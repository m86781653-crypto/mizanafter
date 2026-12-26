import { getYemenBusinessDate } from '@/lib/report-utils';
import { meterPhotoInstant } from '@/lib/evidenceValidation';
import { FieldError, toArabicError } from '@/lib/arabic-error';
import { differsFromOcr } from '../lib/reading-governance';
import { startAuthenticatedRealtime, subscribeWithRefresh } from '@/lib/realtime-subscription';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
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
import { idbDeleteOwnedQueueWithPhoto, readFieldCache, saveFieldCache } from '@/lib/mirrorOfflineDb';
import { formatDateTime, formatNumber, formatRelativeTime, readingStatusLabels, displayLabel } from '@/lib/utils';
import type { Customer, Meter, MeterReading } from '@/types';
import { toast } from 'sonner';

type MeterWithCustomer = Meter & {
  subscriber_capture_revision?: string;
  customers: Customer & { subscriber_capture_revision?: string };
};
type RosterCache = {
  meters: MeterWithCustomer[];
  readings: MeterReading[];
};
type CaptureContext = {
  meterId: string | undefined;
  projectId: string | undefined;
  userId: string | undefined;
  key: string;
};
type CaptureBinding = { context: CaptureContext; generation: number };

const emptyReadingForm = {
  reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '',
  gps_lat: '', gps_lng: '', gps_accuracy: '', notes: '',
};

// Catalog grants plus the legacy super_admin alias. The governance migration
// removes the earlier project_manager grant when it rebuilds the role.
const meterExceptionRoles: readonly string[] = [
  'platform_admin', 'super_admin', 'tenant_manager', 'operations_officer',
  'operations_maintenance', 'data_exception_officer',
];

const cacheKey = (userId: string, projectId: string) => `field-roster:${userId}:${projectId}`;

function normalizeSearch(value: string) {
  return value.trim().toLocaleLowerCase('ar');
}

