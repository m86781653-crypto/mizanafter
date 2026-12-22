import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { getExclusiveDateEnd, reportInstant, toYemenBoundaryUtc } from '@/lib/report-utils';
import { formatDateTime, formatNumber } from '@/lib/utils';
import { metric, showMetric, type SupervisoryRow } from '@/lib/supervisory-reports';

export const sources = {
  production_m3: 'دورات الضخ المكتملة',
  period_new_invoiced_amount: 'الفواتير غير الملغاة',
  open_maintenance_count: 'أوامر الصيانة المفتوحة',
  fault_count: 'الأعطال المبلّغ عنها',
} as const;
export type Indicator = keyof typeof sources;
type LiveIndicator = Exclude<Indicator, 'period_new_invoiced_amount'>;
type Entry = { id: string; label: string; time: string };
const pageSize = 20;

// Match the live predicates in mizan_operational_report, including carry-in open orders.
// PostgREST applies the signed-in user's RLS. Never fetch customer or staff details.
async function readPage(key: LiveIndicator, project: string, start: string, end: string,
  offset: number, signal: AbortSignal) {
  const from = toYemenBoundaryUtc(start);
  const until = toYemenBoundaryUtc(getExclusiveDateEnd(end));
  const last = offset + pageSize - 1;
  const result = key === 'production_m3'
    ? await supabase.from('pump_operation_cycles')
      .select('id,project_id,stopped_at,production_m3', { count: 'exact' })
      .eq('project_id',project).eq('status','completed').gte('stopped_at',from).lt('stopped_at',until)
      .order('stopped_at',{ ascending:false }).order('id').range(offset,last).abortSignal(signal)
    : key === 'fault_count'
      ? await supabase.from('faults').select('id,project_id,reported_at,fault_number',{ count:'exact' })
        .eq('project_id',project).gte('reported_at',from).lt('reported_at',until)
        .order('reported_at',{ ascending:false }).order('id').range(offset,last).abortSignal(signal)
      : await supabase.from('maintenance_work_orders').select('id,project_id,created_at,work_order_number',{ count:'exact' })
        .eq('project_id',project).in('status',['open','in_progress','review_required']).lt('created_at',until)
        .order('created_at',{ ascending:false }).order('id').range(offset,last).abortSignal(signal);
  const { data, count, error } = result;
  if (error || !data || count === null || data.length !== Math.min(pageSize,count-offset)) {
    throw new Error('SOURCE_UNAVAILABLE');
  }
  const entries: Entry[] = data.map(record => {
    const time = 'reported_at' in record ? record.reported_at :
      'created_at' in record ? record.created_at : record.stopped_at;
    const instant = reportInstant(time);
    if (!record.id || record.project_id !== project || !Number.isFinite(instant) ||
      instant >= Date.parse(until) || (key !== 'open_maintenance_count' && instant < Date.parse(from))) {
      throw new Error('SOURCE_SCOPE');
    }
    const label = 'fault_number' in record ? record.fault_number :
      'work_order_number' in record ? record.work_order_number : showMetric(metric(record.production_m3),' م³');
    return { id: record.id, time, label };
  });
  return { entries, count };
}

function LiveRecords({ indicator, project, start, end }: {
  indicator: LiveIndicator; project: string; start: string; end: string;
}) {
  const [offset,setOffset] = useState(0);
  const [result,setResult] = useState<Awaited<ReturnType<typeof readPage>> | 'error' | null>(null);
  useEffect(() => {
    const controller = new AbortController();
    const { signal } = controller;
    void readPage(indicator,project,start,end,offset,signal)
      .then(page => { if (!signal.aborted) setResult(page); })
      .catch(() => { if (!signal.aborted) setResult('error'); });
    return () => controller.abort();
  },[indicator,project,start,end,offset]);
  if (!result) return <p role="status">جارٍ جلب السجلات…</p>;
  if (result === 'error') return <p role="alert">تعذر التحقق من السجلات ضمن نطاق صلاحياتك.</p>;
  if (!result.count) return <p>لا توجد سجلات متاحة ضمن صلاحياتك لهذا النطاق.</p>;
  return <>
    <p>السجلات الحية المتاحة الآن بتوقيت عدن · {formatNumber(result.count)}</p>
    <ul className="divide-y">{result.entries.map(item => <li key={item.id} className="flex flex-wrap gap-3 py-2">
      <strong>{item.label}</strong><bdi>{formatDateTime(item.time)}</bdi>
      <bdi className="break-all text-neutral-600">{item.id}</bdi>
    </li>)}</ul>
    {result.count > pageSize && <div className="flex gap-2">
      <button className="btn-secondary" disabled={!offset} onClick={() => { setResult(null); setOffset(offset-pageSize); }}>السابق</button>
      <button className="btn-secondary" disabled={offset+pageSize>=result.count} onClick={() => { setResult(null); setOffset(offset+pageSize); }}>التالي</button>
    </div>}
  </>;
}

export function PortfolioSources({ indicator, rows, start, end }: {
  indicator: Indicator; rows: SupervisoryRow[]; start: string; end: string;
}) {
  const [selected,setSelected] = useState('');
  const row = rows.find(item => item.project_id === selected);
  return <section aria-label="مصادر المؤشر" className="mt-4 rounded-lg border p-4 text-sm leading-7 print:hidden">
    <h3 className="font-bold">{sources[indicator]} · <bdi>{start}</bdi> إلى <bdi>{end}</bdi> بتوقيت عدن</h3>
    {indicator === 'open_maintenance_count' && <p>تشمل الأوامر المفتوحة المنشأة قبل نهاية الفترة، ولو بدأت قبلها.</p>}
    <div className="flex flex-wrap gap-2 my-2">{rows.map(item =>
      <button key={item.project_id} className={item === row ? 'btn-primary' : 'btn-secondary'}
        aria-pressed={item === row} onClick={() => setSelected(item.project_id)}>
        {item.project_name} · {showMetric(indicator === 'production_m3' && item.operation.has_production_measurement !== true
          ? null : metric(item.operation[indicator]))}
      </button>)}</div>
    {row && <div key={row.project_id}>
      <p>مرجع المشروع <bdi>{row.project_id}</bdi> · وقت الملاحظة <bdi>{formatDateTime(row.observed_at)}</bdi></p>
      {row.report_source === 'live' && row.period_closed === false && !row.closure_id
        ? indicator === 'period_new_invoiced_amount'
          ? <p>تفاصيل الفواتير محجوبة عن الحوكمة المركزية. يمكن للمخوّلين مراجعتها في تقرير المشروع.</p>
          : <LiveRecords indicator={indicator} project={row.project_id} start={start} end={end}/>
        : row.period_closed && row.closure_id
          ? <p>مرجع الإقفال <bdi>{row.closure_id}</bdi> · الإصدار {row.snapshot_version} · التفاصيل محجوبة في اللقطة المركزية.</p>
          : <p role="alert">تعذر التحقق من مصدر التقرير.</p>}
    </div>}
  </section>;
}
