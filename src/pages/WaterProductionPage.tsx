import { FieldError, toArabicError } from '@/lib/arabic-error';
import { differsFromOcr } from '@/lib/reading-governance';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { CheckCircle2, Clock3, Gauge, Play, Square, Loader2, AlertTriangle, Plus } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { MeterCamera } from '@/components/MeterCamera';
import { Modal } from '@/components/ui/Modal';
import { formatDateTime, formatNumber } from '@/lib/utils';
import { listProductionCaptures, type ProductionCapture, type ProductionEvidence } from '@/lib/productionOfflineDb';
import { prepareProductionEvidence, queueProductionCapture, syncProductionCaptures, validProductionConfidence } from '@/lib/productionSync';
import type { Pump, Well } from '@/types';

type ProductionMeter = {
  id: string;
  project_id: string;
  well_id: string;
  pump_id: string;
  meter_number: string;
  serial_number: string | null;
  unit: string;
  status: string;
  initial_reading: number;
};

type ProductionCycle = {
  id: string;
  pump_id: string;
  production_meter_id: string;
  started_at: string;
  stopped_at: string | null;
  production_m3: number | null;
  status: string;
};

function cycleStatusLabel(status: ProductionCycle['status']) {
  switch (status) {
    case 'completed':
      return <span className="text-success-700 flex items-center gap-1"><CheckCircle2 size={15}/> مكتملة</span>;
    case 'running': return 'قيد التشغيل';
    case 'cancelled': return 'ملغاة';
    case 'review_required': return 'تحتاج مراجعة';
    default: return 'حالة غير محددة';
  }
}

type Photo = {
  file: File;
  evidence: ProductionEvidence;
  capturedAt: string;
  projectId: string;
  meterId: string;
  captureGeneration: number;
};
type ProductionQueryStatus = 'pending' | 'success' | 'error' | 'unavailable';
type ProductionReadiness = 'idle' | 'loading' | 'ready' | 'empty' | 'error';
type ProductionQueryStatuses = { meters: ProductionQueryStatus; pumps: ProductionQueryStatus; wells: ProductionQueryStatus; cycles: ProductionQueryStatus };
type ProductionQueryDiagnostic = { httpStatus: number | null; errorCode: string | null; sqlState: string | null; rowCount: number | null };
type ProductionQueryDiagnostics = { meters: ProductionQueryDiagnostic; pumps: ProductionQueryDiagnostic; wells: ProductionQueryDiagnostic; cycles: ProductionQueryDiagnostic };
type ProductionQueryResponse<T> = { data: T[] | null; error: { code?: string } | null; status: number };
type ProductionQueryOutcome<T> = ProductionQueryResponse<T> | { data: null; error: { code: 'CLIENT_TRANSPORT_ERROR' }; status: null };

function normalizeProductionQuery<T>(result: PromiseSettledResult<ProductionQueryResponse<T>>): ProductionQueryOutcome<T> {
  return result.status === 'fulfilled'
    ? result.value
    : { data: null, error: { code: 'CLIENT_TRANSPORT_ERROR' }, status: null };
}

function describeProductionQuery<T>(result: ProductionQueryOutcome<T>): ProductionQueryDiagnostic {
  const rawCode = result.error?.code;
  const errorCode = rawCode && (/^[0-9A-Z]{5}$/.test(rawCode) || /^PGRST[0-9]{3}$/.test(rawCode))
    ? rawCode
    : result.error ? 'UNCLASSIFIED' : null;
  return {
    httpStatus: typeof result.status === 'number' && Number.isInteger(result.status) && result.status >= 100 && result.status <= 599 ? result.status : null,
    errorCode,
    sqlState: rawCode && /^[0-9A-Z]{5}$/.test(rawCode) ? rawCode : null,
    rowCount: result.error ? null : (result.data ?? []).length,
  };
}

