import { ProjectBaseline } from '@/components/ProjectBaseline';
import { FieldError, toArabicError } from '@/lib/arabic-error';
import { matchesPortfolioScope } from '@/lib/governed-report';
import { getExclusiveDateEnd, getYemenBusinessDate } from '@/lib/report-utils';
import { capacityForPeriod, capacityLabel, declaredCapacity, metric, showMetric, type SupervisoryRow } from '@/lib/supervisory-reports';
import { suggestEnglishProjectName, taizDistrictNames } from '@/lib/taiz-districts';
import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { Modal } from '@/components/ui/Modal';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { formatNumber, formatDate, displayLabel, projectStatusLabels } from '@/lib/utils';
import { Plus, Building2, MapPin, Users, Droplets, Calendar, Check, UserCheck, Copy, AlertCircle, KeyRound } from 'lucide-react';

interface CreatedCredential {
  role: string;
  role_label?: string;
  full_name: string;
  email: string;
  password?: string;
  status?: 'pending_claim' | 'failed';
  onboarding_token?: string;
  must_change_password?: boolean;
}

export function ProjectsPage({ onOpenProject }: { onOpenProject: () => void }) {
  const { projects, setCurrentProjectId, currentProject, refreshProjects } = useProject();
  const { profile } = useAuth();
  const canCreateSubtenant = profile?.role === 'central_governance';
  const [historyId, setHistoryId] = useState<string | null>(null);
  const historyProject = canCreateSubtenant && projects.find(p => p.id === historyId);
  const today = getYemenBusinessDate();
  const [portfolio, setPortfolio] = useState<SupervisoryRow[] | null>(null);
  useEffect(() => {
    if (!canCreateSubtenant) return;
    let active = true;
    setPortfolio(null);
    const until = getExclusiveDateEnd(today);
    void supabase.rpc('mizan_central_supervisory_report', {p_period_start:today,p_period_end:until})
      .then(({data,error}) => {
        if (active) setPortfolio(!error && matchesPortfolioScope(data, projects, today, until) ? data : null);
      });
    return () => { active=false; };
  }, [canCreateSubtenant,projects,today,profile?.id]);
  const totalDesign = projects.every(p => declaredCapacity(p.design_capacity) !== null)
    ? projects.reduce((sum,p) => sum+p.design_capacity,0) : null;
  const openFaults = portfolio && portfolio.length > 0 && portfolio.every(row=>metric(row.operation.open_fault_count) !== null)
    ? portfolio.reduce((sum,row)=>sum+(metric(row.operation.open_fault_count) ?? 0),0) : null;
  const [districts, setDistricts] = useState<{id:string;name_ar:string}[]>([]);
  const [englishEdited, setEnglishEdited] = useState(false);
  useEffect(() => {
    if (!canCreateSubtenant) return;
    let active = true;
    void supabase.from('districts').select('id,name_ar,regions!inner(name_ar,code)')
      .in('name_ar', [...taizDistrictNames]).or('code.eq.TAIZ,name_ar.in.(تعز,محافظة تعز)', { referencedTable:'regions' })
      .order('id').then(({data}) => {
        if (active) setDistricts(taizDistrictNames.flatMap(name => {
          const district = data?.find(row => row.name_ar === name);
          return district ? [district] : [];
        }));
      });
    return () => { active = false; };
  }, [canCreateSubtenant]);
  const [showForm, setShowForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [createdCreds, setCreatedCreds] = useState<CreatedCredential[] | null>(null);
  const [createdProjectName, setCreatedProjectName] = useState('');
  const [copiedIdx, setCopiedIdx] = useState<number | null>(null);
  const [form, setForm] = useState({
    name_ar: '', name_en: '', funding_source: '',
    donor: '', funding_currency: '', funding_amount: '', beneficiary_count: '',
    design_capacity: '', district_id: '', address: '', established_date: '',
    manager_name: '', manager_email: '',
    reader_name: '', reader_email: '',
    collector_name: '', collector_email: '',
    operations_name: '', operations_email: '',
  });

  const handleSave = async () => {
    if (!form.name_ar.trim() || !districts.some(d => d.id === form.district_id)
      || !Number.isFinite(Number(form.design_capacity)) || Number(form.design_capacity) <= 0) {
      setError('أدخل اسم المشروع واختر مديرية تعز وحدد طاقة تصميمية أكبر من صفر.');
      return;
    }
    const users = [
      { role: 'project_manager', full_name: form.manager_name.trim(), email: form.manager_email.trim().toLowerCase(), label: 'مدير المشروع' },
      { role: 'meter_reader', full_name: form.reader_name.trim(), email: form.reader_email.trim().toLowerCase(), label: 'قارئ العدادات' },
      { role: 'collection_officer', full_name: form.collector_name.trim(), email: form.collector_email.trim().toLowerCase(), label: 'المحصل' },
      { role: 'operations_maintenance', full_name: form.operations_name.trim(), email: form.operations_email.trim().toLowerCase(), label: 'مسؤول التشغيل والصيانة' },
    ];
    if (users.some((u) => !u.full_name || !u.email)) {
      setError('يجب إدخال اسم وبريد إلكتروني لكل من المستخدمين الأربعة.');
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const { data: setup, error: setupError } = await supabase.rpc('mizan_provision_taiz_subtenant', {
        p_tenant_name_ar: form.name_ar.trim(),
        p_tenant_name_en: form.name_en.trim() || null,
        p_project_name_ar: form.name_ar.trim(),
        p_project_name_en: form.name_en.trim() || null,
        p_timezone: 'Asia/Aden',
        p_funding_source: form.funding_source.trim() || null,
        p_funding_amount: form.funding_amount ? Number(form.funding_amount) : null,
        p_funding_currency: form.funding_currency.trim() || null,
        p_donor: form.donor.trim() || null,
        p_beneficiary_count: form.beneficiary_count ? Number(form.beneficiary_count) : 0,
        p_design_capacity: form.design_capacity ? Number(form.design_capacity) : 0,
        p_address: form.address.trim() || null,
        p_established_date: form.established_date || null,
        p_district_id: form.district_id,
        p_users: users.map(({ role, full_name, email }) => ({ role, full_name, email })),
      });

      if (setupError || !setup) {
        throw setupError || new FieldError('فشل إنشاء المستأجر والمشروع والحسابات.');
      }

      const credentials: CreatedCredential[] = (setup?.user_slots || []).map((slot: any) => ({
        role: slot.role,
        role_label: users.find((u) => u.role === slot.role)?.label || slot.role,
        full_name: slot.full_name,
        email: slot.email,
        onboarding_token: slot.onboarding_token,
        status: 'pending_claim',
        must_change_password: true,
      }));

      setCreatedCreds(credentials);
      refreshProjects();
      setCreatedProjectName(form.name_ar);
      setShowForm(false);
      setEnglishEdited(false);
      setForm({name_ar:'',name_en:'',funding_source:'',funding_currency:'',funding_amount:'',donor:'',beneficiary_count:'',design_capacity:'',district_id:'',address:'',established_date:'',manager_name:'',manager_email:'',reader_name:'',reader_email:'',collector_name:'',collector_email:'',operations_name:'',operations_email:''});
    } catch (err) {
      setError(toArabicError(err));
    } finally {
      setSaving(false);
    }
  };
  const copyCredential = (cred: CreatedCredential, idx: number) => {
    const text = `الدور: ${cred.role_label || cred.role}\nالاسم: ${cred.full_name}\nالبريد: ${cred.email}\nرمز التهيئة: ${cred.onboarding_token}\nالمشروع: ${createdProjectName}`;
    navigator.clipboard.writeText(text);
    setCopiedIdx(idx);
    setTimeout(() => setCopiedIdx(null), 2000);
  };

  const copyAll = () => {
    if (!createdCreds) return;
    const text = createdCreds.map(c =>
      `--- ${c.role_label || c.role} ---\nالاسم: ${c.full_name}\nالبريد: ${c.email}\nرمز التهيئة: ${c.onboarding_token}\n`
    ).join('\n');
    navigator.clipboard.writeText(text);
    setCopiedIdx(-1);
    setTimeout(() => setCopiedIdx(null), 2000);
  };

  return (
    <div className="space-y-6 animate-fade-in">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-neutral-900">إدارة المشاريع</h1>
          <p className="text-sm text-neutral-500 mt-1">{formatNumber(projects.length)} مشروع مسجل</p>
        </div>
        {canCreateSubtenant && <button onClick={() => setShowForm(true)} className="btn-primary">
          <Plus size={18} /> إنشاء مستأجر فرعي ومشروع
        </button>}
      </div>

      {projects.length === 0 ? (
        <div className="card">
          <EmptyState
            icon={Building2}
            title="لا توجد مشاريع بعد"
            description={canCreateSubtenant ? "أنشئ مستأجراً فرعياً ومشروع مياه. سيتم إنشاء 4 حسابات (مدير مشروع، قارئ عدادات، محصل، ومسؤول التشغيل والصيانة) عبر رموز تهيئة تظهر مرة واحدة." : "هذا هو المشروع المخصص لمستأجرك الفرعي."}
            action={canCreateSubtenant ? { label: 'إنشاء مستأجر فرعي ومشروع', onClick: () => setShowForm(true) } : undefined}
          />
        </div>
      ) : canCreateSubtenant ? (
        <section className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-4">
            <div className="card p-4">المشاريع النشطة <strong>{formatNumber(projects.filter(p => p.status === 'active').length)}</strong></div>
            <div className="card p-4">المديريات الممثلة <strong>{formatNumber(new Set(projects.map(p => p.district_id).filter(Boolean)).size)}</strong></div>
            <div className="card p-4">الطاقة التصميمية المسجلة <strong>{capacityLabel(totalDesign,'خط الأساس')}</strong></div>
            <div className="card p-4">الأعطال المفتوحة <strong>{showMetric(openFaults)}</strong></div>
          </div>
          <div className="card overflow-x-auto"><table className="w-full text-right text-sm">
            <thead><tr>{['المشروع','المديرية','الحالة','القدرات (م³/يوم)','أوامر الصيانة المفتوحة','فتح المشروع'].map(label => <th key={label} className="p-3">{label}</th>)}</tr></thead>
            <tbody>{projects.map(p => {
              const row = portfolio?.find(item => item.project_id === p.id);
              const values = capacityForPeriod(p.design_capacity, p.operational_capacity, 1,
                row?.days === 1 ? row.operation : undefined);
              return <tr key={p.id} className="border-t">
              <th className="p-3">{p.name_ar}</th><td>{districts.find(d => d.id === p.district_id)?.name_ar ?? 'غير محددة'}</td>
              <td><Badge status={p.status} label={displayLabel(projectStatusLabels, p.status)}/></td><td className="p-3 leading-6">
                <div>التصميمية: {capacityLabel(values.design,'خط الأساس')}</div>
                <div>التشغيلية: {capacityLabel(values.operational,'المسجلة حالياً')}</div>
                <div>الفعلية: {capacityLabel(values.actual,today + ' بتوقيت عدن')}</div>
              </td><td>{showMetric(metric(row?.operation.open_maintenance_count))}</td>
              <td><button className="btn-secondary" onClick={() => { setCurrentProjectId(p.id); onOpenProject(); }}>فتح {p.name_ar}</button>
                <button type="button" className="btn-secondary" onClick={() => setHistoryId(p.id)}
                  aria-label={'خط الأساس والمتابعة · ' + p.name_ar}>خط الأساس والمتابعة</button>
              </td>
            </tr>; })}</tbody>
          </table></div>
        </section>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {projects.map((p) => (
            <div
              key={p.id}
              onClick={() => setCurrentProjectId(p.id)}
              className={`card-hover p-5 cursor-pointer ${currentProject?.id === p.id ? 'ring-2 ring-primary-500' : ''}`}
            >
              <div className="flex items-start justify-between mb-3">
                <div className="p-2.5 rounded-xl bg-primary-50 text-primary-700">
                  <Building2 size={24} />
                </div>
                <Badge status={p.status} label={displayLabel(projectStatusLabels, p.status)} />
              </div>
              <h3 className="font-bold text-lg text-neutral-900 mb-1">{p.name_ar}</h3>
              {p.name_en && <p className="text-xs text-neutral-400 mb-3">{p.name_en}</p>}
              <div className="space-y-2 text-sm">
                {p.address && (
                  <div className="flex items-center gap-2 text-neutral-600">
                    <MapPin size={14} className="text-neutral-400" /> {p.address}
                  </div>
                )}
                <div className="flex items-center gap-2 text-neutral-600">
                  <Users size={14} className="text-neutral-400" /> المستفيدون: {formatNumber(p.beneficiary_count)}
                </div>
                <div className="flex items-center gap-2 text-neutral-600">
                  <Droplets size={14} className="text-neutral-400" /> الطاقة التشغيلية: {capacityLabel(declaredCapacity(p.operational_capacity), "المسجلة حالياً")}
                </div>
                {p.established_date && (
                  <div className="flex items-center gap-2 text-neutral-600">
                    <Calendar size={14} className="text-neutral-400" /> {formatDate(p.established_date)}
                  </div>
                )}
              </div>
              {currentProject?.id === p.id && (
                <div className="mt-3 flex items-center gap-1 text-primary-600 text-xs font-medium">
                  <Check size={14} /> المشروع الحالي
                </div>
              )}
            </div>
          ))}
        </div>
      )}

      {historyProject && <Modal open title={'خط الأساس والمتابعة · ' + historyProject.name_ar}
        onClose={() => setHistoryId(null)} size="lg">
        <ProjectBaseline key={JSON.stringify([profile?.id, historyProject.id])} project={historyProject}
          today={today} row={portfolio?.find(row => row.project_id === historyProject.id)} />
      </Modal>}

      <Modal open={showForm} onClose={() => setShowForm(false)} title="إنشاء مستأجر فرعي ومشروع مع 4 حسابات مستخدمين" size="lg">

        {error && (
          <div role="alert" className="flex items-center gap-2 px-4 py-3 rounded-xl bg-error-50 text-error-700 text-sm mb-4 animate-fade-in">
            <AlertCircle size={18} className="shrink-0" />
            <span>{error}</span>
          </div>
        )}

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label htmlFor="project-name_ar" className="label-field">اسم المشروع (عربي) *</label>
            <input id="project-name_ar" className="input-field" value={form.name_ar} onChange={(e) => setForm({ ...form, name_ar: e.target.value, name_en: englishEdited ? form.name_en : suggestEnglishProjectName(e.target.value) })} placeholder="مثال: مشروع مياه الخالد" />
          </div>
          <div>
            <label htmlFor="project-name_en" className="label-field">الاسم (إنجليزي)</label>
            <input id="project-name_en" className="input-field" value={form.name_en} onChange={(e) => { setEnglishEdited(true); setForm({ ...form, name_en: e.target.value }); }} placeholder="Al-Khalid Water Project" />
          </div>
          <div>
            <label htmlFor="project-beneficiary_count" className="label-field">عدد المستفيدين</label>
            <input id="project-beneficiary_count" type="number" className="input-field" value={form.beneficiary_count} onChange={(e) => setForm({ ...form, beneficiary_count: e.target.value })} placeholder="3500" />
          </div>
          <div>
            <label htmlFor="project-funding_source" className="label-field">مصدر التمويل</label>
            <input id="project-funding_source" className="input-field" value={form.funding_source} onChange={(e) => setForm({ ...form, funding_source: e.target.value })} placeholder="منحة إنسانية" />
          </div>
          <div>
            <label htmlFor="project-funding_amount" className="label-field">مبلغ التمويل</label>
            <input id="project-funding_amount" type="number" min="0" className="input-field" value={form.funding_amount} onChange={(e) => setForm({ ...form, funding_amount: e.target.value })} placeholder="100000" />
          </div>
          <div>
            <label htmlFor="project-funding_currency" className="label-field">عملة التمويل</label>
            <input id="project-funding_currency" className="input-field" value={form.funding_currency} onChange={(e) => setForm({ ...form, funding_currency: e.target.value })} placeholder="USD" />
          </div>
          <div>
            <label htmlFor="project-donor" className="label-field">الجهة الداعمة</label>
            <input id="project-donor" className="input-field" value={form.donor} onChange={(e) => setForm({ ...form, donor: e.target.value })} placeholder="UNICEF" />
          </div>
          <div>
            <label htmlFor="project-design_capacity" className="label-field">الطاقة التصميمية (م³/يوم) *</label>
            <input id="project-design_capacity" type="number" min="0" step="any" required className="input-field" value={form.design_capacity} onChange={(e) => setForm({ ...form, design_capacity: e.target.value })} placeholder="500" />
          </div>
          <label className="label-field">اسم المديرية *
            <select className="input-field" required value={form.district_id} onChange={event => setForm({...form, district_id:event.target.value})}>
              <option value="">اختر مديرية</option>
              {districts.map(district => <option key={district.id} value={district.id}>{district.name_ar}</option>)}
            </select>
          </label>
          <div className="md:col-span-2">
            <label htmlFor="project-address" className="label-field">العنوان</label>
            <input id="project-address" className="input-field" value={form.address} onChange={(e) => setForm({ ...form, address: e.target.value })} placeholder="تعز - مديرية الخالد" />
          </div>
          <div>
            <label htmlFor="project-established_date" className="label-field">تاريخ الإنشاء</label>
            <input id="project-established_date" dir="ltr" lang="en-US" type="date" className="input-field" value={form.established_date} onChange={(e) => setForm({ ...form, established_date: e.target.value })} />
          </div>
        </div>

        {/* User accounts section */}
        <div className="mt-6 pt-6 border-t border-neutral-200">
          <h3 className="font-bold text-neutral-800 mb-1">حسابات المستخدمين</h3>
          <p className="text-xs text-neutral-500 mb-4">سيتم إنشاء خانات التهيئة فقط. الحساب الفعلي ينشئه المستخدم بنفسه عبر صفحة التهيئة باستخدام بريده وكلمة المرور التي يختارها.</p>

          <div className="space-y-4">
            {/* Manager */}
            <div className="rounded-xl border border-neutral-200 p-4">
              <div className="flex items-center gap-2 mb-3">
                <div className="p-1.5 rounded-lg bg-primary-50 text-primary-700"><UserCheck size={16} /></div>
                <span className="text-sm font-semibold text-neutral-800">مدير المشروع</span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                <input aria-label="الاسم الكامل · مدير المشروع" className="input-field" placeholder="الاسم الكامل" value={form.manager_name} onChange={(e) => setForm({ ...form, manager_name: e.target.value })} />
                <input aria-label="البريد الإلكتروني · مدير المشروع" type="email" className="input-field" placeholder="البريد الإلكتروني *" value={form.manager_email} onChange={(e) => setForm({ ...form, manager_email: e.target.value })} />
              </div>
            </div>

            {/* Reader */}
            <div className="rounded-xl border border-neutral-200 p-4">
              <div className="flex items-center gap-2 mb-3">
                <div className="p-1.5 rounded-lg bg-accent-50 text-accent-700"><UserCheck size={16} /></div>
                <span className="text-sm font-semibold text-neutral-800">قارئ العدادات</span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                <input aria-label="الاسم الكامل · قارئ العدادات" className="input-field" placeholder="الاسم الكامل" value={form.reader_name} onChange={(e) => setForm({ ...form, reader_name: e.target.value })} />
                <input aria-label="البريد الإلكتروني · قارئ العدادات" type="email" className="input-field" placeholder="البريد الإلكتروني *" value={form.reader_email} onChange={(e) => setForm({ ...form, reader_email: e.target.value })} />
              </div>
            </div>

            {/* Collector */}
            <div className="rounded-xl border border-neutral-200 p-4">
              <div className="flex items-center gap-2 mb-3">
                <div className="p-1.5 rounded-lg bg-success-50 text-success-700"><UserCheck size={16} /></div>
                <span className="text-sm font-semibold text-neutral-800">المحصل</span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                <input aria-label="الاسم الكامل · المحصل" className="input-field" placeholder="الاسم الكامل" value={form.collector_name} onChange={(e) => setForm({ ...form, collector_name: e.target.value })} />
                <input aria-label="البريد الإلكتروني · المحصل" type="email" className="input-field" placeholder="البريد الإلكتروني *" value={form.collector_email} onChange={(e) => setForm({ ...form, collector_email: e.target.value })} />
              </div>
            </div>
            {/* Operations & Maintenance */}
            <div className="rounded-xl border border-neutral-200 p-4">
              <div className="flex items-center gap-2 mb-3">
                <div className="p-1.5 rounded-lg bg-warning-50 text-warning-700"><UserCheck size={16} /></div>
                <span className="text-sm font-semibold text-neutral-800">مسؤول التشغيل والصيانة</span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                <input aria-label="الاسم الكامل · مسؤول التشغيل والصيانة" className="input-field" placeholder="الاسم الكامل" value={form.operations_name} onChange={(e) => setForm({ ...form, operations_name: e.target.value })} />
                <input aria-label="البريد الإلكتروني · مسؤول التشغيل والصيانة" type="email" className="input-field" placeholder="البريد الإلكتروني *" value={form.operations_email} onChange={(e) => setForm({ ...form, operations_email: e.target.value })} />
              </div>
            </div>
          </div>
        </div>

        <div className="flex gap-3 mt-6">
          <button onClick={() => setShowForm(false)} className="btn-secondary flex-1">إلغاء</button>
          <button onClick={handleSave} disabled={saving || !form.name_ar.trim()} className="btn-primary flex-1">
            {saving ? 'جاري الإنشاء...' : 'إنشاء المشروع والحسابات'}
          </button>
        </div>
      </Modal>

      {/* Credentials Display Modal */}
      {createdCreds && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-neutral-900/60 p-4 animate-fade-in">
          <div className="bg-white rounded-2xl shadow-2xl max-w-2xl w-full max-h-[90vh] overflow-y-auto animate-scale-in">
            <div className="px-6 py-5 border-b border-neutral-200">
              <div className="flex items-center gap-3">
                <div className="p-2 rounded-xl bg-success-100 text-success-600"><KeyRound size={24} /></div>
                <div>
                  <h2 className="text-xl font-bold text-neutral-900">تم إنشاء المشروع بنجاح</h2>
                  <p className="text-sm text-neutral-500">احفظ بيانات الحسابات التالية وسلّمها للمستخدمين</p>
                </div>
              </div>
            </div>

            <div className="p-6 space-y-4">
              <div className="rounded-xl bg-warning-50 px-4 py-3 text-sm text-warning-700 flex items-center gap-2">
                <AlertCircle size={18} className="shrink-0" />
                <span>هذه رموز تهيئة لمرة واحدة/لفترة محدودة. سلّم كل رمز للمستخدم المقصود فقط؛ المستخدم يحدد كلمة المرور بنفسه.</span>
              </div>

              {createdCreds.map((cred, idx) => (
                <div key={idx} className="rounded-xl border border-neutral-200 p-4">
                  <div className="flex items-center justify-between mb-3">
                    <div className="flex items-center gap-2">
                      <span className={`px-2.5 py-1 rounded-lg text-xs font-bold ${
                        cred.role === 'tenant_manager' ? 'bg-primary-100 text-primary-700' :
                        cred.role === 'meter_reader' ? 'bg-accent-100 text-accent-700' :
                        'bg-success-100 text-success-700'
                      }`}>{cred.role_label}</span>
                    </div>
                    <button
                      onClick={() => copyCredential(cred, idx)}
                      className="flex items-center gap-1 text-xs text-primary-600 font-medium hover:text-primary-700 transition-smooth"
                    >
                      {copiedIdx === idx ? <Check size={14} /> : <Copy size={14} />}
                      {copiedIdx === idx ? 'تم النسخ' : 'نسخ'}
                    </button>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-sm">
                    <div>
                      <span className="text-neutral-400 text-xs">الاسم</span>
                      <p className="font-medium text-neutral-800">{cred.full_name}</p>
                    </div>
                    <div>
                      <span className="text-neutral-400 text-xs">البريد الإلكتروني</span>
                      <p className="font-medium text-neutral-800" dir="ltr" style={{ textAlign: 'right' }}>{cred.email}</p>
                    </div>
                    <div>
                      <span className="text-neutral-400 text-xs">رمز التهيئة</span>
                      <p className="font-bold text-primary-700 font-mono break-all" dir="ltr" style={{ textAlign: 'right' }}>{cred.onboarding_token}</p>
                    
                    </div>
                  </div>
                </div>
              ))}

              <button onClick={copyAll} className="w-full flex items-center justify-center gap-2 px-4 py-3 rounded-xl bg-neutral-100 text-neutral-700 font-medium hover:bg-neutral-200 transition-smooth text-sm">
                {copiedIdx === -1 ? <Check size={18} /> : <Copy size={18} />}
                {copiedIdx === -1 ? 'تم نسخ الكل' : 'نسخ جميع البيانات'}
              </button>
            </div>

            <div className="px-6 py-4 border-t border-neutral-200 flex justify-end">
              <button onClick={() => setCreatedCreds(null)} className="btn-primary">
                تم، إغلاق
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
