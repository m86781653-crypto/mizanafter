import { getCurrentOutstandingAmount } from '@/lib/report-utils';
import { startAuthenticatedRealtime, subscribeWithRefresh } from '@/lib/realtime-subscription';
import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { StatCard } from '@/components/ui/StatCard';
import { Badge } from '@/components/ui/Badge';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import {
  Droplets, Users, Receipt, TrendingDown, AlertTriangle,
  Wrench, Gauge, Activity, Wallet, Building2, MapPin, BrainCircuit,
} from 'lucide-react';
import {
  formatNumber, formatCurrency, formatRelativeTime, statusColor,
  faultStatusLabels, invoiceStatusLabels,
} from '@/lib/utils';
import type { Invoice, Fault, WorkOrder, MeterReading, Well, Pump } from '@/types';

export function DashboardPage() {
  const { currentProject, projects, loading: projectsLoading } = useProject();
  const { profile, session, loading: authLoading, user } = useAuth();
  const realtimeUserId = authLoading ? undefined : user?.id;
  const realtimeToken = authLoading ? undefined : session?.access_token;
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [stats, setStats] = useState({
    customers: 0,
    meters: 0,
    invoices: [] as Invoice[],
    outstandingAmount: null as number | null,
    totalRevenue: 0,
    newInvoiced: null as number | null,
    waterBalanceGap: 0,
    tankStorageDelta: null as number | null,
    storageAdjustedGap: null as number | null,
    collectedRevenue: 0,
    faults: [] as Fault[],
    workOrders: [] as WorkOrder[],
    readings: [] as MeterReading[],
    wells: [] as Well[],
    pumps: [] as Pump[],
    waterProduction: 0,
    waterConsumption: 0,
    ocrReadings: 0,
    anomalies: 0,
    lowConfidence: 0,
    openFaultCount: 0,
    openMaintenanceCount: 0,
    waterBalanceComparable: false,
  });

  const fetchData = async (silent = false) => {
    if (!currentProject) return;
    const pid = currentProject.id;
    if (!silent) setLoading(true);
    setError(null);
    try {
      const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Aden', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date());
      const [year, month, day] = today.split('-').map(Number);
      const tomorrow = new Date(Date.UTC(year, month - 1, day + 1)).toISOString().slice(0, 10);
      const [customers, meters, invoices, payments, faults, wos, readings, wells, pumps, ocrReadings, anomalies, lowConfidence, operational] = await Promise.all([
        supabase.from('customers').select('id', { count: 'exact', head: true }).eq('project_id', pid).eq('status', 'active'),
        supabase.from('meters').select('id', { count: 'exact', head: true }).eq('project_id', pid).eq('status', 'active'),
        supabase.from('invoices').select('*').eq('project_id', pid).order('issue_date', { ascending: false }).limit(50),
        supabase.from('payments').select('amount,approval_status').eq('project_id', pid),
        supabase.from('faults').select('*').eq('project_id', pid).order('reported_at', { ascending: false }).limit(10),
        supabase.from('maintenance_work_orders').select('*').eq('project_id', pid).order('created_at', { ascending: false }).limit(10),
        supabase.from('meter_readings').select('*').eq('project_id', pid).order('reading_date', { ascending: false }).limit(10),
        supabase.from('wells').select('*').eq('project_id', pid),
        supabase.from('pumps').select('*').eq('project_id', pid),
        supabase.from('meter_readings').select('id', { count: 'exact', head: true }).eq('project_id', pid).not('ai_extracted_value','is',null),
        supabase.from('meter_readings').select('id', { count: 'exact', head: true }).eq('project_id', pid).eq('anomaly_flag',true),
        supabase.from('meter_readings').select('id', { count: 'exact', head: true }).eq('project_id', pid).not('ai_extracted_value','is',null).lt('ai_confidence',80),
        supabase.rpc('mizan_operational_report', { p_project_id: pid, p_period_start: today, p_period_end: tomorrow }),
      ]);

      const invData = invoices.data as Invoice[] || [];
      if (operational.error) throw operational.error;
      const operationalReport = (operational.data || {}) as any;
      const totalRev = Number(operationalReport.invoiced_amount || 0);
      const collectedRev = Number(operationalReport.approved_collected_amount || 0);
      const production = Number(operationalReport.production_m3 || 0);
      const consumption = Number(operationalReport.recorded_consumption_m3 || 0);

      setStats({
        customers: customers.count || 0,
        meters: meters.count || 0,
        invoices: invData,
        outstandingAmount: getCurrentOutstandingAmount(operationalReport),
        totalRevenue: totalRev,
        newInvoiced: operationalReport.period_new_invoiced_amount == null ? null : Number(operationalReport.period_new_invoiced_amount),
        waterBalanceGap: Number(operationalReport.water_balance_gap_m3 ?? 0),
        tankStorageDelta: operationalReport.tank_storage_adjusted === true && operationalReport.tank_storage_delta_m3 != null
          ? Number(operationalReport.tank_storage_delta_m3) : null,
        storageAdjustedGap: operationalReport.water_balance_adjusted_gap_m3 == null
          ? null : Number(operationalReport.water_balance_adjusted_gap_m3),
        collectedRevenue: collectedRev,
        faults: faults.data as Fault[] || [],
        workOrders: wos.data as WorkOrder[] || [],
        readings: readings.data as MeterReading[] || [],
        wells: wells.data as Well[] || [],
        pumps: pumps.data as Pump[] || [],
        waterProduction: production,
        waterConsumption: consumption,
        ocrReadings: ocrReadings.count || 0,
        anomalies: anomalies.count || 0,
        lowConfidence: lowConfidence.count || 0,
        openFaultCount: Number(operationalReport.open_fault_count || 0),
        openMaintenanceCount: Number(operationalReport.open_maintenance_count || 0),
        waterBalanceComparable: operationalReport.data_quality?.water_balance_is_comparable === true,
      });
    } catch (err: any) {
      setError(err?.message || 'حدث خطأ غير متوقع أثناء تحميل البيانات');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (!currentProject || !realtimeUserId || !realtimeToken) return;
    void fetchData();

    return startAuthenticatedRealtime(supabase, realtimeToken, () => {
      const channel = supabase
        .channel(`dashboard-${currentProject.id}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'payments', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); });
      const refresh = () => { void fetchData(true); };
      const stop = subscribeWithRefresh(channel, 'dashboard', refresh);

      window.addEventListener('focus', refresh);
      return () => {
        stop();
        window.removeEventListener('focus', refresh);
        void supabase.removeChannel(channel);
      };
    });
  }, [currentProject, realtimeUserId, realtimeToken]);

  const centralTenantId = profile?.role === 'central_governance' ? profile.tenant_id : undefined;
  const governanceProjects = projects.filter(project => project.status === 'active' && project.tenant_id !== centralTenantId);
  const governanceProjectIds = governanceProjects.map(project => project.id).join(',');
  const [governanceCounts, setGovernanceCounts] = useState<{ scope: string; faults: number; workOrders: number } | null>(null);
  const [governanceErrorScope, setGovernanceErrorScope] = useState<string | null>(null);
  const governanceScope = JSON.stringify([centralTenantId, governanceProjectIds]);

  useEffect(() => {
    if (!centralTenantId || !governanceProjectIds || !realtimeToken) return;
    let active = true;
    const ids = governanceProjectIds.split(',');
    async function refreshGovernanceCounts() {
      const [faults, orders] = await Promise.all([
        supabase.from('faults').select('id', { count: 'exact', head: true }).in('project_id', ids)
          .not('status', 'in', '(closed,resolved)'),
        supabase.from('maintenance_work_orders').select('id', { count: 'exact', head: true }).in('project_id', ids)
          .in('status', ['open', 'in_progress', 'review_required']),
      ]);
      if (!active) return;
      if (faults.error || orders.error) {
        setGovernanceErrorScope(governanceScope);
        return;
      }
      setGovernanceErrorScope(null);
      setGovernanceCounts({ scope: governanceScope, faults: faults.count ?? 0, workOrders: orders.count ?? 0 });
    }
    void refreshGovernanceCounts();
    window.addEventListener('focus', refreshGovernanceCounts);
    return () => {
      active = false;
      window.removeEventListener('focus', refreshGovernanceCounts);
    };
  }, [centralTenantId, governanceProjectIds, governanceScope, realtimeToken]);

  if (profile?.role === 'central_governance' && !currentProject) {
    return projectsLoading ? <LoadingSpinner /> : <section className="card p-5">
      <h1 className="text-xl font-bold">ملخص إشرافي للمشاريع التابعة</h1>
      <p>لا توجد مشاريع نشطة ضمن نطاق الهيئة.</p>
    </section>;
  }

  if (!currentProject) {
    return (
      <div className="flex items-center justify-center py-20 text-neutral-400">
        <Building2 size={48} className="opacity-40" />
        <p className="mr-3 text-lg">اختر مشروعاً للبدء</p>
      </div>
    );
  }

  if (loading) {
    return <LoadingSpinner />;
  }

  if (error) {
    return <ErrorState message={error} onRetry={fetchData} />;
  }

  const waterBalanceComparable = stats.waterBalanceComparable;
  const waterGapPercent: number | null = waterBalanceComparable && stats.waterProduction > 0
    ? (stats.waterBalanceGap / stats.waterProduction * 100)
    : null;
  const collectionRate = stats.totalRevenue > 0
    ? (stats.collectedRevenue / stats.totalRevenue * 100)
    : 0;
  const openFaults = stats.faults.filter(f => f.status !== 'closed' && f.status !== 'resolved');
  const openFaultCount = stats.openFaultCount;
  const openWOs = stats.workOrders.filter(w => w.status === 'open' || w.status === 'in_progress');
  const openMaintenanceCount = stats.openMaintenanceCount;

  return (
    <div className="space-y-6 animate-fade-in">
      {profile?.role === 'central_governance' && <section className="card p-5" aria-label="ملخص إشرافي للمشاريع التابعة">
        <h2 className="text-lg font-bold">ملخص إشرافي للمشاريع التابعة</h2>
        <p>عدد المشاريع التابعة النشطة: {governanceProjects.length}</p>
        {governanceErrorScope === governanceScope ? <p role="alert">تعذر تحميل مؤشرات الرقابة.</p>
          : governanceCounts?.scope === governanceScope ? <dl className="mt-2 flex flex-wrap gap-4">
            <div><dt>الأعطال المفتوحة</dt><dd>{governanceCounts.faults}</dd></div>
            <div><dt>أوامر الصيانة المفتوحة</dt><dd>{governanceCounts.workOrders}</dd></div>
          </dl> : <p role="status">جاري تحميل مؤشرات الرقابة…</p>}
        <ul className="mt-2 list-inside list-disc">
          {governanceProjects.map(project => (
            <li key={project.id}>{project.name_ar}</li>
          ))}
        </ul>
      </section>}

      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold text-neutral-900">لوحة قيادة {currentProject.name_ar}</h1>
          <p className="text-sm text-neutral-500 mt-1">
            <MapPin size={14} className="inline ml-1" />
            {currentProject.address || 'تعز - اليمن'}
            <span className="mx-2 text-neutral-300">|</span>
            المستفيدون: {formatNumber(currentProject.beneficiary_count)} شخص
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Badge status={currentProject.status} label={currentProject.status === 'active' ? 'نشط' : 'غير نشط'} />
          <button className="btn-secondary" onClick={() => void fetchData(true)}>تحديث البيانات</button>
        </div>
      </div>

      {/* KPI Cards Row 1 */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard
          title="إنتاج المياه اليومي"
          value={`${formatNumber(stats.waterProduction)} م³`}
          icon={Droplets}
          color="primary"
          subtitle="من دورات الإنتاج المكتملة"
        />
        <StatCard
          title="الاستهلاك المسجل"
          value={`${formatNumber(stats.waterConsumption)} م³`}
          icon={Gauge}
          color="accent"
          subtitle="من القراءات المعتمدة"
        />
        <StatCard
          title="فجوة الميزان قبل تصحيح المخزون"
          value={waterGapPercent === null ? '—' : `${formatNumber(waterGapPercent)}%`}
          icon={TrendingDown}
          color={waterGapPercent === null ? 'success' : waterGapPercent > 30 ? 'error' : waterGapPercent > 15 ? 'warning' : 'success'}
          subtitle={waterBalanceComparable ? "فجوة بين الإنتاج والاستهلاك المسجل" : "تعذرت المقارنة لعدم تزامن أيام قياس الإنتاج والاستهلاك أو غياب أحد القياسين."}
        />
        <StatCard
          title="المشتركين النشطين"
          value={formatNumber(stats.customers)}
          icon={Users}
          color="neutral"
          subtitle={`${formatNumber(stats.meters)} عداد نشط`}
        />
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <StatCard title="تغيّر مخزون الخزانات" icon={Droplets}
          value={stats.tankStorageDelta === null ? 'غير متاح' : `${formatNumber(stats.tankStorageDelta)} م³`}
          subtitle={stats.tankStorageDelta === null ? 'يلزم قياس البداية والنهاية لكل خزان.' : undefined} />
        <StatCard title="الفجوة المصححة بمخزون الخزانات" icon={TrendingDown}
          value={stats.storageAdjustedGap === null ? 'غير متاحة' : `${formatNumber(stats.storageAdjustedGap)} م³`} />
      </div>

      {/* KPI Cards Row 2 - Financial */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard
          title="إجمالي الفواتير شاملاً المتأخرات"
          value={formatCurrency(stats.totalRevenue)}
          icon={Wallet}
          color="success"
        />
        <StatCard
          title="صافي الاستحقاقات الجديدة للفترة"
          value={stats.newInvoiced === null ? 'غير متاح' : formatCurrency(stats.newInvoiced)}
          icon={Receipt}
          color="neutral"
        />
        <StatCard
          title="المحصّل"
          value={formatCurrency(stats.collectedRevenue)}
          icon={Receipt}
          color="success"
          trend={{ value: `نسبة التحصيل ${formatNumber(collectionRate)}%`, positive: collectionRate > 60 }}
        />
        <StatCard
          title="الرصيد المستحق الحالي"
          value={stats.outstandingAmount === null ? 'غير متاح' : formatCurrency(stats.outstandingAmount)}
          icon={AlertTriangle}
          color={(stats.outstandingAmount ?? 0) > 0 ? 'error' : 'neutral'}
        />
        <StatCard
          title="أعطال مفتوحة"
          value={formatNumber(openFaultCount)}
          icon={AlertTriangle}
          color={openFaults.length > 0 ? 'error' : 'success'}
          subtitle={`${openMaintenanceCount} أمر صيانة مفتوح`}
        />
      </div>

      {/* Infrastructure Overview */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-4">
            <Droplets size={18} className="text-primary-600" />
            <h3 className="font-bold text-neutral-800">حالة الآبار</h3>
          </div>
          {stats.wells.length === 0 ? (
            <p className="text-sm text-neutral-400 py-4">لا توجد آبار مسجلة</p>
          ) : (
            <div className="space-y-3">
              {stats.wells.map((w) => (
                <div key={w.id} className="flex items-center justify-between text-sm">
                  <div>
                    <span className="font-medium text-neutral-700">{w.code}</span>
                    <span className="text-neutral-400 mr-2">{w.name_ar}</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-xs text-neutral-500">{formatNumber(w.daily_output_m3)} م³/يوم</span>
                    <Badge status={w.status} label={w.status === 'operational' ? 'يعمل' : 'متوقف'} />
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="card p-5">
          <div className="flex items-center gap-2 mb-4">
            <Activity size={18} className="text-accent-600" />
            <h3 className="font-bold text-neutral-800">حالة المضخات</h3>
          </div>
          {stats.pumps.length === 0 ? (
            <p className="text-sm text-neutral-400 py-4">لا توجد مضخات مسجلة</p>
          ) : (
            <div className="space-y-3">
              {stats.pumps.map((p) => (
                <div key={p.id} className="flex items-center justify-between text-sm">
                  <div>
                    <span className="font-medium text-neutral-700">{p.code}</span>
                    <span className="text-neutral-400 mr-2">{p.manufacturer}</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-xs text-neutral-500">{formatNumber(p.operating_hours)} ساعة</span>
                    <Badge status={p.status} label={p.status === 'operational' ? 'يعمل' : 'متوقف'} />
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="card p-5">
          <div className="flex items-center gap-2 mb-4">
            <Wrench size={18} className="text-warning-600" />
            <h3 className="font-bold text-neutral-800">آخر أوامر الصيانة</h3>
          </div>
          {stats.workOrders.length === 0 ? (
            <p className="text-sm text-neutral-400 py-4">لا توجد أوامر صيانة</p>
          ) : (
            <div className="space-y-3">
              {stats.workOrders.slice(0, 5).map((w) => (
                <div key={w.id} className="flex items-center justify-between text-sm">
                  <div className="min-w-0">
                    <span className="font-medium text-neutral-700">{w.work_order_number}</span>
                    <p className="text-xs text-neutral-400 truncate">{w.description}</p>
                  </div>
                  <Badge status={w.status} label={w.status === 'open' ? 'مفتوح' : w.status === 'in_progress' ? 'قيد التنفيذ' : w.status === 'completed' ? 'مكتمل' : w.status} />
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Recent Activities */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Recent Invoices */}
        <div className="card p-5">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-2">
              <Receipt size={18} className="text-success-600" />
              <h3 className="font-bold text-neutral-800">أحدث الفواتير</h3>
            </div>
          </div>
          {stats.invoices.length === 0 ? (
            <p className="text-sm text-neutral-400 py-4">لا توجد فواتير</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-right text-xs text-neutral-400 border-b border-neutral-200">
                    <th className="pb-2 font-medium">رقم الفاتورة</th>
                    <th className="pb-2 font-medium">المبلغ</th>
                    <th className="pb-2 font-medium">الحالة</th>
                    <th className="pb-2 font-medium">التاريخ</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-neutral-100">
                  {stats.invoices.slice(0, 6).map((inv) => (
                    <tr key={inv.id} className="hover:bg-neutral-50 transition-smooth">
                      <td className="py-2.5 font-medium text-neutral-700">{inv.invoice_number}</td>
                      <td className="py-2.5 text-neutral-600">{formatCurrency(inv.grand_total)}</td>
                      <td className="py-2.5">
                        <Badge status={inv.status} label={invoiceStatusLabels[inv.status] || inv.status} />
                      </td>
                      <td className="py-2.5 text-xs text-neutral-400">{formatRelativeTime(inv.issue_date)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Recent Faults */}
        <div className="card p-5">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-2">
              <AlertTriangle size={18} className="text-error-600" />
              <h3 className="font-bold text-neutral-800">آخر البلاغات والأعطال</h3>
            </div>
          </div>
          {stats.faults.length === 0 ? (
            <p className="text-sm text-neutral-400 py-4">لا توجد أعطال مسجلة</p>
          ) : (
            <div className="space-y-3">
              {stats.faults.slice(0, 6).map((f) => (
                <div key={f.id} className="flex items-start justify-between gap-2 py-2 border-b border-neutral-100 last:border-0">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="font-medium text-sm text-neutral-700">{f.fault_number}</span>
                      <span className={`badge ${statusColor(f.severity)}`}>
                        {f.severity === 'high' ? 'عالٍ' : f.severity === 'critical' ? 'حرج' : f.severity === 'medium' ? 'متوسط' : 'منخفض'}
                      </span>
                    </div>
                    <p className="text-xs text-neutral-500 mt-1 truncate">{f.description}</p>
                    <p className="text-[10px] text-neutral-400 mt-0.5">{formatRelativeTime(f.reported_at)}</p>
                  </div>
                  <Badge status={f.status} label={faultStatusLabels[f.status] || f.status} />
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {profile?.role === 'tenant_manager' && (
        <div className="card p-5 border-primary-200 bg-primary-50/40">
          <div className="flex items-center gap-2 mb-4">
            <BrainCircuit size={20} className="text-primary-700" />
            <div>
              <h3 className="font-bold text-neutral-900">Intelligence Engine</h3>
              <p className="text-xs text-neutral-500">OCR → Anomaly Detection → Analytics → AI Assistant → Decision Support</p>
            </div>
          </div>
          <div className="grid grid-cols-2 lg:grid-cols-5 gap-3">
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">قراءات OCR</p><p className="text-xl font-bold">{formatNumber(stats.ocrReadings)}</p></div>
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">شذوذ مكتشف</p><p className="text-xl font-bold text-error-600">{formatNumber(stats.anomalies)}</p></div>
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">OCR منخفض الثقة</p><p className="text-xl font-bold text-warning-600">{formatNumber(stats.lowConfidence)}</p></div>
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">الفجوة المائية</p><p className="text-xl font-bold">{waterGapPercent === null ? '—' : formatNumber(waterGapPercent) + '%'}</p></div>
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">أعطال مفتوحة</p><p className="text-xl font-bold">{formatNumber(openFaults.length)}</p></div>
          </div>
          <div className="mt-4 rounded-xl bg-white border border-neutral-100 p-4">
            <p className="text-sm font-semibold text-neutral-800 mb-2">دعم القرار</p>
            <ul className="text-sm text-neutral-600 space-y-1">
              {stats.anomalies > 0 && <li>• مراجعة القراءات الشاذة قبل اعتمادها في الفوترة.</li>}
              {stats.lowConfidence > 0 && <li>• التحقق من صور العدادات ذات الثقة المنخفضة.</li>}
              {waterGapPercent !== null && waterGapPercent > 30 && <li>• فتح تحليل فاقد تشغيلي/شبكي لأن الفجوة المائية تجاوزت 30%.</li>}
              {openFaults.some(f => f.severity === 'critical') && <li>• إعطاء أولوية للأعطال الحرجة المفتوحة.</li>}
              {stats.anomalies === 0 && stats.lowConfidence === 0 && (waterGapPercent === null || waterGapPercent <= 30) && !openFaults.some(f => f.severity === 'critical') && <li>• لا توجد إشارة حرجة تلقائياً من البيانات الحالية؛ استمر في دورة القياس والتحقق.</li>}
            </ul>
            <p className="text-xs text-neutral-400 mt-3">التوصيات تفسيرية ولا تنفذ أي تغيير تلقائياً. مساعد ميزان يعمل ضمن صلاحيات المشروع ويعتمد على البيانات المصرح بها.</p>
          </div>
        </div>
      )}

      {/* Executive Summary Bar */}
      <div className="card p-5 bg-gradient-to-l from-primary-900 to-primary-800 text-white border-0">
        <div className="flex items-center gap-2 mb-3">
          <Activity size={20} className="text-accent-300" />
          <h3 className="font-bold">الملخص التنفيذي - ماذا يحدث الآن؟</h3>
        </div>
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 mt-4">
          <div>
            <p className="text-primary-300 text-xs">معدل التحصيل</p>
            <p className={`text-2xl font-bold ${collectionRate > 60 ? 'text-success-300' : 'text-warning-300'}`}>{formatNumber(collectionRate)}%</p>
          </div>
          <div>
            <p className="text-primary-300 text-xs">نسبة الفجوة المائية</p>
            <p className={`text-2xl font-bold ${waterGapPercent === null ? 'text-success-300' : waterGapPercent < 15 ? 'text-success-300' : waterGapPercent < 30 ? 'text-warning-300' : 'text-error-300'}`}>{waterGapPercent === null ? '—' : `${formatNumber(waterGapPercent)}%`}</p>
          </div>
          <div>
            <p className="text-primary-300 text-xs">أعطال حرجة</p>
            <p className="text-2xl font-bold text-white">{openFaults.filter(f => f.severity === 'critical' || f.severity === 'high').length}</p>
          </div>
          <div>
            <p className="text-primary-300 text-xs">أوامر صيانة معلقة</p>
            <p className="text-2xl font-bold text-white">{openWOs.length}</p>
          </div>
        </div>
      </div>
    </div>
  );
}
