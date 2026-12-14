import { useAuth } from '@/context/AuthContext';
import { startAuthenticatedRealtime, watchProduction } from '@/lib/realtime-subscription';
import { useEffect, useState } from 'react';
import { useProject } from '@/context/ProjectContext';
import { supabase } from '@/lib/supabase';
import { getExclusiveDateEnd, getYemenBusinessDate } from '@/lib/report-utils';
import { metric, showMetric } from '@/lib/supervisory-reports';

type Entry = { id: string; name_ar?: string; code?: string; description?: string; status: string };
export function OperationsDashboard() {
  const { currentProject } = useProject();
  const { session, loading, user } = useAuth();
  const token = loading ? undefined : session?.access_token;
  const projectId = currentProject?.id;
  const [result, setResult] = useState<{ id:string; report:Record<string,unknown>; lists:Entry[][] }>();
  const [failed, setFailed] = useState<string>();
  useEffect(() => {
    if (!projectId || !token || !user?.id) return;
    let generation = 0;
    let active = true;
    async function refresh() {
      const request = ++generation;
      const today = getYemenBusinessDate();
      const [report, wells, pumps, tanks, orders] = await Promise.all([
        supabase.rpc('mizan_operations_dashboard', { p_project_id: projectId, p_period_start: today, p_period_end: getExclusiveDateEnd(today) }),
        ...(['wells','pumps','tanks'] as const).map(table=>supabase.from(table).select(table === 'pumps' ? 'id,code,status' : 'id,name_ar,code,status').eq('project_id',projectId!)),
        supabase.from('maintenance_work_orders').select('id,description,status').eq('project_id',projectId!)
          .in('status',['open','in_progress','review_required']).limit(20),
      ]);
      if (!active || request !== generation) return;
      if ([report,wells,pumps,tanks,orders].some(item=>item.error)) { setFailed(projectId); return; }
      setFailed(undefined);
      setResult({ id:projectId!, report:report.data ?? {}, lists:[wells,pumps,tanks,orders].map(item=>(item.data ?? []) as Entry[]) });
    }
    void refresh();
    const unsubscribe = startAuthenticatedRealtime(supabase,token,() =>
      watchProduction(supabase,projectId,() => { void refresh(); }));
    window.addEventListener('focus',refresh);
    return () => { active = false; unsubscribe(); window.removeEventListener('focus',refresh); };
  }, [projectId, token, user?.id]);
  if (!currentProject) return <p>لا يوجد مشروع مرتبط بالحساب.</p>;
  if (failed === projectId) return <p role="alert">تعذر تحميل مؤشرات التشغيل.</p>;
  if (!result || result.id !== projectId) return <p role="status">جاري تحميل مؤشرات التشغيل…</p>;
  const report = result.report;
  const indicators: [string, number | null, string][] = [
    ['الإنتاج المقاس (P)', report.water_balance_has_production === true ? metric(report.production_m3) : null, ' م³'],
    ['تغيّر الخزانات (ΔS)', metric(report.tank_storage_delta_m3), ' م³'],
    ['الأعطال المفتوحة', metric(report.open_fault_count), ''],
    ['الانقطاعات المفتوحة', metric(report.open_service_interruption_count), ''],
  ];
  return <section className="space-y-5">
    <h1 className="text-2xl font-bold">لوحة قيادة {currentProject.name_ar}</h1>
    <div className="grid gap-4 md:grid-cols-4">{indicators.map(([title,value,suffix]) =>
      <div className="card p-4" key={title}><h2>{title}</h2><strong>{showMetric(value,suffix)}</strong></div>)}</div>
    <div className="grid gap-4 md:grid-cols-2">{['حالة الآبار','حالة المضخات','حالة الخزانات','أوامر الصيانة النشطة'].map((title,index)=>
      <section className="card p-4" key={title}><h2 className="font-bold">{title}</h2>
        {result.lists[index].length ? <ul className="divide-y">{result.lists[index].map(item=>
          <li key={item.id} className="flex justify-between py-2"><span>{item.name_ar || item.code || item.description}</span>
            <span>{({
              operational:'يعمل', active:'نشط', running:'يعمل', maintenance:'صيانة', broken:'متعطل', inactive:'متوقف', open:'مفتوح',in_progress:'قيد التنفيذ',review_required:'بانتظار المراجعة',
            } as Record<string,string>)[item.status] ?? 'غير محددة'}</span></li>)}</ul> : <p className="text-sm text-neutral-500">لا توجد سجلات.</p>}
      </section>)}</div>
  </section>;
}
