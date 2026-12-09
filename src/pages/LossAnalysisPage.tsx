import { getExclusiveDateEnd, getYemenBusinessDate } from '@/lib/report-utils';
import { metric, showMetric } from '@/lib/supervisory-reports';
import { useAuth } from '@/context/AuthContext';
import { formatNumber } from '@/lib/utils';
import { useEffect, useMemo, useState } from 'react';
import { BarChart3 } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';

type BalanceRow = {
  has_production: boolean;
  has_consumption: boolean;
  project_id: string;
  period_date: string;
  production_m3: number | null;
  recorded_consumption_m3: number | null;
  unaccounted_gap_m3: number | null;
};

export function LossAnalysisPage() {
  const { currentProject } = useProject();
  const { profile } = useAuth();
  const [balance, setBalance] = useState<{id:string; delta:number|null;gap:number|null;production:number|null;consumption:number|null}>();
  useEffect(() => {
    if (!currentProject) return;
    const id = currentProject.id;
    let active = true;
    const today = getYemenBusinessDate();
    const start = today.slice(0,8)+'01';
    const end = getExclusiveDateEnd(today);
    const central = profile?.role === 'central_governance';
    void supabase.rpc(central ? 'mizan_central_supervisory_report' : 'mizan_operational_report', {
      p_project_id:id,p_period_start:start,p_period_end:end,
    }).then(({data,error})=>{
      if (!active) return;
      const report = error ? null : central ? data?.[0]?.operation : data;
      setBalance({id,delta:metric(report?.tank_storage_delta_m3),gap:metric(report?.water_balance_adjusted_gap_m3),
        production:report?.water_balance_has_production === true ? metric(report.production_m3) : null,
        consumption:report?.water_balance_has_consumption === true ? metric(report.recorded_consumption_m3) : null});
    });
    return () => { active = false; };
  }, [currentProject,profile?.role]);
  const [rows, setRows] = useState<BalanceRow[]>([]);
  const [loading, setLoading] = useState(false);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let alive = true;
    (async () => {
      if (!currentProject) { setRows([]); return; }
      setLoading(true);
      setFailed(false);
      const { data, error } = await supabase
        .from('mizan_water_balance')
        .select('project_id,period_date,production_m3,recorded_consumption_m3,unaccounted_gap_m3,has_production,has_consumption')
        .eq('project_id', currentProject.id)
        .order('period_date', { ascending: false })
        .limit(366);
      if (alive) {
        setFailed(Boolean(error));
        setRows(error ? [] : ((data || []) as BalanceRow[]));
        setLoading(false);
      }
    })();
    return () => { alive = false; };
  }, [currentProject]);

  const monthlyRows = useMemo(() => {
    const grouped = new Map<string, {
      period_date: string; production_m3: number; recorded_consumption_m3: number;
      unaccounted_gap_m3: number; has_production: boolean; has_consumption: boolean;
    }>();
    for (const row of rows) {
      const month = String(row.period_date).slice(0, 7);
      const current = grouped.get(month) || { period_date: month, production_m3: 0, recorded_consumption_m3: 0, unaccounted_gap_m3: 0, has_production: true, has_consumption: true };
      current.production_m3 += Number(row.production_m3 || 0);
      current.recorded_consumption_m3 += Number(row.recorded_consumption_m3 || 0);
      current.unaccounted_gap_m3 += Number(row.unaccounted_gap_m3 || 0);
      current.has_production = current.has_production && row.has_production === true;
      current.has_consumption = current.has_consumption && row.has_consumption === true;
      grouped.set(month, current);
    }
    return Array.from(grouped.values()).sort((a, b) => b.period_date.localeCompare(a.period_date)).slice(0, 12);
  }, [rows]);

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;

  return <div className="space-y-6" dir="rtl">
    <div>
      <h1 className="text-2xl md:text-3xl font-bold flex items-center gap-2"><BarChart3 className="w-6 h-6"/>تحليل الفاقد وميزان المياه</h1>
      <p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p>
    </div>
    {loading ? <div className="rounded-xl border bg-white p-8 text-center text-neutral-500">جاري تحميل القياسات...</div> : failed ?
      <p role="alert" className="text-error-700">تعذر تحميل قياسات ميزان المياه.</p> :
      <><h2 className="font-semibold">ميزان الشهر الحالي</h2><div className="grid md:grid-cols-4 gap-4">
        <Metric title="الإنتاج المقاس (P)" value={showMetric(balance?.id === currentProject.id ? balance.production : null)} unit="م³"/>
        <Metric title="الاستهلاك المسجل (C)" value={showMetric(balance?.id === currentProject.id ? balance.consumption : null)} unit="م³"/>
        <Metric title="فجوة الميزان المائي (P - C - ΔS)" value={showMetric(balance?.id === currentProject.id ? balance.gap : null)} unit="م³ · الشهر الحالي"/>
        <Metric title="تغيّر الخزانات (ΔS)" value={showMetric(balance?.id === currentProject.id ? balance.delta : null)} unit="م³ · الشهر الحالي"/>
      </div>
      <div className="rounded-xl border bg-white overflow-hidden">
        <div className="p-4 border-b font-semibold">السجل الشهري المبني على القياسات الفعلية</div>
        {monthlyRows.length===0?<div className="p-8 text-center text-neutral-500">لا توجد قياسات إنتاج واستهلاك قابلة للعرض بعد.</div>:<table className="w-full text-sm"><thead className="bg-neutral-50"><tr><th className="p-3 text-right">الفترة</th><th className="p-3 text-right">الإنتاج</th><th className="p-3 text-right">الاستهلاك</th><th className="p-3 text-right">فجوة الميزان</th><th className="p-3 text-right">التغطية</th></tr></thead><tbody>{monthlyRows.map((r)=><tr key={r.period_date} className="border-t"><td className="p-3">{r.period_date}</td><td className="p-3">{r.has_production ? formatNumber(Number(r.production_m3||0)) : '—'}</td><td className="p-3">{r.has_consumption ? formatNumber(Number(r.recorded_consumption_m3||0)) : '—'}</td><td className="p-3">{r.has_production && r.has_consumption ? formatNumber(Number(r.unaccounted_gap_m3||0))+' م³' : '—'}</td><td className="p-3">{r.has_production && r.has_consumption ? 'متطابقة' : 'بيانات قياس ناقصة'}</td></tr>)}</tbody></table>}
      </div>
      </>
    }
  </div>;
}

function Metric({title,value,unit}:{title:string;value:string;unit:string}) {
  return <div className="rounded-xl border bg-white p-5"><div className="text-sm text-neutral-500">{title}</div><div className="text-2xl font-bold mt-2">{value} <span className="text-sm font-normal text-neutral-500">{unit}</span></div></div>;
}