import { toArabicError } from '@/lib/arabic-error';
import { metric, showMetric } from '@/lib/supervisory-reports';
import { startAuthenticatedRealtime, subscribeWithRefresh } from '@/lib/realtime-subscription';
import { useEffect, useState, useCallback, useRef } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import { PeriodClosure } from '@/components/PeriodClosure';
import { useProject } from '@/context/ProjectContext';
import { StatCard } from '@/components/ui/StatCard';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import { formatDateTime, formatNumber, formatCurrency, formatDate, workOrderTypeLabels, workOrderPriorityLabels, workOrderStatusLabels } from '@/lib/utils';
import { assertReportRowsComplete, getYemenBusinessDate, getExclusiveDateEnd, isValidDateRange, isValidIsoDate, toYemenBoundaryUtc, serializeCsv } from '@/lib/report-utils';
import {
  BarChart3, Droplets, Users, Receipt, AlertTriangle,
  Wrench, TrendingDown, Activity, Download, FileText,
} from 'lucide-react';

export function ReportsPage() {
  const { currentProject } = useProject();
  const { profile, session, loading: authLoading, user } = useAuth();
  const realtimeUserId = authLoading ? undefined : user?.id;
  const realtimeToken = authLoading ? undefined : session?.access_token;
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [periodStart, setPeriodStart] = useState(() => `${getYemenBusinessDate().slice(0, 4)}-01-01`);
  const [periodEnd, setPeriodEnd] = useState(() => getYemenBusinessDate());
  const fetchGeneration = useRef(0);
  const [maintenanceReport, setMaintenanceReport] = useState<any | null>(null);
  const [operationalReport, setOperationalReport] = useState<any | null>(null);
  const validPeriod = isValidDateRange(periodStart, periodEnd);
  const periodEndExclusive = isValidIsoDate(periodEnd) ? getExclusiveDateEnd(periodEnd) : periodEnd;
  const periodStartAt = isValidIsoDate(periodStart) ? toYemenBoundaryUtc(periodStart) : periodStart;
  const periodEndExclusiveAt = isValidIsoDate(periodEndExclusive) ? toYemenBoundaryUtc(periodEndExclusive) : periodEndExclusive;
  const [data, setData] = useState({
    customers: 0,
    meters: 0,
    invoices: [] as any[],
    readingCount: 0,
    faultCount: 0,
    faults: [] as any[],
    workOrders: [] as any[],
    wellCount: 0,
    pumpCount: 0,
    assetCount: 0,
    assets: [] as any[],
    interruptions: [] as any[],
  });

  const fetchData = useCallback(async (silent = false) => {
    if (!currentProject) { fetchGeneration.current += 1; setLoading(false); return; }
    if (!validPeriod) {
      fetchGeneration.current += 1;
      setLoading(false);
      return;
    }
    const requestGeneration = ++fetchGeneration.current;
    if (!silent) setLoading(true);
    setError(null);
    const pid = currentProject.id;
    try {
      const [c, m, inv, r, f, wo, w, p, a, assetRows, si, operational] = await Promise.all([
        supabase.from('customers').select('id', { count: 'exact', head: true }).eq('project_id', pid),
        supabase.from('meters').select('id', { count: 'exact', head: true }).eq('project_id', pid),
        supabase.from('invoices').select('invoice_number,total_amount,grand_total,amount_paid,balance,status,issue_date', { count: 'exact' }).eq('project_id', pid).gte('issue_date', periodStartAt).lt('issue_date', periodEndExclusiveAt),
        supabase.from('meter_readings').select('id', { count: 'exact', head: true }).eq('project_id', pid).gte('reading_date', periodStartAt).lt('reading_date', periodEndExclusiveAt),
        supabase.from('faults').select('fault_number,fault_type,severity,status,reported_at', { count: 'exact' }).eq('project_id', pid).gte('reported_at', periodStartAt).lt('reported_at', periodEndExclusiveAt),
        supabase.from('maintenance_work_orders').select('work_order_number,type,priority,status,assigned_to,scheduled_date,completed_date,closed_at,created_at', { count: 'exact' }).eq('project_id', pid).or(`and(created_at.gte.${periodStartAt},created_at.lt.${periodEndExclusiveAt}),and(completed_date.gte.${periodStartAt},completed_date.lt.${periodEndExclusiveAt}),and(closed_at.gte.${periodStartAt},closed_at.lt.${periodEndExclusiveAt})`),
        supabase.from('wells').select('id', { count: 'exact', head: true }).eq('project_id', pid),
        supabase.from('pumps').select('id', { count: 'exact', head: true }).eq('project_id', pid),
        supabase.from('assets').select('id', { count: 'exact', head: true }).eq('project_id', pid),
        supabase.from('assets').select('asset_code,name_ar,category,status,purchase_cost', { count: 'exact' }).eq('project_id', pid),
        supabase.from('service_interruptions').select('interruption_number,interruption_type,severity,status,started_at,affected_subscribers,potentially_affected_production_m3,coverage_equivalent_person_days', { count: 'exact' }).eq('project_id', pid).lt('started_at', periodEndExclusiveAt).or(`restored_at.is.null,restored_at.gte.${periodStartAt}`).order('started_at',{ ascending: false }),
        supabase.rpc('mizan_operational_report', {
          p_project_id: pid, p_period_start: periodStart, p_period_end: periodEndExclusive,
        }),
      ]);
      if (requestGeneration !== fetchGeneration.current) return;
      const firstError = c.error || m.error || inv.error || r.error || f.error || wo.error || w.error || p.error || a.error || assetRows.error || si.error || operational.error;
      if (firstError) throw firstError;
      assertReportRowsComplete(inv.data, inv.count, 'الفواتير');
      assertReportRowsComplete(f.data, f.count, 'الأعطال');
      assertReportRowsComplete(wo.data, wo.count, 'أوامر الصيانة');
      assertReportRowsComplete(assetRows.data, assetRows.count, 'الأصول');
      assertReportRowsComplete(si.data, si.count, 'التوقفات');
      setOperationalReport(operational.data);
      setData({
        customers: c.count || 0,
        meters: m.count || 0,
        invoices: inv.data || [],
        readingCount: r.count || 0,
        faultCount: f.count || 0,
        faults: f.data || [],
        workOrders: wo.data || [],
        wellCount: w.count || 0,
        pumpCount: p.count || 0,
        assetCount: a.count || 0,
        assets: assetRows.data || [],
        interruptions: si.data || [],
      });
    } catch (err) {
      if (requestGeneration !== fetchGeneration.current) return;
      setError(toArabicError(err));
    } finally {
      if (requestGeneration === fetchGeneration.current) setLoading(false);
    }
  }, [currentProject, periodStart, periodEnd, periodEndExclusive, periodStartAt, periodEndExclusiveAt, validPeriod]);

  useEffect(() => { fetchData(false); }, [fetchData]);

  useEffect(() => {
    if (!currentProject || !validPeriod) return;
    let active = true;
    void supabase.rpc('mizan_maintenance_report', {
      p_project_id: currentProject.id,
      p_period_start: periodStart,
      p_period_end: periodEndExclusive,
    }).then(({ data: result, error: rpcError }) => {
      if (!active) return;
      if (rpcError) setError(toArabicError(rpcError));
      else setMaintenanceReport(result as any);
    });
    return () => { active = false; };
  }, [currentProject, periodStart, periodEnd, periodEndExclusive, validPeriod]);

  useEffect(() => {
    if (!currentProject || !realtimeUserId || !realtimeToken) return;
    return startAuthenticatedRealtime(supabase, realtimeToken, () => {
      const channel = supabase.channel(`mizan-reports-${currentProject.id}`)
        .on('postgres_changes', { event: '*', schema: 'public', table: 'meter_readings', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'invoices', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); })
        .on('postgres_changes', { event: '*', schema: 'public', table: 'payments', filter: `project_id=eq.${currentProject.id}` }, () => { void fetchData(true); });
      const refresh = () => { void fetchData(true); };
      const stop = subscribeWithRefresh(channel, 'reports', refresh);
      window.addEventListener('focus', refresh);
      return () => {
        stop();
        window.removeEventListener('focus', refresh);
        void supabase.removeChannel(channel);
      };
    });
  }, [currentProject, fetchData, realtimeUserId, realtimeToken]);

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;
  if (loading) return <LoadingSpinner label="جاري تحليل البيانات..." />;
  if (error) return <ErrorState message={error} onRetry={fetchData} />;

  const report = operationalReport || {};
  const totalRevenue = Number(report.invoiced_amount || 0);
  const newInvoiced = report.period_new_invoiced_amount == null ? 'غير متاح' : formatCurrency(Number(report.period_new_invoiced_amount));
  const collected = Number(report.approved_collected_amount || 0);
  const outstanding = Number(report.current_outstanding_amount || 0);
  const production = Number(report.production_m3 || 0);
  const consumption = Number(report.recorded_consumption_m3 || 0);
  const waterBalanceGap = Number(report.water_balance_gap_m3 || 0);
  const tankStorageDelta = report.tank_storage_adjusted === true && report.tank_storage_delta_m3 != null ? Number(report.tank_storage_delta_m3) : null;
  const adjustedGap = report.water_balance_adjusted_gap_m3 == null ? null : Number(report.water_balance_adjusted_gap_m3);
  const tankStorageLabel = tankStorageDelta === null ? 'غير متاح — قياسات الحدود ناقصة' : `${formatNumber(tankStorageDelta)} م³`;
  const adjustedGapLabel = adjustedGap === null ? 'غير متاحة' : `${formatNumber(adjustedGap)} م³`;
  const waterBalanceComparable = report.data_quality?.water_balance_is_comparable === true;
  const waterGapPercent = waterBalanceComparable && production > 0 ? (waterBalanceGap / production) * 100 : null;
  const netBilling = metric(report.period_new_invoiced_amount);
  const collectionRate = netBilling !== null && netBilling > 0 ? collected / netBilling * 100 : null;
  const openFaults = Number(report.open_fault_count || 0);
  const openWOs = Number(maintenanceReport?.work_orders_open_at_end ?? report.open_maintenance_count ?? 0);
  const anomalies = Number(report.reading_anomaly_count || 0);
  const periodReadings = Number(report.reading_count || 0);
  const dataCoverage = data.meters > 0 ? Math.min(periodReadings / data.meters * 100, 100) : 0; // coverage proxy, not completeness
  const startedInterruptions = Number(report.service_interruption_count || 0);
  const coverageEquivalent = report.coverage_equivalent_person_days == null ? null : Number(report.coverage_equivalent_person_days);
  const openInterruptions = Number(report.open_service_interruption_count || 0);

  const printReport = (title: string, body: string) => {
    const filename = `${currentProject.name_ar} - ${title}`;
    const printWindow = window.open('', '_blank');
    if (!printWindow) { setError('تعذر فتح نافذة الطباعة. اسمح بالنوافذ المنبثقة ثم أعد المحاولة.'); return; }
    printWindow.opener = null;
    const escapeHtml = (value: unknown) => String(value ?? '')
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#039;');
    printWindow.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${escapeHtml(filename)}</title>
      <style>@page{size:A4;margin:14mm}body{font-family:Arial,Tahoma,sans-serif;color:#17202a;line-height:1.6;font-size:12px}h1{font-size:20px;margin:0 0 4px}h2{font-size:15px;margin:18px 0 8px;border-bottom:1px solid #ddd;padding-bottom:5px}.meta{color:#667085;margin-bottom:18px}.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}.card{border:1px solid #ddd;padding:9px}.label{color:#667085;font-size:10px}.value{font-size:16px;font-weight:700}table{width:100%;border-collapse:collapse;margin-top:8px}th,td{border:1px solid #ddd;padding:6px;text-align:right}th{background:#f5f5f5}.footer{margin-top:22px;color:#667085;font-size:10px}</style></head><body>
      <h1>${escapeHtml(title)}</h1><div class="meta">المشروع: <strong>${escapeHtml(currentProject.name_ar)}</strong><br>الفترة: <strong>${escapeHtml(periodStart)} → ${escapeHtml(periodEnd)}</strong><br>تاريخ الإصدار: ${escapeHtml(formatDateTime(new Date().toISOString()))}</div>
      ${body}<div class="footer">تم إنشاء التقرير من MIZAN AI — البيانات المتاحة للمشروع وقت الإصدار.</div>
      <script>window.onload=function(){window.print();}</script></body></html>`);
    printWindow.document.close();
  };

  const exportPDF = (type: 'full' | 'maintenance') => {
    const escapeHtml = (value: unknown) => String(value ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#039;');
    if (type === 'maintenance') {
      const reportLabel = `${periodStart} → ${periodEnd}`;
      const rows = data.workOrders.map((w: any) => `<tr><td>${escapeHtml(w.work_order_number)}</td><td>${escapeHtml(workOrderTypeLabels[w.type] || 'غير محدد')}</td><td>${escapeHtml(workOrderPriorityLabels[w.priority] || 'غير محدد')}</td><td>${escapeHtml(workOrderStatusLabels[w.status] || 'غير محدد')}</td><td>${escapeHtml(w.assigned_to || '—')}</td><td>${escapeHtml(formatDate(w.scheduled_date))}</td><td>${escapeHtml(formatDate(w.completed_date))}</td><td>${escapeHtml(formatDate(w.closed_at))}</td></tr>`).join('');
      const m = maintenanceReport || {};
      printReport(`تقرير الصيانة - ${reportLabel}`, `<div class="grid">
        <div class="card"><div class="label">أوامر الصيانة المنشأة</div><div class="value">${m.work_orders_created ?? 0}</div></div>
        <div class="card"><div class="label">المكتملة خلال الفترة</div><div class="value">${m.work_orders_completed ?? 0}</div></div>
        <div class="card"><div class="label">المغلقة</div><div class="value">${m.work_orders_closed ?? 0}</div></div>
        <div class="card"><div class="label">المفتوحة عند نهاية الشهر</div><div class="value">${m.work_orders_open_at_end ?? 0}</div></div>
        <div class="card"><div class="label">الأعطال المبلغ عنها</div><div class="value">${m.faults_reported ?? 0}</div></div>
        <div class="card"><div class="label">تكلفة الصيانة</div><div class="value">${formatCurrency(Number(m.total_maintenance_cost || 0))}</div></div>
        <div class="card"><div class="label">ساعات التوقف المسجلة</div><div class="value">${formatNumber(Number(m.total_downtime_hours || 0))}</div></div>
        <div class="card"><div class="label">متوسط زمن الحل</div><div class="value">${m.average_resolution_hours == null ? '—' : formatNumber(Number(m.average_resolution_hours)) + ' ساعة'}</div></div>
      </div><h2>تفاصيل دورة الصيانة خلال الفترة</h2><table><thead><tr><th>رقم الأمر</th><th>النوع</th><th>الأولوية</th><th>الحالة</th><th>المسؤول</th><th>الموعد</th><th>اكتمل</th><th>أُغلق</th></tr></thead><tbody>${rows || '<tr><td colspan="8">لا توجد حركة صيانة مسجلة لهذه الفترة.</td></tr>'}</tbody></table><p class="footer">المؤشرات الحسابية في هذا القسم صادرة من قاعدة البيانات وفق الفترة المختارة، وليست تقديرات واجهة.</p>`);
      return;
    }
    printReport('التقرير التشغيلي الشامل', `<div class="grid">
      <div class="card"><div class="label">معدل التحصيل</div><div class="value">${showMetric(collectionRate,'%')}</div></div>
      <div class="card"><div class="label">الفجوة المائية</div><div class="value">${waterGapPercent === null ? '—' : formatNumber(waterGapPercent)+'%'}</div></div>
      <div class="card"><div class="label">تغطية القراءات</div><div class="value">${formatNumber(dataCoverage)}%</div></div>
      <div class="card"><div class="label">الفواتير</div><div class="value">${Number(report.invoice_count || 0)}</div></div>
      <div class="card"><div class="label">أعطال مفتوحة</div><div class="value">${openFaults}</div></div>
      <div class="card"><div class="label">أوامر صيانة مفتوحة</div><div class="value">${openWOs}</div></div>
    </div><h2>ميزان المياه</h2><table><tbody><tr><th>الإنتاج خلال الفترة المسجل للآبار</th><td>${formatNumber(production)} م³</td></tr><tr><th>الاستهلاك المسجل من القراءات</th><td>${formatNumber(consumption)} م³</td></tr><tr><th>فجوة ميزان المياه</th><td>${waterBalanceComparable ? formatNumber(waterBalanceGap)+' م³' : 'غير متاحة — فترات القياس غير متطابقة أو البيانات ناقصة'}</td></tr><tr><th>تغيّر مخزون الخزانات</th><td>${tankStorageLabel}</td></tr><tr><th>الفجوة المصححة</th><td>${adjustedGapLabel}</td></tr><tr><th>التصنيف</th><td>${waterBalanceComparable ? 'فجوة ميزان المياه وليست NRW نهائياً' : 'غير مكتمل'}</td></tr></tbody></table>
    <h2>الإيرادات والتحصيل</h2><table><tbody><tr><th>إجمالي الفواتير شاملاً المتأخرات</th><td>${formatCurrency(totalRevenue)}</td></tr><tr><th>صافي الاستحقاقات الجديدة للفترة</th><td>${newInvoiced}</td></tr><tr><th>التحصيل المعتمد</th><td>${formatCurrency(collected)}</td></tr><tr><th>الرصيد المستحق الحالي</th><td>${formatCurrency(outstanding)}</td></tr></tbody></table>`);
  };

  const exportCSV = (type: string) => {
    let rows: (string | number)[][] = [];
    let filename = '';

    switch (type) {
      case 'production':
        filename = 'production_report';
        rows = [['المؤشر', 'القيمة', 'المصدر', 'الفترة']];
        rows.push(['الإنتاج المسجل', production, 'قاعدة البيانات', `${periodStart} → ${periodEnd}`]);
        rows.push(['الاستهلاك المسجل', consumption, 'قاعدة البيانات', `${periodStart} → ${periodEnd}`]);
        break;
      case 'nrw':
        filename = 'nrw_report';
        rows = [['الإنتاج (م³)', 'الاستهلاك (م³)', 'فجوة ميزان المياه (م³)', 'الحالة']];
        rows.push([production, consumption, waterBalanceComparable ? waterBalanceGap : '—', waterBalanceComparable ? 'قابلة للمقارنة' : 'غير مكتملة']);
        rows[0].push('تغيّر المخزون (م³)', 'الفجوة المصححة (م³)');
        rows[1].push(tankStorageDelta ?? '—', adjustedGap ?? '—');
        break;
      case 'revenue':
        filename = 'revenue_report';
        rows = [['رقم الفاتورة', 'الاستحقاق الجديد', 'الإجمالي شاملاً المتأخرات', 'المدفوع', 'المتبقي', 'الحالة', 'التاريخ']];
        data.invoices.forEach((i: any) => {
          rows.push([i.invoice_number, Number(i.total_amount || 0), Number(i.grand_total || 0), Number(i.amount_paid || 0), Number(i.balance || 0), i.status, formatDate(i.issue_date)]);
        });
        break;
      case 'customers':
        filename = 'customers_report';
        rows = [['عدد المشتركين', 'عدد العدادات', 'عدد الفواتير', 'عدد القراءات']];
        rows.push([data.customers, data.meters, Number(report.invoice_count || 0), periodReadings]);
        break;
      case 'faults':
        filename = 'faults_report';
        rows = [['رقم العطل', 'النوع', 'الخطورة', 'الحالة', 'التاريخ']];
        data.faults.forEach((f: any) => {
          rows.push([f.fault_number, f.fault_type || '', f.severity, f.status, formatDate(f.reported_at)]);
        });
        break;
      case 'interruptions':
        filename = 'service_interruptions_report';
        rows = [['رقم التوقف','النوع','الخطورة','الحالة','بداية التوقف','المشتركون المتأثرون','الإنتاج المحتمل المتأثر م3']];
        data.interruptions.forEach((x:any) => rows.push([x.interruption_number,x.interruption_type||'',x.severity,x.status,formatDate(x.started_at),String(x.affected_subscribers||0),String(x.potentially_affected_production_m3||0)]));
        break;
      case 'assets':
        filename = 'assets_report';
        rows = [['الرمز', 'الاسم', 'التصنيف', 'الحالة', 'التكلفة']];
        data.assets.forEach((a: any) => {
          rows.push([a.asset_code, a.name_ar, a.category || '', a.status, String(a.purchase_cost || 0)]);
        });
        break;
      case 'quality':
        filename = 'data_quality_report';
        rows = [['عدد العدادات', 'عدد القراءات', 'قراءات شاذة', 'تغطية القراءات (%)']];
        rows.push([data.meters, periodReadings, anomalies, dataCoverage.toFixed(1)]);
        break;
      case 'performance':
        filename = 'performance_report';
        rows = [['المؤشر', 'القيمة']];
        rows.push(['معدل التحصيل (%)', collectionRate ?? '—']);
        rows.push(['إدخال النظام (م³)', report.system_input_m3 ?? '—']);
        rows.push(['الاستهلاك المفوتر (م³)', report.billed_consumption_m3 ?? '—']);
        rows.push(['الفاقد NRW (م³)', report.nrw_m3 ?? '—']);
        rows.push(['الفاقد NRW (%)', report.nrw_percent ?? '—']);
        rows.push(['فجوة ميزان المياه (م³)', waterBalanceComparable ? waterBalanceGap : '—']);
        rows.push(['تغطية القراءات (%)', dataCoverage]);
        rows.push(['أعطال مفتوحة', openFaults]);
        rows.push(['أوامر صيانة معلقة', openWOs]);
        break;
      default:
        return;
    }

    const csv = serializeCsv(rows);
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `${filename}_${new Date().toISOString().split('T')[0]}.csv`;
    link.click();
    URL.revokeObjectURL(url);
  };

  const reports = [
    { id: 'production', title: 'تقرير الإنتاج والاستهلاك', desc: 'إنتاج المياه مقابل الاستهلاك المسجل', icon: Droplets, color: 'primary' },
    { id: 'nrw', title: 'تقرير الفجوة المائية', desc: 'يظهر فقط عند توفر قياسات متزامنة لنفس الفترة', icon: TrendingDown, color: 'warning' },
    { id: 'revenue', title: 'تقرير الإيرادات والتحصيل', desc: 'الإيرادات، المحصّل، المتأخرات', icon: Receipt, color: 'success' },
    { id: 'customers', title: 'تقرير المشتركين', desc: 'إحصائيات المشتركين والأنواع', icon: Users, color: 'accent' },
    { id: 'faults', title: 'تقرير الأعطال والصيانة', desc: 'الأعطال، أوامر الصيانة، الأوقات', icon: AlertTriangle, color: 'error' },
    { id: 'interruptions', title: 'تقرير التوقفات', desc: 'الانقطاعات النشطة أو المتداخلة مع الفترة', icon: AlertTriangle, color: 'error' },
    { id: 'assets', title: 'تقرير الأصول', desc: 'الأصول وحالتها ودورة الحياة', icon: Wrench, color: 'neutral' },
    { id: 'quality', title: 'تقرير جودة البيانات', desc: 'اكتمال البيانات والقراءات الشاذة', icon: Activity, color: 'primary' },
    { id: 'performance', title: 'تقرير الأداء التشغيلي', desc: 'مؤشرات الأداء الرئيسية', icon: BarChart3, color: 'accent' },
  ];

  return (
    <div className="space-y-6 animate-fade-in">
      <div>
        <h1 className="text-2xl font-bold text-neutral-900">التقارير والتحليلات</h1>
        <p className="text-sm text-neutral-500 mt-1">{currentProject.name_ar}</p>
      </div>

      <div className="flex flex-wrap items-center gap-2 print:hidden">
        <button disabled={!validPeriod} onClick={() => void fetchData(true)} className="btn-primary flex items-center gap-2 disabled:opacity-50"><Activity size={16} /> تطبيق الفترة</button>
        <input aria-label="بداية الفترة" aria-invalid={!validPeriod} aria-describedby="report-period-error" dir="ltr" lang="en-US" type="date" className="input-field w-auto" value={periodStart} onChange={e=>setPeriodStart(e.target.value)} />
        <input aria-label="نهاية الفترة" aria-invalid={!validPeriod} aria-describedby="report-period-error" dir="ltr" lang="en-US" type="date" className="input-field w-auto" value={periodEnd} onChange={e=>setPeriodEnd(e.target.value)} />
        {!validPeriod && <p id="report-period-error" role="alert" className="basis-full text-sm text-error-700">يجب إدخال تاريخين صحيحين، وأن تكون نهاية الفترة مساوية للبداية أو بعدها.</p>}
        <button onClick={() => exportPDF('full')} className="btn-secondary flex items-center gap-2"><FileText size={16} /> PDF للفترة</button>
        <button onClick={() => exportPDF('maintenance')} className="btn-secondary flex items-center gap-2"><FileText size={16} /> PDF الصيانة</button>
      </div>

      {validPeriod && profile && (
        <PeriodClosure key={`${profile.id}:${currentProject.id}:${periodStart}:${periodEndExclusive}`}
          projectId={currentProject.id} periodStart={periodStart} periodEnd={periodEndExclusive}
          canClose={profile.role === 'project_manager' && profile.project_id === currentProject.id && currentProject.status === 'active'} />
      )}

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="معدل التحصيل" value={showMetric(collectionRate,'%')} icon={Receipt} color={collectionRate === null ? 'neutral' : collectionRate > 60 ? 'success' : 'warning'} />
        <StatCard title="نسبة الفجوة المائية" value={waterGapPercent === null ? "غير متاح" : `${formatNumber(waterGapPercent)}%`} icon={TrendingDown} color={waterGapPercent === null ? "neutral" : "warning"} />
        <StatCard title="تغطية القراءات" value={`${formatNumber(dataCoverage)}%`} icon={Activity} color={dataCoverage > 80 ? 'success' : 'warning'} />
        <StatCard title="قراءات شاذة" value={formatNumber(anomalies)} icon={AlertTriangle} color={anomalies > 0 ? 'error' : 'neutral'} />
        <StatCard title="تغيّر مخزون الخزانات" value={tankStorageLabel} icon={Droplets} />
        <StatCard title="الفجوة المصححة بمخزون الخزانات" value={adjustedGapLabel} icon={TrendingDown} />
        <StatCard title="الانقطاعات التي بدأت خلال الفترة" value={formatNumber(startedInterruptions)} icon={AlertTriangle} color="neutral" />
        {coverageEquivalent !== null && <StatCard title="التغطية النظرية للانقطاعات التي بدأت خلال الفترة" value={`${formatNumber(coverageEquivalent)} شخص-يوم`} icon={Users} color="neutral" />}
        <StatCard title="توقفات مفتوحة" value={formatNumber(openInterruptions)} icon={AlertTriangle} color={openInterruptions > 0 ? 'warning' : 'success'} />
      </div>

      <div className="card p-6">
        <div className="flex items-center gap-2 mb-4">
          <Droplets size={20} className="text-primary-600" />
          <h2 className="text-lg font-bold text-neutral-800">ميزان المياه</h2>
        </div>
        <section aria-label="مؤشرات ميزان المياه" className="mb-4 space-y-3">
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard title="إدخال النظام" value={showMetric(metric(report.system_input_m3),' م³')} icon={Droplets}/>
            <StatCard title="تغيّر الخزانات" value={tankStorageLabel} icon={Droplets}/>
            <StatCard title="الاستهلاك المفوتر" value={showMetric(metric(report.billed_consumption_m3),' م³')} icon={Activity}/>
            <StatCard title="الفاقد المائي NRW" value={showMetric(metric(report.nrw_m3),' م³')}
              subtitle={showMetric(metric(report.nrw_percent),'%')} icon={TrendingDown}/>
          </div>
          <p className="text-sm">قياسات الإنتاج {report.has_production_measurement ? 'متاحة' : 'ناقصة'} ·
            الاستهلاك {report.has_consumption_measurement ? 'متاح' : 'ناقص'} ·
            الخزانات {report.has_tank_measurement ? 'متاحة' : 'ناقصة'}</p>
          {report.nrw_m3 == null && <p className="text-sm text-amber-800">يتطلب حساب الفاقد إدخالاً موجباً وقياسات متزامنة وفوترة مطابقة للاستهلاك.</p>}
        </section>
        <div className="space-y-4">
          <div>
            <div className="flex justify-between text-sm mb-1.5">
              <span className="text-neutral-600">الإنتاج خلال الفترة</span>
              <span className="font-bold text-neutral-800">{formatNumber(production)} م³</span>
            </div>
            <div className="h-6 bg-neutral-100 rounded-lg overflow-hidden">
              <div role="progressbar" aria-label="الإنتاج المسجل خلال الفترة" aria-valuemin={0} aria-valuemax={100} aria-valuenow={100} className="h-full bg-primary-500 flex items-center justify-start px-2" style={{ width: '100%' }}>
                <span className="text-xs text-white font-medium">100%</span>
              </div>
            </div>
          </div>
          <div>
            <div className="flex justify-between text-sm mb-1.5">
              <span className="text-neutral-600">الاستهلاك المسجل من القراءات خلال الفترة</span>
              <span className="font-bold text-neutral-800">{formatNumber(consumption)} م³</span>
            </div>
            <div className="h-6 bg-neutral-100 rounded-lg overflow-hidden">
              <div role="progressbar" aria-label="نسبة الاستهلاك إلى الإنتاج" aria-valuemin={0} aria-valuemax={100} aria-valuenow={production > 0 ? Math.min(Math.max(consumption / production * 100, 0), 100) : 0} className="h-full bg-success-500 flex items-center justify-start px-2" style={{ width: `${production > 0 ? Math.min(Math.max(consumption / production * 100, 0), 100) : 0}%` }}>
                <span className="text-xs text-white font-medium">{production > 0 ? formatNumber(consumption / production * 100) : 0}%</span>
              </div>
            </div>
          </div>
          <div>
            <div className="flex justify-between text-sm mb-1.5">
              <span className="text-neutral-600">الفجوة المائية</span>
              <span className="font-bold text-neutral-700">
                {waterBalanceComparable ? `${formatNumber(waterBalanceGap)} م³` : 'تعذرت المقارنة لعدم تزامن أيام قياس الإنتاج والاستهلاك أو غياب أحد القياسين.'}
              </span>
            </div>
            <div className="h-6 bg-neutral-100 rounded-lg overflow-hidden">
              <div role="progressbar" aria-label="نسبة فجوة ميزان المياه من الإنتاج" aria-valuemin={0} aria-valuemax={100} aria-valuenow={waterBalanceComparable && production > 0 ? Math.min(Math.max(Math.abs(waterBalanceGap) / production * 100, 0), 100) : 0} className="h-full bg-neutral-300 flex items-center justify-start px-2" style={{ width: waterBalanceComparable && production > 0 ? `${Math.min(Math.max(Math.abs(waterBalanceGap) / production * 100, 0), 100)}%` : '0%' }}>
                <span className="text-xs text-white font-medium">{waterBalanceComparable ? formatNumber(Math.abs(waterBalanceGap) / Math.max(production, 1) * 100) + '%' : '—'}</span>
              </div>
            </div>
          </div>
        </div>
        <p className="text-xs text-neutral-500 mt-4">الفارق أعلاه هو فجوة ميزان المياه (الإنتاج − الاستهلاك المسجل) للفترة، وليس تقديراً نهائياً لـ NRW. لا يُعرض NRW كنسبة إلا بعد اكتمال أساس القياس المطلوب.</p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-3"><Receipt size={18} className="text-success-600" /><h3 className="font-bold text-neutral-800">الإيرادات</h3></div>
          <div className="space-y-2 text-sm">
            <div className="flex justify-between"><span className="text-neutral-400">إجمالي الفواتير شاملاً المتأخرات</span><span className="font-semibold text-neutral-700">{formatCurrency(totalRevenue)}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">صافي الاستحقاقات الجديدة للفترة</span><span className="font-semibold text-neutral-700">{newInvoiced}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">المحصّل</span><span className="font-semibold text-success-600">{formatCurrency(collected)}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">الرصيد المستحق الحالي</span><span className="font-semibold text-error-600">{formatCurrency(outstanding)}</span></div>
            <div className="flex justify-between border-t border-neutral-100 pt-2"><span className="text-neutral-400">عدد الفواتير</span><span className="font-semibold text-neutral-700">{Number(report.invoice_count || 0)}</span></div>
          </div>
        </div>
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-3"><AlertTriangle size={18} className="text-error-600" /><h3 className="font-bold text-neutral-800">الأعطال والصيانة</h3></div>
          <div className="space-y-2 text-sm">
            <div className="flex justify-between"><span className="text-neutral-400">إجمالي الأعطال</span><span className="font-semibold text-neutral-700">{data.faultCount}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">أعطال مفتوحة</span><span className="font-semibold text-error-600">{openFaults}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">أوامر صيانة مفتوحة</span><span className="font-semibold text-warning-600">{openWOs}</span></div>
            <div className="flex justify-between border-t border-neutral-100 pt-2"><span className="text-neutral-400">إجمالي الأصول</span><span className="font-semibold text-neutral-700">{data.assetCount}</span></div>
          </div>
        </div>
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-3"><Activity size={18} className="text-primary-600" /><h3 className="font-bold text-neutral-800">التشغيل</h3></div>
          <div className="space-y-2 text-sm">
            <div className="flex justify-between"><span className="text-neutral-400">الآبار</span><span className="font-semibold text-neutral-700">{data.wellCount}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">المضخات</span><span className="font-semibold text-neutral-700">{data.pumpCount}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">المشتركين</span><span className="font-semibold text-neutral-700">{formatNumber(data.customers)}</span></div>
            <div className="flex justify-between border-t border-neutral-100 pt-2"><span className="text-neutral-400">القراءات</span><span className="font-semibold text-neutral-700">{data.readingCount}</span></div>
          </div>
        </div>
      </div>

      <section className="card p-5 overflow-x-auto">
        <h2 className="text-lg font-bold text-neutral-800 mb-3">الانقطاعات النشطة أو المتداخلة مع الفترة</h2>
        {data.interruptions.length === 0 ? <p className="text-sm text-neutral-500">لا توجد انقطاعات متداخلة مع الفترة.</p> : (
          <table className="w-full text-sm text-right">
            <thead><tr>
              <th scope="col">رقم الانقطاع</th>
              <th scope="col">وقت البدء</th>
              <th scope="col">الإنتاج المحتمل المتأثر (م³)</th>
              <th scope="col">التغطية النظرية (شخص-يوم)</th>
            </tr></thead>
            <tbody>{data.interruptions.map(row => (
              <tr key={row.interruption_number} className="border-t border-neutral-100">
                <td className="py-2">{row.interruption_number}</td>
                <td>{formatDate(row.started_at)}</td>
                <td>{row.potentially_affected_production_m3 == null ? '—' : formatNumber(Number(row.potentially_affected_production_m3))}</td>
                <td>{row.coverage_equivalent_person_days == null ? '—' : formatNumber(Number(row.coverage_equivalent_person_days))}</td>
              </tr>
            ))}</tbody>
          </table>
        )}
      </section>

      <div>
        <h2 className="text-lg font-bold text-neutral-800 mb-3">التقارير المتاحة (تصدير CSV)</h2>
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          {reports.map((r, i) => {
            const Icon = r.icon;
            const colorMap: Record<string, string> = {
              primary: 'bg-primary-50 text-primary-700', accent: 'bg-accent-50 text-accent-700',
              success: 'bg-success-50 text-success-700', warning: 'bg-warning-50 text-warning-700',
              error: 'bg-error-50 text-error-700', neutral: 'bg-neutral-100 text-neutral-600',
            };
            return (
              <div key={i} className="card-hover p-5">
                <div className={`p-2.5 rounded-xl mb-3 ${colorMap[r.color]}`}><Icon size={20} /></div>
                <h3 className="font-bold text-neutral-900 text-sm">{r.title}</h3>
                <p className="text-xs text-neutral-500 mt-1">{r.desc}</p>
                <button aria-label={`تصدير ${r.title} بصيغة CSV`} onClick={() => exportCSV(r.id)} className="text-primary-600 text-xs font-medium mt-3 flex items-center gap-1 hover:text-primary-700 transition-smooth">
                  <Download size={14} /> تصدير CSV
                </button>
              </div>
            );
          })}
        </div>
      </div>

      <div className="card p-5 bg-neutral-50 border-neutral-200">
        <div className="flex items-start gap-3">
          <FileText size={20} className="text-neutral-400 shrink-0 mt-0.5" />
          <div>
            <h3 className="font-bold text-neutral-700 text-sm">ملاحظة حول جودة البيانات</h3>
            <p className="text-xs text-neutral-500 mt-1">
              جميع المؤشرات محسوبة من البيانات الفعلية في النظام. نسبة اكتمال البيانات: {formatNumber(dataCoverage)}%.
              المؤشرات قد تكون غير دقيقة إذا كانت بيانات القراءات غير مكتملة. يُنصح بإتمام دورة قراءة العدادات لتحسين دقة المؤشرات.
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}
