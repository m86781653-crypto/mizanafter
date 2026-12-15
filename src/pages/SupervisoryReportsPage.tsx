import { formatDateTime } from '@/lib/utils';
import { useEffect, useRef, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { getYemenBusinessDate, getExclusiveDateEnd, isValidDateRange } from '@/lib/report-utils';
import { metric, showMetric, waterMetrics, type SupervisoryRow } from '@/lib/supervisory-reports';

const reports = [
  { label: 'مقارنة أداء المشاريع (IBNET)', columns: ['استغلال الطاقة %', 'المياه غير المدرة للإيراد %', 'لتر للفرد / اليوم', 'كفاءة التحصيل %', 'استرداد تكلفة التشغيل والصيانة %'] },
  { label: 'ميزان المياه (IWA)', columns: ['الإنتاج P', 'تغيّر الخزانات ΔS', 'مدخل النظام بعد تصحيح المخزون', 'الاستهلاك المفوتر C', 'الفجوة (م³)', 'الفجوة %', 'اكتمال القياس'] },
  { label: 'الحوكمة والشفافية المالية', columns: ['صافي الفوترة (ر.ي)', 'التحصيل المعتمد (ر.ي)', 'الرصيد المستحق حسب مصدر التقرير (ر.ي)', 'التسويات والإعفاءات', 'إقفال الفترة'] },
  { label: 'الأصول والتوقفات (ISO 55000)', columns: ['الآبار', 'المضخات', 'الخزانات', 'الأعطال', 'متوسط وقت الإصلاح (ساعة)', 'تكلفة الصيانة (ر.ي)'] },
];

function cells(row: SupervisoryRow, report: number) {
  const op = row.operation;
  const water = waterMetrics(row);
  const billed = metric(op.period_new_invoiced_amount);
  const collected = metric(op.approved_collected_amount);
  if (report === 0) return [
    showMetric(metric(row.capacity_utilization_percent), '%'),
    showMetric(water.nrw, '%'), 'غير متاح — يلزم عدد السكان المخدومين للفترة',
    showMetric(metric(op.collection_efficiency_percent), '%'), 'غير متاح — يلزم إجمالي تكاليف التشغيل والصيانة',
  ];
  if (report === 1) return [water.production, water.delta, water.input, water.billed, water.gap, water.nrw].map(value =>
    showMetric(value)).concat(water.comparable ? 'متطابقة' : 'تغطية أو مطابقة ناقصة');
  if (report === 2) return [
    showMetric(billed), showMetric(collected), showMetric(metric(op.current_outstanding_amount)),
    'غير متاح — لا يوجد سجل مالي مخصص', row.period_closed ? 'مقفلة' : 'لا يوجد إقفال مطابق للفترة',
  ];
  return row.assets.map(asset => asset.active===null || asset.down===null || asset.total===null ? 'غير متاح' : `${asset.active} عامل · ${asset.down} متوقف · ${asset.total - asset.active - asset.down} آخر`)
    .concat([op.fault_count, row.mttr_hours, op.maintenance_cost].map(value => showMetric(metric(value))));
}

export function SupervisoryReportsPage() {
  const { projects } = useProject();
  const issuedAt = useRef<HTMLTimeElement>(null);
  useEffect(() => {
    const stamp = () => {
      const stampNode = issuedAt.current;
      if (!stampNode) return;
      stampNode.dateTime = new Date().toISOString();
      stampNode.textContent = formatDateTime(stampNode.dateTime);
    };
    window.addEventListener('beforeprint', stamp);
    return () => window.removeEventListener('beforeprint', stamp);
  }, []);
  const today = getYemenBusinessDate();
  const [start, setStart] = useState(today.slice(0, 8) + '01');
  const [end, setEnd] = useState(today);
  const [tab, setTab] = useState(0);
  const [project, setProject] = useState('');
  const [district, setDistrict] = useState('');
  const [districts, setDistricts] = useState<{id:string;name_ar:string}[]>([]);
  const [rows, setRows] = useState<SupervisoryRow[]>([]);
  const [status, setStatus] = useState<'loading'|'error'|'ready'>('loading');
  const selectionKey=JSON.stringify([start,end,project,district]);
  const [loadedKey,setLoadedKey]=useState('');

  useEffect(() => {
    let active = true;
    void supabase.from('districts').select('id,name_ar').order('name_ar').then(result => {
      if (active) setDistricts(result.data ?? []);
    });
    return () => { active = false; };
  }, []);

  useEffect(() => {
    let active = true;
    const exclusiveEnd = isValidDateRange(start,end) ? getExclusiveDateEnd(end) : null;
    setRows([]);
    if (!exclusiveEnd) { setStatus('error'); return; }
    setStatus('loading');
    void supabase.rpc('mizan_central_supervisory_report', {
      p_period_start:start,p_period_end:exclusiveEnd,p_project_id:project || null,p_district_id:district || null,
    }).then(({data,error}) => {
      if (!active) return;
      const valid = !error && Array.isArray(data);
      setRows(valid ? data : []);
      setLoadedKey(selectionKey);
      setStatus(valid ? 'ready' : 'error');
    });
    return () => { active = false; };
  }, [start,end,project,district,selectionKey]);

  const selected = reports[tab];
  const summary = rows[0]?.portfolio_summary;
  const indicators = [
    ['production_m3', 'إجمالي الإنتاج', ' م³'],
    ['system_input_m3', 'إدخال النظام', ' م³'],
    ['billed_consumption_m3', 'الاستهلاك المفوتر', ' م³'],
    ['nrw_m3', 'الفاقد المائي NRW', ' م³'],
    ['nrw_percent', 'نسبة الفاقد', '%'],
    ['period_new_invoiced_amount', 'صافي الفوترة', ' ر.ي'],
    ['approved_collected_amount', 'التحصيل المعتمد', ' ر.ي'],
    ['collection_efficiency_percent', 'نسبة التحصيل', '%'],
    ['current_outstanding_amount', 'المستحقات حسب مصدر التقرير', ' ر.ي'],
    ['open_maintenance_count', 'أوامر الصيانة المفتوحة', ''],
    ['open_service_interruption_count', 'الانقطاعات المفتوحة', ''],
  ] as const;
  return <section dir="rtl" className="space-y-5">
    <h1 className="text-2xl font-bold print:hidden">التقارير والتحليلات</h1>
    <div className="flex flex-wrap gap-2 print:hidden">{reports.map((report,index) =>
      <button key={report.label} className={tab === index ? 'btn-primary' : 'btn-secondary'} onClick={() => setTab(index)} aria-pressed={tab===index}>{report.label}</button>)}</div>
    <div className="card grid gap-3 p-4 md:grid-cols-4 print:hidden">
      <label>المديرية<select className="input-field" value={district} onChange={event => {setDistrict(event.target.value);setProject('');}}>
        <option value="">كل المديريات</option>{districts.filter(d => projects.some(p => p.district_id===d.id)).map(d => <option key={d.id} value={d.id}>{d.name_ar}</option>)}
      </select></label>
      <label>المشروع<select className="input-field" value={project} onChange={event => setProject(event.target.value)}>
        <option value="">كل المشاريع التابعة</option>{projects.filter(p=> !district || p.district_id===district).map(p => <option key={p.id} value={p.id}>{p.name_ar}</option>)}
      </select></label>
      <label>بداية الفترة<input className="input-field" type="date" dir="ltr" lang="en-US" value={start} onChange={event=>setStart(event.target.value)}/></label>
      <label>نهاية الفترة<input className="input-field" type="date" dir="ltr" lang="en-US" value={end} onChange={event=>setEnd(event.target.value)}/></label>
    </div>
    {status === 'error' && <p role="alert">تعذر تحميل التقرير. تحقّق من نطاق الفترة ثم أعد المحاولة.</p>}
    {status === 'loading' && <p role="status">جاري تحميل التقرير…</p>}
    {status === 'ready' && loadedKey===selectionKey && <div className="card p-4" id="supervisory-print">
      <style>{'@media print{@page{size:A4 landscape;margin:10mm}body:has(#supervisory-print) aside,body:has(#supervisory-print) header{display:none!important} #supervisory-print tr{break-inside:avoid} #supervisory-print thead{display:table-header-group}}'}</style>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div><p>هيئة مياه الريف — محافظة تعز</p><h2 className="text-xl font-bold">{selected.label}</h2><p><bdi>{start}</bdi> إلى <bdi>{end}</bdi></p>
          <p className="hidden print:block">تاريخ الإصدار بتوقيت عدن <time ref={issuedAt} dir="ltr" /></p>
        </div>
        <button className="btn-secondary print:hidden" disabled={!rows.length} onClick={() => window.print()}>طباعة / PDF</button>
      </div>
      {summary && <section aria-label="ملخص المحفظة" className="mt-4 space-y-3">
        <h3 className="font-bold">ملخص المحفظة ضمن النطاق المحدد</h3>
        <p>تجميع لمصادر الصفوف الموضحة؛ لا يمثل إقفالاً موحداً للمحفظة.</p>
        <p>مشاريع تتوفر لها بيانات الفاقد {summary.nrw_project_count} من {summary.project_count}.
          تظهر مؤشرات المياه المجمعة عند اكتمال بياناتها لكل المشاريع.</p>
        <dl className="grid grid-cols-2 gap-3 md:grid-cols-4">
          {indicators.map(([key,label,unit]) => <div key={key} className="rounded-lg bg-neutral-50 p-3">
            <dt>{label}</dt><dd className="font-bold">{showMetric(metric(summary[key]),unit)}</dd>
          </div>)}
        </dl>
      </section>}
      {rows.length === 0 ? <p className="mt-4">لا توجد مشاريع تابعة نشطة تطابق المرشحات.</p> :
        <div className="mt-4 overflow-x-auto print:overflow-visible"><table className="w-full text-right text-sm">
          <thead><tr><th>المشروع</th><th>المديرية</th><th>مصدر التقرير</th>{selected.columns.map(column=><th key={column} className="p-2">{column}</th>)}</tr></thead>
          <tbody>{rows.map(row=><tr key={row.project_id} className="border-t"><th className="py-2">{row.project_name}</th><td>{row.district ?? 'غير محددة'}</td><td>{row.report_source==='closed' ? 'دورة مغلقة (v2)' : row.report_source==='closed_legacy' ? 'لقطة v1 — حقول محفوظة فقط' : row.report_source==='live' ? 'بيانات جارية' : 'مصدر غير محدد'}{row.closure_id && <div><bdi>{row.closure_id}</bdi></div>}
            {row.observed_at && <div>وقت الملاحظة بتوقيت عدن <bdi>{formatDateTime(row.observed_at)}</bdi></div>}
          </td>{cells(row,tab).map((cell,index)=><td className="p-2" key={index}>{cell}</td>)}</tr>)}</tbody>
        </table></div>}
      <p className="mt-3 text-sm text-neutral-600">تُعرض المقاييس لكل مشروع. «غير متاح» تعني أن المصدر أو التغطية اللازمة للحساب غير متوفرة.</p>
    </div>}
  </section>;
}
