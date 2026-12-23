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
import { reconcileAfterRPCError } from '@/lib/water-production-reconcile';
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
  const { profile } = useAuth();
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

  const projectId = currentProject?.id;
  const cycleId = activeCycle?.id;
  // MeterCamera owns its preview. Remount it when the capture context is replaced.
  const cameraContext = useMemo(() => ({
    projectId,
    meterId: selectedMeterId,
    key: JSON.stringify([projectId, selectedMeterId, cycleId, cameraRevision]),
  }), [projectId, selectedMeterId, cycleId, cameraRevision]);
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
    setPhoto({ file, capturedAt: metrics.capturedAt, projectId, meterId, captureGeneration: generation });
    setError(null);
    setOcrProcessing(true);
    try {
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
      setOcrValue(result.readingValue);
      setReading(String(result.readingValue));
      setDetectedSerial(result.detectedMeterSerialNumber || meterSnapshot.serial_number || null);
      setOcrConfidence(result.readingConfidence);
    } catch (e) {
      if (isCurrent()) setError(toArabicError(e));
    } finally {
      if (isCurrent()) setOcrProcessing(false);
    }
  };

  const uploadEvidence = async (projectId: string, meterId: string, file: File) => {
    const id = crypto.randomUUID();
    const extension = file.type.includes('png') ? 'png' : file.type.includes('webp') ? 'webp' : 'jpg';
    const path = `${projectId}/production/${meterId}/${id}.${extension}`;
    const result = await supabase.storage.from('meter-readings').upload(path, file, {
      contentType: file.type || 'image/jpeg',
      upsert: false,
    });
    if (result.error) throw result.error;
    return path;
  };

  const cleanupWarningAt = useRef<number | null>(null);
  const warnEvidenceCleanup = () => {
    const now = Date.now();
    if (cleanupWarningAt.current === null || now - cleanupWarningAt.current >= 60_000) {
      cleanupWarningAt.current = now;
      console.warn('Production evidence cleanup failed');
    }
  };

  const submit = async () => {
    if (!currentProject || !selectedMeter) return;
    const projectId = currentProject.id;
    const meterSnapshot = { ...selectedMeter };
    const photoSnapshot = currentPhoto;
    const phaseSnapshot = phase;
    const cycleSnapshot = activeCycle ? { ...activeCycle } : null;
    const readingSnapshot = reading;
    const serialSnapshot = detectedSerial;
    const confidenceSnapshot = ocrConfidence;
    const isCurrent = beginWrite('submitProductionReading', projectId);
    const value = Number(readingSnapshot);
    if (!Number.isFinite(value) || value < 0) {
      setError('قراءة عداد الإنتاج غير صحيحة.');
      return;
    }
    if (ocrProcessing || !readingSnapshot.trim() || differsFromOcr(value,ocrValue)) {
      setError('القراءة لا تطابق الصورة. أعد التصوير أو استعد القيمة المستخرجة.');
      return;
    }
    if (!photoSnapshot || activeCameraContext.current !== cameraContext ||
        photoSnapshot.captureGeneration !== captureGeneration.current) {
      setError('تصوير عداد الإنتاج مطلوب عند بداية التشغيل ونهايته.');
      return;
    }
    setSaving(true);
    setError(null);
    let imagePath: string | null = null;
    let deleteEvidenceOnCaptureFailure = false;
    let serverWriteConfirmed = false;
    try {
      imagePath = await uploadEvidence(projectId, meterSnapshot.id, photoSnapshot.file);
      const gps = await new Promise<{ lat: number | null; lng: number | null; accuracy: number | null }>((resolve) => {
        if (!navigator.geolocation) return resolve({ lat: null, lng: null, accuracy: null });
        navigator.geolocation.getCurrentPosition(
          (pos) => resolve({ lat: pos.coords.latitude, lng: pos.coords.longitude, accuracy: pos.coords.accuracy }),
          () => resolve({ lat: null, lng: null, accuracy: null }),
          { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
        );
      });

      const captureResponse = await supabase.rpc('mizan_capture_water_production_reading', {
        p_production_meter_id: meterSnapshot.id,
        p_reading_value: value,
        p_captured_at: photoSnapshot.capturedAt,
        p_capture_phase: phaseSnapshot,
        p_image_url: imagePath,
        p_gps_lat: gps.lat,
        p_gps_lng: gps.lng,
        p_gps_accuracy: gps.accuracy,
        p_notes: null,
        p_detected_serial_number: serialSnapshot,
        p_ai_confidence: confidenceSnapshot,
        p_ai_model: 'local-tesseract',
      });

      let readingId = captureResponse.data;
      if (captureResponse.error) {
        const reconciliation = await reconcileAfterRPCError({
          rpcType: 'capture',
          error: captureResponse.error,
          fetchServerState: async () => {
            const { data, error: queryError } = await supabase
              .from('water_production_readings')
              .select('id')
              .eq('project_id', projectId)
              .eq('production_meter_id', meterSnapshot.id)
              .eq('capture_phase', phaseSnapshot)
              .eq('image_url', imagePath)
              .maybeSingle();
            if (queryError) throw queryError;
            return data ? { kind: 'reading' as const, readingId: data.id } : null;
          },
        });
        if (reconciliation.action === 'treat-as-success' && reconciliation.state.kind === 'reading') {
          readingId = reconciliation.state.readingId;
          serverWriteConfirmed = true;
        } else if (reconciliation.action === 'treat-as-failure') {
          deleteEvidenceOnCaptureFailure = true;
          throw captureResponse.error;
        } else {
          throw new FieldError('حالة حفظ قراءة الإنتاج غير مؤكدة. أعد فتح الصفحة للتحقق قبل إعادة المحاولة.');
        }
      } else {
        serverWriteConfirmed = true;
      }

      if (!readingId) throw new FieldError('لم يُرجع الخادم معرّف قراءة إنتاج صالحاً.');

      if (phaseSnapshot === 'start') {
        const { error: startError } = await supabase.rpc('mizan_start_pump_operation_cycle', {
          p_production_meter_id: meterSnapshot.id,
          p_reading_id: readingId,
          p_started_at: photoSnapshot.capturedAt,
          p_notes: null,
        });
        if (startError) {
          const reconciliation = await reconcileAfterRPCError({
            rpcType: 'start',
            error: startError,
            fetchServerState: async () => {
              const { data, error: queryError } = await supabase
                .from('pump_operation_cycles')
                .select('id,status')
                .eq('project_id', projectId)
                .eq('start_reading_id', readingId)
                .maybeSingle();
              if (queryError) throw queryError;
              return data
                ? { kind: 'cycle' as const, cycleId: data.id, status: data.status as 'running' | 'completed' | 'cancelled' | 'review_required' }
                : null;
            },
          });
          if (reconciliation.action === 'treat-as-success') {
            serverWriteConfirmed = true;
          } else if (reconciliation.action === 'treat-as-failure') {
            throw startError;
          } else {
            throw new FieldError('حالة بدء دورة الإنتاج غير مؤكدة. أعد فتح الصفحة للتحقق قبل إعادة المحاولة.');
          }
        } else {
          serverWriteConfirmed = true;
        }
      } else {
        if (!cycleSnapshot) throw new FieldError('لا توجد دورة تشغيل مفتوحة لهذه المضخة.');
        const { error: stopError } = await supabase.rpc('mizan_stop_pump_operation_cycle', {
          p_cycle_id: cycleSnapshot.id,
          p_reading_id: readingId,
          p_stopped_at: photoSnapshot.capturedAt,
          p_notes: null,
        });
        if (stopError) {
          const reconciliation = await reconcileAfterRPCError({
            rpcType: 'stop',
            error: stopError,
            fetchServerState: async () => {
              const { data, error: queryError } = await supabase
                .from('pump_operation_cycles')
                .select('id,status')
                .eq('project_id', projectId)
                .eq('id', cycleSnapshot.id)
                .maybeSingle();
              if (queryError) throw queryError;
              return data
                ? { kind: 'cycle' as const, cycleId: data.id, status: data.status as 'running' | 'completed' | 'cancelled' | 'review_required' }
                : null;
            },
          });
          if (reconciliation.action === 'treat-as-success') {
            serverWriteConfirmed = true;
          } else if (reconciliation.action === 'treat-as-failure') {
            throw stopError;
          } else {
            throw new FieldError('حالة إيقاف دورة الإنتاج غير مؤكدة. أعد فتح الصفحة للتحقق قبل إعادة المحاولة.');
          }
        } else {
          serverWriteConfirmed = true;
        }
      }

      if (isCurrent()) {
        resetCamera();
        await load();
      }
    } catch (e) {
      if (imagePath && deleteEvidenceOnCaptureFailure) {
        try {
          const { error: cleanupError } = await supabase.storage.from('meter-readings').remove([imagePath]);
          if (cleanupError) warnEvidenceCleanup();
        } catch {
          warnEvidenceCleanup();
        }
      }
      if (isCurrent()) {
        if (serverWriteConfirmed) await load();
        setError(toArabicError(e));
      }
    } finally {
      if (isCurrent()) setSaving(false);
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
