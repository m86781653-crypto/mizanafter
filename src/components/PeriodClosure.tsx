import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { formatDateTime, formatCurrency, formatNumber } from '@/lib/utils';

type CarryForward = {
  work_orders: { source_work_order_id: string }[];
  interruptions: { source_interruption_id: string }[];
  pump_cycles: { source_cycle_id: string }[];
  receivables: { customer_id: string; source_invoice_id: string; balance: number }[];
};

type Closure = {
  id: string;
  period_end: string;
  closed_at: string;
  snapshot_version: number;
  closing_result: Record<string, unknown>;
};

type Balances = {
  period_end_receivables: number | null;
  closure_observed_receivables: number | null;
  current_outstanding_receivables: number | null;
};

type Readiness = Balances & {
  ready: boolean;
  period_ended: boolean;
  pending_readings_count: number;
  pending_payments_count: number;
  blockers: string[];
};

type PeriodState = Balances & {
  closure: Closure | null;
  opening: { previous_closure_id: string; state: CarryForward } | null;
};

const messages: Record<string, string> = {
  PERIOD_NOT_ENDED: 'لا يمكن إقفال الفترة قبل نهايتها بتوقيت عدن.',
  PERIOD_OVERLAP: 'تتداخل الفترة مع فترة مقفلة.',
  UNRESOLVED_METER_READINGS: 'راجع قراءات العدادات المعلّقة في الفترة واحسمها قبل الإقفال.',
  PERIOD_PENDING_RECEIPTS: 'اعتمد إيصالات التحصيل المعلقة في الفترة أو أرجعها قبل الإقفال.',
  PERIOD_GAP: 'يجب أن تبدأ الفترة عند نهاية آخر فترة مقفلة.',
};

const balanceLabels = [
  ['period_end_receivables', 'الرصيد في نهاية الفترة'],
  ['closure_observed_receivables', 'الرصيد عند إقفال الفترة'],
  ['current_outstanding_receivables', 'الرصيد الجاري الآن'],
] as const;

const metrics = [
  ['production_m3', 'الإنتاج المقاس', false],
  ['recorded_consumption_m3', 'الاستهلاك المسجل', false],
  ['invoiced_amount', 'إجمالي الفواتير', true],
  ['approved_collected_amount', 'التحصيل المعتمد', true],
  ['fault_count', 'الأعطال', false],
  ['service_interruption_count', 'الانقطاعات', false],
  ['maintenance_created_count', 'أوامر العمل المنشأة', false],
  ['maintenance_closed_count', 'أوامر العمل المغلقة', false],
] as const;

