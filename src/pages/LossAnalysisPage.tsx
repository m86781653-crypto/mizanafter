import { getExclusiveDateEnd, getYemenBusinessDate, isValidDateRange } from '@/lib/report-utils';
import { metric, showMetric } from '@/lib/supervisory-reports';
import { matchesReportScope, parseGovernedReport, reportSourceLabel } from '@/lib/governed-report';
import { useAuth } from '@/context/AuthContext';
import { useEffect, useState } from 'react';
import { BarChart3 } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';

type Cycle = { closure_id:string; period_start:string; period_end_exclusive:string; snapshot_version:number;
  production_m3:number|null; recorded_consumption_m3:number|null; water_balance_adjusted_gap_m3:number|null;
  tank_storage_delta_m3:number|null; water_balance_is_comparable:boolean|null };
type Balance = { label:string; production:number|null; consumption:number|null; delta:number|null; gap:number|null };
export function LossAnalysisPage() {
  const { currentProject }=useProject();
  const { profile }=useAuth();
  const [start,setStart]=useState(getYemenBusinessDate);
  const [end,setEnd]=useState(getYemenBusinessDate);
  const scope=currentProject?.id;
  const role=profile?.role;
  const key=JSON.stringify([scope,role,start,end]);
  const [result,setResult]=useState<{key:string; balance:Balance|null; cycles:Cycle[]; failed:boolean}|null>(null);
  useEffect(()=>{
    if(!scope || !role || !isValidDateRange(start,end)) return;
    let active=true;
    const exclusive=getExclusiveDateEnd(end);
    const central=role==='central_governance';
    void Promise.all([
      supabase.rpc(central?'mizan_central_supervisory_report':'mizan_governed_report',{p_project_id:scope,p_period_start:start,p_period_end:exclusive}),
      supabase.rpc('mizan_list_reporting_cycles',{p_project_id:scope})
    ]).then(([report,cycles])=>{
      if(!active) return;
      const governed=central?null:parseGovernedReport(report.data,scope,start,exclusive);
      const row=central?report.data?.[0]:null;
      const op=central?row?.operation:governed?.report_snapshot.operation;
      const source=central?row:governed;
      if(report.error || cycles.error || !Array.isArray(cycles.data) || !op || !source || (central && (row.project_id!==scope || !matchesReportScope(op, scope, start, exclusive)))){
        setResult({key,balance:null,cycles:[],failed:true});return;
      }
      setResult({key,failed:false,cycles:cycles.data as Cycle[],balance:{
        label:reportSourceLabel(source),
        production:op.water_balance_has_production===true?metric(op.production_m3):null,
        consumption:op.water_balance_has_consumption===true?metric(op.recorded_consumption_m3):null,
        delta:metric(op.tank_storage_delta_m3),gap:metric(op.water_balance_adjusted_gap_m3)
      }});
    }).catch(()=>{if(active)setResult({key,balance:null,cycles:[],failed:true});});
    return()=>{active=false;};
  },[scope,role,start,end,key]);
  if(!currentProject)return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  const selected=result?.key===key?result:null;
  const valid=isValidDateRange(start,end);
  const balance=selected?.balance;
  return <div className="space-y-6" dir="rtl">
    <h1 className="text-2xl font-bold flex items-center gap-2"><BarChart3 className="w-6 h-6"/>تحليل الفاقد وميزان المياه</h1>
    <p>{currentProject.name_ar}</p>
    <div className="card p-4 grid gap-3 md:grid-cols-2">
      <label>بداية الفترة<input type="date" dir="ltr" className="input-field" value={start} onChange={e=>setStart(e.target.value)}/></label>
      <label>نهاية الفترة<input type="date" dir="ltr" className="input-field" value={end} onChange={e=>setEnd(e.target.value)}/></label>
    </div>
    {!valid?<p role="alert">اختر نطاقاً زمنياً صحيحاً.</p>:!selected?<p role="status">جاري تحميل القياسات...</p>:selected.failed?<p role="alert">تعذر تحميل قياسات ميزان المياه.</p>:<>
      <h2 className="font-semibold">ميزان الفترة المحددة</h2><p>{balance?.label}</p>
      <div className="grid md:grid-cols-4 gap-4">
        <Metric title="الإنتاج المقاس (P)" value={showMetric(balance?.production??null,' م³')}/>
        <Metric title="الاستهلاك المسجل (C)" value={showMetric(balance?.consumption??null,' م³')}/>
        <Metric title="فجوة الميزان المائي (P - C - ΔS)" value={showMetric(balance?.gap??null,' م³')}/>
        <Metric title="تغيّر الخزانات (ΔS)" value={showMetric(balance?.delta??null,' م³')}/>
      </div>
      <div className="rounded-xl border bg-white overflow-x-auto">
        <h2 className="p-4 border-b font-semibold">سجل دورات التشغيل المغلقة</h2>
        {!selected.cycles.length?<p className="p-4">لا توجد دورات مغلقة محفوظة.</p>:<table className="w-full text-sm">
          <thead><tr>{['بداية الفترة','نهاية حصرية','الإقفال / الإصدار','الإنتاج','الاستهلاك','فجوة الميزان','التغطية'].map(label=><th key={label} className="p-3 text-right">{label}</th>)}</tr></thead>
          <tbody>{selected.cycles.map(c=><tr key={c.closure_id} className="border-t"><td className="p-3">{c.period_start}</td><td>{c.period_end_exclusive}</td><td><bdi>{c.closure_id}</bdi> · v{c.snapshot_version}</td><td>{showMetric(metric(c.production_m3))}</td><td>{showMetric(metric(c.recorded_consumption_m3))}</td><td>{showMetric(metric(c.water_balance_adjusted_gap_m3))}</td><td>{c.water_balance_is_comparable===true?'متطابقة':'بيانات قياس ناقصة'}</td></tr>)}</tbody>
        </table>}
      </div>
    </>}
  </div>;
}
function Metric({title,value}:{title:string;value:string}){
  return <div className="rounded-xl border bg-white p-5"><div className="text-sm text-neutral-500">{title}</div><div className="text-2xl font-bold mt-2">{value}</div></div>;
}
