import { useState } from 'react';
import { showMetric } from '@/lib/supervisory-reports';

export function DashboardMetricChart({title,unit,metrics}: {
  title:string; unit:string; metrics:{ label:string; value:number|null }[];
}) {
  const [selected,setSelected] = useState(0);
  const focused = metrics[selected];
  const max = Math.max(1,...metrics.map(item=>Math.abs(item.value ?? 0)));
  return <section className="card p-4">
    <h2 className="mb-3 font-bold">{title}</h2>
    <ul className="space-y-2">{metrics.map((item,index)=><li key={item.label}>
      <button type="button" aria-pressed={selected===index} onClick={()=>setSelected(index)} className="w-full rounded p-2 text-right hover:bg-primary-50 focus-visible:outline">
        <span className="flex justify-between gap-2"><span>{item.label}</span><b>{showMetric(item.value,unit)}</b></span>
        {item.value !== null && <span aria-hidden="true" className="mt-1 block h-2 rounded bg-neutral-100">
          <span className={`block h-full rounded ${item.value < 0 ? 'bg-error-600' : 'bg-primary-600'}`} style={{width:`${Math.abs(item.value)/max*100}%`}}/>
        </span>}
      </button>
    </li>)}</ul>
    <p aria-live="polite" className="mt-2 border-t pt-2 text-sm">{focused.label} · {showMetric(focused.value,unit)}</p>
  </section>;
}
