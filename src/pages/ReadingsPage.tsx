import { useCallback, useEffect, useMemo, useState } from 'react';
import { Camera, CheckCircle, Cloud, CloudOff, Gauge, Loader2, Search, AlertTriangle, Save, Clock3 } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { StatCard } from '@/components/ui/StatCard';
import { MeterCamera } from '@/components/MeterCamera';
import { recognizeMeterImage } from '@/lib/meter-ocr';
import { addPendingReading, getPendingReadings, startMeterReadingSync, subscribeToMeterQueue, syncPendingReadings, type PendingReading } from '@/lib/mirrorSync';
import { readFieldCache, saveFieldCache } from '@/lib/mirrorOfflineDb';
import { formatNumber, formatRelativeTime, readingStatusLabels, syncStatusLabels } from '@/lib/utils';
import type { Customer, Meter, MeterReading } from '@/types';
import { toast } from 'sonner';

type MeterWithCustomer = Meter & { customers: Customer };
type RosterCache = {
  meters: MeterWithCustomer[];
  readings: MeterReading[];
  tenantName: string;
};
type MeterReadingConflict = {
  id: string;
  meter_id: string;
  project_id: string;
  proposed_reading: number;
  previous_reading: number;
  meter_baseline_at_submission: number;
  reading_date: string;
  evidence_path: string;
  submitted_by_user_id: string;
  status: string;
  operations_recommendation: string | null;
  manager_decision: string | null;
  manager_review_note: string | null;
  created_at: string;
};

const cacheKey = (projectId: string) => `field-roster:${projectId}`;

function normalizeSearch(value: string) {
  return value.trim().toLocaleLowerCase('ar');
}

