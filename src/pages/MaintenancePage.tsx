import { parseAdenLocalTime } from '@/lib/report-utils';
import { renderMaintenanceMemoDocument } from '@/lib/maintenance-print';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { AlertTriangle, Activity, Wrench, Clock3, Plus, Printer, UserRound, CheckCircle2, Camera } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { completeInterruptionEvidence, type InterruptionEvidenceState } from '@/lib/interruption-evidence-lifecycle';
import { prepareInterruptionEvidenceUpload } from '@/lib/interruption-evidence-upload';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { Modal } from '@/components/ui/Modal';
import { Badge } from '@/components/ui/Badge';
import { StatCard } from '@/components/ui/StatCard';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import { MeterCamera } from '@/components/MeterCamera';
import { formatDate, formatRelativeTime, severityLabels, faultStatusLabels, workOrderStatusLabels, workOrderPriorityLabels, statusColor } from '@/lib/utils';
import type { Asset, Fault, Pump, Well, WorkOrder } from '@/types';

interface MaintenanceAssignee {
  id: string;
  full_name: string | null;
  role: string;
  project_id?: string | null;
}

type Tab = 'overview' | 'faults' | 'outages' | 'workorders';
type Interruption = {
  id:string; project_id:string; interruption_number:string; interruption_type:string; severity:string; status:string;
  cause_category:string|null; cause_description:string|null; description:string|null; started_at:string;
  restored_by:string|null; restored_at:string|null; closed_at:string|null; affected_subscribers:number|null; estimated_water_loss_m3:number|null;
  reported_at:string; fault_id:string|null; asset_id:string|null; well_id:string|null; pump_id:string|null; production_meter_id:string|null; stop_reading_id:string|null; restart_reading_id:string|null; interruption_class:string; potentially_affected_production_m3:number|null;
  reported_by:string|null; resolution_notes:string|null; coverage_benchmark_lpd:number|null;
};

const interruptionLabels:Record<string,string> = {
  service_stop:'توقف خدمة', pressure_drop:'انخفاض ضغط', production_stop:'توقف إنتاج',
  planned_shutdown:'توقف مخطط', emergency_shutdown:'توقف طارئ'
};
const interruptionStatuses:Record<string,string> = {
  open:'مفتوح', investigating:'قيد التحقيق', mitigating:'قيد المعالجة', restored:'تمت الاستعادة', closed:'مغلق'
};

const faultTypeLabels: Record<string, string> = {
  pump_failure: 'عطل مضخة', pipe_leak: 'تسرّب', electrical: 'عطل كهربائي',
  meter_issue: 'عطل عداد', water_quality: 'جودة المياه', other: 'أخرى',
};
function maintenanceError(error: unknown, fallback: string): string {
  const message = typeof error === 'object' && error !== null && 'message' in error
    ? String(error.message) : '';
  if (/FORBIDDEN|ACCESS_DENIED|permission denied/i.test(message)) return 'ليست لديك صلاحية تنفيذ هذا الإجراء.';
  if (/AUTH_REQUIRED/i.test(message)) return 'انتهت جلسة الدخول. سجّل الدخول مجددًا.';
  // Preserve already-localized validation errors only.
  return /^[\u0600-\u06ff][\u0600-\u06ff\s،.؟!0-9]+$/u.test(message) ? message : fallback;
}

