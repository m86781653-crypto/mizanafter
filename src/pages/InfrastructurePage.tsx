import { parseAdenLocalTime } from '@/lib/report-utils';
import { toArabicError } from '@/lib/arabic-error';
import { WaterProductionPage } from './WaterProductionPage';
import { AncillaryAssets } from './AncillaryAssets';
import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import { useProject } from '@/context/ProjectContext';
import { Modal } from '@/components/ui/Modal';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import { formatDateTime, formatNumber } from '@/lib/utils';
import { Plus, Droplets, Activity, Database, Gauge, Cpu } from 'lucide-react';
import type { Well, Pump, Tank } from '@/types';

type Tab = 'wells' | 'pumps' | 'tanks' | 'production' | 'assets';

export function InfrastructurePage() {
  const { currentProject } = useProject();
  const { profile } = useAuth();
  const canRecordLevel = profile?.role === 'project_manager' || profile?.role === 'operations_maintenance';
  const [selectedTank, setSelectedTank] = useState<Tank | null>(null);
  const [measurement, setMeasurement] = useState({ method: 'volume', value: '', observed: '', notes: '', id: '' });
  const [calibrationHeight, setCalibrationHeight] = useState('');
  const [levelHistory, setLevelHistory] = useState<{ id: string; observed_at: string; volume_m3: number }[]>([]);
  const [tab, setTab] = useState<Tab>(profile?.role === 'operations_maintenance' ? 'production' : 'wells');
  const [wells, setWells] = useState<Well[]>([]);
  const [pumps, setPumps] = useState<Pump[]>([]);
  const [tanks, setTanks] = useState<Tank[]>([]);
  const [showForm, setShowForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState<Record<string, string>>({});
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [formError, setFormError] = useState<string | null>(null);

  const loadGeneration = useRef(0);
  const mountedRef = useRef(false);
  const activeProjectId = useRef(currentProject?.id);
  const writeSequence = useRef<Record<string, number>>({});
  const beginWrite = (key: string, projectId: string | undefined) => {
    const token = (writeSequence.current[key] || 0) + 1;
    writeSequence.current[key] = token;
    return () => mountedRef.current && activeProjectId.current === projectId && writeSequence.current[key] === token;
  };
  useLayoutEffect(() => {
    const projectId = currentProject?.id;
    if (activeProjectId.current === projectId) return;
    activeProjectId.current = projectId;
    Object.keys(writeSequence.current).forEach((key) => { writeSequence.current[key] += 1; });
    loadGeneration.current += 1;
    setWells([]);
    setPumps([]);
    setTanks([]);
    setSelectedTank(null);
    setSaving(false);
    setShowForm(false);
    setForm({});
    setFormError(null);
    setLoading(Boolean(projectId));
    setError(null);
  }, [currentProject?.id]);

  const fetchData = useCallback(async () => {
    const pid=currentProject?.id;
    if(!mountedRef.current||activeProjectId.current!==pid)return;
    const requestId=++loadGeneration.current;
    const isCurrent=()=>mountedRef.current&&requestId===loadGeneration.current&&activeProjectId.current===pid;
    if(!pid){setWells([]);setPumps([]);setTanks([]);setLoading(false);setError(null);return;}
    setLoading(true);setError(null);
    try {
      const [w,p,t]=await Promise.all([
        supabase.from('wells').select('*').eq('project_id',pid).order('code'),
        supabase.from('pumps').select('*').eq('project_id',pid).order('code'),
        supabase.from('tanks').select('*').eq('project_id',pid).order('code'),
      ]);
      if(!isCurrent())return;
      const wErr=w.error||p.error||t.error;
      if(wErr)throw wErr;
      setWells((w.data as Well[])||[]);
      setPumps((p.data as Pump[])||[]);
      setTanks((t.data as Tank[])||[]);
    } catch(err) {
      if(isCurrent())setError(toArabicError(err));
    } finally { if(isCurrent())setLoading(false); }
  },[currentProject?.id]);

  useEffect(()=>{
    mountedRef.current=true;
    void fetchData();
    return ()=>{mountedRef.current=false;loadGeneration.current+=1;};
  },[fetchData]);

  const openForm = () => { setForm({ status: 'operational' }); setFormError(null); setShowForm(true); };

  const openLevels = async (tank: Tank) => {
    const isCurrent = beginWrite('tankHistory', tank.project_id);
    setSelectedTank(tank);
    setCalibrationHeight(tank.full_water_height_m?.toString() ?? '');
    setMeasurement({ method: 'volume', value: '', observed: '', notes: '', id: crypto.randomUUID() });
    setLevelHistory([]);
    setFormError(null);
    const { data, error: historyError } = await supabase.rpc('mizan_list_tank_level_readings', {
      p_project_id: tank.project_id, p_tank_id: tank.id, p_limit: 10,
    });
    if (!isCurrent()) return;
    if (historyError) setFormError('تعذر تحميل سجل القياسات');
    else setLevelHistory(data ?? []);
  };

  const saveCalibration = async () => {
    if (!selectedTank || profile?.role !== 'project_manager' || saving) return;
    const tank = selectedTank;
    const height = Number(calibrationHeight);
    if (!Number.isFinite(height) || height <= 0 || !tank.capacity_m3 || tank.capacity_m3 <= 0) {
      setFormError('تتطلب معايرة الارتفاع سعة خزان وارتفاع امتلاء أكبر من الصفر.');
      return;
    }
    const isCurrent = beginWrite('tankCalibration', tank.project_id);
    setSaving(true);
    setFormError(null);
    try {
      const { data, error: calibrationError } = await supabase.from('tanks').update({ full_water_height_m: height })
        .eq('id', tank.id).eq('project_id', tank.project_id).select().single();
      if (calibrationError || !data) throw calibrationError;
      if (isCurrent()) {
        setSelectedTank(data as Tank);
        setTanks(previous => previous.map(item => item.id === tank.id ? data as Tank : item));
      }
    } catch {
      if (isCurrent()) setFormError('تعذر حفظ معايرة الخزان.');
    } finally {
      if (isCurrent()) setSaving(false);
    }
  };

  const recordLevel = async () => {
    if (!selectedTank || saving || !canRecordLevel) return;
    const tank = selectedTank;
    const value = Number(measurement.value);
    const observed = parseAdenLocalTime(measurement.observed);
    if (!measurement.value.trim() || !Number.isFinite(value) || value < 0 || !Number.isFinite(observed.getTime())) {
      setFormError('أدخل كمية موجبة أو صفراً ووقت قياس صالحاً.');
      return;
    }
    const isCurrent = beginWrite('tankCapture', tank.project_id);
    setSaving(true);
    setFormError(null);
    try {
      const { error: captureError } = await supabase.rpc('mizan_record_tank_level_reading', {
        p_project_id: tank.project_id, p_tank_id: tank.id, p_observed_at: observed.toISOString(),
        p_client_capture_id: measurement.id, p_volume_m3: measurement.method === 'volume' ? value : null,
        p_level_height_m: measurement.method === 'height' ? value : null, p_notes: measurement.notes || null,
      });
      if (captureError) throw captureError;
      if (isCurrent()) {
        await fetchData();
        if (isCurrent()) await openLevels(tank);
      }
    } catch {
      if (isCurrent()) setFormError('تعذر حفظ القراءة. تحقق من وقت القياس والسعة والمعايرة، ثم أعد المحاولة.');
    } finally {
      if (isCurrent()) setSaving(false);
    }
  };

  const handleSave = async () => {
    if (!currentProject) return;
    const pid = currentProject.id;
    const tabSnapshot = tab;
    const formSnapshot = { ...form };
    const isCurrent = beginWrite('handleSave', pid);
    setSaving(true);
    setFormError(null);
    const table = tabSnapshot === 'wells' ? 'wells' : tabSnapshot === 'pumps' ? 'pumps' : 'tanks';
    if (tabSnapshot === 'production' || tabSnapshot === 'assets') { setSaving(false); return; }
    const payload: Record<string, unknown> = { project_id: pid, status: 'operational' };
    const fields = tabSnapshot === 'wells'
      ? ['name_ar', 'depth_m', 'status', 'water_source', 'capacity_m3_h', 'operating_hours', 'water_level_m']
      : tabSnapshot === 'pumps'
      ? ['well_id', 'manufacturer', 'model', 'serial_number', 'power_kw', 'flow_rate_m3_h', 'head_m', 'status']
      : ['name_ar', 'capacity_m3', 'full_water_height_m', 'material', 'status'];

    fields.forEach((f) => {
      if (formSnapshot[f] !== undefined && formSnapshot[f] !== '') {
        const numericFields = ['depth_m', 'capacity_m3_h', 'operating_hours', 'water_level_m', 'power_kw', 'flow_rate_m3_h', 'head_m', 'capacity_m3', 'full_water_height_m'];
        if (numericFields.includes(f)) payload[f] = parseFloat(formSnapshot[f]);
        else payload[f] = formSnapshot[f];
      }
    });

    if (tabSnapshot === 'wells') payload.pump_installed = formSnapshot.pump_installed === 'true';
    if ((tabSnapshot === 'pumps' && !payload.well_id) ||
        (tabSnapshot === 'tanks' && (!formSnapshot.name_ar?.trim() || !(Number(payload.capacity_m3) > 0)))) {
      setSaving(false); setFormError('أكمل الحقول المطلوبة.'); return;
    }

    try {
      const { data, error: insertError } = await supabase.from(table).insert(payload).select().single();
      if (insertError) throw insertError;
      if (data && isCurrent()) {
        setShowForm(false);
        if (tabSnapshot === 'wells') setWells((rows) => [...rows, data as Well]);
        if (tabSnapshot === 'pumps') setPumps((rows) => [...rows, data as Pump]);
        if (tabSnapshot === 'tanks') setTanks((rows) => [...rows, data as Tank]);
      }
    } catch (err) {
      if (isCurrent()) setFormError(toArabicError(err));
    } finally {
      if (isCurrent()) setSaving(false);
    }
  };

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;

  const tabs = [
    { id: 'wells' as Tab, label: 'الآبار', icon: Droplets, count: wells.length },
    { id: 'pumps' as Tab, label: 'المضخات', icon: Activity, count: pumps.length },
    { id: 'tanks' as Tab, label: 'الخزانات', icon: Database, count: tanks.length },
    { id: 'production' as Tab, label: 'عدادات الإنتاج والضخ', icon: Gauge, count: null },
    { id: 'assets' as Tab, label: 'الأصول المساندة', icon: Cpu, count: null },
  ];

  return (
    <div className="space-y-6 animate-fade-in">
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div>
          <h1 className="text-2xl font-bold text-neutral-900">البنية التحتية المائية</h1>
          <p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p>
        </div>
        {profile?.role === 'project_manager' && tab !== 'production' && tab !== 'assets' && <button onClick={openForm} className="btn-primary">
          <Plus size={18} /> إضافة {tab === 'wells' ? 'بئر' : tab === 'pumps' ? 'مضخة' : 'خزان'}
        </button>}
      </div>

      <div className="flex gap-1 bg-neutral-100 p-1 rounded-xl w-fit">
        {tabs.map((t) => {
          const Icon = t.icon;
          return (
            <button
              key={t.id}
              onClick={() => setTab(t.id)}
              className={`flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-medium transition-all ${
                tab === t.id ? 'bg-white text-primary-700 shadow-sm' : 'text-neutral-600 hover:text-neutral-800'
              }`}
            >
              <Icon size={16} /> {t.label}
              <span className={`text-xs px-1.5 py-0.5 rounded-full ${tab === t.id ? 'bg-primary-100 text-primary-700' : 'bg-neutral-200 text-neutral-500'}`}>{t.count}</span>
            </button>
          );
        })}
      </div>

      {loading && <LoadingSpinner />}

      {!loading && error && <ErrorState message={error} onRetry={fetchData} />}

      {/* Wells */}
      {tab === 'production' && <WaterProductionPage />}
      {tab === 'assets' && <AncillaryAssets key={currentProject.id} projectId={currentProject.id} canCreate={profile?.role === 'project_manager'} />}
      {!loading && !error && tab === 'wells' && (
        wells.length === 0 ? (
          <div className="card"><EmptyState icon={Droplets} title="لا توجد آبار مسجلة" description="أضف بئراً لبدء تتبع إنتاج المياه" action={{ label: 'إضافة بئر', onClick: openForm }} /></div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {wells.map((w) => (
              <div key={w.id} className="card-hover p-5">
                <div className="flex items-start justify-between mb-3">
                  <div className="p-2.5 rounded-xl bg-primary-50 text-primary-700"><Droplets size={22} /></div>
                  <Badge status={w.status} label={w.status === 'operational' ? 'يعمل' : 'متوقف'} />
                </div>
                <h3 className="font-bold text-neutral-900">{w.code}</h3><p className="text-sm">تاريخ ووقت الإضافة {formatDateTime(w.created_at)}</p>
                {w.name_ar && <p className="text-sm text-neutral-500 mb-3">{w.name_ar}</p>}
                <div className="grid grid-cols-2 gap-3 text-sm mt-3">
                  <div><p className="text-xs text-neutral-400">العمق</p><p className="font-semibold text-neutral-700">{formatNumber(w.depth_m)} م</p></div>
                  <div><p className="text-xs text-neutral-400">القدرة</p><p className="font-semibold text-neutral-700">{formatNumber(w.capacity_m3_h)} م³/ساعة</p></div>
                  <div><p className="text-xs text-neutral-400">ساعات التشغيل</p><p className="font-semibold text-neutral-700">{formatNumber(w.operating_hours)} س</p></div>
                </div>
                {w.water_level_m != null && (
                  <div className="mt-3 pt-3 border-t border-neutral-100">
                    <p className="text-xs text-neutral-400">مستوى المياه: <span className="font-semibold text-neutral-700">{formatNumber(w.water_level_m)} م</span></p>
                  </div>
                )}
              </div>
            ))}
          </div>
        )
      )}

      {/* Pumps */}
      {!loading && !error && tab === 'pumps' && (
        pumps.length === 0 ? (
          <div className="card"><EmptyState icon={Activity} title="لا توجد مضخات مسجلة" description="أضف مضخة لبدء تتبع أدائها" action={{ label: 'إضافة مضخة', onClick: openForm }} /></div>
        ) : (
          <div className="card overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-right text-xs text-neutral-400 border-b border-neutral-200 bg-neutral-50">
                  <th className="px-4 py-3 font-medium">الرمز</th>
                  <th className="px-4 py-3 font-medium">المصنع</th>
                  <th className="px-4 py-3 font-medium">الموديل</th>
                  <th className="px-4 py-3 font-medium">القدرة (كيلوواط)</th>
                  <th className="px-4 py-3 font-medium">التدفق (م³/ساعة)</th>
                  <th className="px-4 py-3 font-medium">ساعات التشغيل</th>
                  <th className="px-4 py-3 font-medium">الكفاءة</th>
                  <th className="px-4 py-3 font-medium">الحالة</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-neutral-100">
                {pumps.map((p) => (
                  <tr key={p.id} className="hover:bg-neutral-50 transition-smooth">
                    <td className="px-4 py-3 font-medium text-neutral-800">{p.code}<div className="text-xs">تاريخ ووقت الإضافة {formatDateTime(p.created_at)}</div></td>
                    <td className="px-4 py-3 text-neutral-600">{p.manufacturer || '—'}</td>
                    <td className="px-4 py-3 text-neutral-600">{p.model || '—'}</td>
                    <td className="px-4 py-3 text-neutral-600">{formatNumber(p.power_kw)}</td>
                    <td className="px-4 py-3 text-neutral-600">{formatNumber(p.flow_rate_m3_h)}</td>
                    <td className="px-4 py-3 text-neutral-600">{formatNumber(p.operating_hours)}</td>
                    <td className="px-4 py-3">
                      {p.efficiency != null ? (
                        <div className="flex items-center gap-2">
                          <div className="w-16 h-1.5 bg-neutral-200 rounded-full overflow-hidden">
                            <div className={`h-full ${p.efficiency > 70 ? 'bg-success-500' : p.efficiency > 50 ? 'bg-warning-500' : 'bg-error-500'}`} style={{ width: `${p.efficiency}%` }} />
                          </div>
                          <span className="text-xs text-neutral-600">{formatNumber(p.efficiency)}%</span>
                        </div>
                      ) : '—'}
                    </td>
                    <td className="px-4 py-3"><Badge status={p.status} label={p.status === 'operational' ? 'تعمل' : 'متوقف'} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )
      )}

      {/* Tanks */}
      {!loading && !error && tab === 'tanks' && (
        tanks.length === 0 ? (
          <div className="card"><EmptyState icon={Database} title="لا توجد خزانات مسجلة" description="أضف خزاناً لبدء تتبع مستوى المياه" action={{ label: 'إضافة خزان', onClick: openForm }} /></div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {tanks.map((t) => {
              const fillPct = t.capacity_m3 && t.capacity_m3 > 0 ? (Number(t.current_level_m3) / Number(t.capacity_m3) * 100) : 0;
              return (
                <div key={t.id} className="card-hover p-5">
                  <div className="flex items-start justify-between mb-3">
                    <div className="p-2.5 rounded-xl bg-accent-50 text-accent-700"><Database size={22} /></div>
                    <Badge status={t.status} label={t.status === 'operational' ? 'يعمل' : 'متوقف'} />
                  </div>
                  <h3 className="font-bold text-neutral-900">{t.code}</h3><p className="text-sm">تاريخ ووقت الإضافة {formatDateTime(t.created_at)}</p>
                  {t.name_ar && <p className="text-sm text-neutral-500 mb-3">{t.name_ar}</p>}
                  <div className="space-y-2 text-sm">
                    <div className="flex justify-between"><span className="text-neutral-400">السعة</span><span className="font-semibold text-neutral-700">{formatNumber(t.capacity_m3)} م³</span></div>
                    <div className="flex justify-between"><span className="text-neutral-400">المستوى الحالي</span><span className="font-semibold text-neutral-700">{formatNumber(t.current_level_m3)} م³</span></div>
                    <button type="button" className="btn-secondary" onClick={() => void openLevels(t)}>سجل قياسات الخزان</button>
                    {t.material && <div className="flex justify-between"><span className="text-neutral-400">الخامة</span><span className="text-neutral-700">{t.material}</span></div>}
                  </div>
                  <div className="mt-3">
                    <div className="flex justify-between text-xs mb-1">
                      <span className="text-neutral-400">نسبة الامتلاء</span>
                      <span className={`font-semibold ${fillPct > 70 ? 'text-success-600' : fillPct > 30 ? 'text-warning-600' : 'text-error-600'}`}>{formatNumber(fillPct)}%</span>
                    </div>
                    <div className="h-2 bg-neutral-200 rounded-full overflow-hidden">
                      <div className={`h-full transition-all ${fillPct > 70 ? 'bg-success-500' : fillPct > 30 ? 'bg-warning-500' : 'bg-error-500'}`} style={{ width: `${fillPct}%` }} />
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )
      )}

      <Modal open={selectedTank !== null} onClose={() => { if (!saving) setSelectedTank(null); }} title="سجل قياسات الخزان">
        {selectedTank && <div className="space-y-3">
          <p className="font-semibold">{selectedTank.name_ar ?? selectedTank.code}</p>
          {profile?.role === 'project_manager' && <details>
            <summary>معايرة خزان ثابت المقطع</summary>
            <label className="block">ارتفاع الماء عند الامتلاء (م)
              <input className="input-field" type="number" min="0" step="any" value={calibrationHeight}
                onChange={event => setCalibrationHeight(event.target.value)} />
            </label>
            <button type="button" className="btn-secondary mt-2" disabled={saving} onClick={() => void saveCalibration()}>حفظ المعايرة</button>
          </details>}
          {canRecordLevel && <form className="space-y-3" onSubmit={event => { event.preventDefault(); void recordLevel(); }}>
            <label className="block">طريقة القياس
              <select className="input-field" value={measurement.method} onChange={event => setMeasurement({ ...measurement, method: event.target.value, value: '' })}>
                <option value="volume">الحجم المباشر (م³)</option>
                {selectedTank.full_water_height_m != null && <option value="height">ارتفاع الماء المعاير (م)</option>}
              </select>
            </label>
            <label className="block">قيمة القياس<input className="input-field" required min="0" step="any" type="number" value={measurement.value} onChange={event => setMeasurement({ ...measurement, value: event.target.value })} /></label>
            <label className="block">وقت القياس المحلي (بتوقيت عدن)<input className="input-field" required dir="ltr" lang="en-US" type="datetime-local" value={measurement.observed} onChange={event => setMeasurement({ ...measurement, observed: event.target.value })} /></label>
            <label className="block">ملاحظات<input className="input-field" maxLength={1000} value={measurement.notes} onChange={event => setMeasurement({ ...measurement, notes: event.target.value })} /></label>
            <button className="btn-primary" disabled={saving}>حفظ قياس الخزان</button>
          </form>}
          {formError && <p role="alert" className="text-error-700">{formError}</p>}
          {levelHistory.length > 0 && <ul className="divide-y">{levelHistory.map(reading => (
            <li key={reading.id} className="py-2">{formatNumber(reading.volume_m3)} م³ · {formatDateTime(reading.observed_at)}</li>
          ))}</ul>}
        </div>}
      </Modal>

      {/* Form Modal */}
      <Modal open={showForm} onClose={() => setShowForm(false)} title={tab === 'wells' ? 'إضافة بئر جديد' : tab === 'pumps' ? 'إضافة مضخة جديدة' : 'إضافة خزان جديد'}>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {tab === 'wells' && (
            <>
              <label>الرمز<input className="input-field" readOnly value="يُولّد عند الحفظ" /></label>
              <label>تاريخ ووقت الإضافة<input className="input-field" readOnly value="يُسجّل عند الحفظ" /></label>
              <FormInput label="الاسم" field="name_ar" form={form} setForm={setForm} placeholder="البئر الرئيسي *" />
              <FormInput label="العمق (م)" field="depth_m" form={form} setForm={setForm} type="number" />
              <FormSelect label="الحالة" field="status" form={form} setForm={setForm} options={[{ v: 'operational', l: 'يعمل' }, { v: 'stopped', l: 'متوقف' }, { v: 'maintenance', l: 'صيانة' }]} />
              <FormInput label="مصدر المياه" field="water_source" form={form} setForm={setForm} placeholder="مياه جوفية" />
              <FormInput label="القدرة (م³/ساعة)" field="capacity_m3_h" form={form} setForm={setForm} type="number" />
              <FormInput label="ساعات التشغيل" field="operating_hours" form={form} setForm={setForm} type="number" />
              <FormInput label="مستوى المياه (م)" field="water_level_m" form={form} setForm={setForm} type="number" />
              <FormCheckbox label="مركب عليه مضخة" field="pump_installed" form={form} setForm={setForm} />
            </>
          )}
          {tab === 'pumps' && (
            <>
              <label>الرمز<input className="input-field" readOnly value="يُولّد عند الحفظ" /></label>
              <label>تاريخ ووقت الإضافة<input className="input-field" readOnly value="يُسجّل عند الحفظ" /></label>
              <FormSelect label="البئر المرتبط *" field="well_id" form={form} setForm={setForm} options={wells.map((w) => ({ v: w.id, l: w.code }))} />
              <FormInput label="المصنع" field="manufacturer" form={form} setForm={setForm} placeholder="Grundfos" />
              <FormInput label="الموديل" field="model" form={form} setForm={setForm} placeholder="SP30-10" />
              <FormInput label="الرقم التسلسلي" field="serial_number" form={form} setForm={setForm} />
              <FormInput label="القدرة (كيلوواط)" field="power_kw" form={form} setForm={setForm} type="number" />
              <FormInput label="التدفق (م³/ساعة)" field="flow_rate_m3_h" form={form} setForm={setForm} type="number" />
              <FormInput label="الرفع الديناميكي الكلي (م)" field="head_m" form={form} setForm={setForm} type="number" />
              <FormSelect label="الحالة" field="status" form={form} setForm={setForm} options={[{ v: 'operational', l: 'تعمل' }, { v: 'stopped', l: 'متوقف' }, { v: 'maintenance', l: 'صيانة' }]} />
            </>
          )}
          {tab === 'tanks' && (
            <>
              <label>الرمز<input className="input-field" readOnly value="يُولّد عند الحفظ" /></label>
              <label>تاريخ ووقت الإضافة<input className="input-field" readOnly value="يُسجّل عند الحفظ" /></label>
              <FormInput label="الاسم *" field="name_ar" form={form} setForm={setForm} placeholder="الخزان الرئيسي" />
              <FormInput label="السعة (م³) *" field="capacity_m3" form={form} setForm={setForm} type="number" />
              <FormInput label="الارتفاع الفعّال للماء عند الامتلاء (م)" field="full_water_height_m" form={form} setForm={setForm} type="number" />
              <label>الخامة<select className="input-field" value={form.material ?? ''} onChange={e => setForm({...form, material:e.target.value})}><option value="">—</option>{['خرسانة مسلحة','حجر مبني','حديد مجلفن','بولي إيثيلين / فيبرجلاس'].map(material => <option key={material}>{material}</option>)}</select></label>
              <FormSelect label="الحالة" field="status" form={form} setForm={setForm} options={[{ v: 'operational', l: 'يعمل' }, { v: 'stopped', l: 'متوقف' }, { v: 'maintenance', l: 'صيانة' }]} />
            </>
          )}
        </div>
        {formError && (
          <div className="mt-4 p-3 rounded-lg bg-error-50 border border-error-200 text-sm text-error-700">
            {formError}
          </div>
        )}
        <div className="flex gap-3 mt-6">
          <button onClick={() => setShowForm(false)} className="btn-secondary flex-1">إلغاء</button>
          <button onClick={handleSave} disabled={saving} className="btn-primary flex-1">{saving ? 'جاري الحفظ...' : 'حفظ'}</button>
        </div>
      </Modal>
    </div>
  );
}

function FormInput({ label, field, form, setForm, placeholder, type = 'text' }: { label: string; field: string; form: Record<string, string>; setForm: (f: Record<string, string>) => void; placeholder?: string; type?: string }) {
  return (
    <div>
      <label className="label-field">{label}</label>
      <input type={type} className="input-field" value={form[field] || ''} onChange={(e) => setForm({ ...form, [field]: e.target.value })} placeholder={placeholder} />
    </div>
  );
}

function FormSelect({ label, field, form, setForm, options }: { label: string; field: string; form: Record<string, string>; setForm: (f: Record<string, string>) => void; options: { v: string; l: string }[] }) {
  return (
    <div>
      <label className="label-field">{label}</label>
      <select className="input-field" value={form[field] || ''} onChange={(e) => setForm({ ...form, [field]: e.target.value })}>
        <option value="">— اختر —</option>
        {options.map((o) => <option key={o.v} value={o.v}>{o.l}</option>)}
      </select>
    </div>
  );
}

function FormCheckbox({ label, field, form, setForm }: { label: string; field: string; form: Record<string, string>; setForm: (f: Record<string, string>) => void }) {
  return (
    <div className="flex items-center gap-2">
      <input
        type="checkbox"
        id={field}
        className="w-4 h-4 rounded border-neutral-300 text-primary-600 focus:ring-primary-500"
        checked={form[field] === 'true'}
        onChange={(e) => setForm({ ...form, [field]: e.target.checked ? 'true' : 'false' })}
      />
      <label htmlFor={field} className="label-field !mb-0 cursor-pointer">{label}</label>
    </div>
  );
}