export function ReadingsPage() {
  const { currentProject } = useProject();
  const { profile } = useAuth();
  const [meters, setMeters] = useState<MeterWithCustomer[]>([]);
  const [readings, setReadings] = useState<MeterReading[]>([]);
  const [tenantName, setTenantName] = useState('');
  const [selectedMeter, setSelectedMeter] = useState<MeterWithCustomer | null>(null);
  const [search, setSearch] = useState('');
  const [showResults, setShowResults] = useState(false);
  const [capturedPhoto, setCapturedPhoto] = useState<{ file: File; previewUrl: string } | null>(null);
  const [form, setForm] = useState({ reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '', gps_lat: '', gps_lng: '', gps_accuracy: '', notes: '' });
  const [online, setOnline] = useState(typeof navigator === 'undefined' ? true : navigator.onLine);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [ocrProcessing, setOcrProcessing] = useState(false);
  const [ocrFailed, setOcrFailed] = useState(false);
  const [manualEntry, setManualEntry] = useState(false);
  const [pageError, setPageError] = useState<string | null>(null);
  const [formError, setFormError] = useState<string | null>(null);
  const [reviewNotes, setReviewNotes] = useState<Record<string, string>>({});
  const [reviewSaving, setReviewSaving] = useState<string | null>(null);
  const [conflicts, setConflicts] = useState<MeterReadingConflict[]>([]);
  const [conflictNotes, setConflictNotes] = useState<Record<string, string>>({});
  const [conflictSaving, setConflictSaving] = useState<string | null>(null);
  const [queuedReadings, setQueuedReadings] = useState<PendingReading[]>([]);
  const [queueReadError, setQueueReadError] = useState<string | null>(null);
  const [queueSyncError, setQueueSyncError] = useState<string | null>(null);
  const [queueRefreshing, setQueueRefreshing] = useState(false);
  const canReviewQuality = profile?.role === 'project_manager' || profile?.role === 'platform_admin' || profile?.role === 'super_admin';
  const canManualException = profile?.role === 'operations_maintenance' || profile?.role === 'platform_admin' || profile?.role === 'super_admin';

  const refreshQueue = useCallback(async () => {
    try {
      const items = await getPendingReadings();
      setQueuedReadings(items.filter((item) => item.projectId === currentProject?.id));
      setQueueReadError(null);
    } catch {
      setQueueReadError('تعذر قراءة طابور المزامنة المحلي. لم يتم اعتبار الطابور فارغاً؛ تحقق من التخزين المحلي قبل متابعة العمل.');
    }
  }, [currentProject?.id]);

  const retryQueue = useCallback(async () => {
    setQueueRefreshing(true);
    setQueueSyncError(null);
    try {
      const result = await syncPendingReadings(true);
      if (result.failed > 0) setQueueSyncError(`تعذرت مزامنة ${result.failed} قراءة. احتفظ النظام بالقراءات المحلية؛ راجع تفاصيل الخطأ وأعد المحاولة بعد معالجة السبب.`);
    } catch (error) {
      setQueueSyncError(error instanceof Error ? error.message : 'تعذرت قراءة الطابور أو بدء المزامنة.');
    } finally {
      setQueueRefreshing(false);
      await refreshQueue();
    }
  }, [refreshQueue]);

  useEffect(() => {
    return startMeterReadingSync();
  }, []);

  useEffect(() => {
    void refreshQueue();
    return subscribeToMeterQueue(() => { void refreshQueue(); });
  }, [refreshQueue]);

  useEffect(() => {
    if (!profile?.id || !online) return;
    void syncPendingReadings().then(() => refreshQueue()).catch((error) => {
      setQueueSyncError(error instanceof Error ? error.message : 'تعذر التحقق من هوية منشئ القراءات المحلية.');
    });
  }, [profile?.id, online, refreshQueue]);

  useEffect(() => {
    const onOnline = () => setOnline(true);
    const onOffline = () => setOnline(false);
    window.addEventListener('online', onOnline);
    window.addEventListener('offline', onOffline);
    return () => { window.removeEventListener('online', onOnline); window.removeEventListener('offline', onOffline); };
  }, []);


  const load = useCallback(async () => {
    if (!currentProject) { setLoading(false); return; }
    setLoading(true);
    setPageError(null);
    const pid = currentProject.id;

    if (!navigator.onLine) {
      const cached = await readFieldCache<RosterCache>(cacheKey(pid));
      if (cached?.data) {
        setMeters(cached.data.meters);
        setReadings(cached.data.readings);
        setTenantName(cached.data.tenantName);
        setLoading(false);
        return;
      }
      setLoading(false);
      setPageError('لا توجد بيانات ميدانية محفوظة على الجهاز لهذا المشروع. اتصل بالإنترنت مرة واحدة لمزامنة قائمة المشتركين والعدادات.');
      return;
    }

    try {
      const [meterResult, readingResult, tenantResult, conflictResult] = await Promise.all([
        supabase.from('meters').select('*, customers!fk_meters_project_customer!inner(*)').eq('project_id', pid).eq('status', 'active').order('meter_number'),
        supabase.from('meter_readings').select('*').eq('project_id', pid).order('reading_date', { ascending: false }).limit(100),
        supabase.from('tenants').select('name_ar').eq('id', currentProject.tenant_id).maybeSingle(),
        supabase.from('meter_reading_conflicts').select('*').eq('project_id', pid).order('created_at', { ascending: false }).limit(50),
      ]);
      if (meterResult.error) throw meterResult.error;
      if (readingResult.error) throw readingResult.error;
      if (conflictResult.error) throw conflictResult.error;
      const roster = {
        meters: (meterResult.data || []) as MeterWithCustomer[],
        readings: (readingResult.data || []) as MeterReading[],
        tenantName: tenantResult.data?.name_ar || currentProject.name_ar,
      };
      setMeters(roster.meters);
      setReadings(roster.readings);
      setConflicts((conflictResult.data || []) as MeterReadingConflict[]);
      setTenantName(roster.tenantName);
      await saveFieldCache(cacheKey(pid), roster);
    } catch (err) {
      const cached = await readFieldCache<RosterCache>(cacheKey(pid));
      if (cached?.data) {
        setMeters(cached.data.meters);
        setReadings(cached.data.readings);
        setTenantName(cached.data.tenantName);
        toast.info('تم فتح آخر نسخة ميدانية محفوظة على الجهاز.');
      } else {
        setPageError(err instanceof Error ? err.message : 'فشل تحميل بيانات القراءة');
      }
    } finally {
      setLoading(false);
    }
  }, [currentProject]);

  useEffect(() => { void load(); }, [load]);

  useEffect(() => {
    if (!currentProject) return;
    const channel = supabase.channel(`mizan-field-${currentProject.id}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, () => { void load(); })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, () => { void load(); })
      .subscribe();
    return () => { void supabase.removeChannel(channel); };
  }, [currentProject, load]);

  const filteredMeters = useMemo(() => {
    const q = normalizeSearch(search);
    if (!q) return meters.slice(0, 30);
    return meters.filter((m) =>
      normalizeSearch(m.customers.name_ar).includes(q) ||
      normalizeSearch(m.customers.phone || '').includes(q) ||
      normalizeSearch(m.meter_number).includes(q) ||
      normalizeSearch(m.serial_number || '').includes(q)
    ).slice(0, 30);
  }, [meters, search]);

  const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Aden' }).format(new Date());
  const alreadyReadToday = selectedMeter
    ? readings.some((r) => r.meter_id === selectedMeter.id && r.business_date === today && !['void','exception'].includes(r.status))
    : false;

  const openCustomer = (meter: MeterWithCustomer) => {
    setSelectedMeter(meter);
    setSearch(meter.customers.name_ar);
    setShowResults(false);
    setCapturedPhoto(null);
    setOcrFailed(false);
    setManualEntry(false);
    setForm({ reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '', gps_lat: '', gps_lng: '', gps_accuracy: '', notes: '' });
    const hasTodayReading = readings.some((r) => r.meter_id === meter.id && r.business_date === today && !['void','exception'].includes(r.status));
    setFormError(hasTodayReading ? 'تم تسجيل قراءة لهذا العداد اليوم. يمنع النظام تكرار القراءة في نفس التاريخ.' : null);
  };

  const captureLocation = () => {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) => setForm((f) => ({ ...f, gps_lat: pos.coords.latitude.toFixed(6), gps_lng: pos.coords.longitude.toFixed(6), gps_accuracy: String(Math.round(pos.coords.accuracy)) })),
      () => undefined,
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
    );
  };

  const handleCapture = async (file: File, previewUrl: string) => {
    if (!selectedMeter) return;
    setCapturedPhoto({ file, previewUrl });
    setForm((f) => ({ ...f, reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '' }));
    setFormError(null);
    setOcrFailed(false);
    setManualEntry(false);
    setOcrProcessing(true);
    captureLocation();
    try {
      const result = await recognizeMeterImage(file, {
        knownMeterNumber: selectedMeter.serial_number || undefined,
        previousReading: selectedMeter.last_reading,
      });
      if (result.readingAmbiguous || result.readingValue == null) {
        throw new Error('تعذر استخراج قراءة واحدة موثوقة. أعد التصوير مع ظهور رقم العداد والقراءة بوضوح.');
      }
      if (!result.meterNumberMatch) {
        throw new Error('تعذر إثبات هوية العداد من الصورة.');
      }
      setForm((f) => ({
        ...f,
        reading_value: String(result.readingValue),
        ai_extracted_value: String(result.readingValue),
        ai_confidence: String(result.readingConfidence),
        detected_meter_serial: result.detectedMeterSerialNumber || '',
      }));
      setOcrFailed(false);
      toast.success('تم التحقق من هوية العداد واستخراج القراءة آلياً.');
    } catch (err) {
      setOcrFailed(true);
      setFormError(err instanceof Error ? err.message : 'تعذر تحليل صورة العداد');
    } finally {
      setOcrProcessing(false);
    }
  };

  const save = async () => {
    if (!selectedMeter || !currentProject || !profile) return;
    setFormError(null);
    if (alreadyReadToday) { setFormError('لا يمكن تسجيل أكثر من قراءة لنفس العداد في نفس التاريخ.'); return; }
    if (!capturedPhoto) { setFormError('تصوير العداد مطلوب قبل الحفظ.'); return; }
    const value = Number(form.reading_value);
    const confidence = Number(form.ai_confidence);
    if (!Number.isFinite(value) || value < 0) { setFormError('القراءة الحالية غير صحيحة.'); return; }
    if (manualEntry) {
      if (!canManualException) { setFormError('هذا الإجراء مخصص لمسؤول التشغيل والصيانة.'); return; }
      if (!form.notes.trim()) { setFormError('الإدخال اليدوي الاستثنائي يتطلب توثيق سبب الإدخال ونتيجة التحقق البشري من هوية العداد.'); return; }
    } else {
      if (!Number.isFinite(confidence) || confidence < 70) { setFormError('الثقة في استخراج القراءة أقل من الحد المسموح. أعد التصوير.'); return; }
      if (!form.detected_meter_serial) { setFormError('تعذر حفظ إثبات هوية العداد المستخرج من الصورة. أعد التصوير.'); return; }
    }
    if (value < selectedMeter.last_reading) { setFormError('القراءة الحالية أقل من القراءة السابقة. يلزم إجراء استثناء معتمد؛ لم تُرسل القراءة.'); return; }

    setSaving(true);
    const readingDate = new Date().toISOString();
    try {
      const queued = await addPendingReading({
        createdByUserId: profile.id,
        customerId: selectedMeter.customer_id!,
        meterId: selectedMeter.id,
        meterNumber: selectedMeter.meter_number,
        meterSerialNumber: selectedMeter.serial_number!,
        projectId: currentProject.id,
        current: value,
        readingDate,
        latitude: form.gps_lat ? Number(form.gps_lat) : null,
        longitude: form.gps_lng ? Number(form.gps_lng) : null,
        accuracy: form.gps_accuracy ? Number(form.gps_accuracy) : null,
        readingSource: manualEntry ? 'MANUAL' : 'OCR',
        aiExtractedValue: manualEntry ? null : value,
        aiConfidence: manualEntry ? null : confidence,
        aiModel: manualEntry ? null : 'local-ocr',
        detectedMeterSerialNumber: manualEntry ? null : form.detected_meter_serial,
        notes: form.notes || null,
      }, capturedPhoto.file);

      // Persist the capture and its evidence before any network request. The queue's
      // clientId is the idempotency key used by both Storage and the governed RPC.
      setSelectedMeter(null);
      setCapturedPhoto(null);
      setOcrFailed(false);
      setManualEntry(false);
      setForm({ reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '', gps_lat: '', gps_lng: '', gps_accuracy: '', notes: '' });

      if (!navigator.onLine) {
        toast.success('تم حفظ القراءة والصورة محلياً. ستتم المزامنة تلقائياً عند عودة الاتصال.');
        return;
      }

      try {
        await syncPendingReadings(true);
        const latest = (await getPendingReadings()).find((item) => item.clientId === queued.clientId);
        if (latest?.status === 'conflict' && latest.serverConflictId) {
          toast.warning('تم تسجيل تعارض القراءة على الخادم. بانتظار تحقيق مسؤول التشغيل والصيانة ثم قرار مدير المشروع؛ لم تتغير القراءة المرجعية أو الفاتورة.');
          void load();
        } else if (latest?.status === 'synced') {
          if (latest.serverQualityReviewStatus === 'pending') {
            toast.success('تم رفع القراءة والأدلة إلى الخادم. القراءة بانتظار مراجعة مدير المشروع، ولم تصدر فاتورة بعد.');
          } else {
            toast.success('تم تسجيل القراءة وحساب الفاتورة تلقائياً. الاعتماد المالي يكون عند التحصيل.');
          }
          void load();
        } else if (latest?.status === 'identity_conflict') {
          toast.warning('حُفظت القراءة والصورة محلياً، لكن المزامنة متوقفة حتى يعود حساب منشئ القراءة. لم يُرفع الدليل ولم تُنسب القراءة إلى مستخدم آخر.');
        } else {
          const detail = latest?.lastError ? ` التفاصيل: ${latest.lastError}` : '';
          toast.warning(`حُفظت القراءة والصورة محلياً، لكن لم يتأكد اكتمال المزامنة. ستبقى محفوظة لإعادة المحاولة.${detail}`);
        }
      } catch (syncError) {
        const detail = syncError instanceof Error ? syncError.message : String(syncError);
        toast.warning(`حُفظت القراءة والصورة محلياً، لكن تعذر التحقق من المزامنة. لا تعاود إدخال القراءة؛ ستبقى في الطابور المحلي. التفاصيل: ${detail}`);
      }
      return;
    } catch (err) {
      setFormError(err instanceof Error ? err.message : 'تعذر تسجيل القراءة');
    } finally {
      setSaving(false);
    }
  };

  const reviewReading = async (readingId: string, decision: 'confirmed' | 'rejected' | 'waived') => {
    const note = (reviewNotes[readingId] || '').trim();
    if (!note) {
      toast.error('أدخل ملاحظة المراجعة قبل اعتماد القرار.');
      return;
    }
    setReviewSaving(readingId);
    try {
      const { data, error } = await supabase.rpc('mrx_review_meter_reading', {
        p_reading_id: readingId,
        p_decision: decision,
        p_note: note,
      });
      if (error) throw error;
      const reviewed = data as MeterReading;
      setReadings((rows) => rows.map((row) => row.id === reviewed.id ? reviewed : row));
      setReviewNotes((notes) => ({ ...notes, [readingId]: '' }));
      toast.success('تم توثيق قرار مراجعة جودة القراءة.');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'تعذر حفظ قرار المراجعة');
    } finally {
      setReviewSaving(null);
    }
  };

  const reviewMeterConflict = async (conflictId: string) => {
    const recommendation = (conflictNotes[conflictId] || '').trim();
    if (!recommendation) { toast.error('وثّق نتيجة التحقيق والتوصية قبل الإرسال.'); return; }
    setConflictSaving(conflictId);
    try {
      const { data, error } = await supabase.rpc('mrx_review_meter_reading_conflict', {
        p_conflict_id: conflictId,
        p_operations_recommendation: recommendation,
      });
      if (error) throw error;
      const reviewed = data as MeterReadingConflict;
      setConflicts((rows) => rows.map((row) => row.id === reviewed.id ? reviewed : row));
      setConflictNotes((notes) => ({ ...notes, [conflictId]: '' }));
      toast.success('تم توثيق تحقيق التشغيل والصيانة. أُحيلت التوصية إلى مدير المشروع؛ لم تتغير القراءة أو الفاتورة.');
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'تعذر توثيق التحقيق التشغيلي');
    } finally { setConflictSaving(null); }
  };

  const decideMeterConflict = async (conflictId: string, decision: 'approved' | 'rejected') => {
    const note = (conflictNotes[conflictId] || '').trim();
    if (!note) { toast.error('أدخل مبرر قرار مدير المشروع.'); return; }
    setConflictSaving(conflictId);
    try {
      const { data, error } = await supabase.rpc('mrx_decide_meter_reading_conflict', {
        p_conflict_id: conflictId,
        p_decision: decision,
        p_note: note,
      });
      if (error) throw error;
      const decided = data as MeterReadingConflict;
      setConflicts((rows) => rows.map((row) => row.id === decided.id ? decided : row));
      setConflictNotes((notes) => ({ ...notes, [conflictId]: '' }));
      toast.success(decision === 'approved'
        ? 'تم اعتماد توصية التشغيل والصيانة. لم يُعدّل النظام القراءة المرجعية أو الفاتورة؛ يلزم تنفيذ معالجة فنية/مالية معتمدة مستقلة.'
        : 'تم رفض توصية التشغيل والصيانة وتوثيق القرار. لم تتغير القراءة المرجعية أو الفاتورة.');
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'تعذر حفظ قرار مدير المشروع');
    } finally { setConflictSaving(null); }
  };

  const consumption = selectedMeter && form.reading_value ? Math.max(Number(form.reading_value) - Number(selectedMeter.last_reading), 0) : 0;
  const unresolvedQueue = queuedReadings.filter((item) => item.status !== 'synced');
  const failedQueueCount = unresolvedQueue.filter((item) => item.status === 'failed').length;
  const conflictQueueCount = unresolvedQueue.filter((item) => item.status === 'conflict').length;
  const retryableQueueCount = unresolvedQueue.filter((item) => item.status === 'pending' || item.status === 'failed' || (item.status === 'identity_conflict' && item.createdByUserId === profile?.id)).length;
  const identityConflictCount = unresolvedQueue.filter((item) => item.status === 'identity_conflict').length;

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  if (loading) return <LoadingSpinner label="جاري تجهيز سجل القراءة الميداني..." />;
  if (pageError) return <ErrorState message={pageError} onRetry={load} />;

  return (
    <div className="space-y-6 animate-fade-in" dir="rtl">
      <div className="flex items-start justify-between flex-wrap gap-3">
        <div>
          <h1 className="text-2xl font-bold text-neutral-900">قراءة العدادات</h1>
          <p className="text-sm text-neutral-500 mt-1">{tenantName || currentProject.name_ar} · {currentProject.name_ar}</p>
        </div>
        <div className={`flex items-center gap-2 px-3 py-2 rounded-lg text-sm font-medium ${online ? 'bg-success-50 text-success-700' : 'bg-warning-50 text-warning-700'}`}>
          {online ? <><Cloud size={16}/> متصل</> : <><CloudOff size={16}/> وضع العمل دون اتصال</>}
        </div>
      </div>

      <div className="grid grid-cols-2 md:grid-cols-3 gap-4">
        <StatCard title="عدادات نشطة" value={formatNumber(meters.length)} icon={Gauge} color="primary"/>
        <StatCard title="قراءات مسجلة" value={formatNumber(readings.length)} icon={CheckCircle} color="success"/>
        <StatCard title="آخر مزامنة" value={online ? 'متصل' : 'محلي'} icon={Clock3} color={online ? 'success' : 'warning'}/>
      </div>

      <section className="card p-4 space-y-3" aria-label="حالة مزامنة القراءات المحلية">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div><h2 className="font-bold text-neutral-900">مزامنة القراءات المحفوظة محلياً</h2><p className="text-sm text-neutral-500 mt-1">غير مكتملة: {formatNumber(unresolvedQueue.length)} · فشلت محاولتها: {formatNumber(failedQueueCount)} · تعارض قراءة: {formatNumber(conflictQueueCount)} · تعارض هوية: {formatNumber(identityConflictCount)}</p></div>
          <button className="btn-secondary text-sm" disabled={!online || queueRefreshing || retryableQueueCount === 0 || !!queueReadError} onClick={() => void retryQueue()}>{queueRefreshing ? 'جارٍ التحقق والمزامنة...' : 'إعادة محاولة المزامنة'}</button>
        </div>
        {queueReadError && <div role="alert" className="p-3 rounded-lg bg-error-50 text-error-700 text-sm"><AlertTriangle size={16} className="inline ml-1"/>{queueReadError}</div>}
        {queueSyncError && <div role="alert" className="p-3 rounded-lg bg-warning-50 text-warning-800 text-sm"><AlertTriangle size={16} className="inline ml-1"/>{queueSyncError}</div>}
        {!queueReadError && unresolvedQueue.length === 0 && <p className="text-sm text-success-700">لا توجد قراءات محلية بانتظار المزامنة لهذا المشروع.</p>}
        {unresolvedQueue.length > 0 && <ul className="space-y-2">{unresolvedQueue.slice(0, 5).map((item) => <li key={item.clientId} className="rounded-lg border p-3 text-sm"><div className="flex flex-wrap justify-between gap-2"><span className="font-medium">العداد {item.meterNumber}</span><span className={item.status === 'conflict' ? 'text-warning-800 font-semibold' : item.status === 'identity_conflict' || item.status === 'failed' ? 'text-error-700' : 'text-warning-700'}>{item.status === 'conflict' ? 'تتطلب مراجعة تشغيلية' : item.status === 'identity_conflict' ? 'مقيدة بهوية المنشئ' : item.status === 'failed' ? 'فشلت المزامنة' : item.status === 'syncing' ? 'جارٍ المزامنة' : 'بانتظار المزامنة'}</span></div>{item.status === 'conflict' && <p className="mt-1 text-xs text-warning-800">{item.serverConflictId ? `سُجلت الحالة لدى الخادم برقم ${item.serverConflictId}. لم تُعتمد القراءة ولم تتغير القراءة المرجعية أو الفاتورة؛ يتولى مسؤول التشغيل والصيانة التحقيق ثم يقرر مدير المشروع.` : 'لم يثبت تسجيل الحالة على الخادم بعد. احتفظ بالصورة ولا تعاود إدخال القراءة؛ ستعاد محاولة التسجيل الآمن عند معالجة سبب الفشل.'}</p>}{item.status === 'identity_conflict' && <p className="mt-1 text-xs text-error-700">{item.createdByUserId ? 'هذه القراءة مرتبطة بحساب منشئها. سجّل الدخول بالحساب الأصلي قبل إعادة المزامنة.' : 'هذه قراءة من طابور قديم لا يحتوي على هوية منشئ موثوقة. أوقف النظام مزامنتها ولم يغيّر نسبتها؛ احتفظ بالدليل ولا تعاود إدخالها قبل مراجعة موثقة.'}</p>}{item.lastError && <p className="mt-1 text-xs text-error-700 break-words">تفاصيل الخطأ: {item.lastError}</p>}</li>)}</ul>}
        {unresolvedQueue.length > 5 && <p className="text-xs text-neutral-500">تُعرض أول 5 قراءات من أصل {formatNumber(unresolvedQueue.length)} قراءة غير متزامنة.</p>}
      </section>

      {(conflicts.length > 0 || canManualException || canReviewQuality) && <section className="card p-5 space-y-3" aria-label="تعارضات قراءات العدادات">
        <div><h2 className="font-bold text-neutral-900">تعارضات قراءات العدادات</h2><p className="text-xs text-neutral-500 mt-1">مسار التحقيق والتوصية والقرار موثق على الخادم. اعتماد التوصية لا يغير القراءة المرجعية أو الفاتورة تلقائياً.</p></div>
        {conflicts.length === 0 ? <p className="text-sm text-neutral-500">لا توجد حالات تعارض مسجلة لهذا المشروع.</p> : <ul className="space-y-3">{conflicts.map((conflict) => <li key={conflict.id} className="rounded-lg border p-3 space-y-2">
          <div className="flex flex-wrap items-center justify-between gap-2"><span className="font-semibold">العداد {conflict.meter_id}</span><Badge status={conflict.status === 'decision_rejected' ? 'error' : conflict.status === 'decision_approved' ? 'success' : 'warning'} label={conflict.status === 'pending_operations_review' ? 'بانتظار تحقيق التشغيل والصيانة' : conflict.status === 'pending_project_manager_decision' ? 'بانتظار قرار مدير المشروع' : conflict.status === 'decision_approved' ? 'التوصية معتمدة — المعالجة لم تطبق' : 'التوصية مرفوضة'}/></div>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-2 text-xs"><div>القراءة السابقة: <strong>{formatNumber(conflict.previous_reading)}</strong></div><div>القراءة المقترحة: <strong>{formatNumber(conflict.proposed_reading)}</strong></div><div>القراءة المرجعية عند الإرسال: <strong>{formatNumber(conflict.meter_baseline_at_submission)}</strong></div><div>تاريخ القراءة: <strong>{formatRelativeTime(conflict.reading_date)}</strong></div></div>
          <p className="text-xs text-neutral-500 break-all">الدليل: {conflict.evidence_path}</p>
          {conflict.operations_recommendation && <p className="text-sm bg-neutral-50 rounded p-2">توصية التشغيل والصيانة: {conflict.operations_recommendation}</p>}
          {conflict.manager_review_note && <p className="text-sm bg-neutral-50 rounded p-2">قرار مدير المشروع: {conflict.manager_review_note}</p>}
          {conflict.status === 'pending_operations_review' && canManualException && <div className="space-y-2"><textarea className="input-field min-h-20" placeholder="وثّق نتيجة التحقيق والتوصية الفنية المقترحة." value={conflictNotes[conflict.id] || ''} onChange={(event) => setConflictNotes((notes) => ({ ...notes, [conflict.id]: event.target.value }))} disabled={conflictSaving === conflict.id}/><button className="btn-secondary text-sm" disabled={conflictSaving === conflict.id} onClick={() => void reviewMeterConflict(conflict.id)}>إحالة التوصية إلى مدير المشروع</button></div>}
          {conflict.status === 'pending_project_manager_decision' && canReviewQuality && <div className="space-y-2"><textarea className="input-field min-h-20" placeholder="مبرر اعتماد أو رفض توصية التشغيل والصيانة." value={conflictNotes[conflict.id] || ''} onChange={(event) => setConflictNotes((notes) => ({ ...notes, [conflict.id]: event.target.value }))} disabled={conflictSaving === conflict.id}/><div className="flex flex-wrap gap-2"><button className="btn-secondary text-sm" disabled={conflictSaving === conflict.id} onClick={() => void decideMeterConflict(conflict.id,'approved')}>اعتماد التوصية</button><button className="btn-secondary text-sm" disabled={conflictSaving === conflict.id} onClick={() => void decideMeterConflict(conflict.id,'rejected')}>رفض التوصية</button></div></div>}
          {conflict.status === 'decision_approved' && <p className="text-xs text-warning-800">اعتماد التوصية لا يطبق إعادة ضبط العداد أو تصحيح القراءة أو أي أثر مالي. يلزم تحديد إجراء المعالجة المعتمد قبل تغيير البيانات.</p>}
        </li>)}</ul>}
      </section>}

      <section className="card p-5">
        <div className="flex items-center gap-2 mb-4"><Search size={19} className="text-primary-700"/><h2 className="font-bold text-neutral-900">اختر المشترك</h2></div>
        <div className="relative">
          <input
            className="input-field pr-10 text-base"
            placeholder="ابحث باسم المشترك أو رقم الهاتف أو رقم العداد أو الرقم التسلسلي..."
            value={search}
            onChange={(e) => { setSearch(e.target.value); setShowResults(true); }}
            onFocus={() => setShowResults(true)}
            autoComplete="off"
          />
          <Search size={18} className="absolute right-3 top-1/2 -translate-y-1/2 text-neutral-400"/>
          {showResults && filteredMeters.length > 0 && (
            <div className="absolute z-30 mt-2 w-full bg-white border border-neutral-200 rounded-xl shadow-xl max-h-80 overflow-y-auto">
              {filteredMeters.map((m) => (
                <button key={m.id} className="w-full text-right px-4 py-3 hover:bg-neutral-50 border-b last:border-0" onMouseDown={(e) => e.preventDefault()} onClick={() => openCustomer(m)}>
                  <div className="flex items-center justify-between gap-4">
                    <div><p className="font-semibold text-neutral-900">{m.customers.name_ar}</p><p className="text-xs text-neutral-500 mt-1">{m.customers.phone || 'بدون هاتف'} · هوية العداد: {m.serial_number || 'غير مسجلة'}</p></div>
                  </div>
                </button>
              ))}
            </div>
          )}
        </div>
      </section>

      {selectedMeter && (
        <section className="card p-5 space-y-5">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4 bg-neutral-50 rounded-xl p-4">
            <div><p className="text-xs text-neutral-400">المشترك</p><p className="font-bold">{selectedMeter.customers.name_ar}</p></div>
            <div><p className="text-xs text-neutral-400">هوية العداد (الرقم التسلسلي)</p><p className="font-bold">{selectedMeter.serial_number || 'غير مسجلة'}</p></div>
            <div><p className="text-xs text-neutral-400">الهاتف</p><p className="font-bold">{selectedMeter.customers.phone || '—'}</p></div>
            <div><p className="text-xs text-neutral-400">القراءة السابقة</p><p className="font-bold text-primary-700">{formatNumber(selectedMeter.last_reading)}</p></div>
          </div>

          {alreadyReadToday && <div className="p-3 rounded-lg bg-warning-50 text-warning-800 text-sm flex gap-2"><AlertTriangle size={18}/> توجد قراءة مسجلة لهذا العداد اليوم. يمنع النظام أي قراءة ثانية في نفس التاريخ.</div>}

          <div className="border rounded-xl p-4 bg-neutral-50/70">
            <div className="flex items-center gap-2 mb-3"><Camera size={18} className="text-primary-700"/><h3 className="font-bold">تصوير العداد والتحقق</h3></div>
            <p className="text-xs text-neutral-500 mb-3">يجب أن يظهر الرقم التسلسلي للعداد والقراءة في الصورة. يتم التحقق آلياً من التطابق قبل تسجيل القراءة؛ لا يوجد اعتماد مالي للقراءة.</p>
            <MeterCamera initialPreview={capturedPhoto?.previewUrl} disabled={saving || alreadyReadToday} onCapture={handleCapture}/>
            {ocrProcessing && <div className="mt-3 flex items-center gap-2 text-sm text-primary-700"><Loader2 size={16} className="animate-spin"/> جارٍ التحقق من هوية العداد واستخراج القراءة...</div>}
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div><label className="label-field">القراءة الحالية</label><input className="input-field text-lg font-bold" value={form.reading_value} readOnly={!manualEntry} inputMode={manualEntry ? 'decimal' : undefined} onChange={(e) => setForm({ ...form, reading_value: e.target.value })} placeholder={manualEntry ? 'أدخل القراءة التي تحققت منها' : 'تُملأ تلقائياً من الصورة'}/></div>
            <div><label className="label-field">الاستهلاك المحسوب</label><div className="input-field bg-neutral-50 font-bold">{formatNumber(consumption)} م³</div></div>
            <div><label className="label-field">ثقة الاستخراج</label><div className="input-field bg-neutral-50">{manualEntry ? 'إدخال يدوي — دون ثقة OCR' : form.ai_confidence ? `${form.ai_confidence}%` : '—'}</div></div>
          </div>

          <div><label className="label-field">{manualEntry ? 'سبب الإدخال اليدوي ونتيجة التحقق من هوية العداد (إلزامي)' : 'ملاحظة ميدانية (اختيارية)'}</label><textarea className="input-field min-h-20" required={manualEntry} value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} placeholder={manualEntry ? 'وثّق سبب تعذر OCR وكيف تحققت من هوية العداد والقراءة.' : 'تُستخدم فقط عند الحاجة لتوثيق ملاحظة ميدانية.'}/></div>

          {formError && <div className="p-3 rounded-lg bg-error-50 text-error-700 text-sm flex gap-2"><AlertTriangle size={18}/>{formError}</div>}
          {ocrFailed && capturedPhoto && !manualEntry && <div className="rounded-lg border border-warning-300 bg-warning-50 p-3 space-y-2"><p className="text-sm text-warning-900">الصورة محفوظة في النموذج لكن تعذر إكمال OCR. الإدخال اليدوي الاستثنائي مخصص لمسؤول التشغيل والصيانة، ويخضع لمراجعة مدير المشروع قبل تحديث القراءة المرجعية أو إصدار الفاتورة.</p>{canManualException ? <button type="button" className="btn-secondary text-sm" disabled={saving || ocrProcessing} onClick={() => { setManualEntry(true); setForm((current) => ({ ...current, reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '' })); setFormError(null); }}>الانتقال إلى الإدخال اليدوي الاستثنائي</button> : <p className="text-xs text-warning-900">أحِل القراءة والأدلة إلى مسؤول التشغيل والصيانة؛ لا تستخدم إدخالاً يدوياً بحساب قارئ العدادات.</p>}</div>}
          {manualEntry && <div role="note" className="rounded-lg border border-warning-300 bg-warning-50 p-3 text-sm text-warning-900">يتطلب هذا المسار صلاحية meter.exception وتوثيق السبب. لا يسمح بتسجيل قراءة أقل من القراءة السابقة؛ تعارض انخفاض القراءة ينتظر إجراءً معتمداً منفصلاً.</div>}

          <div className="flex gap-3">
            <button className="btn-secondary flex-1" onClick={() => setSelectedMeter(null)}>إلغاء</button>
            <button className="btn-primary flex-1" disabled={saving || ocrProcessing || alreadyReadToday || !form.reading_value || !capturedPhoto} onClick={save}>
              {saving ? <><Loader2 size={17} className="animate-spin"/> جاري الحفظ...</> : <><Save size={17}/> حفظ القراءة</>}
            </button>
          </div>

          <div className="text-xs text-neutral-500">
            القراءة العادية غير المتطلبة للمراجعة تُسجل وتصدر فاتورتها ضمن المعاملة. أي قراءة عليها إشارة جودة أو إدخال استثنائي تبقى معلقة حتى اعتماد مدير المشروع، ولا تُحدّث القراءة المرجعية أو تصدر فاتورة قبل الاعتماد.
          </div>
        </section>
      )}

      <section>
        <h2 className="text-lg font-bold mb-3">آخر القراءات</h2>
        {readings.length === 0 ? <div className="card"><EmptyState icon={Gauge} title="لا توجد قراءات مسجلة"/></div> :
          <div className="card overflow-x-auto"><table className="w-full text-sm"><thead><tr className="text-right text-xs text-neutral-400 bg-neutral-50 border-b">
            <th className="px-4 py-3">المشترك</th><th className="px-4 py-3">هوية العداد</th><th className="px-4 py-3">السابقة</th><th className="px-4 py-3">الحالية</th><th className="px-4 py-3">الاستهلاك</th><th className="px-4 py-3">الحالة</th><th className="px-4 py-3">التاريخ</th>
          </tr></thead><tbody className="divide-y">
            {readings.slice(0,30).map((r) => {
              const meter = meters.find((m) => m.id === r.meter_id);
              return <tr key={r.id}><td className="px-4 py-3">{meter?.customers.name_ar || '—'}</td><td className="px-4 py-3">{meter?.serial_number || '—'}</td><td className="px-4 py-3">{formatNumber(r.previous_reading)}</td><td className="px-4 py-3 font-semibold">{formatNumber(r.reading_value)}</td><td className="px-4 py-3">{formatNumber(r.consumption)} م³</td><td className="px-4 py-3">
  <div className="flex flex-wrap gap-1 items-center">
    <Badge status={r.status} label={readingStatusLabels[r.status] || r.status}/>
    {r.anomaly_flag && <Badge status="warning" label={r.quality_review_status === 'pending' ? 'مراجعة مطلوبة' : `مراجعة: ${r.quality_review_status}`}/>}
  </div>
  {r.anomaly_flag && r.anomaly_reason && <div className="text-[11px] text-warning-700 mt-1">{r.anomaly_reason}</div>}
  {r.anomaly_flag && r.quality_review_status === 'pending' && canReviewQuality && (
    <div className="mt-2 space-y-2 min-w-[260px]">
      <input
        className="input-field text-xs"
        placeholder="سبب/ملاحظة المراجعة (مطلوب)"
        value={reviewNotes[r.id] || ''}
        onChange={(e) => setReviewNotes((notes) => ({ ...notes, [r.id]: e.target.value }))}
        disabled={reviewSaving === r.id}
      />
      <div className="flex flex-wrap gap-1">
        <button className="btn-secondary text-xs px-2 py-1" disabled={reviewSaving === r.id} onClick={() => void reviewReading(r.id, 'confirmed')}>تأكيد القراءة</button>
        <button className="btn-secondary text-xs px-2 py-1" disabled={reviewSaving === r.id} onClick={() => void reviewReading(r.id, 'rejected')}>رفض القراءة</button>
        <button className="btn-secondary text-xs px-2 py-1" disabled={reviewSaving === r.id} onClick={() => void reviewReading(r.id, 'waived')}>تجاوز الإشارة</button>
      </div>
    </div>
  )}
  {r.quality_review_note && <div className="text-[11px] text-neutral-500 mt-1">ملاحظة المراجعة: {r.quality_review_note}</div>}
</td><td className="px-4 py-3 text-xs text-neutral-400">{formatRelativeTime(r.reading_date)}</td></tr>;
            })}
          </tbody></table></div>}
      </section>
    </div>
  );
}