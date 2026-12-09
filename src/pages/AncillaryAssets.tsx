import { useCallback, useEffect, useState } from 'react';
import { Plus } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { Modal } from '@/components/ui/Modal';
import { Badge } from '@/components/ui/Badge';
import { formatCurrency } from '@/lib/utils';
import type { Asset } from '@/types';

const categories: Record<string,string> = {
  generator:'مولدة كهربائية', solar:'منظومة طاقة شمسية', electrical:'لوحة تحكم كهربائية',
  valve:'صمام / محبس', pipe:'خط أنابيب رئيسي', other:'أخرى',
};
const assetStatusLabels: Record<string,string> = {
  operational: 'يعمل', needs_repair: 'يحتاج صيانة', out_of_service: 'خارج الخدمة', retired:'متقاعد',
};
const assetCategoryLabels: Record<string,string> = {...categories,pump:'مضخة',meter:'عداد'};
const statusColor = (status:string) => status;
export function AncillaryAssets({projectId,canCreate}:{projectId:string;canCreate:boolean}) {
  const [assets,setAssets]=useState<Asset[]>([]);
  const [form,setForm]=useState<Record<string,string>>({});
  const [show,setShow]=useState(false);
  const [saving,setSaving]=useState(false);
  const [error,setError]=useState('');
  const load=useCallback(async ()=>{
    const {data,error:failure}=await supabase.from('assets').select('*').eq('project_id',projectId).order('asset_code');
    if(failure) setError('تعذر تحميل الأصول المساندة');
    else setAssets(data ?? []);
  },[projectId]);
  useEffect(()=>{ void load(); },[load]);
  const createAsset=async(projectId: string, formSnapshot: Record<string,string>)=>{
    if(!projectId||!formSnapshot.name_ar?.trim())throw new Error('اسم الأصل مطلوب');
    const {error:e}=await supabase.rpc('mizan_register_asset',{
      p_project_id:projectId,p_name_ar:formSnapshot.name_ar,p_category:formSnapshot.category||null,p_type:formSnapshot.type||null,
      p_manufacturer:formSnapshot.manufacturer||null,p_model:formSnapshot.model||null,p_serial_number:formSnapshot.serial_number||null,
      p_status:formSnapshot.status||'operational',p_purchase_cost:formSnapshot.purchase_cost?Number(formSnapshot.purchase_cost):null,
      p_expected_lifespan_years:formSnapshot.expected_lifespan_years?Number(formSnapshot.expected_lifespan_years):null,
      p_purchase_date:formSnapshot.purchase_date||null,p_installation_date:formSnapshot.installation_date||null
    });
    if(e)throw e;
  };


  const save=async()=>{
    if(saving||!canCreate)return;
    setSaving(true);setError('');
    try { await createAsset(projectId,{...form}); setShow(false); await load(); }
    catch { setError('تعذر حفظ الأصل. تحقق من البيانات المدخلة.'); }
    finally { setSaving(false); }
  };
  return <div className="space-y-4">
    {error&&<p role="alert">{error}</p>}
        <div className="space-y-3">{canCreate && <div className="flex justify-end"><button className="btn-primary" onClick={()=>(setForm({}),setShow(true))}><Plus size={18}/> إضافة أصل مساند</button></div>}<div className="card overflow-x-auto"><table className="w-full text-sm"><thead><tr className="text-right text-xs text-neutral-400 bg-neutral-50 border-b"><th className="px-4 py-3">الرمز</th><th className="px-4 py-3">الأصل</th><th className="px-4 py-3">التصنيف</th><th className="px-4 py-3">الحالة</th><th className="px-4 py-3">التكلفة</th></tr></thead><tbody className="divide-y">{assets.map(a=><tr key={a.id}><td className="px-4 py-3 font-semibold">{a.asset_code}</td><td className="px-4 py-3">{a.name_ar}</td><td className="px-4 py-3">{assetCategoryLabels[a.category || '']||'—'}</td><td className="px-4 py-3"><Badge status={a.status} label={assetStatusLabels[a.status]||'غير محددة'}/></td><td className="px-4 py-3">{a.purchase_cost?formatCurrency(a.purchase_cost):'—'}</td></tr>)}</tbody></table></div></div>
    <Modal open={show} onClose={()=>setShow(false)} title="إضافة أصل مساند">
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div><label className="label-field">رمز الأصل</label><div className="input-field bg-neutral-50 text-neutral-400">يُولّد تلقائياً</div></div>
        <div><label className="label-field">الاسم *</label><input className="input-field" value={form.name_ar||''} onChange={e=>setForm({...form,name_ar:e.target.value})}/></div>
        <div><label className="label-field">التصنيف</label><select className="input-field" value={form.category||''} onChange={e=>setForm({...form,category:e.target.value})}><option value="">—</option>{Object.entries(categories).map(([id,label])=><option key={id} value={id}>{label}</option>)}</select></div>
        <div><label className="label-field">النوع</label><input className="input-field" value={form.type||''} onChange={e=>setForm({...form,type:e.target.value})}/></div>
        <div><label className="label-field">المصنع</label><input className="input-field" value={form.manufacturer||''} onChange={e=>setForm({...form,manufacturer:e.target.value})}/></div>
        <div><label className="label-field">الموديل</label><input className="input-field" value={form.model||''} onChange={e=>setForm({...form,model:e.target.value})}/></div>
        <div><label className="label-field">الرقم التسلسلي</label><input className="input-field" value={form.serial_number||''} onChange={e=>setForm({...form,serial_number:e.target.value})}/></div>
        <div><label className="label-field">الحالة</label><select className="input-field" value={form.status||'operational'} onChange={e=>setForm({...form,status:e.target.value})}><option value="operational">يعمل</option><option value="needs_repair">يحتاج صيانة</option><option value="out_of_service">خارج الخدمة</option><option value="retired">متقاعد</option></select></div>
        <div><label className="label-field">التكلفة</label><input type="number" className="input-field" value={form.purchase_cost||''} onChange={e=>setForm({...form,purchase_cost:e.target.value})}/></div>
        <div><label className="label-field">العمر المتوقع (سنوات)</label><input type="number" className="input-field" value={form.expected_lifespan_years||''} onChange={e=>setForm({...form,expected_lifespan_years:e.target.value})}/></div>
        <div><label className="label-field">تاريخ الشراء</label><input dir="ltr" lang="en-US" type="date" className="input-field" value={form.purchase_date||''} onChange={e=>setForm({...form,purchase_date:e.target.value})}/></div>
        <div><label className="label-field">تاريخ التركيب</label><input dir="ltr" lang="en-US" type="date" className="input-field" value={form.installation_date||''} onChange={e=>setForm({...form,installation_date:e.target.value})}/></div>
      </div>
      <button className="btn-primary mt-4" onClick={()=>void save()} disabled={saving || !form.name_ar?.trim()}>حفظ</button>
    </Modal>
  </div>;
}
