import { FieldError, toArabicError } from '@/lib/arabic-error';
import { DashboardMetricChart } from '@/components/DashboardMetricChart';
import { showMetric, percent, metric } from '@/lib/supervisory-reports';
import { matchesReportScope } from '@/lib/governed-report';
import { getCurrentOutstandingAmount, getExclusiveDateEnd, getYemenBusinessDate } from '@/lib/report-utils';
import { startAuthenticatedRealtime, subscribeWithRefresh, watchDashboardChanges, watchProduction } from '@/lib/realtime-subscription';
import { useCallback, useEffect, useRef, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth } from '@/context/AuthContext';
import { StatCard } from '@/components/ui/StatCard';
import { Badge } from '@/components/ui/Badge';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import {
  Droplets, Receipt, TrendingDown, AlertTriangle,
  Wrench, Gauge, Activity, Wallet, Building2, MapPin, BrainCircuit,
} from 'lucide-react';
import {
  formatNumber, formatCurrency, formatRelativeTime, statusColor,
  displayLabel, faultStatusLabels, invoiceStatusLabels, workOrderStatusLabels,
} from '@/lib/utils';
import type { Invoice, Fault, WorkOrder, MeterReading, Well, Pump } from '@/types';

type PanelState<T> = { status: 'loading' } | { status: 'error' } | { status: 'success'; value: T };

const countQueries = {
  customers: (id: string, signal: AbortSignal) => supabase.from('customers')
    .select('id', { count: 'exact', head: true }).eq('project_id', id).eq('status', 'active').abortSignal(signal),
  meters: (id: string, signal: AbortSignal) => supabase.from('meters')
    .select('id', { count: 'exact', head: true }).eq('project_id', id).eq('status', 'active').abortSignal(signal),
  ocrReadings: (id: string, signal: AbortSignal) => supabase.from('meter_readings')
    .select('id', { count: 'exact', head: true }).eq('project_id', id).not('ai_extracted_value', 'is', null).abortSignal(signal),
  anomalies: (id: string, signal: AbortSignal) => supabase.from('meter_readings')
    .select('id', { count: 'exact', head: true }).eq('project_id', id).eq('anomaly_flag', true).abortSignal(signal),
  lowConfidence: (id: string, signal: AbortSignal) => supabase.from('meter_readings')
    .select('id', { count: 'exact', head: true }).eq('project_id', id)
    .not('ai_extracted_value', 'is', null).lt('ai_confidence', 80).abortSignal(signal),
};

const panelQueries = {
  ...countQueries,
  faults: (id: string, signal: AbortSignal) => supabase.from('faults')
    .select('*').eq('project_id', id).order('reported_at', { ascending: false }).limit(10).abortSignal(signal),
  maintenance_work_orders: (id: string, signal: AbortSignal) => supabase.from('maintenance_work_orders')
    .select('*').eq('project_id', id).order('created_at', { ascending: false }).limit(10).abortSignal(signal),
};

type PanelData = Record<keyof typeof countQueries, number> & { faults: Fault[]; maintenance_work_orders: WorkOrder[] };

function useDashboardPanel<K extends keyof PanelData>(resource: K, projectId?: string) {
  const [state, setState] = useState<PanelState<PanelData[K]>>({ status: 'loading' });
  const active = useRef<AbortController | null>(null);
  useEffect(() => () => {
    active.current?.abort();
    active.current = null;
  }, [projectId]);

  const reload = useCallback(async () => {
    if (!projectId) return;
    active.current?.abort();
    const controller = new AbortController();
    active.current = controller;
    setState({ status: 'loading' });
    const timer = window.setTimeout(() => controller.abort(), 15000);
    let httpStatus = 0;
    try {
      const result = await panelQueries[resource](projectId, controller.signal);
      if (active.current !== controller) return;
      httpStatus = result.status;
      const countOnly = resource in countQueries;
      const value = countOnly ? result.count : result.data;
      const valid = countOnly ? typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 : Array.isArray(value);
      if (controller.signal.aborted || result.error || !valid) throw new Error('Dashboard query failed');
      setState({ status: 'success', value: value as PanelData[K] });
    } catch {
      if (active.current !== controller) return;
      console.warn('Dashboard query failed', {
        resource, httpStatus, timeout: controller.signal.aborted, timestamp: new Date().toISOString(),
      });
      setState({ status: 'error' });
    } finally {
      window.clearTimeout(timer);
    }
  }, [projectId, resource]);
  return [state, reload] as const;
}

