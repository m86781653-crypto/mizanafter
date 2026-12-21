import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { projectCycles, certifiedBaseline, type Cycle } from '@/lib/project-baseline';
import { capacityForPeriod, type SupervisoryRow } from '@/lib/supervisory-reports';
import { formatNumber } from '@/lib/utils';
import type { Project } from '@/types';

function Snapshot({ project, cycle, title }: { project: string; cycle: Cycle; title: string }) {
  const [values, setValues] = useState<ReturnType<typeof certifiedBaseline> | 'error'>();
  const [revision, retry] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    const { signal } = controller;
    setValues(undefined);
    void (async () => {
      try {
        const { data, error } = await supabase.rpc('mizan_get_certified_report', {
          p_project_id: project, p_period_start: cycle.period_start, p_period_end: cycle.period_end_exclusive,
        }).abortSignal(signal);
        if (error) throw error;
        if (!signal.aborted) setValues(certifiedBaseline(data, project, cycle));
      } catch {
        if (!signal.aborted) setValues('error');
      }
    })();
    return () => controller.abort();
  }, [project, cycle, revision]);

  return <section className="card p-4 space-y-2" aria-label={title}>
    <h4 className="font-bold">{title}</h4>
    {values === 'error' ? <div role="alert">تعذر التحقق من لقطة الإغلاق.
      <button className="btn-secondary" onClick={() => retry(n => n + 1)}>إعادة المحاولة</button>
    </div> : !values ? <p role="status">جارٍ التحقق…</p> : <>
      <p>من {cycle.period_start} إلى ما قبل {cycle.period_end_exclusive} بتوقيت عدن</p>
      <p>الطاقة التصميمية: {formatNumber(values.design)} م³/يوم</p>
      <p>متوسط الإنتاج المقاس: {formatNumber(values.actual)} م³/يوم</p>
      <p>المضخات المسجلة: {formatNumber(values.pumps)}</p>
      {cycle.snapshot_version === 1 && <p>لقطة قديمة بلا إثبات اكتمال القياس أو بيانات التصميم.</p>}
      <p className="text-sm break-words">المصدر: إغلاق معتمد v{cycle.snapshot_version} · <bdi>{cycle.closure_id}</bdi></p>
    </>}
  </section>;
}

export function ProjectBaseline({ project, today, row }: { project: Project; today: string; row?: SupervisoryRow }) {
  const [cycles, setCycles] = useState<Cycle[] | 'error'>();
  const [revision, retry] = useState(0);
  const [selection, select] = useState('');
  useEffect(() => {
    const controller = new AbortController();
    const { signal } = controller;
    setCycles(undefined);
    void (async () => {
      try {
        const { data, error } = await supabase.rpc('mizan_list_reporting_cycles', { p_project_id: project.id }).abortSignal(signal);
        if (error) throw error;
        if (!signal.aborted) setCycles(projectCycles(data, project.id));
      } catch {
        if (!signal.aborted) setCycles('error');
      }
    })();
    return () => controller.abort();
  }, [project.id, revision]);

  const { design, actual } = capacityForPeriod(project.design_capacity, null, 1,
    row?.project_id === project.id && row.days === 1 ? row.operation : undefined);
  const history = Array.isArray(cycles) ? cycles.slice(1) : [];
  const selected = history.find(c => c.closure_id === selection) ?? history[history.length - 1];
  return <div className="space-y-4">
    <p>تاريخ التأسيس والطاقة التصميمية من سجل المشروع. لا يثبت التصميم أو التسجيل اكتمال التجهيز أو الجاهزية.</p>
    <p>التأسيس: {project.established_date || '—'} · التصميم الحالي: {formatNumber(design)} م³/يوم</p>
    <p>إنتاج اليوم من التقرير الرقابي ({today} بتوقيت عدن): {formatNumber(actual)} م³</p>
    <p className="text-sm">— تعني أن الدليل غير متاح. أول إغلاق متاح هو مرجع المتابعة، وقد يختلف عن تاريخ بدء التشغيل.</p>
    {cycles === 'error' ? <div role="alert">تعذر تحميل سجل المشروع.
      <button className="btn-secondary" onClick={() => retry(n => n + 1)}>إعادة المحاولة</button>
    </div> : !cycles ? <p role="status">جارٍ تحميل الإغلاقات…</p> : !cycles.length ?
      <p role="status">لم يُسجّل إغلاق معتمد بعد. خط الأساس التشغيلي غير متاح.</p> :
      <Snapshot project={project.id} cycle={cycles[0]} title="خط الأساس · أول إغلاق" />}
    {selected && <>
      <label className="label-field">فترة المتابعة
        <select className="input-field" value={selected.closure_id} onChange={e => select(e.target.value)}>
          {history.map(c => <option key={c.closure_id} value={c.closure_id}>{c.period_start}</option>)}
        </select>
      </label>
      <Snapshot key={selected.closure_id} project={project.id} cycle={selected} title="إغلاق المتابعة" />
    </>}
  </div>;
}