export function MaintenancePage() {
  const { currentProject } = useProject();
  const { profile, user } = useAuth();
  const authorizationScope = JSON.stringify([user?.id, profile?.id, profile?.role]);
  const canManageWorkOrders = profile?.role === 'project_manager';
  const canCaptureEvidence = profile?.role === 'operations_maintenance';
  const [restoring, setRestoring] = useState(false);
  const [tab,setTab] = useState<Tab>('overview');
  const [faults,setFaults] = useState<Fault[]>([]);
  const [interruptions,setInterruptions] = useState<Interruption[]>([]);
  const [workOrders,setWorkOrders] = useState<WorkOrder[]>([]);
  const [tanks,setTanks] = useState<{id:string;code:string;name_ar:string|null}[]>([]);
  const [focusedOrder,setFocusedOrder] = useState<string | null>(null);
  const [assets,setAssets] = useState<Asset[]>([]);
  const [wells,setWells] = useState<Well[]>([]);
  const [pumps,setPumps] = useState<Pump[]>([]);
  const [productionMeters,setProductionMeters] = useState<any[]>([]);
  const [evidenceInterruption,setEvidenceInterruption] = useState<Interruption|null>(null);
  const [evidencePhase,setEvidencePhase] = useState<'stop'|'restart'>('stop');
  const [evidencePhoto,setEvidencePhoto] = useState<{file:File;previewUrl:string}|null>(null);
  const [evidenceReading,setEvidenceReading] = useState('');
  const [evidenceOcrSerial,setEvidenceOcrSerial] = useState<string|null>(null);
  const [evidenceOcrConfidence,setEvidenceOcrConfidence] = useState<number|null>(null);
  const [evidenceProcessing,setEvidenceProcessing] = useState(false);
  const [evidenceSaving,setEvidenceSaving] = useState(false);
  const [show,setShow] = useState(false);
  const [form,setForm] = useState<Record<string,string>>({});
  const [saving,setSaving] = useState(false);
  const [error,setError] = useState<string|null>(null);
  const [loading,setLoading] = useState(true);
  const [formError,setFormError] = useState<string|null>(null);
  const [submittingExecution, setSubmittingExecution] = useState(false);
  const executionPendingRef = useRef(false);
  const [executionOrder,setExecutionOrder] = useState<WorkOrder|null>(null);
  const [executionForm,setExecutionForm] = useState<Record<string,string>>({});

  const [assigningOrder, setAssigningOrder] = useState<WorkOrder | null>(null);
  const [projectAssignees, setProjectAssignees] = useState<MaintenanceAssignee[]>([]);
  const [assigneesLoading, setAssigneesLoading] = useState(false);
  const [assigneesError, setAssigneesError] = useState<string | null>(null);
  const [selectedAssigneeId, setSelectedAssigneeId] = useState('');
  const [scheduledDateInput, setScheduledDateInput] = useState('');
  const [assignmentSaving, setAssignmentSaving] = useState(false);

  const assignmentSavingRef = useRef(false);
  const loadGeneration = useRef(0);
  const mountedRef = useRef(false);
  const activeProjectId = useRef(currentProject?.id);
  const activeAuthorizationScope = useRef(authorizationScope);
  const writeSequence = useRef<Record<string, number>>({});
  const evidenceContextRevision = useRef(0);
  const evidencePendingIntentIdRef = useRef<string|null>(null);
  const evidencePendingFileRef = useRef<File|null>(null);
  const beginWrite = (key: string, projectId: string | undefined) => {
    const token = (writeSequence.current[key] || 0) + 1;
    writeSequence.current[key] = token;
    return () => mountedRef.current && activeProjectId.current === projectId &&
      activeAuthorizationScope.current === authorizationScope && writeSequence.current[key] === token;
  };
  useLayoutEffect(() => {
    const projectId = currentProject?.id;
    if (activeProjectId.current === projectId && activeAuthorizationScope.current === authorizationScope) return;
    activeProjectId.current = projectId;
    activeAuthorizationScope.current = authorizationScope;
    Object.keys(writeSequence.current).forEach((key) => { writeSequence.current[key] += 1; });
    loadGeneration.current += 1;
    setFaults([]);
    setInterruptions([]);
    setRestoring(false);
    setWorkOrders([]);
    setAssets([]);
    setWells([]);
    setPumps([]);
    setProductionMeters([]);
    setShow(false);
    setForm({});
    setFormError(null);
    evidenceContextRevision.current += 1;
    setEvidenceProcessing(false);
    setEvidenceSaving(false);
    setEvidenceInterruption(null);
    setEvidencePhoto(null);
    setEvidenceReading('');
    setEvidenceOcrSerial(null);
    setEvidenceOcrConfidence(null);
    evidencePendingIntentIdRef.current = null;
    evidencePendingFileRef.current = null;
    assignmentSavingRef.current = false;
    setAssigningOrder(null);
    setProjectAssignees([]);
    setAssigneesLoading(false);
    setAssigneesError(null);
    setSelectedAssigneeId('');
    setScheduledDateInput('');
    setAssignmentSaving(false);
    executionPendingRef.current = false;
    setSubmittingExecution(false);
    setExecutionOrder(null);
    setExecutionForm({});
    setLoading(Boolean(projectId));
    setError(null);
  }, [authorizationScope, currentProject?.id]);

  const load = useCallback(async()=>{
    const pid=currentProject?.id;
    if(!mountedRef.current||activeProjectId.current!==pid||activeAuthorizationScope.current!==authorizationScope)return;
    const requestId=++loadGeneration.current;
    const isCurrent=()=>mountedRef.current&&requestId===loadGeneration.current&&activeProjectId.current===pid&&activeAuthorizationScope.current===authorizationScope;
    if(!pid){
      setFaults([]);setInterruptions([]);setWorkOrders([]);setAssets([]);setWells([]);setPumps([]);setProductionMeters([]);
      setLoading(false);setError(null);return;
    }
    setLoading(true);setError(null);
    try {
      const [f,i,w,a,wl,p,t,pm] = await Promise.all([
        supabase.from('faults').select('*').eq('project_id',pid).order('reported_at',{ascending:false}),
        supabase.from('service_interruptions').select('*').eq('project_id',pid).order('started_at',{ascending:false}),
        supabase.from('maintenance_work_orders').select('*, faults!fk_work_orders_project_fault(fault_number,severity,description)').eq('project_id',pid).order('created_at',{ascending:false}),
        supabase.from('assets').select('*').eq('project_id',pid).order('asset_code'),
        supabase.from('wells').select('*').eq('project_id',pid).order('code'),
        supabase.from('pumps').select('*').eq('project_id',pid).order('code'),
        supabase.from('tanks').select('id,code,name_ar').eq('project_id',pid),
        supabase.from('water_production_meters').select('*').eq('project_id',pid).eq('status','active').order('meter_number'),
      ]);
      if(!isCurrent())return;
      const firstError=[f,i,w,a,wl,p,t,pm].find(x=>x.error);
      if(firstError?.error){setError(maintenanceError(firstError.error, 'تعذر تحميل بيانات الصيانة.'));}
      else{
        setFaults((f.data||[]) as Fault[]);
        setInterruptions((i.data||[]) as Interruption[]);
        setWorkOrders((w.data||[]) as WorkOrder[]);
        setAssets((a.data||[]) as Asset[]);
        setTanks(t.data ?? []);
        setWells((wl.data||[]) as Well[]);
        setPumps((p.data||[]) as Pump[]);
        setProductionMeters(pm.data||[]);
      }
    } catch(e) { if(isCurrent())setError(maintenanceError(e, 'تعذر تحميل بيانات الصيانة')); }
    finally { if(isCurrent())setLoading(false); }
  },[authorizationScope,currentProject?.id]);

  useEffect(()=>{
    mountedRef.current=true;
    void load();
    return ()=>{mountedRef.current=false;loadGeneration.current+=1;};
  },[load]);

  const openFaults=useMemo(()=>faults.filter(x=>!['resolved','closed'].includes(x.status)),[faults]);
  const openOutages=useMemo(()=>interruptions.filter(x=>!['restored','closed'].includes(x.status)),[interruptions]);
  const openOrders=useMemo(()=>workOrders.filter(x=>['open','in_progress'].includes(x.status)),[workOrders]);

  const openForm=(kind:Tab)=>{
    if (kind === 'workorders' && !canManageWorkOrders) return;
    setTab(kind);setForm({});setFormError(null);setShow(true);
  };

  const createFault=async(projectId: string, actorId: string | undefined, formSnapshot: Record<string,string>)=>{
    if(!projectId||!actorId||!formSnapshot.fault_type?.trim())throw new Error('نوع العطل مطلوب');
    const causesInterruption=formSnapshot.causes_service_interruption==='true';
    if (causesInterruption && !formSnapshot.pump_id && !formSnapshot.asset_id && !formSnapshot.well_id) throw new Error('عند تسجيل توقف فعلي يجب تحديد الأصل أو البئر أو المضخة.');
    if (causesInterruption && formSnapshot.started_at && !formSnapshot.start_time_reason?.trim()) throw new Error('سبب اختلاف وقت بداية التوقف مطلوب.');
    const selectedMeter=productionMeters.find((m:any)=>m.id===formSnapshot.production_meter_id);
    const { error: e } = await supabase.rpc('mizan_report_fault_with_impact', {
      p_project_id: projectId,
      p_fault_type: formSnapshot.fault_type,
      p_severity: formSnapshot.severity || 'medium',
      p_description: formSnapshot.description || null,
      p_asset_id: formSnapshot.asset_id || null,
      p_well_id: formSnapshot.well_id || null,
      p_pump_id: formSnapshot.pump_id || null,
      p_causes_service_interruption: causesInterruption,
      p_interruption_type: formSnapshot.interruption_type || 'production_stop',
      p_started_at: causesInterruption && formSnapshot.started_at ? parseAdenLocalTime(formSnapshot.started_at).toISOString() : null,
      p_start_time_reason: causesInterruption ? (formSnapshot.start_time_reason || null) : null,
      p_cause_category: causesInterruption ? (formSnapshot.cause_category || null) : null,
      p_cause_description: causesInterruption ? (formSnapshot.cause_description || null) : null,
      p_production_meter_id: causesInterruption ? (selectedMeter?.id || null) : null,
      p_coverage_benchmark_lpd: causesInterruption && formSnapshot.coverage_benchmark_lpd ? Number(formSnapshot.coverage_benchmark_lpd) : null,
    });
    if (e) throw e;
  };

  const createWorkOrder=async(projectId: string, formSnapshot: Record<string,string>)=>{
    if(!projectId||!formSnapshot.description?.trim())throw new Error('وصف أمر الصيانة مطلوب');
    const {error:e}=await supabase.rpc('mizan_create_targeted_work_order',{
      p_project_id:projectId,p_description:formSnapshot.description,p_type:formSnapshot.type||'corrective',
      p_priority:formSnapshot.priority||'medium',p_assigned_to:null,p_scheduled_date:formSnapshot.scheduled_date||null,
      p_fault_id:formSnapshot.fault_id||null,p_target_kind:formSnapshot.target?.split(':')[0]||null,p_target_id:formSnapshot.target?.split(':')[1]||null
    });
    if(e)throw e;
  };

  const save=async()=>{
    const projectId = currentProject?.id;
    const tabSnapshot = tab;
    if (tabSnapshot === 'workorders' && !canManageWorkOrders) return;
    const formSnapshot = { ...form };
    const actorId = profile?.id;
    const isCurrent = beginWrite('save', projectId);
    setSaving(true);setFormError(null);
    try{
      if(tabSnapshot==='faults')await createFault(projectId || '', actorId, formSnapshot);
      else if(tabSnapshot==='workorders')await createWorkOrder(projectId || '', formSnapshot);
      else throw new Error('اختر نوع العملية');
      if (isCurrent()) { setShow(false);setForm({});await load(); }
    }catch(e){if (isCurrent()) setFormError(maintenanceError(e, 'تعذر حفظ العملية'));}
    finally{if (isCurrent()) setSaving(false);}
  };

  const clearEvidenceCapture = () => {
    evidenceContextRevision.current += 1;
    setEvidenceProcessing(false);
    setEvidenceSaving(false);
    setEvidencePhoto(null);
    setEvidenceReading('');
    setEvidenceOcrSerial(null);
    setEvidenceOcrConfidence(null);
  };

  const closeEvidence = () => {
    clearEvidenceCapture();
    setEvidenceInterruption(null);
  };

  const openEvidence=(x:Interruption,phase:'stop'|'restart')=>{
    clearEvidenceCapture();
    evidencePendingIntentIdRef.current = null;
    evidencePendingFileRef.current = null;
    setEvidenceInterruption(x);setEvidencePhase(phase);setError(null);
  };

  const captureInterruptionEvidence=async(file:File,previewUrl:string)=>{
    const projectId = currentProject?.id;
    const revision = ++evidenceContextRevision.current;
    const sameProject = beginWrite('captureInterruptionEvidence', projectId);
    const isCurrent = () => sameProject() && evidenceContextRevision.current === revision;
    const interruptionSnapshot = evidenceInterruption ? { ...evidenceInterruption } : null;
    setEvidencePhoto({file,previewUrl});setEvidenceReading('');setEvidenceOcrSerial(null);setEvidenceOcrConfidence(null);setEvidenceProcessing(true);setError(null);
    try{
      const meter=interruptionSnapshot?.production_meter_id
        ? productionMeters.find((m:any)=>m.id===interruptionSnapshot.production_meter_id)
        : productionMeters.find((m:any)=>m.pump_id===interruptionSnapshot?.pump_id);
      if (!meter?.serial_number) throw new Error('الرقم التسلسلي لعداد الإنتاج غير مسجل.');
      const {recognizeMeterImage}=await import('@/lib/meter-ocr');
      const result=await recognizeMeterImage(file,{knownMeterNumber:meter.serial_number});
      if (!result.meterNumberMatch || !result.detectedMeterSerialNumber) {
        throw new Error('تعذر التحقق من الرقم التسلسلي من الصورة. أعد التصوير.');
      }
      if(result.readingValue==null||result.readingAmbiguous)throw new Error('تعذر استخراج قراءة موثوقة من الصورة. أعد التصوير مع ظهور أرقام العداد كاملة.');
      if (isCurrent()) {
        setEvidenceReading(String(result.readingValue));
        setEvidenceOcrSerial(result.detectedMeterSerialNumber);
        setEvidenceOcrConfidence(result.readingConfidence);
      }
    }catch(e){if (isCurrent()) setError(maintenanceError(e, 'تعذر تحليل صورة عداد الإنتاج.'));}
    finally{if (isCurrent()) setEvidenceProcessing(false);}
  };

  const saveInterruptionEvidence=async()=>{
    if (!canCaptureEvidence || !user?.id || profile?.id !== user.id) return;
    if(!currentProject||!evidenceInterruption)throw new Error('بيانات التوقف غير متاحة.');
    const projectId = currentProject.id;
    const interruptionSnapshot = { ...evidenceInterruption };
    const photoSnapshot = evidencePhoto;
    const phaseSnapshot = evidencePhase;
    const readingSnapshot = evidenceReading;
    const serialSnapshot = evidenceOcrSerial;
    const confidenceSnapshot = evidenceOcrConfidence;
    const revision = evidenceContextRevision.current;
    const sameProject = beginWrite('saveInterruptionEvidence', projectId);
    const isCurrent = () => sameProject() && evidenceContextRevision.current === revision;
    setEvidenceSaving(true);
    try{
      await completeInterruptionEvidence({
        phase: phaseSnapshot,
        readState: async () => {
          const {data,error}=await supabase.from('service_interruptions')
            .select('status,stop_reading_id,restart_reading_id')
            .eq('id',interruptionSnapshot.id)
            .single();
          if(error)throw error;
          return data as InterruptionEvidenceState;
        },
        capture: async () => {
          const intent = await prepareInterruptionEvidenceUpload({
            getPending: async () => {
              const pendingResult = evidencePendingIntentIdRef.current
                ? await supabase.rpc('mizan_get_interruption_evidence_upload_intent',{p_intent_id:evidencePendingIntentIdRef.current})
                : await supabase.rpc('mizan_get_pending_interruption_evidence_upload',{
                    p_interruption_id:interruptionSnapshot.id,
                    p_evidence_phase:phaseSnapshot
                  });
              if(pendingResult.error)throw pendingResult.error;
              return pendingResult.data as {
                intent:{id:string;object_path:string;expected_size:number;expected_content_type:string};
                object_exists:boolean;
                object_valid:boolean;
              } | null;
            },
            create: async () => {
              if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
              if(!photoSnapshot)throw new Error('صورة عداد الإنتاج مطلوبة لإثبات القراءة الجديدة.');
              if (!serialSnapshot) throw new Error('يلزم التحقق من هوية العداد بالصورة قبل حفظ الدليل.');
              const value=Number(readingSnapshot);
              if(!Number.isFinite(value)||value<0)throw new Error('قراءة العداد غير صحيحة.');
              const meter=interruptionSnapshot.production_meter_id || productionMeters.find((m:any)=>m.pump_id===interruptionSnapshot.pump_id)?.id;
              if(!meter)throw new Error('لا يوجد عداد إنتاج مرتبط بهذا التوقف أو بالمضخة.');
              const gps=await new Promise<{lat:number|null;lng:number|null;accuracy:number|null}>(resolve=>{
                if(!navigator.geolocation)return resolve({lat:null,lng:null,accuracy:null});
                navigator.geolocation.getCurrentPosition(p=>resolve({lat:p.coords.latitude,lng:p.coords.longitude,accuracy:p.coords.accuracy}),()=>resolve({lat:null,lng:null,accuracy:null}),{enableHighAccuracy:true,timeout:10000,maximumAge:60000});
              });
              if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
              const {data,error}=await supabase.rpc('mizan_create_interruption_evidence_upload_intent',{
                p_interruption_id:interruptionSnapshot.id,
                p_evidence_phase:phaseSnapshot,
                p_idempotency_key:crypto.randomUUID(),
                p_expected_size:photoSnapshot.file.size,
                p_expected_content_type:photoSnapshot.file.type||'image/jpeg',
                p_reading_value:value,
                p_detected_serial_number:serialSnapshot,
                p_ai_confidence:confidenceSnapshot,
                p_ai_model:'local-tesseract',
                p_gps_lat:gps.lat,
                p_gps_lng:gps.lng,
                p_gps_accuracy:gps.accuracy
              });
              if(error)throw error;
              const intent=data as {id:string;object_path:string;expected_size:number;expected_content_type:string}|null;
              if(!intent?.id||!intent.object_path)throw new Error('INTERRUPTION_EVIDENCE_INTENT_INVALID');
              if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
              evidencePendingIntentIdRef.current = intent.id;
              evidencePendingFileRef.current = photoSnapshot.file;
              return intent;
            },
            markStarted: async (id) => {
              if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
              const {error}=await supabase.rpc('mizan_mark_interruption_evidence_upload_started',{p_intent_id:id});
              if(error)throw error;
            },
            upload: async (objectPath,file) => {
              if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
              const {error}=await supabase.storage.from('meter-readings').upload(objectPath,file,{
                contentType:file.type||'image/jpeg',
                upsert:false
              });
              if(error)throw error;
            },
            file:photoSnapshot?.file||null,
            reusablePendingFile:evidencePendingIntentIdRef.current&&evidencePendingFileRef.current
              ? {intentId:evidencePendingIntentIdRef.current,file:evidencePendingFileRef.current}
              : null
          });
          if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
          const {data:objectInfo,error:objectInfoError}=await supabase.storage.from('meter-readings').info(intent.object_path);
          if(objectInfoError)throw objectInfoError;
          if(!objectInfo||Number(objectInfo.size)!==intent.expected_size||(objectInfo.contentType&&objectInfo.contentType!==intent.expected_content_type))throw new Error('EVIDENCE_STORAGE_OBJECT_METADATA_MISMATCH');
          if(!isCurrent())throw new Error('STALE_PROJECT_CONTEXT');
          const {data,error}=await supabase.functions.invoke('mizan-subscriber-capture',{
            body:{kind:'interruption',intent_id:intent.id}
          });
          if(error)throw error;
          const finalized=data as {status?:string;reading_id?:string;intent_id?:string;evidence_sha256?:string}|null;
          if (finalized?.status === 'conflict_requires_review') {
            throw new Error('تعذر مطابقة هوية العداد في الدليل. لم تُعتمد القراءة.');
          }
          if (finalized?.status!=='committed' || finalized.intent_id!==intent.id || !finalized.reading_id ||
            !/^[a-f0-9]{64}$/.test(finalized.evidence_sha256 ?? ''))throw new Error('INTERRUPTION_EVIDENCE_RECEIPT_INVALID');
          return {reading_id:finalized.reading_id};
        },
      });
      if (isCurrent()) { evidencePendingIntentIdRef.current=null;evidencePendingFileRef.current=null;setEvidenceInterruption(null);setEvidencePhoto(null);setEvidenceReading('');setEvidenceOcrSerial(null);setEvidenceOcrConfidence(null);await load(); }
    }catch(e){if (isCurrent()) setError(maintenanceError(e, 'تعذر حفظ دليل التوقف.'));}
    finally{if (isCurrent()) setEvidenceSaving(false);}
  };

  const openAssignModal = async (wo: WorkOrder) => {
    const projectId = currentProject?.id;
    if (!canManageWorkOrders || !projectId || wo.project_id !== projectId) return;
    const isCurrent = beginWrite('loadAssignees', projectId);
    setAssigningOrder(wo);
    setSelectedAssigneeId(wo.assigned_user_id ?? '');
    setScheduledDateInput(wo.scheduled_date ?? '');
    setProjectAssignees([]);
    setAssigneesError(null);
    setAssigneesLoading(true);
    try {
      const { data, error: listError } = await supabase.rpc('mizan_list_project_users', {
        p_project_id: projectId,
      });
      if (!isCurrent()) return;
      if (listError) throw listError;
      const users: MaintenanceAssignee[] = data?.users ?? [];
      setProjectAssignees(users.filter(
        (user) => user.role === 'operations_maintenance' && user.project_id === projectId
      ));
    } catch (err) {
      if (isCurrent()) {
        setAssigneesError(maintenanceError(err, 'تعذر تحميل قائمة مسؤولي التشغيل والصيانة'));
      }
    } finally {
      if (isCurrent()) setAssigneesLoading(false);
    }
  };

  const submitAssignment = async (e: React.FormEvent) => {
    e.preventDefault();
    const projectId = currentProject?.id;
    if (!canManageWorkOrders || !projectId || !assigningOrder ||
        assigningOrder.project_id !== projectId || assignmentSavingRef.current ||
        assigneesLoading || !projectAssignees.some((user) => user.id === selectedAssigneeId)) return;

    const isCurrent = beginWrite('assignOrder', projectId);
    assignmentSavingRef.current = true;
    setAssignmentSaving(true);
    setAssigneesError(null);
    try {
      const { error: assignError } = await supabase.rpc('mizan_assign_work_order', {
        p_work_order_id: assigningOrder.id,
        p_assigned_user_id: selectedAssigneeId,
        p_scheduled_date: scheduledDateInput || null,
      });
      if (!isCurrent()) return;
      if (assignError) throw assignError;
      await load();
      if (isCurrent()) {
        setAssigningOrder(null);
        setSelectedAssigneeId('');
        setScheduledDateInput('');
      }
    } catch (err) {
      if (isCurrent()) setAssigneesError(maintenanceError(err, 'فشل إسناد أمر العمل'));
    } finally {
      if (isCurrent()) {
        assignmentSavingRef.current = false;
        setAssignmentSaving(false);
      }
    }
  };

  const recordExecution=async()=>{
    if (!executionOrder || executionPendingRef.current) return;
    const projectId = currentProject?.id;
    const orderId = executionOrder.id;
    const executionSnapshot = { ...executionForm };
    const isCurrent = beginWrite('recordExecution', projectId);
    executionPendingRef.current = true;
    setSubmittingExecution(true);
    try {
      const { error } = await supabase.rpc('mizan_record_work_order_execution', {
        p_work_order_id: orderId,
        p_downtime_hours: executionSnapshot.downtime_hours === '' ? null : Number(executionSnapshot.downtime_hours || 0),
        p_parts_used: executionSnapshot.parts_used || null,
        p_cost: Number(executionSnapshot.cost || 0),
        p_notes: executionSnapshot.notes || null,
      });
      if (error) throw error;
      if (isCurrent()) {
        setExecutionOrder(null);
        setExecutionForm({});
        await load();
      }
    } catch (error) {
      if (isCurrent()) setError(maintenanceError(error, 'تعذر إكمال إجراء الصيانة. تحقق من حالة الأمر قبل إعادة المحاولة.'));
    } finally {
      if (isCurrent()) {
        executionPendingRef.current = false;
        setSubmittingExecution(false);
      }
    }
  };

  const needsRestoration = (order: WorkOrder) => Boolean(order.fault_id &&
    interruptions.some(item => item.fault_id === order.fault_id &&
      (item.status !== 'restored' || !item.restored_at || !item.restored_by || !item.restart_reading_id)));

  const approveRestoration = async (item: Interruption) => {
    if (!canManageWorkOrders || restoring || currentProject?.id !== item.project_id) return;
    if (item.fault_id && (!item.stop_reading_id || !item.restart_reading_id)) return;
    const isCurrent = beginWrite('approveRestoration', item.project_id);
    setRestoring(true);
    setError(null);
    try {
      const { error } = await supabase.rpc('mizan_restore_service_interruption', {
        p_interruption_id: item.id,
        p_restart_reading_id: item.restart_reading_id,
        p_coverage_benchmark_lpd: item.coverage_benchmark_lpd,
      });
      if (error) throw error;
      if (isCurrent()) await load();
    } catch (err) {
      if (isCurrent()) setError(maintenanceError(err, 'تعذر اعتماد استعادة الخدمة. حدّث قائمة التوقفات وتحقق من دليل إعادة التشغيل.'));
    } finally {
      if (isCurrent()) setRestoring(false);
    }
  };

  const closeOrder=async(wo:WorkOrder)=>{
    if (!canManageWorkOrders || wo.project_id !== currentProject?.id) return;
    const projectId = currentProject?.id;
    if (needsRestoration(wo)) return;
    const orderId = wo.id;
    const isCurrent = beginWrite('closeOrder', projectId);
    const notes=window.prompt('ملاحظات الإغلاق (اختياري)',wo.notes||'');
    if(notes===null)return;
    const {error:e}=await supabase.rpc('mizan_close_work_order',{p_work_order_id:orderId,p_notes:notes||null});
    if(e){if(isCurrent())setError(maintenanceError(e, 'تعذر إكمال إجراء الصيانة.'));}else if(isCurrent())await load();
  };

  const targets = [
    { kind:'well',label:'الآبار',items:wells.map(w=>({id:w.id,label:[w.code,w.name_ar].filter(Boolean).join(' · ')})) },
    { kind:'pump',label:'المضخات',items:pumps.map(p=>({id:p.id,label:p.code})) },
    { kind:'tank',label:'الخزانات',items:tanks.map(t=>({id:t.id,label:[t.code,t.name_ar].filter(Boolean).join(' · ')})) },
    { kind:'production_meter',label:'عدادات الإنتاج والضخ',items:productionMeters.map(m=>({id:m.id,label:m.meter_number})) },
    { kind:'asset',label:'الأصول المساندة',items:assets.map(a=>({id:a.id,label:[a.asset_code,a.name_ar].filter(Boolean).join(' · ')})) },
  ];

  const printMemo = async (order: WorkOrder) => {
    if (!currentProject) return;
    const project = currentProject;
    const isCurrent = beginWrite('printMemo', project.id);
    const popup = window.open('', '_blank');
    if (!popup) { setError('تعذر فتح نافذة المذكرة. اسمح بالنوافذ المنبثقة ثم أعد المحاولة.'); return; }
    popup.opener = null;
    try {
      const [issued, district] = await Promise.all([
        supabase.rpc('mizan_mark_work_order_memo_issued', { p_work_order_id: order.id }),
        project.district_id
          ? supabase.from('districts').select('name_ar').eq('id', project.district_id).maybeSingle()
          : Promise.resolve({ data: null }),
      ]);
      if (issued.error) throw issued.error;
      if (!isCurrent()) { popup.close(); return; }
      const targetId = order.tank_id ?? order.production_meter_id ?? order.pump_id ?? order.well_id ?? order.asset_id;
      const target = targets.flatMap(group => group.items).find(item => item.id === targetId);
      const fault = faults.find(item => item.id === order.fault_id);
      renderMaintenanceMemoDocument(popup.document,{ ...order, ...issued.data }, {
        project: project.name_ar, district: district.data?.name_ar ?? null, target: target?.label ?? null,
        diagnosis: fault?.description ?? order.faults?.description ?? null,
      });
      popup.focus();
      popup.print();
      await load();
    } catch {
      popup.close();
      if (isCurrent()) setError('تعذر إصدار مذكرة الصيانة.');
    }
  };

  if(!currentProject)return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  if(loading)return <LoadingSpinner label="جاري تحميل التشغيل والصيانة..." />;
  if(error)return <ErrorState message={error} onRetry={load}/>;

  return <div className="space-y-6 animate-fade-in">
    <div className="flex items-center justify-between flex-wrap gap-3">
      <div><h1 className="text-2xl font-bold text-neutral-900">التشغيل والصيانة</h1><p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p></div>
      <div className="flex gap-2">
        <button className="btn-primary" onClick={()=>openForm('faults')}><Plus size={18}/> تسجيل عطل</button>
        
      </div>
    </div>

    <div className="grid grid-cols-2 lg:grid-cols-5 gap-4">
      <StatCard title="أعطال مفتوحة" value={String(openFaults.length)} icon={AlertTriangle} color={openFaults.length?'error':'success'}/>
      <StatCard title="توقفات مفتوحة" value={String(openOutages.length)} icon={Activity} color={openOutages.length?'warning':'success'}/>
      <StatCard title="أوامر صيانة نشطة" value={String(openOrders.length)} icon={Wrench} color={openOrders.length?'warning':'success'}/>
      <StatCard title="أوامر مكتملة" value={String(workOrders.filter(x=>x.status==='completed').length)} icon={CheckCircle2} color="success"/>
    </div>

    <div className="flex gap-1 bg-neutral-100 p-1 rounded-xl w-full overflow-x-auto">
      {([['overview','نظرة تشغيلية'],['faults','الأعطال'],['outages','التوقفات'],['workorders','أوامر الصيانة']] as [Tab,string][]).map(([id,label])=><button key={id} onClick={()=>{setFocusedOrder(null);setTab(id);}} className={'px-4 py-2.5 rounded-lg text-sm whitespace-nowrap '+(tab===id?'bg-white shadow-sm font-semibold text-primary-700':'text-neutral-600')}>{label}</button>)}
    </div>

    {tab==='overview'&&<div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
      <div className="card p-5"><h2 className="font-bold mb-4">الأعمال التي تحتاج متابعة</h2>{openOrders.slice(0,6).map(wo=><div key={wo.id} className="border-b last:border-0 py-3"><div className="flex justify-between gap-3"><b>{wo.work_order_number}</b><Badge status={statusColor(wo.status)} label={workOrderStatusLabels[wo.status]||'غير محددة'}/></div><p className="text-sm mt-1">{wo.description||'—'}</p><p className="text-xs text-neutral-400 mt-1">{wo.assigned_to||'لم يخصص منفذ بعد'}</p></div>)}{openOrders.length===0&&<EmptyState icon={CheckCircle2} title="لا توجد أعمال مفتوحة" description="الحالة التشغيلية مستقرة حالياً."/>}</div>
      <div className="card p-5"><h2 className="font-bold mb-4">آخر الأعطال والتوقفات</h2>{[...faults.slice(0,3).map(x=>({number:x.fault_number,desc:x.description||faultTypeLabels[x.fault_type || ''],status:x.status,date:x.reported_at})),...interruptions.slice(0,3).map(x=>({number:x.interruption_number,desc:x.description||interruptionLabels[x.interruption_type],status:x.status,date:x.started_at}))].sort((a,b)=>b.date.localeCompare(a.date)).slice(0,6).map(x=><div key={x.number} className="border-b last:border-0 py-3"><div className="flex justify-between"><b>{x.number}</b><span className="text-xs text-neutral-400">{formatRelativeTime(x.date)}</span></div><p className="text-sm mt-1">{x.desc}</p><p className="text-xs text-neutral-500 mt-1">{faultStatusLabels[x.status]||interruptionStatuses[x.status]||'غير محددة'}</p></div>)}</div>
    </div>}

    {tab==='faults'&&<div className="space-y-3">{faults.length===0?<div className="card"><EmptyState icon={AlertTriangle} title="لا توجد أعطال" description="سجل العطل من هنا، وسيُنشئ النظام أمر الصيانة تلقائياً." action={{label:'تسجيل عطل',onClick:()=>openForm('faults')}}/></div>:faults.map(f=><div className="card p-4" key={f.id}><div className="flex flex-wrap items-start justify-between gap-4"><div><div className="flex gap-2 items-center flex-wrap"><b>{f.fault_number}</b><Badge status={f.severity} label={severityLabels[f.severity]||'غير محددة'}/><Badge status={f.status} label={faultStatusLabels[f.status]||'غير محددة'}/></div><p className="text-sm mt-2">{f.description||faultTypeLabels[f.fault_type || '']||'—'}</p><p className="text-xs text-neutral-400 mt-1">{f.reported_by||'—'} · {formatRelativeTime(f.reported_at)}</p></div>{workOrders.some(order=>order.fault_id===f.id)&&<button className="btn-secondary" onClick={()=>{
      setFocusedOrder(workOrders.find(order=>order.fault_id===f.id)?.id ?? null);setTab('workorders');
    }}>عرض أمر الصيانة المرتبط ←</button>}</div></div>)}</div>}

    {tab==='outages'&&<div className="space-y-3">{interruptions.length===0?<div className="card"><EmptyState icon={Clock3} title="لا توجد توقفات" description="التوقفات التي أنشأها النظام من بلاغات الأعطال، مع أدلة العداد والاستعادة."/></div>:interruptions.map(x=><div className="card p-4" key={x.id}><div className="flex flex-wrap justify-between gap-4"><div><div className="flex gap-2 items-center"><b>{x.interruption_number}</b><Badge status={x.severity} label={severityLabels[x.severity]||'غير محددة'}/><Badge status={x.status} label={interruptionStatuses[x.status]||'غير محددة'}/></div><p className="font-medium mt-2">{interruptionLabels[x.interruption_type]||'توقف خدمة'}</p><p className="text-sm text-neutral-600 mt-1">{x.description||'—'}</p><p className="text-xs text-neutral-400 mt-2">بدأ {formatDate(x.started_at)} · المتأثرون {x.affected_subscribers ?? 'غير محدد'} · الإنتاج المحتمل المتأثر {x.potentially_affected_production_m3 ?? 'يحسب عند الاستعادة'} م³</p></div><div className="flex flex-wrap gap-2">{canManageWorkOrders && !['restored','closed'].includes(x.status) && (x.fault_id ? x.stop_reading_id && x.restart_reading_id : !x.stop_reading_id || x.restart_reading_id) && (
      <button className="btn-primary" disabled={restoring} onClick={() => approveRestoration(x)}>اعتماد استعادة الخدمة</button>
    )}
      {x.fault_id && x.status === 'open' && !x.restart_reading_id &&
        <p className="text-sm text-amber-800">يلزم توثيق التوقف وإعادة التشغيل قبل اعتماد الاستعادة وإغلاق أمر الصيانة.</p>}
      {canCaptureEvidence&&x.status==='open'&&!x.stop_reading_id&&(x.production_meter_id||x.pump_id)&&<button className="btn-secondary" onClick={()=>openEvidence(x,'stop')}><Camera size={15}/> توثيق قراءة التوقف</button>}{canCaptureEvidence&&x.status==='open'&&x.stop_reading_id&&!x.restart_reading_id&&<button className="btn-primary" onClick={()=>openEvidence(x,'restart')}><Camera size={15}/> تصوير إعادة التشغيل</button>}</div></div></div>)}</div>}

    {tab==='workorders'&&<div className="space-y-3">{canManageWorkOrders&&<div className="flex justify-end"><button className="btn-primary" onClick={()=>openForm('workorders')}><Plus size={18}/> أمر صيانة جديد</button></div>}{workOrders.length===0?<div className="card"><EmptyState icon={Wrench} title="لا توجد أوامر صيانة" description="العطل الجديد ينشئ أمراً تصحيحياً تلقائياً." /></div>:workOrders.filter(wo=>!focusedOrder||wo.id===focusedOrder).map(wo=>{const canExecute=canCaptureEvidence && wo.assigned_user_id===profile?.id;const canClose=canManageWorkOrders;return <div className="card p-4" key={wo.id}><div className="flex flex-wrap justify-between gap-4"><div className="min-w-0"><div className="flex gap-2 items-center flex-wrap"><b>{wo.work_order_number}</b><Badge status={statusColor(wo.priority)} label={'أولوية '+(workOrderPriorityLabels[wo.priority] || 'غير محددة')}/><Badge status={statusColor(wo.status)} label={workOrderStatusLabels[wo.status]||'غير محددة'}/></div><p className="text-sm mt-2">{wo.description||'—'}</p><p className="text-xs text-neutral-500 mt-2 flex items-center gap-2"><UserRound size={13}/>{wo.assigned_to||'لم يخصص منفذ بعد'} {wo.scheduled_date?' · '+wo.scheduled_date:''}</p>{wo.memo_issued_at&&<p className="text-xs text-emerald-600 mt-1">مذكرة صيانة مولدة آلياً · الإصدار {wo.memo_version}</p>}{needsRestoration(wo) && <p className="text-sm mt-2 text-amber-800">العطل مرتبط بانقطاع. وثّق إعادة التشغيل واعتمد استعادة الخدمة من التوقفات قبل الإغلاق.</p>}{wo.status==='completed'&&!needsRestoration(wo)&&<p className="text-xs text-success-600 mt-1">تم تسجيل التنفيذ والنتيجة — بانتظار إغلاق مدير المشروع.</p>}</div><div className="flex flex-wrap gap-2 h-fit">{canManageWorkOrders&&wo.status!=='closed'&&wo.status!=='completed'&&wo.status!=='cancelled'&&<button className="btn-secondary" onClick={()=>void openAssignModal(wo)}>تخصيص المنفذ</button>}<button className="btn-secondary" onClick={()=>printMemo(wo)}><Printer size={16}/> مذكرة صيانة</button>{canExecute&&wo.status==='in_progress'&&<button className="btn-primary" onClick={()=>{setExecutionOrder(wo);setExecutionForm({downtime_hours:'',parts_used:'',cost:String(wo.cost||0),notes:''});}}>تسجيل التنفيذ</button>}{canClose&&wo.status==='completed'&&<button className="btn-primary" disabled={needsRestoration(wo)} onClick={()=>closeOrder(wo)}><CheckCircle2 size={16}/> إغلاق</button>}{wo.status==='open'&&<span className="text-xs text-neutral-500">بانتظار تخصيص المنفذ</span>}</div></div></div>})}</div>}



    <Modal
      open={!!assigningOrder && canManageWorkOrders}
      onClose={() => { if (!assignmentSavingRef.current) setAssigningOrder(null); }}
      title="تخصيص منفذ أمر الصيانة"
      size="md"
    >
      {assigningOrder && (
        <form onSubmit={submitAssignment} className="space-y-4">
          <div className="rounded-xl bg-neutral-50 p-4 text-sm">
            <b>{assigningOrder.work_order_number}</b>
            <div className="text-neutral-500 mt-1">{assigningOrder.description || '—'}</div>
          </div>
          {assigneesLoading ? (
            <p role="status" className="text-sm text-neutral-500">جاري تحميل منفذي الصيانة...</p>
          ) : (
            <div>
              <label htmlFor="maintenance-assignee" className="label-field">منفذ الصيانة</label>
              <select
                id="maintenance-assignee"
                className="input-field"
                value={selectedAssigneeId}
                disabled={assignmentSaving || projectAssignees.length === 0}
                onChange={(e) => setSelectedAssigneeId(e.target.value)}
              >
                <option value="">اختر منفذ الصيانة</option>
                {projectAssignees.map((user) => (
                  <option key={user.id} value={user.id}>{user.full_name ?? user.id}</option>
                ))}
              </select>
              {projectAssignees.length === 0 && !assigneesError && (
                <p className="text-sm text-neutral-500 mt-2">
                  لا يوجد حساب مسؤول تشغيل وصيانة في المشروع الحالي.
                </p>
              )}
            </div>
          )}
          <div>
            <label htmlFor="maintenance-scheduled-date" className="label-field">تاريخ التنفيذ المخطط</label>
            <input
              id="maintenance-scheduled-date"
              type="date"
              dir="ltr"
              lang="en-US"
              className="input-field"
              value={scheduledDateInput}
              disabled={assignmentSaving}
              onChange={(e) => setScheduledDateInput(e.target.value)}
            />
          </div>
          {assigneesError && (
            <div role="alert" className="rounded-lg bg-error-50 p-3 text-sm text-error-700">
              {assigneesError}
            </div>
          )}
          <div className="flex gap-3">
            <button
              type="button"
              className="btn-secondary flex-1"
              disabled={assignmentSaving}
              onClick={() => setAssigningOrder(null)}
            >
              إلغاء
            </button>
            <button
              type="submit"
              className="btn-primary flex-1"
              disabled={
                assigneesLoading || assignmentSaving ||
                !projectAssignees.some((user) => user.id === selectedAssigneeId)
              }
            >
              {assignmentSaving ? 'جاري التخصيص...' : 'اعتماد التخصيص'}
            </button>
          </div>
        </form>
      )}
    </Modal>

    <Modal open={!!executionOrder} onClose={()=>setExecutionOrder(null)} title="تسجيل تنفيذ الصيانة" size="lg">
      {executionOrder&&<div className="space-y-4">
        <div className="rounded-xl bg-neutral-50 p-4 text-sm"><b>{executionOrder.work_order_number}</b><div className="text-neutral-500 mt-1">{executionOrder.description||'—'}</div></div>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div><label className="label-field">مدة التوقف الفعلية (ساعات)</label><input className="input-field" type="number" min="0" step="0.01" value={executionForm.downtime_hours||''} onChange={e=>setExecutionForm({...executionForm,downtime_hours:e.target.value})}/></div>
          <div><label className="label-field">تكلفة الصيانة</label><input className="input-field" type="number" min="0" step="0.01" value={executionForm.cost||'0'} onChange={e=>setExecutionForm({...executionForm,cost:e.target.value})}/></div>
          <div className="md:col-span-2"><label className="label-field">الأجزاء/المواد المستخدمة</label><textarea className="input-field min-h-20" value={executionForm.parts_used||''} onChange={e=>setExecutionForm({...executionForm,parts_used:e.target.value})}/></div>
          <div className="md:col-span-2"><label className="label-field">نتيجة التنفيذ والملاحظات</label><textarea className="input-field min-h-24" value={executionForm.notes||''} onChange={e=>setExecutionForm({...executionForm,notes:e.target.value})}/></div>
        </div>
        <div className="text-xs text-neutral-500">أدخل مدة التوقف والأعمال المنفذة.</div>
        <div className="flex gap-3"><button className="btn-secondary flex-1" onClick={()=>setExecutionOrder(null)}>إلغاء</button><button className="btn-primary flex-1" disabled={submittingExecution} onClick={recordExecution}>{submittingExecution ? 'جارٍ الاعتماد...' : 'اعتماد التنفيذ وإرساله للإغلاق'}</button></div>
      </div>}
    </Modal>
    <Modal open={!!evidenceInterruption} onClose={closeEvidence} title={evidencePhase==='stop'?'توثيق قراءة عداد عند التوقف':'توثيق قراءة عداد عند إعادة التشغيل'} size="lg">
      {evidenceInterruption&&<div className="space-y-4">
        <div className="rounded-xl bg-neutral-50 p-4 text-sm"><b>{evidenceInterruption.interruption_number}</b><div className="text-neutral-500 mt-1">الصورة والقراءة والوقت والموقع تحفظ كدليل ميداني مرتبط بالتوقف.</div></div>
        {evidencePhase==='restart'&&evidenceInterruption.restart_reading_id
          ? <div className="rounded-xl border border-blue-200 bg-blue-50 p-4 text-sm">يوجد دليل إعادة تشغيل محفوظ بالفعل. اعتماد استعادة الخدمة لدى مدير المشروع.</div>
          : <>
              <MeterCamera initialPreview={evidencePhoto?.previewUrl} disabled={evidenceSaving} onCapture={captureInterruptionEvidence} onClear={clearEvidenceCapture}/>
              <div><label className="label-field">القراءة المستخرجة</label><input className="input-field text-lg font-bold" value={evidenceReading} onChange={e=>setEvidenceReading(e.target.value)} inputMode="decimal"/></div>
              <div className="text-xs text-neutral-500">OCR هو وسيلة استخراج؛ القيمة المؤكدة تبقى تحت مراجعة النظام ولا يصف اختلافها تلقائياً بأنه تلاعب. إذا اكتمل رفع دليل في محاولة سابقة، يمكن استعادته دون إعادة رفعه؛ ولا يُحذف الملف عند غموض نتيجة الحفظ.</div>
            </>}
        <div className="flex gap-3"><button className="btn-secondary flex-1" onClick={closeEvidence}>إلغاء</button><button className="btn-primary flex-1" disabled={evidenceSaving||evidenceProcessing} onClick={()=>void saveInterruptionEvidence()}>{evidenceSaving?'جاري الحفظ...':evidencePhase==='restart'?(evidenceInterruption.restart_reading_id?'تم حفظ الدليل':'حفظ الدليل لاعتماد المدير'):'حفظ دليل التوقف'}</button></div>
      </div>}
    </Modal>
    <Modal open={show && (tab !== 'workorders' || canManageWorkOrders)} onClose={()=>setShow(false)} title={tab==='faults'?'تسجيل عطل':tab==='outages'?'تسجيل توقف خدمة':tab==='workorders'?'إنشاء أمر صيانة':'إضافة أصل'} size="lg">
      {tab==='faults'&&<div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div><label className="label-field">نوع العطل *</label><select className="input-field" value={form.fault_type||''} onChange={e=>setForm({...form,fault_type:e.target.value})}><option value="">— اختر —</option><option value="pump_failure">عطل مضخة</option><option value="pipe_leak">تسريب</option><option value="electrical">كهربائي</option><option value="meter_issue">عداد</option><option value="water_quality">جودة المياه</option><option value="other">أخرى</option></select></div>
        <div><label className="label-field">الخطورة</label><select className="input-field" value={form.severity||'medium'} onChange={e=>setForm({...form,severity:e.target.value})}><option value="low">منخفض</option><option value="medium">متوسط</option><option value="high">عالٍ</option><option value="critical">حرج</option></select></div>
        <div><label className="label-field">المضخة</label><select className="input-field" value={form.pump_id||''} onChange={e=>setForm({...form,pump_id:e.target.value})}><option value="">—</option>{pumps.map(p=><option key={p.id} value={p.id}>{p.code}</option>)}</select></div>
        <div><label className="label-field">البئر</label><select className="input-field" value={form.well_id||''} onChange={e=>setForm({...form,well_id:e.target.value})}><option value="">—</option>{wells.map(w=><option key={w.id} value={w.id}>{w.code} — {w.name_ar}</option>)}</select></div>
        <div><label className="label-field">الأصل</label><select className="input-field" value={form.asset_id||''} onChange={e=>setForm({...form,asset_id:e.target.value})}><option value="">—</option>{assets.map(a=><option key={a.id} value={a.id}>{a.asset_code} — {a.name_ar}</option>)}</select></div>
        <div className="md:col-span-2 rounded-xl bg-neutral-50 p-4"><label className="flex items-center gap-2 text-sm font-semibold"><input type="checkbox" checked={form.causes_service_interruption==='true'} onChange={e=>setForm({...form,causes_service_interruption:String(e.target.checked)})}/> هل تسبب العطل في توقف فعلي للإنتاج/الخدمة؟</label></div>
        {form.causes_service_interruption==='true'&&<><div><label className="label-field">نوع التوقف</label><select className="input-field" value={form.interruption_type||'production_stop'} onChange={e=>setForm({...form,interruption_type:e.target.value})}><option value="production_stop">توقف إنتاج</option><option value="service_stop">توقف خدمة</option><option value="emergency_shutdown">توقف طارئ</option></select></div>
        <div><label className="label-field">عداد الإنتاج المرتبط</label><select className="input-field" value={form.production_meter_id||''} onChange={e=>setForm({...form,production_meter_id:e.target.value})}><option value="">—</option>{productionMeters.filter((m:any)=>!form.pump_id||m.pump_id===form.pump_id).map((m:any)=><option key={m.id} value={m.id}>{m.meter_number}{m.serial_number?' · '+m.serial_number:''}</option>)}</select></div>
        <div><label className="label-field">وقت البداية الفعلي (إن سبق البلاغ) بتوقيت عدن<input className="input-field" dir="ltr" lang="en-US" type="datetime-local" value={form.started_at||''} onChange={e=>setForm({...form,started_at:e.target.value})}/></label></div>
        <div><label className="label-field">سبب اختلاف الوقت</label><input className="input-field" value={form.start_time_reason||''} onChange={e=>setForm({...form,start_time_reason:e.target.value})}/></div>
        <div><label className="label-field">تصنيف السبب</label><input className="input-field" value={form.cause_category||''} onChange={e=>setForm({...form,cause_category:e.target.value})}/></div>
        <div><label className="label-field">معدل معيار التغطية (لتر/فرد/يوم) — اختياري</label><input className="input-field" type="number" min="0" value={form.coverage_benchmark_lpd||''} onChange={e=>setForm({...form,coverage_benchmark_lpd:e.target.value})}/></div></>}
        <div className="md:col-span-2"><label className="label-field">الوصف</label><textarea className="input-field min-h-24" value={form.description||''} onChange={e=>setForm({...form,description:e.target.value})}/></div>
      </div>}
      {tab==='workorders'&&<div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div><label className="label-field">النوع</label><select className="input-field" value={form.type||'corrective'} onChange={e=>setForm({...form,type:e.target.value})}><option value="corrective">تصحيحي</option><option value="preventive">وقائي</option><option value="emergency">طارئ</option></select></div>
        <div><label className="label-field">الأولوية</label><select className="input-field" value={form.priority||'medium'} onChange={e=>setForm({...form,priority:e.target.value})}><option value="low">منخفض</option><option value="medium">متوسط</option><option value="high">عالٍ</option><option value="urgent">عاجل</option></select></div>
        <div><label className="label-field">العطل المرتبط</label><select className="input-field" value={form.fault_id||''} onChange={e=>setForm({...form,fault_id:e.target.value})}><option value="">—</option>{faults.filter(f=>!['closed','resolved'].includes(f.status)).map(f=><option key={f.id} value={f.id}>{f.fault_number} — {f.fault_type}</option>)}</select></div>
        <label>الأصل / المرفق المستهدف<select className="input-field" value={form.target||''} onChange={e=>setForm({...form,target:e.target.value})}>
          <option value="">—</option>{targets.map(group=><optgroup key={group.kind} label={group.label}>
            {group.items.map(item=><option key={item.id} value={group.kind+':'+item.id}>{item.label}</option>)}
          </optgroup>)}
        </select></label>
        <div><label className="label-field">التاريخ المجدول</label><input className="input-field" dir="ltr" lang="en-US" type="date" value={form.scheduled_date||''} onChange={e=>setForm({...form,scheduled_date:e.target.value})}/></div>
        <div className="md:col-span-2"><label className="label-field">الوصف *</label><textarea className="input-field min-h-24" value={form.description||''} onChange={e=>setForm({...form,description:e.target.value})}/></div>
        <div className="md:col-span-2 text-xs text-neutral-500">اسم المنفذ لا يُدخل هنا؛ مدير المشروع يخصصه من سجل أمر الصيانة بعد الإنشاء.</div>
      </div>}
      {formError&&<div className="mt-4 p-3 rounded-lg bg-error-50 text-error-700 text-sm">{formError}</div>}
      <div className="flex gap-3 mt-6"><button className="btn-secondary flex-1" onClick={()=>setShow(false)}>إلغاء</button><button className="btn-primary flex-1" disabled={saving} onClick={save}>{saving?'جاري الحفظ...':'حفظ'}</button></div>
    </Modal>
  </div>;
}