function PanelNotice({ label, status, retry }: {
  label: string; status: 'loading' | 'error'; retry: () => void;
}) {
  if (status === 'loading') return <span role="status">جارٍ تحميل {label}…</span>;
  return (
    <div role="alert" className="flex flex-wrap items-center gap-2 text-sm text-error-700">
      <span>تعذر تحميل {label}. تحقق من الاتصال ثم أعد المحاولة.</span>
      <button type="button" className="btn-secondary text-sm" onClick={retry}>إعادة المحاولة</button>
    </div>
  );
}

function ActiveCount({ label, state, retry, cardTone }: {
  label: string; state: PanelState<number>; retry: () => void; cardTone?: string;
}) {
  return (
    <section aria-label={label} className={cardTone ? 'rounded-xl bg-white p-3 border border-neutral-100' : 'flex flex-wrap items-center gap-3 text-sm'}>
      <span className={cardTone && 'block text-xs text-neutral-600'}>{label}</span>
      <strong className={cardTone && `block text-xl ${cardTone}`}>{state.status === 'success' ? formatNumber(state.value) : '—'}</strong>
      {state.status !== 'success' && <PanelNotice label={label} status={state.status} retry={retry} />}
    </section>
  );
}

export function DashboardPage() {
  const { currentProject } = useProject();
  const auth = useAuth();
  const scope = JSON.stringify([auth.user?.id, auth.profile?.id, auth.profile?.role,
    auth.profile?.tenant_id, auth.profile?.project_id, currentProject?.id]);

  if (auth.loading) return <LoadingSpinner />;
  return <ScopedDashboard key={scope} currentProject={currentProject} auth={auth} />;
}