export function WaterProductionPage() {
  const { currentProject } = useProject();
  const { profile, user } = useAuth();
  const [meters, setMeters] = useState<ProductionMeter[]>([]);
  const [pumps, setPumps] = useState<Pump[]>([]);
  const [wells, setWells] = useState<Well[]>([]);
  const [cycles, setCycles] = useState<ProductionCycle[]>([]);
  const [selectedMeterId, setSelectedMeterId] = useState('');
  const [photo, setPhoto] = useState<Photo | null>(null);
  const [reading, setReading] = useState('');
  const [detectedSerial, setDetectedSerial] = useState<string | null>(null);
  const [ocrValue, setOcrValue] = useState<number | null>(null);
  const mismatch = !!reading && ocrValue !== null && differsFromOcr(Number(reading), ocrValue);
  const [ocrConfidence, setOcrConfidence] = useState<number | null>(null);
  const [phase, setPhase] = useState<'start' | 'stop'>('start');
  const [activeCycle, setActiveCycle] = useState<ProductionCycle | null>(null);
  const [saving, setSaving] = useState(false);
  const [ocrProcessing, setOcrProcessing] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [readiness, setReadiness] = useState<ProductionReadiness>('idle');
  const [queryStatuses, setQueryStatuses] = useState<ProductionQueryStatuses>({ meters: 'unavailable', pumps: 'unavailable', wells: 'unavailable', cycles: 'unavailable' });
  const [queryDiagnostics, setQueryDiagnostics] = useState<ProductionQueryDiagnostics>({
    meters: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
    pumps: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
    wells: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
    cycles: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
  });
  const [showMeterForm, setShowMeterForm] = useState(false);
  const [meterForm, setMeterForm] = useState({ well_id: '', pump_id: '', installed_at: '', serial_number: '', initial_reading: '0' });
  const [cameraRevision, setCameraRevision] = useState(0);
  const [outbox, setOutbox] = useState<ProductionCapture[]>([]);

  const projectId = currentProject?.id;
  const ownerUserId = user?.id;
  const productionScope = useMemo(() => ownerUserId && projectId
    ? { owner_user_id: ownerUserId, project_id: projectId } : null, [ownerUserId, projectId]);
  const activeProductionScope = useRef<typeof productionScope>(null);
  useLayoutEffect(() => {
    activeProductionScope.current = productionScope;
    setOutbox([]);
    setSaving(false);
    return () => { activeProductionScope.current = null; };
  }, [productionScope]);
  const cycleId = activeCycle?.id;
  // MeterCamera owns its preview. Remount it when the capture context is replaced.
  const cameraContext = useMemo(() => ({
    projectId,
    meterId: selectedMeterId,
    key: JSON.stringify([projectId, ownerUserId, selectedMeterId, cycleId, cameraRevision]),
  }), [projectId, ownerUserId, selectedMeterId, cycleId, cameraRevision]);
  const activeCameraContext = useRef<typeof cameraContext | null>(null);
  const captureGeneration = useRef(0);
  const clearCapture = useCallback(() => {
    captureGeneration.current += 1;
    setPhoto(null);
    setReading('');
    setDetectedSerial(null);
    setOcrValue(null);
    setOcrConfidence(null);
    setOcrProcessing(false);
    return captureGeneration.current;
  }, []);

  useLayoutEffect(() => {
    activeCameraContext.current = cameraContext;
    clearCapture();
    return () => { activeCameraContext.current = null; };
  }, [cameraContext, clearCapture]);

  const currentPhoto = photo &&
    photo.projectId === projectId &&
    photo.meterId === selectedMeterId &&
    photo.captureGeneration === captureGeneration.current ? photo : null;

  const onCameraClear = () => {
    if (activeCameraContext.current !== cameraContext) return;
    clearCapture();
    setError(null);
  };

  const resetCamera = () => {
    activeCameraContext.current = null;
    clearCapture();
    setCameraRevision(revision => revision + 1);
  };

  const isProjectManager = profile?.role === 'project_manager';
  const selectedMeter = meters.find((m) => m.id === selectedMeterId) ?? null;
  const selectedPump = selectedMeter ? pumps.find((p) => p.id === selectedMeter.pump_id) : null;
  const selectedWell = selectedMeter ? wells.find((w) => w.id === selectedMeter.well_id) : null;

  const loadGeneration = useRef(0);
  const mountedRef = useRef(false);
  const activeProjectId = useRef(currentProject?.id);
  const writeSequence = useRef<Record<string, number>>({});
  const beginWrite = (key: string, projectId: string | undefined) => {
    const token = (writeSequence.current[key] || 0) + 1;
    writeSequence.current[key] = token;
    return () => mountedRef.current && activeProjectId.current === projectId && writeSequence.current[key] === token;
  };
  useLayoutEffect(() => {
    const projectId = currentProject?.id;
    if (activeProjectId.current === projectId) return;
    activeProjectId.current = projectId;
    lastLoadedProjectId.current = projectId;
    Object.keys(writeSequence.current).forEach((key) => { writeSequence.current[key] += 1; });
    loadGeneration.current += 1;
    setMeters([]);
    setPumps([]);
    setWells([]);
    setCycles([]);
    setActiveCycle(null);
    setSelectedMeterId('');
    setPhase('start');
    setShowMeterForm(false);
    setMeterForm({ well_id: '', pump_id: '', installed_at: '', serial_number: '', initial_reading: '0' });
    setError(null);
    setReadiness('idle');
    setQueryStatuses({ meters: 'unavailable', pumps: 'unavailable', wells: 'unavailable', cycles: 'unavailable' });
    setQueryDiagnostics({
      meters: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      pumps: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      wells: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      cycles: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
    });
  }, [currentProject?.id]);
  const lastLoadedProjectId = useRef(currentProject?.id);
  const load = async () => {
    const pid=currentProject?.id;
    if(!mountedRef.current||activeProjectId.current!==pid)return;
    const requestId=++loadGeneration.current;
    const isCurrent=()=>mountedRef.current&&requestId===loadGeneration.current&&activeProjectId.current===pid;
    if(!pid){
      lastLoadedProjectId.current=undefined;
      setMeters([]);setPumps([]);setWells([]);setCycles([]);setActiveCycle(null);setSelectedMeterId('');
      clearCapture();setPhase('start');setError(null);setReadiness('idle');setQueryStatuses({ meters: 'unavailable', pumps: 'unavailable', wells: 'unavailable', cycles: 'unavailable' });return;
    }
    if(lastLoadedProjectId.current!==pid){
      lastLoadedProjectId.current=pid;
      setMeters([]);setPumps([]);setWells([]);setCycles([]);setActiveCycle(null);setSelectedMeterId('');
      clearCapture();setPhase('start');setError(null);
    }
    setError(null);
    setReadiness('loading');
    setQueryStatuses({ meters: 'pending', pumps: 'pending', wells: 'pending', cycles: 'pending' });
    setQueryDiagnostics({
      meters: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      pumps: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      wells: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
      cycles: { httpStatus: null, errorCode: null, sqlState: null, rowCount: null },
    });
    try {
      const [mSettled, pSettled, wSettled, cSettled] = await Promise.allSettled([
        supabase.from('water_production_meters').select('*').eq('project_id',pid).eq('status','active').order('meter_number'),
        supabase.from('pumps').select('*').eq('project_id',pid).order('code'),
        supabase.from('wells').select('*').eq('project_id',pid).order('code'),
        supabase.from('pump_operation_cycles').select('*').eq('project_id',pid).order('started_at',{ascending:false}).limit(30),
      ]);
      if(!isCurrent())return;
      const m = normalizeProductionQuery<ProductionMeter>(mSettled);
      const p = normalizeProductionQuery<Pump>(pSettled);
      const w = normalizeProductionQuery<Well>(wSettled);
      const c = normalizeProductionQuery<ProductionCycle>(cSettled);
      const diagnostics: ProductionQueryDiagnostics = {
        meters: describeProductionQuery(m),
        pumps: describeProductionQuery(p),
        wells: describeProductionQuery(w),
        cycles: describeProductionQuery(c),
      };
      setQueryDiagnostics(diagnostics);
      setQueryStatuses({
        meters: m.error ? 'error' : 'success',
        pumps: p.error ? 'error' : 'success',
        wells: w.error ? 'error' : 'success',
        cycles: c.error ? 'error' : 'success',
      });
      const firstError=m.error||p.error||w.error||c.error;
      if(firstError)throw firstError;
      const meterRows=(m.data??[]) as ProductionMeter[];
      const rows=(c.data??[]) as ProductionCycle[];
      setMeters(meterRows);setPumps((p.data??[]) as Pump[]);setWells((w.data??[]) as Well[]);setCycles(rows);
      const running=rows.find(row=>row.status==='running')??null;
      setActiveCycle(running);
      setSelectedMeterId(current=>running?.production_meter_id||(meterRows.some(meter=>meter.id===current)?current:meterRows[0]?.id||''));
      setReadiness(meterRows.length > 0 ? 'ready' : 'empty');
    } catch(e) {
      if(isCurrent()) {
        setReadiness('error');
        setQueryStatuses(current => Object.fromEntries(Object.entries(current).map(([key, status]) => [key, status === 'pending' ? 'unavailable' : status])) as ProductionQueryStatuses);
        setError(toArabicError(e));
      }
    }
  };

  useEffect(()=>{
    mountedRef.current=true;
    void load();
    return ()=>{mountedRef.current=false;loadGeneration.current+=1;};
  },[currentProject?.id]);

  useEffect(() => {
    if (activeCycle) {
      setSelectedMeterId(activeCycle.production_meter_id);
      setPhase('stop');
    } else {
      setPhase('start');
    }
  }, [activeCycle]);

  const openStart = () => {
    if (!selectedMeter) return;
    setPhase('start');
    resetCamera();
    setError(null);
  };

  const openStop = (cycle: ProductionCycle) => {
    setActiveCycle(cycle);
    setSelectedMeterId(cycle.production_meter_id);
    setPhase('stop');
    resetCamera();
    setError(null);
  };

  const capture = async (file: File, previewUrl: string, metrics: { captureMs: number | null; capturedAt: string }) => {
    const { projectId, meterId } = cameraContext;
    if (activeCameraContext.current !== cameraContext || !projectId || !selectedMeter) {
      URL.revokeObjectURL(previewUrl);
      return;
    }
    const meterSnapshot = { ...selectedMeter };
    const phaseSnapshot = phase;
    const cycleSnapshot = activeCycle ? { ...activeCycle } : null;
    const generation = clearCapture();
    const isCurrent = () => mountedRef.current &&
      activeCameraContext.current === cameraContext && captureGeneration.current === generation;
    setError(null);
    setOcrProcessing(true);
    try {
      const evidence = await prepareProductionEvidence(file);
      const { recognizeMeterImage } = await import('@/lib/meter-ocr');
      if (!isCurrent()) return;
      const result = await recognizeMeterImage(file, {
        knownMeterNumber: meterSnapshot.serial_number || meterSnapshot.meter_number,
        previousReading: phaseSnapshot === 'stop' && cycleSnapshot ? undefined : meterSnapshot.initial_reading,
      });
      if (!isCurrent()) return;
      if (result.readingValue == null || result.readingAmbiguous) {
        throw new FieldError('تعذر استخراج قراءة موثوقة من الصورة. أعد التصوير مع ظهور أرقام العداد كاملة.');
      }
      if (!validProductionConfidence(result.readingConfidence)) {
        throw new FieldError('ثقة استخراج قراءة الإنتاج يجب أن تكون بين 70 و100. أعد التصوير.');
      }
      if (!result.detectedMeterSerialNumber?.trim()) {
        throw new FieldError('تعذر استخراج الرقم التسلسلي لعداد الإنتاج من الصورة. أعد التصوير.');
      }
      setPhoto({ file, evidence, capturedAt: metrics.capturedAt, projectId, meterId, captureGeneration: generation });
      setOcrValue(result.readingValue);
      setReading(String(result.readingValue));
      setDetectedSerial(result.detectedMeterSerialNumber);
      setOcrConfidence(result.readingConfidence);
    } catch (e) {
      if (isCurrent()) setError(toArabicError(e));
    } finally {
      if (isCurrent()) setOcrProcessing(false);
    }
  };

  const syncOutbox = async (retryUnresolved = false) => {
    const scope = productionScope;
    if (!scope) return;
    const isCurrent = () => activeProductionScope.current === scope;
    try {
      const queued = await listProductionCaptures(scope);
      if (!isCurrent()) return;
      setOutbox(queued);
      const synced = await syncProductionCaptures(scope, isCurrent, retryUnresolved);
      const remaining = await listProductionCaptures(scope);
      if (!isCurrent()) return;
      setOutbox(remaining);
      if (synced > 0) await load();
    } catch (e) {
      if (isCurrent()) setError(toArabicError(e));
    }
  };

  useEffect(() => {
    if (!productionScope) return;
    const onOnline = () => { void syncOutbox(); };
    onOnline();
    window.addEventListener('online', onOnline);
    return () => window.removeEventListener('online', onOnline);
  }, [productionScope]);

  const submit = async () => {
    if (!selectedMeter || saving) return;
    const scope = productionScope;
    if (!scope) {
      setError('سجّل الدخول قبل حفظ قراءة الإنتاج.');
      return;
    }
    const photoSnapshot = currentPhoto;
    const readingSnapshot = reading;
    const value = Number(readingSnapshot);
    const isScopeCurrent = () => activeProductionScope.current === scope;
    const isCaptureCurrent = () => isScopeCurrent() &&
      activeCameraContext.current === cameraContext && photoSnapshot?.captureGeneration === captureGeneration.current;
    if (!Number.isFinite(value) || value < 0) {
      setError('قراءة عداد الإنتاج غير صحيحة.');
      return;
    }
    if (ocrProcessing || !readingSnapshot.trim() || ocrValue === null || differsFromOcr(value, ocrValue)) {
      setError('القراءة لا تطابق الصورة. أعد التصوير أو استعد القيمة المستخرجة.');
      return;
    }
    if (!photoSnapshot || !isCaptureCurrent()) {
      setError('تصوير عداد الإنتاج مطلوب عند بداية التشغيل ونهايته.');
      return;
    }
    if (!validProductionConfidence(ocrConfidence) || !detectedSerial?.trim()) {
      setError('تحقق من الرقم التسلسلي وثقة الاستخراج قبل حفظ القراءة.');
      return;
    }
    const cycle = phase === 'stop' ? activeCycle : null;
    if (phase === 'stop' && (!cycle || cycle.production_meter_id !== selectedMeter.id || cycle.pump_id !== selectedMeter.pump_id)) {
      setError('لا توجد دورة تشغيل مفتوحة لهذا العداد.');
      return;
    }

    setSaving(true);
    setError(null);
    try {
      const noLocation = { lat: null, lng: null, accuracy: null };
      const gps = await new Promise<{ lat: number | null; lng: number | null; accuracy: number | null }>(resolve => {
        if (!navigator.geolocation || !navigator.onLine) return resolve(noLocation);
        navigator.geolocation.getCurrentPosition(
          (pos) => resolve({ lat: pos.coords.latitude, lng: pos.coords.longitude, accuracy: pos.coords.accuracy }),
          () => resolve(noLocation),
          { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
        );
      }).catch(() => noLocation);

      await queueProductionCapture({
        ...scope,
        ...photoSnapshot.evidence,
        meter_id: selectedMeter.id,
        pump_id: selectedMeter.pump_id,
        cycle_id: cycle?.id ?? null,
        phase,
        device_captured_at: photoSnapshot.capturedAt,
        reading_value: value,
        detected_serial: detectedSerial,
        ai_confidence: ocrConfidence,
        gps,
      }, photoSnapshot.file, isCaptureCurrent);
      if (!isScopeCurrent()) return;
      if (isCaptureCurrent()) resetCamera();
      await syncOutbox();
    } catch (e) {
      if (isScopeCurrent()) setError(toArabicError(e));
    } finally {
      if (isScopeCurrent()) setSaving(false);
    }
  };

  const registerMeter = async () => {
    if (!currentProject) return;
    const projectId = currentProject.id;
    const meterInput = { ...meterForm };
    const isCurrent = beginWrite('registerProductionMeter', projectId);
    if (!meterInput.well_id || !meterInput.pump_id || !meterInput.installed_at || !meterInput.serial_number.trim()) {
      setError('البئر والمضخة وتاريخ التركيب والرقم التسلسلي الفعلي مطلوبة.');
      return;
    }
    const initialReading = Number(meterInput.initial_reading);
    if (!meterInput.initial_reading.trim() || !Number.isFinite(initialReading) || initialReading < 0) {
      setError('أدخل قراءة ابتدائية صالحة.');
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const { data, error: rpcError } = await supabase.rpc('mizan_register_water_production_meter', {
        p_project_id: projectId,
        p_well_id: meterInput.well_id,
        p_pump_id: meterInput.pump_id,
        p_meter_number: null,
        p_serial_number: meterInput.serial_number.trim() || null,
        p_initial_reading: initialReading,
        p_installed_at: meterInput.installed_at,
        p_notes: null,
      });
      if (rpcError) throw rpcError;
      if (isCurrent()) {
        setShowMeterForm(false);
        setMeterForm({ well_id: '', pump_id: '', installed_at: '', serial_number: '', initial_reading: '0' });
        await load();
        setSelectedMeterId(data);
      }
    } catch (e) {
      if (isCurrent()) setError(toArabicError(e));
    } finally {
      if (isCurrent()) setSaving(false);
    }
  };

  const cycleDuration = useMemo(() => {
    if (!activeCycle) return null;
    const minutes = Math.max(0, Math.round((Date.now() - new Date(activeCycle.started_at).getTime()) / 60000));
    return `${Math.floor(minutes / 60)}س ${minutes % 60}د`;
  }, [activeCycle]);
  const pendingCaptures = outbox.filter(item => item.status === 'pending' || item.status === 'unresolved');
  const reviewCaptures = outbox.filter(item => item.status === 'conflict_review' || item.status === 'rejected_durable');

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;

  return (
    <div
      className="space-y-6 animate-fade-in"
      dir="rtl"
      data-testid="water-production-readiness"
      data-readiness={readiness}
      data-meters-status={queryStatuses.meters}
      data-pumps-status={queryStatuses.pumps}
      data-wells-status={queryStatuses.wells}
      data-cycles-status={queryStatuses.cycles}
      data-meters-http-status={queryDiagnostics.meters.httpStatus ?? 'unavailable'}
      data-meters-error-code={queryDiagnostics.meters.errorCode ?? 'not_applicable'}
      data-meters-sqlstate={queryDiagnostics.meters.sqlState ?? 'not_applicable'}
      data-meters-row-count={queryDiagnostics.meters.rowCount ?? 'not_applicable'}
      data-pumps-http-status={queryDiagnostics.pumps.httpStatus ?? 'unavailable'}
      data-pumps-error-code={queryDiagnostics.pumps.errorCode ?? 'not_applicable'}
      data-pumps-sqlstate={queryDiagnostics.pumps.sqlState ?? 'not_applicable'}
      data-pumps-row-count={queryDiagnostics.pumps.rowCount ?? 'not_applicable'}
      data-wells-http-status={queryDiagnostics.wells.httpStatus ?? 'unavailable'}
      data-wells-error-code={queryDiagnostics.wells.errorCode ?? 'not_applicable'}
      data-wells-sqlstate={queryDiagnostics.wells.sqlState ?? 'not_applicable'}
      data-wells-row-count={queryDiagnostics.wells.rowCount ?? 'not_applicable'}
      data-cycles-http-status={queryDiagnostics.cycles.httpStatus ?? 'unavailable'}
      data-cycles-error-code={queryDiagnostics.cycles.errorCode ?? 'not_applicable'}
      data-cycles-sqlstate={queryDiagnostics.cycles.sqlState ?? 'not_applicable'}
      data-cycles-row-count={queryDiagnostics.cycles.rowCount ?? 'not_applicable'}
    >
      <div className="flex items-start justify-between gap-4 flex-wrap">
        <div>
          <h2 className="text-xl font-bold text-neutral-900">إنتاج المياه وتشغيل المضخات</h2>
          <p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar} · توثيق الإنتاج من عداد المضخة</p>
        </div>
        {isProjectManager && (
          <button className="btn-secondary flex items-center gap-2" onClick={() => setShowMeterForm(true)}>
            <Plus size={16} /> تسجيل عداد إنتاج
          </button>
        )}
      </div>

      {error && <div className="rounded-xl bg-error-50 text-error-700 px-4 py-3 text-sm flex gap-2"><AlertTriangle size={18} />{error}</div>}
      {(pendingCaptures.length > 0 || reviewCaptures.length > 0) && (
        <div className="card p-4 space-y-2">
          <p role="status">
            {pendingCaptures.length > 0 && `قراءات إنتاج محفوظة محلياً بانتظار التأكيد: ${formatNumber(pendingCaptures.length)}. `}
            {reviewCaptures.length > 0 && `قراءات إنتاج تحتاج مراجعة: ${formatNumber(reviewCaptures.length)}. احتُفظ بالصور محلياً.`}
          </p>
          {pendingCaptures.length > 0 && (
            <button type="button" className="btn-secondary" disabled={saving} onClick={() => void syncOutbox(true)}>
              إعادة محاولة مزامنة قراءات الإنتاج
            </button>
          )}
        </div>
      )}

      {meters.length === 0 ? (
        <div className="card p-6 text-center">
          <Gauge className="mx-auto text-neutral-400 mb-3" size={32} />
          <h2 className="font-bold text-neutral-900">لا يوجد عداد إنتاج مسجل</h2>
          <p className="text-sm text-neutral-500 mt-1">يجب على مدير المشروع تسجيل عداد الإنتاج وربطه بالبئر والمضخة قبل بدء التوثيق الميداني.</p>
        </div>
      ) : (
        <>
          <section className="card p-5">
            <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
              <div>
                <label className="label-field">عداد الإنتاج</label>
                <select className="input-field" value={selectedMeterId} onChange={(e) => setSelectedMeterId(e.target.value)} disabled={!!activeCycle}>
                  {meters.map((m) => <option key={m.id} value={m.id}>{m.meter_number}{m.serial_number ? ` · ${m.serial_number}` : ''}</option>)}
                </select>
              </div>
              <div><label className="label-field">البئر</label><div className="input-field bg-neutral-50">{selectedWell?.code || '—'}</div></div>
              <div><label className="label-field">المضخة</label><div className="input-field bg-neutral-50">{selectedPump?.code || '—'}</div></div>
            </div>
          </section>

          {activeCycle ? (
            <section className="card p-5 border-2 border-warning-200">
              <div className="flex items-center justify-between gap-4 flex-wrap mb-5">
                <div>
                  <div className="flex items-center gap-2"><Clock3 size={18} className="text-warning-700" /><h2 className="font-bold">المضخة في دورة تشغيل</h2></div>
                  <p className="text-sm text-neutral-500 mt-1">بدأت {formatDateTime(activeCycle.started_at)}</p>
                </div>
                <span className="text-sm font-semibold text-warning-700">{cycleDuration}</span>
              </div>
              <div className="rounded-xl bg-warning-50 p-4 mb-5 text-sm text-warning-900">صوّر عداد الإنتاج الآن عند إيقاف المضخة. سيحسب النظام إنتاج هذه الدورة من فرق القراءتين.</div>
              <div data-testid="meter-camera-mounted" className="contents"><MeterCamera key={cameraContext.key} disabled={saving} onCapture={capture} onClear={onCameraClear} /></div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
                <div><label className="label-field">قراءة الإيقاف</label><input className="input-field text-lg font-bold" value={reading} onChange={(e) => setReading(e.target.value)} inputMode="decimal" /></div>
                <div><label className="label-field">الحالة</label><div className="input-field bg-neutral-50">{ocrProcessing ? 'جارٍ استخراج القراءة...' : reading ? 'القراءة جاهزة للحفظ' : 'التقط صورة أولاً'}</div></div>
              </div>
              {mismatch && <p role="alert" className="text-error-700 mt-2">القراءة لا تطابق الصورة. القيمة المستخرجة {ocrValue}.</p>}
              <button className="btn-primary w-full mt-4" disabled={saving || ocrProcessing || !currentPhoto || !reading.trim() || ocrValue === null || mismatch} onClick={() => void submit()}>
                {saving ? <><Loader2 size={17} className="animate-spin" /> جارٍ حفظ الإيقاف...</> : <><Square size={17} /> تسجيل إيقاف المضخة وحساب الإنتاج</>}
              </button>
            </section>
          ) : (
            <section className="card p-5">
              <div className="flex items-center justify-between gap-4 mb-5">
                <div><h2 className="font-bold">بدء دورة تشغيل</h2><p className="text-sm text-neutral-500 mt-1">صورة + قراءة عداد الإنتاج عند تشغيل المضخة.</p></div>
                <Play size={22} className="text-primary-700" />
              </div>
              <div data-testid="meter-camera-mounted" className="contents"><MeterCamera key={cameraContext.key} disabled={saving} onCapture={capture} onClear={onCameraClear} /></div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
                <div><label className="label-field">قراءة البداية</label><input className="input-field text-lg font-bold" value={reading} onChange={(e) => setReading(e.target.value)} inputMode="decimal" /></div>
                <div><label className="label-field">الحالة</label><div className="input-field bg-neutral-50">{ocrProcessing ? 'جارٍ استخراج القراءة...' : reading ? 'القراءة جاهزة للحفظ' : 'التقط صورة أولاً'}</div></div>
              </div>
              {mismatch && <p role="alert" className="text-error-700 mt-2">القراءة لا تطابق الصورة. القيمة المستخرجة {ocrValue}.</p>}
              <button className="btn-primary w-full mt-4" disabled={saving || ocrProcessing || !currentPhoto || !reading.trim() || ocrValue === null || mismatch} onClick={() => void submit()}>
                {saving ? <><Loader2 size={17} className="animate-spin" /> جارٍ حفظ البداية...</> : <><Play size={17} /> بدء دورة التشغيل</>}
              </button>
            </section>
          )}

          <section className="card overflow-hidden">
            <div className="p-5 border-b"><h2 className="font-bold">آخر دورات التشغيل</h2></div>
            <div className="overflow-x-auto"><table className="w-full text-sm"><thead className="bg-neutral-50 text-xs text-neutral-400"><tr><th className="px-4 py-3 text-right">البداية</th><th className="px-4 py-3 text-right">النهاية</th><th className="px-4 py-3 text-right">الإنتاج</th><th className="px-4 py-3 text-right">الحالة</th><th className="px-4 py-3"></th></tr></thead><tbody className="divide-y">
              {cycles.map((c) => <tr key={c.id}><td className="px-4 py-3">{formatDateTime(c.started_at)}</td><td className="px-4 py-3">{c.stopped_at ? formatDateTime(c.stopped_at) : '—'}</td><td className="px-4 py-3 font-semibold">{c.production_m3 != null ? `${formatNumber(c.production_m3)} م³` : '—'}</td><td className="px-4 py-3">{cycleStatusLabel(c.status)}</td><td className="px-4 py-3">{c.status === 'running' && <button className="btn-secondary text-xs" onClick={() => openStop(c)}>إيقاف</button>}</td></tr>)}
            </tbody></table></div>
          </section>
        </>
      )}

      <Modal open={showMeterForm} onClose={() => setShowMeterForm(false)} title="تسجيل عداد إنتاج المضخة">
        <div className="space-y-4">
          <div><label className="label-field">البئر *</label><select className="input-field" value={meterForm.well_id} onChange={(e) => setMeterForm((f) => ({ ...f, well_id: e.target.value, pump_id: '' }))}><option value="">اختر البئر</option>{wells.map((w) => <option key={w.id} value={w.id}>{w.code} · {w.name_ar || ''}</option>)}</select></div>
          <div><label className="label-field">المضخة *</label><select className="input-field" value={meterForm.pump_id} onChange={(e) => setMeterForm((f) => ({ ...f, pump_id: e.target.value }))}><option value="">اختر المضخة</option>{pumps.filter((p) => p.well_id === meterForm.well_id).map((p) => <option key={p.id} value={p.id}>{p.code}</option>)}</select></div>
          <label>رقم عداد الإنتاج<input className="input-field" readOnly value="يُولّد عند الحفظ (PM)" /></label>
          <label>تاريخ التركيب *<input className="input-field" dir="ltr" lang="en-US" type="date" required value={meterForm.installed_at} onChange={e => setMeterForm({...meterForm, installed_at:e.target.value})} /></label>
          <div><label className="label-field">الرقم التسلسلي الفعلي *</label><input className="input-field" value={meterForm.serial_number} onChange={(e) => setMeterForm((f) => ({ ...f, serial_number: e.target.value }))} /></div>
          <div><label className="label-field">القراءة الابتدائية *</label><input className="input-field" type="number" min="0" step="any" required value={meterForm.initial_reading} onChange={(e) => setMeterForm((f) => ({ ...f, initial_reading: e.target.value }))} inputMode="decimal" /></div>
          <button className="btn-primary w-full" disabled={saving} onClick={() => void registerMeter()}>{saving ? 'جارٍ الحفظ...' : 'حفظ عداد الإنتاج'}</button>
        </div>
      </Modal>
    </div>
  );
}