export function ReadingsPage() {
  const { currentProject } = useProject();
  const { profile, user, session, loading: authLoading } = useAuth();
  const role = profile?.role;
  const canCapture = role === 'meter_reader' || role === 'tenant_manager';
  const canReview = role === 'project_manager';
  const canException = role !== undefined && meterExceptionRoles.includes(role);
  const realtimeUserId = authLoading ? undefined : user?.id;
  const realtimeToken = authLoading ? undefined : session?.access_token;
  const [meters, setMeters] = useState<MeterWithCustomer[]>([]);
  const [readings, setReadings] = useState<MeterReading[]>([]);
  const [selectedMeter, setSelectedMeter] = useState<MeterWithCustomer | null>(null);
  const [search, setSearch] = useState('');
  const [showResults, setShowResults] = useState(false);
  const [capturedPhoto, setCapturedPhoto] = useState<(CaptureBinding & { file: File }) | null>(null);
  const [form, setForm] = useState(emptyReadingForm);
  const [online, setOnline] = useState(typeof navigator === 'undefined' ? true : navigator.onLine);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [ocrProcessing, setOcrProcessing] = useState(false);
  const [ocrFailed, setOcrFailed] = useState(false);
  const [manualEntry, setManualEntry] = useState(false);
  const ocrMismatch = !manualEntry && !!form.reading_value.trim() && !!form.ai_extracted_value &&
    differsFromOcr(Number(form.reading_value), Number(form.ai_extracted_value));
  const [pageError, setPageError] = useState<string | null>(null);
  const [formError, setFormError] = useState<string | null>(null);
  const [reviewNotes, setReviewNotes] = useState<Record<string, string>>({});
  const [reviewSaving, setReviewSaving] = useState<string | null>(null);
  const [queuedReadings, setQueuedReadings] = useState<PendingReading[]>([]);
  const [queueReadError, setQueueReadError] = useState<string | null>(null);
  const [queueSyncError, setQueueSyncError] = useState<string | null>(null);
  const [queueRefreshing, setQueueRefreshing] = useState(false);
  const queueRefreshGeneration = useRef(0);
  const rosterLoadGeneration = useRef(0);
  const activeRosterKey = useRef<string | null>(null);
  const captureGeneration = useRef(0);
  const activeCaptureContext = useRef<CaptureContext | null>(null);
  const [cameraRevision, setCameraRevision] = useState(0);
  const projectId = currentProject?.id;
  const meterId = selectedMeter?.id;
  const userId = user?.id;
  const rosterKey = !authLoading && userId?.trim() && projectId?.trim() ? cacheKey(userId, projectId) : null;
  const captureContext = useMemo<CaptureContext>(() => ({
    projectId, meterId, userId,
    key: JSON.stringify([projectId, meterId, userId, canCapture, cameraRevision]),
  }), [projectId, meterId, userId, canCapture, cameraRevision]);

  const clearCapture = useCallback((keepNotes = false) => {
    captureGeneration.current += 1;
    setCapturedPhoto(null);
    setForm(current => ({ ...emptyReadingForm, notes: keepNotes ? current.notes : '' }));
    setOcrProcessing(false);
    setOcrFailed(false);
    setManualEntry(false);
    return captureGeneration.current;
  }, []);

  useLayoutEffect(() => {
    activeCaptureContext.current = captureContext;
    clearCapture();
    return () => { activeCaptureContext.current = null; };
  }, [captureContext, clearCapture]);

  const isCurrentCapture = ({ context, generation }: CaptureBinding) =>
    activeCaptureContext.current === context && captureGeneration.current === generation;

  const onCameraClear = () => {
    if (activeCaptureContext.current !== captureContext) return;
    clearCapture(true);
    setFormError(null);
  };

  const refreshQueue = useCallback(async () => {
    const generation = ++queueRefreshGeneration.current;
    const requestedUserId = user?.id;
    if (!requestedUserId) {
      setQueuedReadings([]);
      setQueueReadError(null);
      return;
    }
    try {
      const items = await getPendingReadings();
      const { data: { session } } = await supabase.auth.getSession();
      if (generation !== queueRefreshGeneration.current || session?.user.id !== requestedUserId) return;
      setQueuedReadings(items.filter((item) => item.projectId === currentProject?.id));
      setQueueReadError(null);
    } catch {
      if (generation !== queueRefreshGeneration.current) return;
      setQueuedReadings([]);
      setQueueReadError('تعذر فتح القراءات المحفوظة. تحقق من مساحة الهاتف قبل المتابعة.');
    }
  }, [currentProject?.id, user?.id]);

  const retryQueue = useCallback(async () => {
    setQueueRefreshing(true);
    setQueueSyncError(null);
    try {
      const result = await syncPendingReadings(true);
      if (result.failed > 0) setQueueSyncError(`تعذرت مزامنة ${result.failed} قراءة. راجع القراءات قبل إعادة المحاولة.`);
    } catch (error) {
      setQueueSyncError(toArabicError(error));
    } finally {
      setQueueRefreshing(false);
      await refreshQueue();
    }
  }, [refreshQueue]);

  useEffect(() => {
    if (!user?.id) return;
    return startMeterReadingSync();
  }, [user?.id]);

  useEffect(() => {
    queueRefreshGeneration.current += 1;
    setQueuedReadings([]);
    setQueueReadError(null);
    void refreshQueue();
    const unsubscribe = subscribeToMeterQueue(() => { void refreshQueue(); });
    return () => {
      queueRefreshGeneration.current += 1;
      unsubscribe();
    };
  }, [refreshQueue]);

  useEffect(() => {
    const onOnline = () => setOnline(true);
    const onOffline = () => setOnline(false);
    window.addEventListener('online', onOnline);
    window.addEventListener('offline', onOffline);
    return () => { window.removeEventListener('online', onOnline); window.removeEventListener('offline', onOffline); };
  }, []);


  const load = useCallback(async () => {
    if (!projectId || !rosterKey || activeRosterKey.current !== rosterKey) return;
    const generation = ++rosterLoadGeneration.current;
    const isCurrent = () => activeRosterKey.current === rosterKey && rosterLoadGeneration.current === generation;
    setLoading(true);
    setPageError(null);

    try {
      if (!navigator.onLine) {
        const cached = await readFieldCache<RosterCache>(rosterKey);
        if (!isCurrent()) return;
        if (cached?.data) {
          setMeters(cached.data.meters);
          setReadings(cached.data.readings);
        } else {
          setPageError('لا توجد بيانات ميدانية محفوظة على الجهاز لهذا المشروع. اتصل بالإنترنت مرة واحدة لمزامنة قائمة المشتركين والعدادات.');
        }
        return;
      }

      const [meterResult, readingResult] = await Promise.all([
        supabase.from('meters').select('*, customers!fk_meters_project_customer!inner(*)').eq('project_id', projectId).eq('status', 'active').order('meter_number'),
        supabase.from('meter_readings').select('*').eq('project_id', projectId).order('reading_date', { ascending: false }).limit(100),
      ]);
      if (!isCurrent()) return;
      if (meterResult.error) throw meterResult.error;
      if (readingResult.error) throw readingResult.error;
      const roster = {
        meters: (meterResult.data || []) as MeterWithCustomer[],
        readings: (readingResult.data || []) as MeterReading[],
      };
      setMeters(roster.meters);
      setReadings(roster.readings);
      await saveFieldCache(rosterKey, roster);
    } catch (err) {
      if (!isCurrent()) return;
      const cached = await readFieldCache<RosterCache>(rosterKey);
      if (!isCurrent()) return;
      if (cached?.data) {
        setMeters(cached.data.meters);
        setReadings(cached.data.readings);
        toast.info('تم فتح آخر نسخة ميدانية محفوظة على الجهاز.');
      } else {
        setPageError(toArabicError(err));
      }
    } finally {
      if (isCurrent()) setLoading(false);
    }
  }, [projectId, rosterKey]);

  useLayoutEffect(() => {
    activeRosterKey.current = rosterKey;
    setMeters([]);
    setReadings([]);
    setSelectedMeter(null);
    setSearch('');
    setShowResults(false);
    setFormError(null);
    setPageError(null);
    setReviewNotes({});
    setReviewSaving(null);
    setQueueSyncError(null);
    setQueueRefreshing(false);
    setLoading(Boolean(rosterKey));
    return () => {
      activeRosterKey.current = null;
      rosterLoadGeneration.current += 1;
    };
  }, [rosterKey]);

  useEffect(() => {
    void load();
  }, [load]);

  useEffect(() => {
    if (!currentProject || !realtimeUserId || !realtimeToken) return;
    return startAuthenticatedRealtime(supabase, realtimeToken, () => {
      const channel = supabase.channel(`mizan-field-${currentProject.id}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, () => { void load(); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, () => { void load(); });
      const refresh = () => { void load(); };
      const stop = subscribeWithRefresh(channel, 'readings', refresh);
      return () => { stop(); void supabase.removeChannel(channel); };
    });
  }, [currentProject, load, realtimeUserId, realtimeToken]);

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

  const readingDay = getYemenBusinessDate(capturedPhoto ? new Date(capturedPhoto.file.lastModified) : new Date());
  const alreadyReadToday = selectedMeter
    ? readings.some((r) => r.meter_id === selectedMeter.id && r.business_date === readingDay && !['void','exception'].includes(r.status))
    : false;

  const openCustomer = (meter: MeterWithCustomer) => {
    activeCaptureContext.current = null;
    setCameraRevision(revision => revision + 1);
    setSelectedMeter(meter);
    setSearch(meter.customers.name_ar);
    setShowResults(false);
    const today = getYemenBusinessDate();
    const hasTodayReading = readings.some((r) => r.meter_id === meter.id && r.business_date === today && !['void','exception'].includes(r.status));
    setFormError(hasTodayReading ? 'تم تسجيل قراءة لهذا العداد اليوم. يمنع النظام تكرار القراءة في نفس التاريخ.' : null);
  };

  const captureLocation = (binding: CaptureBinding) => {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        if (!isCurrentCapture(binding)) return;
        setForm((f) => ({
          ...f,
          gps_lat: pos.coords.latitude.toFixed(6),
          gps_lng: pos.coords.longitude.toFixed(6),
          gps_accuracy: String(Math.round(pos.coords.accuracy)),
        }));
      },
      () => undefined,
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
    );
  };

  const handleCapture = async (file: File, previewUrl: string) => {
    if (!canCapture || !selectedMeter || !projectId || !userId || activeCaptureContext.current !== captureContext) {
      URL.revokeObjectURL(previewUrl);
      return;
    }
    const binding = { context: captureContext, generation: clearCapture(true) };
    setCapturedPhoto({ ...binding, file });
    setFormError(null);
    setOcrProcessing(true);
    captureLocation(binding);
    try {
      const result = await recognizeMeterImage(file, {
        knownMeterNumber: selectedMeter.serial_number || undefined,
        previousReading: selectedMeter.last_reading,
      });
      if (!isCurrentCapture(binding)) return;
      if (result.readingAmbiguous || result.readingValue == null) {
        throw new FieldError('تعذر استخراج قراءة واحدة موثوقة. أعد التصوير مع ظهور رقم العداد والقراءة بوضوح.');
      }
      if (!result.meterNumberMatch) {
        throw new FieldError('تعذر إثبات هوية العداد من الصورة.');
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
      if (!isCurrentCapture(binding)) return;
      setOcrFailed(true);
      setFormError(toArabicError(err));
    } finally {
      if (isCurrentCapture(binding)) setOcrProcessing(false);
    }
  };

  const save = async () => {
    if (!canCapture || (manualEntry && !canException) || !selectedMeter || !currentProject || !profile || !user?.id) return;
    setFormError(null);
    if (alreadyReadToday) { setFormError('لا يمكن تسجيل أكثر من قراءة لنفس العداد في نفس التاريخ.'); return; }
    if (!capturedPhoto || !isCurrentCapture(capturedPhoto)) { setFormError('تصوير العداد مطلوب قبل الحفظ.'); return; }
    if (!form.reading_value.trim()) { setFormError('القراءة الحالية غير صحيحة.'); return; }
    if (!manualEntry && (ocrMismatch || !form.ai_extracted_value)) {
      setFormError('القيمة المدخلة لا تطابق الصورة. راجع القراءة أو أعد التصوير.');
      return;
    }
    const value = Number(form.reading_value);
    const confidence = Number(form.ai_confidence);
    if (!Number.isFinite(value) || value < 0) { setFormError('القراءة الحالية غير صحيحة.'); return; }
    if (manualEntry) {
      if (!form.notes.trim()) { setFormError('الإدخال اليدوي الاستثنائي يتطلب توثيق سبب الإدخال ونتيجة التحقق البشري من هوية العداد.'); return; }
    } else {
      if (!Number.isFinite(confidence) || confidence < 70) { setFormError('الثقة في استخراج القراءة أقل من الحد المسموح. أعد التصوير.'); return; }
      if (!form.detected_meter_serial) { setFormError('تعذر حفظ إثبات هوية العداد المستخرج من الصورة. أعد التصوير.'); return; }
    }
    if (value < selectedMeter.last_reading) { setFormError('القراءة الحالية أقل من القراءة السابقة. يلزم إجراء استثناء معتمد؛ لم تُرسل القراءة.'); return; }

    setSaving(true);
    const readingDate = meterPhotoInstant(capturedPhoto.file);
    try {
      const queued = await addPendingReading({
        customerId: selectedMeter.customer_id!,
        meterId: selectedMeter.id,
        meterNumber: selectedMeter.meter_number,
        meterSerialNumber: selectedMeter.serial_number!,
        meterRevision: selectedMeter.subscriber_capture_revision,
        customerRevision: selectedMeter.customers.subscriber_capture_revision,
        projectId: currentProject.id,
        current: value,
        readingDate,
        latitude: form.gps_lat ? Number(form.gps_lat) : null,
        longitude: form.gps_lng ? Number(form.gps_lng) : null,
        accuracy: form.gps_accuracy ? Number(form.gps_accuracy) : null,
        readingSource: manualEntry ? 'MANUAL' : 'OCR',
        aiExtractedValue: manualEntry ? null : Number(form.ai_extracted_value),
        aiConfidence: manualEntry ? null : confidence,
        aiModel: manualEntry ? null : 'local-ocr',
        detectedMeterSerialNumber: manualEntry ? null : form.detected_meter_serial,
        notes: form.notes || null,
      }, capturedPhoto.file, user.id);

      // Persist the capture and its evidence before any network request. The queue's
      // clientId is the idempotency key used by both Storage and the governed RPC.
      if (isCurrentCapture(capturedPhoto)) {
        clearCapture();
        setSelectedMeter(null);
      }

      if (!navigator.onLine) {
        toast.success('تم حفظ القراءة والصورة محلياً. ستتم المزامنة تلقائياً عند عودة الاتصال.');
        return;
      }

      try {
        await syncPendingReadings(true);
        const latest = (await getPendingReadings()).find((item) => item.clientId === queued.clientId);
        if (latest?.status === 'synced') {
          toast.success('تم تسجيل القراءة.');
          void load();
        } else if (latest?.status === 'rejected') {
          toast.warning('توقفت المزامنة. راجع القراءة في قسم القراءات المرفوضة.');
        } else {
          toast.warning(toArabicError(latest?.lastError, { savedLocally: true }));
        }
      } catch (syncError) {
        toast.warning(toArabicError(syncError, { savedLocally: true }));
      }
      return;
    } catch (err) {
      setFormError(toArabicError(err));
    } finally {
      setSaving(false);
    }
  };

  const reviewReading = async (readingId: string, decision: 'confirmed' | 'rejected' | 'waived') => {
    if (!canReview) return;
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
      if (err && typeof err === 'object' && 'message' in err && err.message === 'READING_INTERVAL_ALREADY_BILLED') {
        toast.error('شملت فاتورة قراءة لاحقة هذه الفترة. تعذّر تأكيد القراءة حتى لا يُحتسب الاستهلاك مرتين.');
      } else {
        toast.error(toArabicError(err));
      }
    } finally {
      setReviewSaving(null);
    }
  };

  const consumption = selectedMeter && form.reading_value ? Math.max(Number(form.reading_value) - Number(selectedMeter.last_reading), 0) : 0;
  const ownedQueue = queuedReadings.filter(item => user?.id && item.ownerUserId === user.id && item.projectId === currentProject?.id);
  const rejectedQueue = ownedQueue.filter(item => item.status === 'rejected');
  const unresolvedQueue = ownedQueue.filter(item => item.status !== 'synced' && item.status !== 'rejected');
  const failedQueueCount = unresolvedQueue.filter((item) => item.status === 'failed').length;
  const conflictQueueCount = unresolvedQueue.filter((item) => item.status === 'conflict').length;
  const retryableQueueCount = unresolvedQueue.filter((item) => item.status === 'pending' || item.status === 'failed').length;

  const deleteRejected = async (item: PendingReading) => {
    if (item.status !== 'rejected' || !user?.id || item.ownerUserId !== user.id ||
        !window.confirm('هل تريد حذف هذه القراءة وصورتها من هذا الجهاز؟')) return;
    try {
      const { data: { session } } = await supabase.auth.getSession();
      if (session?.user.id !== item.ownerUserId) return;
      await idbDeleteOwnedQueueWithPhoto(item.clientId, item.ownerUserId);
      await refreshQueue();
    } catch {
      setQueueSyncError('تعذّر حذف القراءة وصورتها من الجهاز.');
    }
  };

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  if (loading) return <LoadingSpinner label="جاري تجهيز سجل القراءة الميداني..." />;

  return (
    <div className="space-y-6 animate-fade-in" dir="rtl">
      <div className="flex items-start justify-between flex-wrap gap-3">
        <div>
          <h1 className="text-2xl font-bold text-neutral-900">قراءة العدادات</h1>
          <p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p>
        </div>
        <div className={`flex items-center gap-2 px-3 py-2 rounded-lg text-sm font-medium ${online ? 'bg-success-50 text-success-700' : 'bg-warning-50 text-warning-700'}`}>
          {online ? <><Cloud size={16}/> متصل بالإنترنت</> : <><CloudOff size={16}/> غير متصل</>}
        </div>
      </div>

      <div className="grid grid-cols-2 md:grid-cols-3 gap-4">
        <StatCard title="عدادات نشطة" value={formatNumber(meters.length)} icon={Gauge} color="primary"/>
        <StatCard title="قراءات مسجلة" value={formatNumber(readings.length)} icon={CheckCircle} color="success"/>
        <StatCard title="حالة الاتصال" value={online ? 'متصل بالإنترنت' : 'غير متصل'} icon={Clock3} color={online ? 'success' : 'warning'}/>
      </div>

      <section className="card p-4 space-y-3" aria-label="حالة مزامنة القراءات المحلية">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div><h2 className="font-bold text-neutral-900">مزامنة القراءات المحفوظة محلياً</h2><p className="text-sm text-neutral-600 mt-1">غير مكتملة: {formatNumber(unresolvedQueue.length)} · فشلت محاولتها: {formatNumber(failedQueueCount)} · تتطلب مراجعة: {formatNumber(conflictQueueCount)}</p></div>
          <button className="btn-secondary text-sm" disabled={!online || queueRefreshing || retryableQueueCount === 0 || !!queueReadError} onClick={() => void retryQueue()}>{queueRefreshing ? 'جارٍ التحقق والمزامنة...' : 'إعادة محاولة المزامنة'}</button>
        </div>
        {queueReadError && <div role="alert" className="p-3 rounded-lg bg-error-50 text-error-700 text-sm"><AlertTriangle size={16} className="inline ml-1"/>{queueReadError}</div>}
        {queueSyncError && <div role="alert" className="p-3 rounded-lg bg-warning-50 text-warning-800 text-sm"><AlertTriangle size={16} className="inline ml-1"/>{queueSyncError}</div>}
        {!queueReadError && unresolvedQueue.length === 0 && <p className="text-sm text-success-700">لا توجد قراءات محلية بانتظار المزامنة لهذا المشروع.</p>}
        {unresolvedQueue.length > 0 && <ul className="space-y-2">{unresolvedQueue.slice(0, 5).map((item) => <li key={item.clientId} className="rounded-lg border p-3 text-sm"><div className="flex flex-wrap justify-between gap-2"><span className="font-medium">العداد {item.meterNumber}</span><span className={item.status === 'conflict' ? 'text-warning-800 font-semibold' : item.status === 'failed' ? 'text-error-700' : 'text-warning-700'}>{item.status === 'conflict' ? 'تتطلب مراجعة قبل الإرسال' : item.status === 'failed' ? 'فشلت المزامنة' : item.status === 'syncing' ? 'جارٍ المزامنة' : 'بانتظار المزامنة'}</span></div>{item.status === 'conflict' && <p className="mt-1 text-xs text-warning-800">لا تُدخل القراءة مجدداً. اطلب مراجعة القراءة السابقة من مدير المشروع.</p>}{item.lastError && <p className="mt-1 text-xs text-error-700 break-words">{toArabicError(item.lastError)}</p>}</li>)}</ul>}
        {unresolvedQueue.length > 5 && <p className="text-xs text-neutral-500">تُعرض أول 5 قراءات من أصل {formatNumber(unresolvedQueue.length)} قراءة غير متزامنة.</p>}
      </section>

      {rejectedQueue.length > 0 && <section className="card p-4 space-y-3" aria-label="القراءات المرفوضة">
        <h2 className="font-bold">القراءات المرفوضة</h2>
        <ul className="space-y-2">{rejectedQueue.map(item => <li key={item.clientId} className="rounded-lg border p-3">
          <p className="font-medium">العداد {item.meterNumber}</p>
          <p className="text-sm text-error-700">{item.lastError ? toArabicError(item.lastError) : 'رُفضت مزامنة القراءة.'}</p>
          <time className="text-sm" dateTime={item.readingDate}>{formatDateTime(item.readingDate)}</time>
          <div className="flex flex-wrap gap-2 mt-2">
            <button className="btn-secondary text-error-700" onClick={() => void deleteRejected(item)}>حذف السجل</button>
          </div>
        </li>)}</ul>
      </section>}

      {!canCapture && <p role="status" className="rounded-lg bg-warning-50 p-3 text-warning-900">
        وضع الاطلاع فقط — تسجيل القراءات محصور في قارئ العدادات
      </p>}

      {canException && !canCapture && <section className="card p-4 space-y-2">
        <button type="button" className="btn-secondary" disabled aria-describedby="manual-exception-capture-required">
          الانتقال إلى الإدخال اليدوي الاستثنائي
        </button>
        <p id="manual-exception-capture-required" className="text-sm text-neutral-600">
          يتطلب تسجيل قراءة يدوية جديدة صلاحية التقاط القراءات وصلاحية الاستثناء معاً.
        </p>
      </section>}

      {pageError && <ErrorState message={pageError} onRetry={load} />}
      {!pageError && canCapture && <section className="card p-5">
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
      </section>}

      {!pageError && canCapture && selectedMeter && (
        <section className="card p-5 space-y-5">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4 bg-neutral-50 rounded-xl p-4">
            <div><p className="text-xs text-neutral-400">المشترك</p><p className="font-bold">{selectedMeter.customers.name_ar}</p></div>
            <div><p className="text-xs text-neutral-400">هوية العداد (الرقم التسلسلي)</p><p className="font-bold">{selectedMeter.serial_number || 'غير مسجلة'}</p></div>
            <div><p className="text-xs text-neutral-400">الهاتف</p><p className="font-bold">{selectedMeter.customers.phone || '—'}</p></div>
            <div><p className="text-xs text-neutral-400">القراءة السابقة</p><p className="font-bold text-primary-700">{formatNumber(selectedMeter.last_reading)}</p></div>
          </div>

          {alreadyReadToday && <div className="p-3 rounded-lg bg-warning-50 text-warning-800 text-sm flex gap-2"><AlertTriangle size={18}/> توجد قراءة مسجلة لهذا العداد بتاريخ {readingDay} بتوقيت عدن. يمنع النظام أي قراءة ثانية في نفس التاريخ.</div>}

          <div className="border rounded-xl p-4 bg-neutral-50/70">
            <div className="flex items-center gap-2 mb-3"><Camera size={18} className="text-primary-700"/><h3 className="font-bold">تصوير العداد والتحقق</h3></div>
            <p className="text-xs text-neutral-500 mb-3">يجب أن يظهر الرقم التسلسلي للعداد والقراءة في الصورة. يتم التحقق آلياً من التطابق قبل تسجيل القراءة؛ لا يوجد اعتماد مالي للقراءة.</p>
            <MeterCamera key={captureContext.key} disabled={saving || alreadyReadToday} onCapture={handleCapture} onClear={onCameraClear}/>
            {ocrProcessing && <div className="mt-3 flex items-center gap-2 text-sm text-primary-700"><Loader2 size={16} className="animate-spin"/> جارٍ التحقق من هوية العداد واستخراج القراءة...</div>}
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div><label className="label-field" htmlFor="reading-current">القراءة الحالية</label><input id="reading-current" className="input-field text-lg font-bold" value={form.reading_value} readOnly={!manualEntry && !form.ai_extracted_value} aria-invalid={ocrMismatch} inputMode="decimal" onChange={(e) => { const value = e.target.value; setForm(current => ({ ...current, reading_value: value })); }} placeholder={manualEntry ? 'أدخل القراءة التي تحققت منها' : 'تُملأ تلقائياً من الصورة'}/></div>
            <div><label className="label-field">الاستهلاك المحسوب</label><div className="input-field bg-neutral-50 font-bold">{formatNumber(consumption)} م³</div></div>
            <div><label className="label-field">ثقة الاستخراج</label><div className="input-field bg-neutral-50">{manualEntry ? 'إدخال يدوي' : form.ai_confidence ? `${form.ai_confidence}%` : '—'}</div></div>
          </div>

          <div><label className="label-field">{manualEntry ? 'سبب الإدخال اليدوي ونتيجة التحقق من هوية العداد (إلزامي)' : 'ملاحظة ميدانية (اختيارية)'}</label><textarea className="input-field min-h-20" required={manualEntry} value={form.notes} onChange={(e) => { const value = e.target.value; setForm(current => ({ ...current, notes: value })); }} placeholder={manualEntry ? 'وثّق سبب تعذر قراءة الصورة وكيف تحققت من العداد والقراءة.' : 'تُستخدم فقط عند الحاجة لتوثيق ملاحظة ميدانية.'}/></div>

          {formError && <div className="p-3 rounded-lg bg-error-50 text-error-700 text-sm flex gap-2"><AlertTriangle size={18}/>{formError}</div>}
          {ocrMismatch && <p role="alert" className="text-error-700">
            الفرق عن قراءة الصورة ({form.ai_extracted_value}) أكبر من 0.01. صحّح القيمة أو أعد التصوير.
            {!canException && ' يتطلب الاستثناء اليدوي مستخدماً مخولاً.'}
          </p>}
          {canException && ((ocrFailed && capturedPhoto && !manualEntry) || (ocrMismatch && capturedPhoto)) && <div className="rounded-lg border border-warning-300 bg-warning-50 p-3 space-y-2"><p className="text-sm text-warning-900">أعد التصوير أو أدخل القراءة يدوياً مع السبب. يتحقق الخادم من الصلاحية قبل التسجيل.</p><button type="button" className="btn-secondary text-sm" disabled={saving || ocrProcessing} onClick={() => { setManualEntry(true); setForm((current) => ({ ...current, reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: '' })); setFormError(null); }}>الانتقال إلى الإدخال اليدوي الاستثنائي</button></div>}
          {manualEntry && <div role="note" className="rounded-lg border border-warning-300 bg-warning-50 p-3 text-sm text-warning-900">الإدخال اليدوي متاح للمخولين فقط. اذكر السبب. إذا كانت القراءة أقل من السابقة، اطلب مراجعة مدير المشروع.</div>}

          <div className="flex gap-3">
            <button className="btn-secondary flex-1" onClick={() => setSelectedMeter(null)}>إلغاء</button>
            <button className="btn-primary flex-1" disabled={saving || ocrProcessing || alreadyReadToday || !form.reading_value || !capturedPhoto || ocrMismatch || (manualEntry && (!canException || !form.notes.trim()))} onClick={save}>
              {saving ? <><Loader2 size={17} className="animate-spin"/> جاري الحفظ...</> : <><Save size={17}/> حفظ القراءة</>}
            </button>
          </div>

        </section>
      )}

      {!pageError && <section>
        <h2 className="text-lg font-bold mb-3">آخر القراءات</h2>
        {readings.length === 0 ? <div className="card"><EmptyState icon={Gauge} title="لا توجد قراءات مسجلة"/></div> :
          <div className="card overflow-x-auto"><table className="w-full text-sm"><thead><tr className="text-right text-xs text-neutral-400 bg-neutral-50 border-b">
            <th className="px-4 py-3">المشترك</th><th className="px-4 py-3">هوية العداد</th><th className="px-4 py-3">السابقة</th><th className="px-4 py-3">الحالية</th><th className="px-4 py-3">الاستهلاك</th><th className="px-4 py-3">الحالة</th><th className="px-4 py-3">التاريخ</th>
          </tr></thead><tbody className="divide-y">
            {readings.slice(0,30).map((r) => {
              const meter = meters.find((m) => m.id === r.meter_id);
              return <tr key={r.id}><td className="px-4 py-3">{meter?.customers.name_ar || '—'}</td><td className="px-4 py-3">{meter?.serial_number || '—'}</td><td className="px-4 py-3">{formatNumber(r.previous_reading)}</td><td className="px-4 py-3 font-semibold">{formatNumber(r.reading_value)}</td><td className="px-4 py-3">{formatNumber(r.consumption)} م³</td><td className="px-4 py-3">
  <div className="flex flex-wrap gap-1 items-center">
    <Badge status={r.status} label={displayLabel(readingStatusLabels, r.status)}/>
    {r.anomaly_flag && <Badge status="warning" label={r.quality_review_status === 'pending' ? 'مراجعة مطلوبة' : `مراجعة: ${r.quality_review_status}`}/>}
  </div>
  {r.anomaly_flag && r.anomaly_reason && <div className="text-[11px] text-warning-700 mt-1">{r.anomaly_reason}</div>}
  {canReview && r.quality_review_status === 'pending' && (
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
  {r.quality_review_note && <div className="text-[11px] text-neutral-500 mt-1">{r.quality_review_note === 'AUTO_CONFIRMED_BY_QUALITY_ENGINE' ? 'تأكيد تلقائي بعد فحص الجودة' : `ملاحظة المراجعة: ${r.quality_review_note}`}</div>}
</td><td className="px-4 py-3 text-xs text-neutral-400">{formatRelativeTime(r.reading_date)}</td></tr>;
            })}
          </tbody></table></div>}
      </section>}
    </div>
  );
}