function ScopedDashboard({ currentProject, auth }: {
  currentProject: ReturnType<typeof useProject>['currentProject'];
  auth: ReturnType<typeof useAuth>;
}) {
  const { profile, session, user } = auth;
  const realtimeUserId = user?.id;
  const realtimeToken = session?.access_token;
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [customers, loadCustomers] = useDashboardPanel('customers', currentProject?.id);
  const [meters, loadMeters] = useDashboardPanel('meters', currentProject?.id);
  const [faults, loadFaults] = useDashboardPanel('faults', currentProject?.id);
  const [orders, loadOrders] = useDashboardPanel('maintenance_work_orders', currentProject?.id);
  const indicatorProjectId = profile?.role === 'tenant_manager' ? currentProject?.id : undefined;
  const [ocrReadings, loadOcrReadings] = useDashboardPanel('ocrReadings', indicatorProjectId);
  const [anomalies, loadAnomalies] = useDashboardPanel('anomalies', indicatorProjectId);
  const [lowConfidence, loadLowConfidence] = useDashboardPanel('lowConfidence', indicatorProjectId);
  const [stats, setStats] = useState({
    invoices: [] as Invoice[],
    outstandingAmount: null as number | null,
    totalRevenue: 0,
    newInvoiced: null as number | null,
    waterBalanceGap: 0,
    tankStorageDelta: null as number | null,
    storageAdjustedGap: null as number | null,
    collectedRevenue: 0,
    readings: [] as MeterReading[],
    wells: [] as Well[],
    pumps: [] as Pump[],
    waterProduction: null as number | null,
    billedConsumption: null as number | null,
    waterConsumption: 0,
    openFaultCount: 0,
    openMaintenanceCount: 0,
    waterBalanceComparable: false,
    measuredBalance: null as { input: number | null; gap: number | null; percentage: number | null } | null,
  });

  const generation = useRef(0);
  const fetchData = useCallback(async (silent = false) => {
    if (!currentProject) return;
    const request = ++generation.current;
    const pid = currentProject.id;
    if (!silent) setLoading(true);
    setError(null);
    void loadCustomers();
    void loadMeters();
    void loadFaults();
    void loadOrders();
    void loadOcrReadings();
    void loadAnomalies();
    void loadLowConfidence();
    try {
      const today = getYemenBusinessDate();
      const tomorrow = getExclusiveDateEnd(today);
      const [invoices, readings, wells, pumps, operational, billedConsumption] = await Promise.all([
        supabase.from('invoices').select('*').eq('project_id', pid).order('issue_date', { ascending: false }).limit(50),
        supabase.from('meter_readings').select('*').eq('project_id', pid).order('reading_date', { ascending: false }).limit(10),
        supabase.from('wells').select('*').eq('project_id', pid),
        supabase.from('pumps').select('*').eq('project_id', pid),
        profile?.role === 'central_governance'
          ? supabase.rpc('mizan_central_supervisory_report', { p_project_id: pid,p_period_start:today,p_period_end:tomorrow })
          : supabase.rpc('mizan_operational_report', { p_project_id: pid, p_period_start: today, p_period_end: tomorrow }),
        profile?.role === 'project_manager'
          ? supabase.rpc('mizan_billed_consumption',{p_project_id:pid,p_period_start:today,p_period_end:tomorrow})
          : Promise.resolve({data:null}),
      ]);

      if (request !== generation.current) return;
      const invData = invoices.data as Invoice[] || [];
      if (operational.error) throw operational.error;
      const central = profile?.role === 'central_governance';
      const child = central ? operational.data?.[0] : null;
      if (central && !child) throw new FieldError('المشروع غير متاح للتقارير الإشرافية.');
      const operationalReport = (central ? child.operation : operational.data) as any;
      if ((central && child.project_id !== pid) || !matchesReportScope(operationalReport, pid, today, tomorrow)) {
        throw new FieldError('تعذر التحقق من مشروع التقرير وفترته.');
      }
      const totalRev = Number(operationalReport.invoiced_amount || 0);
      const collectedRev = Number(operationalReport.approved_collected_amount || 0);
      const production = operationalReport.water_balance_has_production === true ? metric(operationalReport.production_m3) : null;
      const consumption = Number(operationalReport.recorded_consumption_m3 || 0);

      setStats({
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
        readings: readings.data as MeterReading[] || [],
        wells: wells.data as Well[] || [],
        pumps: pumps.data as Pump[] || [],
        waterProduction: production,
        billedConsumption: metric(central ? child.billed_consumption_m3 : billedConsumption.data),
        waterConsumption: consumption,
        openFaultCount: Number(operationalReport.open_fault_count || 0),
        openMaintenanceCount: Number(operationalReport.open_maintenance_count || 0),
        measuredBalance: 'nrw_m3' in operationalReport ? {
          input: metric(operationalReport.system_input_m3),
          gap: metric(operationalReport.nrw_m3),
          percentage: metric(operationalReport.nrw_percent),
        } : null,
        waterBalanceComparable: operationalReport.data_quality?.water_balance_is_comparable === true,
      });
    } catch (err) {
      if (request === generation.current) setError(toArabicError(err));
    } finally {
      if (request === generation.current) setLoading(false);
    }
  }, [currentProject, profile?.role, loadCustomers, loadMeters, loadFaults, loadOrders,
    loadOcrReadings, loadAnomalies, loadLowConfidence]);

  useEffect(() => {
    if (!currentProject || !realtimeUserId || !realtimeToken) return;
    const invalidateRequests = () => { ++generation.current; };
    void fetchData();

    let active = true;
    const unsubscribe = startAuthenticatedRealtime(supabase, realtimeToken, () => {
      let scheduled: number | undefined;
      const refresh = () => {
        if (!active || scheduled !== undefined) return;
        scheduled = window.setTimeout(() => {
          scheduled = undefined;
          if (active) void fetchData(true);
        }, 80);
      };
      const channel = supabase
        .channel(`dashboard-${currentProject.id}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, refresh)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, refresh)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'payments', filter: `project_id=eq.${currentProject.id}` }, refresh);
      const stopDashboard = watchDashboardChanges(supabase, currentProject.id, refresh);
      const stopProduction = profile?.role === 'project_manager' || profile?.role === 'central_governance'
        ? watchProduction(supabase, currentProject.id, refresh) : undefined;
      const stop = subscribeWithRefresh(channel, 'dashboard', refresh);

      window.addEventListener('focus', refresh);
      return () => {
        stop();
        stopDashboard();
        stopProduction?.();
        window.clearTimeout(scheduled);
        window.removeEventListener('focus', refresh);
        void supabase.removeChannel(channel);
      };
    });
    return () => {
      active = false;
      invalidateRequests();
      unsubscribe();
    };
  }, [currentProject, realtimeUserId, realtimeToken, profile?.role, fetchData]);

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
  const correctedGap = stats.measuredBalance ? stats.measuredBalance.gap : stats.billedConsumption === stats.waterConsumption && waterBalanceComparable
    ? stats.storageAdjustedGap : null;
  const systemInput = stats.measuredBalance ? stats.measuredBalance.input : stats.waterProduction !== null && stats.tankStorageDelta !== null
    ? stats.waterProduction - stats.tankStorageDelta : null;
  const waterGapPercent = stats.measuredBalance ? stats.measuredBalance.percentage : percent(correctedGap, systemInput);
  const collectionRate = percent(stats.collectedRevenue,stats.newInvoiced);
  const openFaults = faults.status === 'success'
    ? faults.value.filter(f => f.status !== 'closed' && f.status !== 'resolved')
    : null;
  const indicatorsFailed = [ocrReadings, anomalies, lowConfidence].some(panel => panel.status === 'error');
  const noReadingAlerts = ocrReadings.status === 'success'
    && anomalies.status === 'success' && anomalies.value === 0
    && lowConfidence.status === 'success' && lowConfidence.value === 0;

  return (
    <div className="space-y-6 animate-fade-in">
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

      <div className="flex flex-wrap gap-x-6 gap-y-2">
        <ActiveCount label="المشتركون النشطون" state={customers} retry={loadCustomers} />
        <ActiveCount label="العدادات النشطة" state={meters} retry={loadMeters} />
      </div>

      <section aria-label="مؤشرات المشروع" className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <StatCard title="الإنتاج المقاس" value={showMetric(stats.waterProduction,' م³')} icon={Droplets} color="primary" />
        <StatCard title="الاستهلاك المفوتر" value={showMetric(stats.billedConsumption,' م³')} icon={Gauge}
          subtitle={`تغيّر مخزون الخزانات · ${showMetric(stats.tankStorageDelta,' م³')}`} />
        <StatCard title="فجوة الميزان المصححة" value={showMetric(correctedGap,' م³')} icon={TrendingDown}
          color={waterGapPercent === null ? 'neutral' : waterGapPercent > 30 ? 'error' : waterGapPercent > 15 ? 'warning' : 'success'}
          subtitle={waterGapPercent === null ? 'تعذرت المقارنة لعدم تزامن أيام قياس الإنتاج والاستهلاك أو غياب قياس لازم.' : `${showMetric(waterGapPercent,'%')} من مدخل النظام المصحح · حدود تنبيه تشغيلية 15% و30%`} />
        <StatCard title="الرصيد المستحق الحالي" value={stats.outstandingAmount == null ? 'غير متاح' : formatCurrency(stats.outstandingAmount)}
          icon={Wallet} subtitle={`كفاءة التحصيل · ${showMetric(collectionRate,'%')}`} />
      </section>
      <div className="grid gap-4 lg:grid-cols-2">
        <DashboardMetricChart title="ميزان المياه التشغيلي" unit=" م³" metrics={[
          {label:'الإنتاج المقاس',value:stats.waterProduction},{label:'الاستهلاك المسجل',value:waterBalanceComparable ? stats.waterConsumption : null},
          {label:'تغيّر مخزون الخزانات',value:stats.tankStorageDelta},{label:'الفجوة المصححة',value:stats.storageAdjustedGap},
        ]}/>
        <DashboardMetricChart title="الأداء المالي" unit=" ر.ي" metrics={[
          {label:'إجمالي الفواتير شاملاً المتأخرات',value:stats.totalRevenue},
          {label:'صافي الاستحقاقات الجديدة للفترة',value:stats.newInvoiced},{label:'المحصّل',value:stats.collectedRevenue},
        ]}/>
      </div>

      {/* Infrastructure Overview */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-4">
            <Droplets size={18} className="text-primary-600" />
            <h3 className="font-bold text-neutral-800">حالة الآبار</h3>
          </div>
          {stats.wells.length === 0 ? (
            <p className="text-sm text-neutral-600 py-4">لا توجد آبار مسجلة</p>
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
            <p className="text-sm text-neutral-600 py-4">لا توجد مضخات مسجلة</p>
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
          {orders.status !== 'success' ? (
            <PanelNotice label="أوامر الصيانة" status={orders.status} retry={loadOrders} />
          ) : orders.value.length === 0 ? (
            <p className="text-sm text-neutral-600 py-4">لا توجد أوامر صيانة</p>
          ) : (
            <div className="space-y-3">
              {orders.value.slice(0, 5).map((w) => (
                <div key={w.id} className="flex items-center justify-between text-sm">
                  <div className="min-w-0">
                    <span className="font-medium text-neutral-700">{w.work_order_number}</span>
                    <p className="text-xs text-neutral-400 truncate">{w.description}</p>
                  </div>
                  <Badge status={w.status} label={displayLabel(workOrderStatusLabels, w.status)} />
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
            <p className="text-sm text-neutral-600 py-4">لا توجد فواتير</p>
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
                        <Badge status={inv.status} label={displayLabel(invoiceStatusLabels, inv.status)} />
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
          {faults.status !== 'success' ? (
            <PanelNotice label="الأعطال" status={faults.status} retry={loadFaults} />
          ) : faults.value.length === 0 ? (
            <p className="text-sm text-neutral-600 py-4">لا توجد أعطال مسجلة</p>
          ) : (
            <div className="space-y-3">
              {faults.value.slice(0, 6).map((f) => (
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
                  <Badge status={f.status} label={displayLabel(faultStatusLabels, f.status)} />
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
            <h3 className="font-bold text-neutral-900">متابعة جودة القراءات ودعم القرار</h3>
          </div>
          <div className="grid grid-cols-2 lg:grid-cols-5 gap-3">
            <ActiveCount label="قراءات مستخرجة من الصور" state={ocrReadings} retry={loadOcrReadings} cardTone="text-neutral-900" />
            <ActiveCount label="قراءات غير اعتيادية" state={anomalies} retry={loadAnomalies} cardTone="text-error-700" />
            <ActiveCount label="قراءات آلية تحتاج تحققاً" state={lowConfidence} retry={loadLowConfidence} cardTone="text-warning-800" />
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">الفجوة المائية</p><p className="text-xl font-bold">{waterGapPercent === null ? '—' : formatNumber(waterGapPercent) + '%'}</p></div>
            <div className="rounded-xl bg-white p-3 border border-neutral-100"><p className="text-xs text-neutral-400">أعطال مفتوحة</p><p className="text-xl font-bold">{formatNumber(openFaults?.length)}</p></div>
          </div>
          <div className="mt-4 rounded-xl bg-white border border-neutral-100 p-4">
            <p className="text-sm font-semibold text-neutral-800 mb-2">دعم القرار</p>
            <ul className="text-sm text-neutral-600 space-y-1">
              {indicatorsFailed && <li>• تعذر تقييم جميع مؤشرات القراءات. أعد تحميل المؤشرات المتعذرة قبل اتخاذ القرار.</li>}
              {anomalies.status === 'success' && anomalies.value > 0 && <li>• مراجعة القراءات الشاذة قبل اعتمادها في الفوترة.</li>}
              {lowConfidence.status === 'success' && lowConfidence.value > 0 && <li>• التحقق من صور العدادات ذات الثقة المنخفضة.</li>}
              {waterGapPercent !== null && waterGapPercent > 30 && <li>• فتح تحليل فاقد تشغيلي/شبكي لأن الفجوة المائية تجاوزت 30%.</li>}
              {openFaults?.some(f => f.severity === 'critical') && <li>• إعطاء أولوية للأعطال الحرجة المفتوحة.</li>}
              {noReadingAlerts && (waterGapPercent === null || waterGapPercent <= 30) && openFaults && !openFaults.some(f => f.severity === 'critical') && <li>• لا توجد إشارة حرجة تلقائياً من البيانات الحالية؛ استمر في دورة القياس والتحقق.</li>}
            </ul>
            <p className="text-xs text-neutral-400 mt-3">التوصيات تفسيرية ولا تنفذ أي تغيير تلقائياً. مساعد ميزان يعمل ضمن صلاحيات المشروع ويعتمد على البيانات المصرح بها.</p>
          </div>
        </div>
      )}

    </div>
  );
}
