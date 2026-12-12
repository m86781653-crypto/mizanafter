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
  closing_result: Record<string, number | null>;
};

type PeriodState = {
  closure: Closure | null;
  opening: { previous_closure_id: string; state: CarryForward } | null;
};

const metrics = [
  ['production_m3', 'الإنتاج المقاس', false],
  ['recorded_consumption_m3', 'الاستهلاك المسجل', false],
  ['invoiced_amount', 'إجمالي الفواتير', true],
  ['approved_collected_amount', 'التحصيل المعتمد', true],
  ['outstanding_amount', 'الذمم المستمرة', true],
  ['fault_count', 'الأعطال', false],
  ['service_interruption_count', 'الانقطاعات', false],
  ['maintenance_created_count', 'أوامر العمل المنشأة', false],
  ['maintenance_closed_count', 'أوامر العمل المغلقة', false],
] as const;

export function PeriodClosure({ projectId, periodStart, periodEnd, canClose }: {
  projectId: string; periodStart: string; periodEnd: string; canClose: boolean;
}) {
  const [state, setState] = useState<PeriodState | null>(null);
  const [saving, setSaving] = useState(false);
  const [confirming, setConfirming] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    void supabase.rpc('mizan_get_project_period_closure', {
      p_project_id: projectId, p_period_start: periodStart,
    }).then(({ data, error: readError }) => {
      if (!active) return;
      if (readError) setError('تعذر تحميل بيانات إقفال الفترة.');
      else setState(data as PeriodState);
    });
    return () => { active = false; };
  }, [projectId, periodStart]);

  async function closePeriod() {
    if (saving || !state || state.closure) return;
    setSaving(true);
    setError(null);
    try {
      const { data, error: closeError } = await supabase.rpc('mizan_close_project_period', {
        p_project_id: projectId, p_period_start: periodStart, p_period_end: periodEnd,
      });
      if (closeError) {
        const messages: Record<string, string> = {
          PERIOD_NOT_ENDED: 'لا يمكن إقفال الفترة قبل نهايتها بتوقيت عدن.',
          PERIOD_OVERLAP: 'تتداخل الفترة مع فترة مقفلة.',
          UNRESOLVED_METER_READINGS: 'راجع قراءات العدادات المعلّقة في الفترة واحسمها قبل الإقفال.',
          PERIOD_PENDING_RECEIPTS: 'اعتمد إيصالات التحصيل المعلقة في الفترة أو أرجعها قبل الإقفال.',
          PERIOD_GAP: 'يجب أن تبدأ الفترة عند نهاية آخر فترة مقفلة.',
        };
        setError(messages[closeError.message] ?? 'تعذر إقفال الفترة.');
      } else {
        setState({ ...state, closure: data as Closure });
        setConfirming(false);
      }
    } catch {
      setError('تعذر إقفال الفترة.');
    } finally {
      setSaving(false);
    }
  }

  const closure = state?.closure;
  const opening = state?.opening;
  return (
    <section className="card space-y-4 p-6" aria-labelledby="period-closure-heading">
      <h2 id="period-closure-heading" className="text-lg font-bold">إقفال الفترة</h2>
      {error && <p role="alert" className="text-error-700">{error}</p>}
      {state && <p role="status">{closure
        ? `مقفلة بتاريخ ${formatDateTime(closure.closed_at)}`
        : 'مفتوحة'}</p>}
      {state && !closure && canClose && !confirming &&
        <button className="btn-secondary" onClick={() => setConfirming(true)}>إقفال الفترة وتثبيت النتيجة</button>}
      {confirming && !closure && (
        <div className="space-y-2">
          <p>سيُحفظ الإقفال للفترة المحددة وتُثبّت النتائج التاريخية عند الإقفال.</p>
          <button className="btn-primary" disabled={saving} onClick={() => void closePeriod()}>تأكيد الإقفال</button>{' '}
          <button className="btn-secondary" disabled={saving} onClick={() => setConfirming(false)}>إلغاء</button>
        </div>
      )}
      {closure && (
        <>
          <h3 className="font-semibold">اللقطة التاريخية المثبتة</h3>
          <p>الفترة من <bdi>{periodStart}</bdi> إلى <bdi>{closure.period_end}</bdi> (نهاية حصرية). مرجع الإقفال <bdi>{closure.id}</bdi></p>
          <dl className="grid grid-cols-2 gap-3 md:grid-cols-3">
            {metrics.map(([key, label, currency]) => {
              const value = closure.closing_result[key];
              return <div key={key}><dt>{label}</dt><dd data-testid={`closed-${key}`}>{value == null ? 'غير متاح' : currency ? formatCurrency(value) : formatNumber(value)}</dd></div>;
            })}
          </dl>
        </>
      )}
      {opening && (
        <div className="space-y-2">
          <h3 className="font-semibold">افتتاح الفترة من الإقفال السابق</h3>
          <p>مرجع الإقفال السابق <bdi data-testid="opening-closure-id">{opening.previous_closure_id}</bdi></p>
          <p>أوامر العمل {opening.state.work_orders.length}، الانقطاعات {opening.state.interruptions.length}، دورات الضخ {opening.state.pump_cycles.length}</p>
          <ul className="space-y-1">
            {opening.state.receivables.map((entry) => (
              <li key={entry.customer_id}>رصيد {formatCurrency(entry.balance)}، مرجع الفاتورة <bdi>{entry.source_invoice_id}</bdi></li>
            ))}
          </ul>
        </div>
      )}
    </section>
  );
}
