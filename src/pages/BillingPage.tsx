import { toArabicError } from '@/lib/arabic-error';
import { renderToStaticMarkup } from 'react-dom/server';
import { Scale } from 'lucide-react';
import { renderInvoicePrint } from '@/lib/invoice-print';
import { billingOutstanding, isCollectible, loadBillingRows } from '@/lib/billing-rows';
import { startAuthenticatedRealtime, subscribeWithRefresh } from '@/lib/realtime-subscription';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { toast } from 'sonner';
import { AlertCircle, CheckCircle, FileText, Loader2, Plus, Receipt, Search, TrendingUp, Wallet } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { Modal } from '@/components/ui/Modal';
import { StatCard } from '@/components/ui/StatCard';
import { ErrorState, LoadingSpinner } from '@/lib/hooks';
import { formatCurrency, formatDate, formatNumber, customerClassification, displayLabel, invoiceStatusLabels } from '@/lib/utils';
import type { Customer, Invoice, Payment, Tariff, TariffTier } from '@/types';
import {
  isDefinitivePaymentRejection,
  parsePendingPaymentDraft,
  pendingPaymentStorageKey,
  type PendingPaymentDraft,
} from '@/lib/payment-idempotency';

type BillingInvoice = Invoice & { meters?: { meter_number: string } | null };
type BillingPayment = Pick<Payment, 'id' | 'receipt_number' | 'amount' | 'collector_name' | 'approval_status' | 'recorded_by' | 'payment_date'> & {
  customers: Pick<Customer, 'name_ar'> | null;
};

function meterNumber(invoice: BillingInvoice) {
  return invoice.print_identity_snapshot?.meter_snapshot?.operational_number || invoice.meters?.meter_number;
}

type Tab = 'invoices' | 'payments' | 'tariffs';

const paymentApprovalStatusLabels: Record<string,string> = { pending:'بانتظار الاعتماد', approved:'معتمد', rejected:'مرفوض / مُعاد' };
const paymentMethodLabels: Record<string,string> = { cash:'نقدي', wallet:'محفظة إلكترونية', bank:'حوالة بنكية', other:'أخرى' };