export function PeriodClosure({ projectId, periodStart, periodEnd, displayEnd, canClose, onClosed }: {
  projectId: string; periodStart: string; periodEnd: string; displayEnd: string; canClose: boolean; onClosed?: () => void;
}) {
  const [state, setState] = useState<PeriodState | null>(null);
  const [rangeConflict,setRangeConflict] = useState(false);
  const [saving, setSaving] = useState(false);
  const [confirming, setConfirming] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [readiness, setReadiness] = useState<Readiness | null>(null);
  const [revision, setRevision] = useState(0);
  const ready = canClose && !rangeConflict && readiness?.ready === true && readiness.period_ended &&
    readiness.pending_readings_count === 0 && readiness.pending_payments_count === 0 &&
    readiness.blockers.length === 0;

  useEffect(() => {
    let active = true;
    setState(null);
    setRangeConflict(false);
    setReadiness(null);
    setConfirming(false);
    async function refresh() {
      const range = { p_project_id: projectId, p_period_start: periodStart };
      const result = await supabase.rpc('mizan_get_project_period_closure', range);
      if (!active) return;
      if (result.error || !result.data) throw new Error();
      const period = result.data as PeriodState;
      const conflict = Boolean(period.closure && period.closure.period_end!==periodEnd);
      setRangeConflict(conflict);
      if (conflict) { setState({...period, closure:null, period_end_receivables:null, closure_observed_receivables:null}); return; }
      setState(period);
      if (canClose && !period.closure) {
        const check = await supabase.rpc('mizan_check_period_closure_readiness', {
          ...range, p_period_end: periodEnd,
        });
        if (!active) return;
        const result = check.data as Readiness | null;
        if (check.error || !result || !Array.isArray(result.blockers) ||
            !result.blockers.every(code => typeof code === 'string') ||
            typeof result.ready !== 'boolean' || typeof result.period_ended !== 'boolean' ||
            !Number.isInteger(result.pending_readings_count) || !Number.isInteger(result.pending_payments_count)) {
          throw new Error();
        }
        setReadiness(result);
      }
    }
    void refresh().catch(() => {
      if (active) setError('تعذر التحقق من حالة الإقفال. أعد تحميل الأرصدة والجاهزية.');
    });
    return () => { active = false; };
  }, [projectId, periodStart, periodEnd, canClose, revision]);

  function refreshPeriod() {
    setReadiness(null);
    setConfirming(false);
    setError(null);
    setRevision(value => value + 1);
  }

  async function closePeriod() {
    if (saving || !state || state.closure || !ready) return;
    setSaving(true);
    setError(null);
    try {
      const { error: closeError } = await supabase.rpc('mizan_close_project_period', {
        p_project_id: projectId, p_period_start: periodStart, p_period_end: periodEnd,
      });
      if (closeError) {
        setReadiness(null);
        setConfirming(false);
        setError(messages[closeError.message] ?? 'تعذر إقفال الفترة.');
      } else {
        refreshPeriod();
        onClosed?.();
      }
    } catch {
      setReadiness(null);
      setConfirming(false);
      setError('تعذر إقفال الفترة.');
    } finally {
      setSaving(false);
    }
  }

  const closure = state?.closure;
  const opening = state?.opening;
  const balances = closure ? state : readiness;
  return (
    <section className="card space-y-4 p-6" aria-labelledby="period-closure-heading">
      <h2 id="period-closure-heading" className="text-lg font-bold">إقفال الفترة</h2>
      {error && <p role="alert" className="text-error-700">{error}</p>}
      {rangeConflict && <p role="alert">يوجد إقفال بنفس البداية ونهاية مختلفة؛ اختر النطاق المطابق.</p>}
      {state && !rangeConflict && <p role="status">{closure
        ? `مقفلة بتاريخ ${formatDateTime(closure.closed_at)}`
        : 'مفتوحة'}</p>}
      {!confirming && (canClose || closure || error) &&
        <button className="btn-secondary" disabled={saving} onClick={refreshPeriod}>تحديث الأرصدة والجاهزية</button>}
      {canClose && state && !rangeConflict && !closure && (
        <div className="rounded-xl bg-neutral-50 p-4 space-y-2" aria-live="polite">
          <h3 className="font-semibold">جاهزية الإقفال بتوقيت عدن</h3>
          {readiness ? <>
            <p>{ready ? 'الفترة جاهزة للإقفال' : 'الإقفال غير متاح حالياً'}</p>
            <p>قراءات معلّقة {readiness.pending_readings_count} · دفعات معلّقة {readiness.pending_payments_count}</p>
            {readiness.blockers.map(code => <p key={code}>{messages[code] ?? 'راجع حالة الفترة قبل الإقفال.'}</p>)}
            <p>المبالغ معاينة فقط. يثبت رصيد الإقفال عند التأكيد.</p>
          </> : !error && <p>جارٍ التحقق…</p>}
        </div>
      )}
      {balances && <dl className="grid gap-3 md:grid-cols-3">
        {balanceLabels.map(([key, label]) => {
          const amount = balances[key];
          return <div key={key}><dt>{label}</dt>
            <dd data-testid={closure && key === 'closure_observed_receivables' ? 'closed-outstanding_amount' : key}>
              {amount == null ? 'غير متاح' : formatCurrency(amount)}
            </dd></div>;
        })}
      </dl>}
      {state && !rangeConflict && !closure && canClose && !confirming &&
        <button className="btn-secondary" disabled={!ready || saving} onClick={() => setConfirming(true)}>إقفال الفترة وتثبيت النتيجة</button>}
      {confirming && !closure && (
        <div className="space-y-2">
          <p>سيُحفظ الإقفال للفترة المحددة وتُثبّت النتائج التاريخية عند الإقفال.</p>
          <button className="btn-primary" disabled={!ready || saving} onClick={() => void closePeriod()}>تأكيد الإقفال</button>{' '}
          <button className="btn-secondary" disabled={saving} onClick={() => setConfirming(false)}>إلغاء</button>
        </div>
      )}
      {closure && (
        <>
          <h3 className="font-semibold">اللقطة التاريخية المثبتة</h3>
          <p>من <bdi>{periodStart}</bdi> إلى <bdi>{displayEnd}</bdi> شاملًا</p>
          <details className="break-words text-sm">
            <summary className="cursor-pointer text-primary-700">تفاصيل الإقفال</summary>
            <p>نهاية حصرية <bdi>{closure.period_end}</bdi></p>
            <p>مرجع الإقفال <bdi>{closure.id}</bdi> · إصدار {closure.snapshot_version}</p>
          </details>
          <dl className="grid grid-cols-2 gap-3 md:grid-cols-3">
            {metrics.map(([key, label, currency]) => {
              const raw = closure.closing_result[key];
              const value = typeof raw==='number' && Number.isFinite(raw) ? raw : null;
              return <div key={key}><dt>{label}</dt><dd data-testid={`closed-${key}`}>{value == null ? 'غير متاح' : currency ? formatCurrency(value) : formatNumber(value)}</dd></div>;
            })}
          </dl>
        </>
      )}
      {opening && (
        <div className="space-y-2">
          <h3 className="font-semibold">افتتاح الفترة من الإقفال السابق</h3>
          <details className="break-words text-sm">
            <summary className="cursor-pointer text-primary-700">مرجع الإقفال السابق</summary>
            <bdi data-testid="opening-closure-id">{opening.previous_closure_id}</bdi>
          </details>
          <p>أوامر العمل {opening.state.work_orders.length}، الانقطاعات {opening.state.interruptions.length}، دورات الضخ {opening.state.pump_cycles.length}</p>
          <ul className="space-y-1">
            {opening.state.receivables.map((entry) => (
              <li key={entry.customer_id}>
                <details className="break-words">
                  <summary className="cursor-pointer">رصيد {formatCurrency(entry.balance)} · مرجع الفاتورة</summary>
                  <bdi>{entry.source_invoice_id}</bdi>
                </details>
              </li>
            ))}
          </ul>
        </div>
      )}
    </section>
  );
}