export function BillingPage() {
  const { currentProject } = useProject();
  const { profile, session, loading: authLoading, user } = useAuth();
  const realtimeUserId = authLoading ? undefined : user?.id;
  const realtimeToken = authLoading ? undefined : session?.access_token;
  const canRecordPayment = profile?.role === 'collection_officer';
  const canApprove = profile?.role === 'project_manager';
  const canManageTariff = profile?.role === 'project_manager';
  const [tab,setTab] = useState<Tab>('invoices');
  const [invoices,setInvoices] = useState<BillingInvoice[]>([]);
  const [outstanding, setOutstanding] = useState(0);
  const [payments,setPayments] = useState<BillingPayment[]>([]);
  const [tariffs,setTariffs] = useState<Tariff[]>([]);
  const [tiers,setTiers] = useState<Record<string,TariffTier[]>>({});
  const [search,setSearch] = useState('');
  const [showPaymentForm,setShowPaymentForm] = useState(false);
  const [showTariffForm,setShowTariffForm] = useState(false);
  const [paymentForm,setPaymentForm] = useState<Record<string,string>>({});
  const [paymentRetryLocked,setPaymentRetryLocked] = useState(false);
  const [tariffForm,setTariffForm] = useState({name_ar:'',customer_type:'residential',fixed_fee:'0',base_liters_per_person_per_day:'50',base_price_per_m3:'0',reference_period_days:'30',tiers:[{from_m3:'0',to_m3:'',price_per_m3:''}]});
  const [loading,setLoading]=useState(true);
  const [saving,setSaving]=useState(false);
  const [error,setError]=useState<string|null>(null);
  const [formError,setFormError]=useState<string|null>(null);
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
    Object.keys(writeSequence.current).forEach((key) => { writeSequence.current[key] += 1; });
    loadGeneration.current += 1;
    setOutstanding(0);
    setInvoices([]);
    setPayments([]);
    setTariffs([]);
    setTiers({});
    setShowPaymentForm(false);
    setPaymentForm({});
    setPaymentRetryLocked(false);
    setShowTariffForm(false);
    setTariffForm({name_ar:'',customer_type:'residential',fixed_fee:'0',base_liters_per_person_per_day:'50',base_price_per_m3:'0',reference_period_days:'30',tiers:[{from_m3:'0',to_m3:'',price_per_m3:''}]});
    setFormError(null);
    setLoading(Boolean(projectId));
    setError(null);
  }, [currentProject?.id]);

  const fetchData=useCallback(async()=>{
    const project = currentProject;
    const projectId = project?.id;
    if (!mountedRef.current || activeProjectId.current !== projectId) return;
    const requestId = ++loadGeneration.current;
    const isCurrent = () => mountedRef.current && requestId === loadGeneration.current && activeProjectId.current === projectId;
    if(!project || !projectId){
      setLoading(false);setError(null);return;
    }
    if (canRecordPayment && profile?.project_id !== projectId) {
      setLoading(false);
      setError('المشروع المحدد غير مرتبط بحساب المحصّل.');
      return;
    }
    setLoading(true);setError(null);
    try{
      const [invoiceRows, paymentRows, tar] = await Promise.all([
        // Oldest first, matching the opening balance order in private.mizan_current_receivables.
        loadBillingRows<BillingInvoice>((from, to) => supabase.from('invoices')
          .select(`
            id, project_id, customer_id, invoice_number, status, issue_date, due_date,
            billing_period_start, billing_period_end, billing_days, previous_reading,
            current_reading, consumption_m3, fixed_fee, consumption_fee, total_amount,
            previous_balance, grand_total, amount_paid, balance, print_identity_snapshot,
            customers!fk_invoices_project_customer(name_ar,phone),
            meters!fk_invoices_project_meter(meter_number)
          `, { count: 'exact' })
          .eq('project_id', projectId)
          .order('issue_date', { nullsFirst: false }).order('created_at', { nullsFirst: false }).order('id')
          .range(from, to).overrideTypes<BillingInvoice[], { merge: false }>(), isCurrent),
        loadBillingRows<BillingPayment>((from, to) => supabase.from('payments')
          .select(`
            id, receipt_number, amount, collector_name, approval_status, recorded_by, payment_date,
            customers!fk_payments_project_customer(name_ar), invoices!fk_payments_project_invoice(invoice_number)
          `, { count: 'exact' })
          .eq('project_id', projectId)
          .order('payment_date', { ascending: false }).order('id')
          .range(from, to).overrideTypes<BillingPayment[], { merge: false }>(), isCurrent),
        canManageTariff
          ? supabase.from('tariffs').select('*').eq('project_id',projectId).order('effective_from',{ascending:false})
          : { data: [], error: null },
      ]);
      if(!isCurrent())return;
      if(tar.error)throw tar.error;
      const nextTiers:Record<string,TariffTier[]>={};
      await Promise.all((tar.data||[]).map(async(t:any)=>{
        const {data,error:e}=await supabase.from('tariff_tiers').select('*').eq('tariff_id',t.id).order('from_m3');
        if(e)throw e;
        nextTiers[t.id]=(data||[]) as TariffTier[];
      }));
      if(!isCurrent())return;
      setOutstanding(billingOutstanding(invoiceRows));
      setInvoices(invoiceRows.reverse());
      setPayments(paymentRows);
      setTariffs((tar.data||[]) as Tariff[]);
      setTiers(nextTiers);
    }catch(e){if(isCurrent())setError(toArabicError(e));}
    finally{if(isCurrent())setLoading(false);}
  },[currentProject, canManageTariff, canRecordPayment, profile?.project_id]);

  useEffect(()=>{
    mountedRef.current = true;
    void fetchData();
    return () => { mountedRef.current = false; loadGeneration.current += 1; };
  },[fetchData]);

  useEffect(() => {
    setPaymentForm({});
    setShowPaymentForm(false);
    setPaymentRetryLocked(false);
    setFormError(null);
  }, [currentProject?.id, profile?.id]);

  useEffect(() => {
    if (!currentProject?.id || !profile?.id) return;
    const storageKey = pendingPaymentStorageKey(currentProject.id, profile.id);
    let raw: string | null;
    try {
      raw = sessionStorage.getItem(storageKey);
    } catch {
      setPaymentRetryLocked(true);
      setFormError('تعذر الوصول إلى سجل محاولة التحصيل المحفوظ؛ لن تُرسل عملية جديدة حفاظاً على سلامة السجلات المالية.');
      return;
    }
    if (!raw) {
      setPaymentRetryLocked(false);
      return;
    }
    setPaymentRetryLocked(true);
    const draft = parsePendingPaymentDraft(raw);
    if (!draft || draft.projectId !== currentProject.id || draft.actorId !== profile.id) {
      setFormError('تعذر التحقق من محاولة التحصيل المحفوظة. أُوقفت إعادة الإرسال حفاظاً على سلامة السجل المالي.');
      setShowPaymentForm(true);
      return;
    }
    if (loading) return;
    const invoice = invoices.find((item) => item.id === draft.invoiceId);
    if (invoice?.status === 'void') {
      // A voided invoice cannot be replayed. Retain its original key for
      // reconciliation without blocking new payments on other invoices.
      try {
        sessionStorage.setItem(storageKey + ':void:' + draft.clientPaymentId, raw);
        sessionStorage.removeItem(storageKey);
        setPaymentRetryLocked(false);
        setShowPaymentForm(false);
        setPaymentForm({});
        toast.warning('الفاتورة ملغاة. حُفظت محاولة التحصيل للمراجعة ولم تُرسل مجدداً.');
      } catch {
        setFormError('تعذّر حفظ محاولة الفاتورة الملغاة للمراجعة. لم تُرسل أي دفعة.');
        setPaymentForm({ invoice_id: draft.invoiceId });
        setShowPaymentForm(true);
      }
      return;
    }
    setPaymentForm({
      invoice_id: draft.invoiceId,
      amount: draft.amount,
      payment_method: draft.paymentMethod,
      reference_number: draft.referenceNumber,
      client_payment_id: draft.clientPaymentId,
    });
    setFormError(invoice
      ? 'تمت استعادة محاولة تحصيل غير محسومة. أعد إرسال البيانات نفسها للتحقق من النتيجة؛ لا تغيّرها.'
      : 'محاولة التحصيل المحفوظة تشير إلى فاتورة غير متاحة حالياً. لم تُحذف المحاولة ولم تُنشأ عملية جديدة.');
    setShowPaymentForm(true);
  }, [currentProject?.id, profile?.id, invoices, loading]);


  useEffect(() => {
    if (!currentProject || !realtimeUserId || !realtimeToken) return;
    return startAuthenticatedRealtime(supabase, realtimeToken, () => {
      const channel = supabase.channel(`mizan-billing-${currentProject.id}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'payments', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(); });
      const refresh = () => { void fetchData(); };
      const stop = subscribeWithRefresh(channel, 'billing', refresh);
      return () => { stop(); void supabase.removeChannel(channel); };
    });
  }, [currentProject, fetchData, realtimeUserId, realtimeToken]);

  const filteredInvoices=useMemo(()=>{
    const q=search.trim().toLocaleLowerCase('ar');
    if(!q)return invoices;
    return invoices.filter(i=>i.invoice_number.toLocaleLowerCase().includes(q)||(i.customers?.name_ar||'').toLocaleLowerCase().includes(q)||(i.customers?.phone||'').includes(q)||(meterNumber(i)||'').toLowerCase().includes(q));
  },[invoices,search]);

  const collected=payments.filter(p=>p.approval_status==='approved').reduce((s,p)=>s+Number(p.amount||0),0);
  const pendingPayments=payments.filter(p=>(p.approval_status??'pending')==='pending').reduce((s,p)=>s+Number(p.amount||0),0);


  const paymentInvoiceVoided = invoices.some(i => i.id === paymentForm.invoice_id && i.status === 'void');
  const openPayment=(invoice:Invoice)=>{
    if (!canRecordPayment || !isCollectible(invoice)) return;
    if (!currentProject?.id || !profile?.id) {
      setFormError('تعذر تحديد المشروع أو المستخدم الحالي؛ لم تُفتح عملية تحصيل جديدة.');
      return;
    }
    const storageKey = pendingPaymentStorageKey(currentProject.id, profile.id);
    let raw: string | null;
    try {
      raw = sessionStorage.getItem(storageKey);
    } catch {
      setPaymentRetryLocked(true);
      setFormError('تعذر الوصول إلى سجل محاولة التحصيل المحفوظ؛ لن تُنشأ عملية جديدة.');
      setShowPaymentForm(true);
      return;
    }
    if (raw) {
      const pending = parsePendingPaymentDraft(raw);
      setPaymentRetryLocked(true);
      if (!pending || pending.projectId !== currentProject.id || pending.actorId !== profile.id) {
        setFormError('تعذر التحقق من محاولة التحصيل المحفوظة. أُوقفت إعادة الإرسال حفاظاً على سلامة السجل المالي.');
        setShowPaymentForm(true);
        return;
      }
      setPaymentForm({
        invoice_id: pending.invoiceId,
        amount: pending.amount,
        payment_method: pending.paymentMethod,
        reference_number: pending.referenceNumber,
        client_payment_id: pending.clientPaymentId,
      });
      setFormError('توجد محاولة تحصيل غير محسومة. أعد إرسال بياناتها نفسها قبل بدء تحصيل آخر.');
      setShowPaymentForm(true);
      return;
    }
    setPaymentRetryLocked(false);
    setPaymentForm({
      invoice_id:invoice.id,
      amount:String(invoice.balance),
      payment_method:'cash',
      reference_number:'',
      client_payment_id:crypto.randomUUID()
    });
    setFormError(null);
    setShowPaymentForm(true);
  };

  const recordPayment=async()=>{
    const invoice=invoices.find(i=>i.id===paymentForm.invoice_id);
    if(!invoice){setFormError('الفاتورة غير موجودة');return;}
    if (!canRecordPayment || invoice.status === 'void') {
      setFormError('لا يمكن تسجيل التحصيل لهذه الفاتورة.');
      return;
    }
    if (!currentProject?.id || !profile?.id) {
      setFormError('تعذر تحديد المشروع أو المستخدم الحالي؛ لم تُرسل عملية التحصيل.');
      return;
    }
    const amount=Number(paymentForm.amount);
    if(!Number.isFinite(amount)||amount<=0||amount>Number(invoice.balance)){setFormError('مبلغ التحصيل غير صالح أو يتجاوز المتبقي');return;}

    const projectId = currentProject.id;
    const actorId = profile.id;
    const paymentInput = { ...paymentForm };
    const invoiceId = invoice.id;
    const paymentMethod = paymentInput.payment_method || 'cash';
    const referenceNumber = paymentInput.reference_number || '';
    const clientPaymentId = paymentInput.client_payment_id;
    const isCurrent = beginWrite('recordPayment', projectId);
    const storageKey = pendingPaymentStorageKey(projectId, actorId);
    try {
      const raw = sessionStorage.getItem(storageKey);
      if (raw) {
        const existing = parsePendingPaymentDraft(raw);
        if (
          !existing ||
          existing.projectId !== projectId ||
          existing.actorId !== actorId ||
          existing.invoiceId !== invoiceId ||
          existing.amount !== paymentInput.amount ||
          existing.paymentMethod !== paymentMethod ||
          existing.referenceNumber !== referenceNumber ||
          existing.clientPaymentId !== clientPaymentId
        ) {
          setPaymentRetryLocked(true);
          setFormError('تختلف البيانات الحالية عن محاولة محفوظة غير محسومة. لم تُرسل العملية؛ استعد المحاولة المحفوظة أولاً.');
          return;
        }
      } else {
        const draft: PendingPaymentDraft = {
          version: 1,
          projectId,
          actorId,
          invoiceId,
          amount: paymentInput.amount,
          paymentMethod,
          referenceNumber,
          clientPaymentId,
          createdAt: Date.now(),
        };
        sessionStorage.setItem(storageKey, JSON.stringify(draft));
      }
    } catch {
      setFormError('تعذر حفظ هوية عملية التحصيل محلياً. لم تُرسل العملية؛ تحقق من إعدادات تخزين المتصفح ثم أعد المحاولة.');
      return;
    }

    setPaymentRetryLocked(true);
    setSaving(true);
    setFormError(null);
    try{
      const {error:e}=await supabase.rpc('mizan_record_payment',{
        p_invoice_id:invoiceId,p_amount:amount,p_payment_method:paymentMethod,
        p_reference_number:referenceNumber||null,p_notes:null,p_client_payment_id:clientPaymentId
      });
      if(e)throw e;
      try { sessionStorage.removeItem(storageKey); } catch { /* Same-key replay remains safe if storage cleanup fails. */ }
      if (isCurrent()) {
        toast('تم تسجيل التحصيل بانتظار اعتماد المدير.');
        setPaymentRetryLocked(false);
        setShowPaymentForm(false);
        setPaymentForm({});
        await fetchData();
      }
    }catch(e){
      const rejected = isDefinitivePaymentRejection(e);
      if (rejected) {
        try {
          sessionStorage.removeItem(storageKey);
          if (isCurrent()) setPaymentRetryLocked(false);
        } catch {
          // Retain the lock if the durable operation record cannot be cleared.
        }
      }
      if (isCurrent() && e && typeof e === 'object' && 'message' in e && e.message === 'INVOICE_VOID') {
        setShowPaymentForm(false);
        toast.error('أُلغيت الفاتورة. لم يُسجّل التحصيل.');
        await fetchData();
        return;
      }
      if (isCurrent()) setFormError(rejected
        ? toArabicError(e)
        : `لم تتأكد نتيجة التحصيل. لا تسجل دفعة جديدة. تحقّق من المحاولة السابقة. ${toArabicError(e)}`);
    }finally{if (isCurrent()) setSaving(false);}
  };

  const reviewPayment=async(paymentId:string,decision:'approved'|'rejected')=>{
    const projectId = currentProject?.id;
    const isCurrent = beginWrite('reviewPayment', projectId);
    const targetPaymentId = paymentId;
    const targetDecision = decision;
    const reason=targetDecision==='rejected'?window.prompt('سبب الإرجاع مطلوب:')?.trim():null;
    if(targetDecision==='rejected'&&!reason)return;
    if(targetDecision==='approved'&&!window.confirm('تأكيد اعتماد التحصيل؟'))return;
    setSaving(true);setError(null);
    try{
      const {error:e}=await supabase.rpc('mizan_review_payment',{p_payment_id:targetPaymentId,p_decision:targetDecision,p_reason:reason||null});
      if(e)throw e;
      if (isCurrent()) await fetchData();
    }catch(e){if (isCurrent()) setError(toArabicError(e));}
    finally{if (isCurrent()) setSaving(false);}
  };

  const lastTariffTier = tariffForm.tiers[tariffForm.tiers.length - 1];
  const canAddTariffTier = !lastTariffTier || (lastTariffTier.to_m3 !== ''
    && Number(lastTariffTier.to_m3) > Number(lastTariffTier.from_m3));

  const saveTariff=async()=>{
    if(!currentProject||!tariffForm.name_ar.trim()){setFormError('اسم التعرفة مطلوب');return;}
    const projectId = currentProject.id;
    const tariffInput = { ...tariffForm, tiers: tariffForm.tiers.map(t => ({ ...t })) };
    const isCurrent = beginWrite('saveTariff', projectId);
    const baseLiters=Number(tariffInput.base_liters_per_person_per_day);
    const basePrice=Number(tariffInput.base_price_per_m3);
    const normalized=tariffInput.tiers.map(t=>({
      from_m3:Number(t.from_m3),
      to_m3:t.to_m3?Number(t.to_m3):null,
      price_per_m3:Number(t.price_per_m3)
    }));

    if(!Number.isFinite(baseLiters)||baseLiters<0){setFormError('قيمة الأساس للفرد غير صالحة');return;}
    if(!Number.isFinite(basePrice)||basePrice<0){setFormError('سعر المتر الأساسي غير صالح');return;}
    if(!Number.isInteger(Number(tariffInput.reference_period_days))||Number(tariffInput.reference_period_days)<=0){setFormError('الفترة المرجعية غير صالحة');return;}
    if(!normalized.length){setFormError('أضف شريحة تعرفة واحدة على الأقل');return;}
    for(let i=0;i<normalized.length;i++){
      const tier=normalized[i];
      if(!Number.isFinite(tier.from_m3)||tier.from_m3<0||!Number.isFinite(tier.price_per_m3)||tier.price_per_m3<0){
        setFormError('بيانات شرائح التعرفة غير صالحة');return;
      }
      if(tier.to_m3!==null&&(!Number.isFinite(tier.to_m3)||tier.to_m3<=tier.from_m3)){
        setFormError('نطاق شريحة التعرفة غير صالح');return;
      }
      if(i>0&&normalized[i].from_m3!==normalized[i-1].to_m3){
        setFormError('شرائح التعرفة يجب أن تكون متصلة بلا فجوات');return;
      }
    }
    if(normalized[0].from_m3!==0){setFormError('يجب أن تبدأ أول شريحة من 0 م³');return;}
    if(normalized[normalized.length-1].to_m3!==null){setFormError('يجب أن تنتهي شريحة التعرفة الزائدة بشريحة مفتوحة');return;}

    setSaving(true);setFormError(null);
    try{
      const {error:e}=await supabase.rpc('mizan_create_tariff_with_tiers',{
        p_project_id:projectId,
        p_name_ar:tariffInput.name_ar.trim(),
        p_customer_type:tariffInput.customer_type,
        p_fixed_fee:Number(tariffInput.fixed_fee)||0,
        p_base_liters_per_person_per_day:baseLiters,
        p_base_price_per_m3:basePrice,
        p_reference_period_days:Number(tariffInput.reference_period_days)||30,
        p_tiers:normalized
      });
      if(e)throw e;
      if (isCurrent()) {
        setShowTariffForm(false);
        setTariffForm({name_ar:'',customer_type:'residential',fixed_fee:'0',base_liters_per_person_per_day:'50',base_price_per_m3:'0',reference_period_days:'30',tiers:[{from_m3:'0',to_m3:'',price_per_m3:''}]});
        await fetchData();
      }
    }catch(e){if (isCurrent()) setFormError(toArabicError(e));}
    finally{if (isCurrent()) setSaving(false);}
  };

  const printInvoice = (invoice: Invoice) => {
    const popup = window.open('', '_blank');
    if (!popup) { toast.error('اسمح بالنوافذ المنبثقة لطباعة الفاتورة.'); return; }
    popup.opener = null;
    popup.document.open();
    popup.document.write(renderInvoicePrint(invoice, renderToStaticMarkup(<Scale size={24} />)));
    popup.document.close();
    popup.focus();
    popup.print();
  };

  if(!currentProject)return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  if(loading)return <LoadingSpinner label="جاري تحميل الفوترة والتحصيل..." />;
  if(error)return <ErrorState message={error} onRetry={fetchData}/>;

  const tabs=[{id:'invoices' as Tab,label:'الفواتير',icon:Receipt,count:invoices.length},{id:'payments' as Tab,label:'التحصيل',icon:Wallet,count:payments.length},...(canManageTariff?[{id:'tariffs' as Tab,label:'التعريفات',icon:TrendingUp,count:tariffs.length}]:[])];

  return <div className="space-y-6 animate-fade-in" dir="rtl">
    <div className="flex items-center justify-between flex-wrap gap-3"><div><h1 className="text-2xl font-bold">الفوترة والتحصيل</h1><p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p></div>{canManageTariff&&tab==='tariffs'&&<button className="btn-primary" onClick={()=>{setFormError(null);setShowTariffForm(true)}}><Plus size={17}/> تعرفة جديدة</button>}</div>
    <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
      <StatCard title="إجمالي الفواتير" value={formatNumber(invoices.length)} icon={FileText} color="primary"/>
      <StatCard title="المبالغ المستحقة" value={formatCurrency(outstanding)} icon={Receipt} color={outstanding>0?'error':'success'}/>
      <StatCard title="المحصّل المعتمد" value={formatCurrency(collected)} icon={CheckCircle} color="success"/>
      <StatCard title="بانتظار الاعتماد" value={formatCurrency(pendingPayments)} icon={Loader2} color="warning"/>
    </div>
    <div className="flex gap-1 bg-neutral-100 p-1 rounded-xl w-fit">{tabs.map(t=><button key={t.id} onClick={()=>setTab(t.id)} className={`flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm ${tab===t.id?'bg-white text-primary-700 shadow-sm':'text-neutral-500'}`}><t.icon size={16}/>{t.label}<span className="text-xs px-1.5 rounded-full bg-neutral-200">{t.count}</span></button>)}</div>

    {tab==='invoices'&&<><div className="relative max-w-lg"><Search size={18} className="absolute right-3 top-1/2 -translate-y-1/2 text-neutral-400"/><input className="input-field pr-10" placeholder="بحث برقم الفاتورة أو العداد أو اسم المشترك أو الهاتف..." value={search} onChange={e=>setSearch(e.target.value)}/></div>
      {filteredInvoices.length===0?<div className="card"><EmptyState icon={Receipt} title="لا توجد فواتير" description="تظهر الفاتورة تلقائياً بعد اعتماد قراءة العداد وحسابها وفق الفترة الفعلية." /></div>:
      <div className="card overflow-x-auto"><table className="w-full text-sm"><thead><tr className="text-right text-xs text-neutral-400 bg-neutral-50 border-b"><th className="px-4 py-3">الفاتورة</th><th className="px-4 py-3">المشترك</th><th className="px-4 py-3">رقم العداد</th><th className="px-4 py-3">الفترة</th><th className="px-4 py-3">الاستهلاك</th><th className="px-4 py-3">المتأخرات</th><th className="px-4 py-3">الإجمالي</th><th className="px-4 py-3">المتبقي</th><th className="px-4 py-3">الحالة</th><th className="px-4 py-3">إجراء</th></tr></thead><tbody className="divide-y">{filteredInvoices.map(inv=><tr key={inv.id}><td className="px-4 py-3 font-semibold">{inv.invoice_number}</td><td className="px-4 py-3">{inv.customers?.name_ar||'—'}</td><td className="px-4 py-3"><bdi>{meterNumber(inv)||'—'}</bdi></td><td className="px-4 py-3">{formatNumber(inv.billing_days)} يوم</td><td className="px-4 py-3">{formatNumber(inv.consumption_m3)} م³</td><td className="px-4 py-3">{formatCurrency(inv.previous_balance)}</td><td className="px-4 py-3 font-semibold">{formatCurrency(inv.grand_total)}</td><td className="px-4 py-3 font-semibold">{formatCurrency(inv.balance)}</td><td className="px-4 py-3"><Badge status={inv.status} label={displayLabel(invoiceStatusLabels, inv.status)}/></td><td className="px-4 py-3"><div className="flex gap-2">{canRecordPayment&&isCollectible(inv)&&<button className="text-primary-700 text-xs font-semibold" onClick={()=>openPayment(inv)}>تحصيل</button>}<button className="text-neutral-700 text-xs font-semibold" onClick={()=>printInvoice(inv)}>طباعة / PDF</button></div></td></tr>)}</tbody></table></div>}</>}

    {tab==='payments'&&(payments.length===0?<div className="card"><EmptyState icon={Wallet} title="لا توجد تحصيلات" description="تظهر التحصيلات هنا بعد تسجيلها من المحصل." /></div>:
      <div className="card overflow-x-auto"><table className="w-full text-sm"><thead><tr className="text-right text-xs text-neutral-400 bg-neutral-50 border-b"><th className="px-4 py-3">الإيصال</th><th className="px-4 py-3">المشترك</th><th className="px-4 py-3">المبلغ</th><th className="px-4 py-3">المحصل</th><th className="px-4 py-3">الحالة</th><th className="px-4 py-3">التاريخ</th>{canApprove&&<th className="px-4 py-3">المراجعة</th>}</tr></thead><tbody className="divide-y">{payments.map(p=><tr key={p.id}><td className="px-4 py-3 font-semibold">{p.receipt_number}</td><td className="px-4 py-3">{p.customers?.name_ar||'—'}</td><td className="px-4 py-3">{formatCurrency(p.amount)}</td><td className="px-4 py-3">{p.collector_name||'—'}</td><td className="px-4 py-3"><Badge status={p.approval_status??'pending'} label={displayLabel(paymentApprovalStatusLabels, p.approval_status ?? 'pending')}/></td><td className="px-4 py-3 text-xs">{formatDate(p.payment_date)}</td>{canApprove&&p.approval_status==='pending'&&p.recorded_by!==profile?.id&&<td className="px-4 py-3"><div className="flex gap-2"><button disabled={saving} onClick={()=>reviewPayment(p.id,'approved')} className="text-success-700 text-xs">اعتماد</button><button disabled={saving} onClick={()=>reviewPayment(p.id,'rejected')} className="text-error-700 text-xs">إرجاع</button></div></td>}</tr>)}</tbody></table></div>)}

    {tab==='tariffs'&&<div className="grid grid-cols-1 md:grid-cols-2 gap-4">{tariffs.length===0?<div className="card md:col-span-2"><EmptyState icon={TrendingUp} title="لا توجد تعريفات" description="أنشئ التعرفة التي سيستخدمها النظام تلقائياً عند إصدار الفاتورة."/></div>:tariffs.map(t=><div className="card-hover p-5" key={t.id}><div className="flex justify-between"><div><h3 className="font-bold">{t.name_ar}</h3><p className="text-sm text-neutral-500">{customerClassification(t.customer_type)}</p></div>{t.is_active&&<Badge status="active" label="سارية"/>}</div><div className="mt-4 text-sm space-y-2"><div className="flex justify-between"><span>الحد الأساسي للفرد/اليوم</span><b>{formatNumber(t.base_liters_per_person_per_day)} لتر</b></div><div className="flex justify-between"><span>سعر المتر الأساسي</span><b>{formatCurrency(t.base_price_per_m3)}</b></div><div className="flex justify-between"><span>الرسوم الثابتة / الفترة المرجعية</span><b>{formatCurrency(t.fixed_fee)} · {t.reference_period_days} يوم</b></div><div className="border-t pt-2"><p className="text-xs text-neutral-400 mb-1">شرائح ما بعد الحد الأساسي</p>{(tiers[t.id]||[]).map(x=><div key={x.id} className="flex justify-between"><span>{x.to_m3===null ? `أكثر من ${formatNumber(x.from_m3)} م³` : `${formatNumber(x.from_m3)} - ${formatNumber(x.to_m3)} م³`}</span><b>{formatCurrency(x.price_per_m3)}/م³</b></div>)}</div></div></div>)}</div>}

    <Modal open={showPaymentForm} onClose={()=>setShowPaymentForm(false)} title="تسجيل تحصيل" size="md">
      {formError&&!paymentInvoiceVoided&&<div className="mb-4 p-3 rounded-lg bg-error-50 text-error-700 text-sm"><AlertCircle size={16} className="inline ml-1"/>{formError}</div>}
      <div className="space-y-4">{paymentRetryLocked&&!paymentInvoiceVoided&&<div className="p-3 rounded-lg bg-warning-50 text-warning-800 text-sm">لا تُنشئ دفعة جديدة. أعد المحاولة نفسها دون تغيير البيانات.</div>}<div className="bg-neutral-50 rounded-xl p-4 text-sm"><b>{invoices.find(i=>i.id===paymentForm.invoice_id)?.customers?.name_ar}</b><div className="mt-2">المتبقي: <strong>{formatCurrency(invoices.find(i=>i.id===paymentForm.invoice_id)?.balance||0)}</strong></div></div><div><label className="label-field">المبلغ *</label><input type="number" className="input-field text-lg font-bold" disabled={paymentRetryLocked} value={paymentForm.amount||''} onChange={e=>setPaymentForm({...paymentForm,amount:e.target.value})}/></div><div><label className="label-field">طريقة الدفع</label><select className="input-field" disabled={paymentRetryLocked} value={paymentForm.payment_method||'cash'} onChange={e=>setPaymentForm({...paymentForm,payment_method:e.target.value})}>{Object.entries(paymentMethodLabels).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></div><div><label className="label-field">مرجع العملية</label><input className="input-field" disabled={paymentRetryLocked} value={paymentForm.reference_number||''} onChange={e=>setPaymentForm({...paymentForm,reference_number:e.target.value})}/></div></div>
      <div className="flex gap-3 mt-6"><button className="btn-secondary flex-1" onClick={()=>setShowPaymentForm(false)}>إلغاء</button>{paymentInvoiceVoided ? <p role="alert">الفاتورة ملغاة. راجع سجل الدفعات مع مدير المشروع قبل أي تحصيل آخر.</p> : <button className="btn-primary flex-1" disabled={saving} onClick={recordPayment}>{saving?<><Loader2 size={16} className="animate-spin"/> جاري الحفظ...</>:paymentRetryLocked?'إعادة المحاولة الآمنة':'تسجيل التحصيل'}</button>}</div>
    </Modal>

    <Modal open={showTariffForm} onClose={()=>setShowTariffForm(false)} title="تعرفة جديدة" size="lg">
      {formError&&<div className="mb-4 p-3 rounded-lg bg-error-50 text-error-700 text-sm"><AlertCircle size={16} className="inline ml-1"/>{formError}</div>}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div><label className="label-field">اسم التعرفة *</label><input className="input-field" value={tariffForm.name_ar} onChange={e=>setTariffForm({...tariffForm,name_ar:e.target.value})}/></div>
        <div><label className="label-field">نوع المشترك</label><select className="input-field" value={tariffForm.customer_type} onChange={e=>setTariffForm({...tariffForm,customer_type:e.target.value})}><option value="residential">منزلي</option><option value="commercial">تجاري</option><option value="institutional">مؤسسي</option></select></div>
        <div><label className="label-field">الأساس للفرد/اليوم (لتر)</label><input type="number" min="0" className="input-field" value={tariffForm.base_liters_per_person_per_day} onChange={e=>setTariffForm({...tariffForm,base_liters_per_person_per_day:e.target.value})}/></div>
        <div><label className="label-field">سعر المتر ضمن الحد الأساسي</label><input type="number" min="0" className="input-field" value={tariffForm.base_price_per_m3} onChange={e=>setTariffForm({...tariffForm,base_price_per_m3:e.target.value})}/></div>
        <div><label className="label-field">رسوم ثابتة للفترة المرجعية</label><input type="number" min="0" className="input-field" value={tariffForm.fixed_fee} onChange={e=>setTariffForm({...tariffForm,fixed_fee:e.target.value})}/></div>
        <div><label className="label-field">أيام الفترة المرجعية</label><input type="number" min="1" className="input-field" value={tariffForm.reference_period_days} onChange={e=>setTariffForm({...tariffForm,reference_period_days:e.target.value})}/></div>
      </div>
      <div className="mt-5">
        <div className="mb-2 flex items-center justify-between">
          <h3 className="font-bold">شرائح الاستهلاك بعد الحد الأساسي</h3>
          <button className="btn-secondary text-xs" disabled={!canAddTariffTier} onClick={() =>
            setTariffForm(form => ({...form, tiers: [...form.tiers, {from_m3: form.tiers[form.tiers.length - 1]?.to_m3 ?? '0', to_m3: '', price_per_m3: ''}]}))
          }><Plus size={14}/> شريحة</button>
        </div>
        <p className="mb-2 text-xs text-dark-400">حدد نهاية الشريحة الأخيرة لإضافة شريحة بعدها. اترك نهاية آخر شريحة فارغة لتبقى مفتوحة.</p>
        <div className="space-y-2">
          <div className="grid grid-cols-[1fr_1fr_1fr_2.5rem] gap-2 text-xs font-semibold">
            <span>من (م³)</span><span>إلى (م³)</span><span>السعر (ر.ي/م³)</span>
          </div>
          {tariffForm.tiers.map((tier, index) => <div className="grid grid-cols-[1fr_1fr_1fr_2.5rem] gap-2" key={index}>
            <input className="input-field min-w-0" type="number" min="0" step="any" aria-label={`من (م³) - الشريحة ${index + 1}`} value={tier.from_m3} readOnly/>
            <input className="input-field min-w-0" type="number" min="0" step="any" aria-label={`إلى (م³) - الشريحة ${index + 1}`} value={tier.to_m3} onChange={e => {
              const end = e.target.value;
              setTariffForm(form => ({...form, tiers: form.tiers.map((item, i) => i === index ? {...item, to_m3: end} : i === index + 1 ? {...item, from_m3: end} : item)}));
            }}/>
            <input className="input-field min-w-0" type="number" min="0" step="any" aria-label={`السعر (ر.ي/م³) - الشريحة ${index + 1}`} value={tier.price_per_m3} onChange={e => {
              const price = e.target.value;
              setTariffForm(form => ({...form, tiers: form.tiers.map((item, i) => i === index ? {...item, price_per_m3: price} : item)}));
            }}/>
            {tariffForm.tiers.length > 1 && <button className="text-error-600" aria-label={`حذف الشريحة ${index + 1}`} onClick={() =>
              setTariffForm(form => {
                const remaining = form.tiers.filter((_, i) => i !== index);
                return {...form, tiers: remaining.map((item, i) => ({...item, from_m3: remaining[i - 1]?.to_m3 ?? '0'}))};
              })
            }>حذف</button>}
          </div>)}
        </div>
      </div>
      <div className="flex gap-3 mt-6"><button className="btn-secondary flex-1" onClick={()=>setShowTariffForm(false)}>إلغاء</button><button className="btn-primary flex-1" disabled={saving} onClick={saveTariff}>{saving?'جاري الحفظ...':'حفظ التعرفة'}</button></div>
    </Modal>
  </div>;
}
