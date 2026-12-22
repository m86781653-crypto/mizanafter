import { toArabicError } from '@/lib/arabic-error';
import { metric, showMetric } from '@/lib/supervisory-reports';
import { printText, renderReportPrint, type ReportPrintModel } from '@/lib/report-print';
import { canRequestProjectReport, downloadReport, portableReport } from '@/lib/report-export';
import { parseGovernedReport, reportSourceLabel, type GovernedReport, type ReportDetails } from '@/lib/governed-report';
import { startAuthenticatedRealtime, subscribeWithRefresh } from '@/lib/realtime-subscription';
import { useEffect, useState, useCallback, useRef } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import { PeriodClosure } from '@/components/PeriodClosure';
import { useProject } from '@/context/ProjectContext';
import { StatCard } from '@/components/ui/StatCard';
import { LoadingSpinner, ErrorState } from '@/lib/hooks';
import { formatDateTime, formatNumber, formatCurrency, formatDate, workOrderTypeLabels, workOrderPriorityLabels, workOrderStatusLabels } from '@/lib/utils';
import { getYemenBusinessDate, getExclusiveDateEnd, isValidDateRange, isValidIsoDate, serializeCsv } from '@/lib/report-utils';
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
  const [periodEnd, setPeriodEnd] = useState(() => getYemenBusinessDate());
  const [periodStart, setPeriodStart] = useState(() => `${periodEnd.slice(0, 4)}-01-01`);
  const fetchGeneration = useRef(0);
  const [loaded, setLoaded] = useState<{key:string; report:GovernedReport} | null>(null);
  const validPeriod = isValidDateRange(periodStart, periodEnd);
  const periodEndExclusive = isValidIsoDate(periodEnd) ? getExclusiveDateEnd(periodEnd) : periodEnd;
  const authorized = canRequestProjectReport(realtimeUserId, profile, currentProject);
  const selectionKey = JSON.stringify([profile?.id, profile?.role, profile?.tenant_id, currentProject?.id, periodStart, periodEndExclusive]);
  const governed = authorized && loaded?.key===selectionKey && validPeriod ? loaded.report : null;
  const completeReport = governed !== null && governed.report_source !== 'closed_legacy' && governed.report_snapshot.details !== null;
  const data: ReportDetails = governed?.report_snapshot.details ?? {
    customers:0,meters:0,readingCount:0,faultCount:0,wellCount:0,pumpCount:0,assetCount:0,
    invoices:[],faults:[],workOrders:[],assets:[],interruptions:[],
  };
  const maintenanceReport = governed?.report_snapshot.maintenance ?? null;
  const operationalReport = governed?.report_snapshot.operation ?? null;

  const fetchData = useCallback(async (silent = false) => {
    const requestGeneration = ++fetchGeneration.current;
    if (!authorized || !currentProject || !profile || !validPeriod) { setLoading(false); setError(null); return; }
    if (!silent) setLoading(true);
    setError(null);
    try {
      const result = await supabase.rpc('mizan_governed_report', {
        p_project_id:currentProject.id,p_period_start:periodStart,p_period_end:periodEndExclusive,
      });
      if (requestGeneration !== fetchGeneration.current) return;
      if (result.error) throw result.error;
      const parsed = parseGovernedReport(result.data,currentProject.id,periodStart,periodEndExclusive);
      if (!parsed) throw new Error('تعذر التحقق من عقد التقرير المحكوم للفترة المحددة.');
      setLoaded({key:selectionKey,report:parsed});
    } catch (err) {
      if (requestGeneration !== fetchGeneration.current) return;
      setLoaded(null);
      setError(toArabicError(err));
    } finally {
      if (requestGeneration === fetchGeneration.current) setLoading(false);
    }
  }, [authorized,currentProject,profile,periodStart,periodEndExclusive,validPeriod,selectionKey]);

  useEffect(() => { void fetchData(false); }, [fetchData]);

  useEffect(() => {
    if (!authorized || !currentProject || !realtimeUserId || !realtimeToken) return;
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
  }, [authorized, currentProject, fetchData, realtimeUserId, realtimeToken]);

  if (!currentProject) return <div className="text-center py-20 text-neutral-400">اختر مشروعاً للبدء</div>;

  if (authLoading) return <LoadingSpinner label="جاري التحقق من صلاحية التقرير..." />;
  if (!authorized) return <p role="alert">لا تملك صلاحية عرض تقارير هذا المشروع.</p>;

  const report = operationalReport ?? {};
  const totalRevenue = metric(report.invoiced_amount);
  const newInvoiced = metric(report.period_new_invoiced_amount) === null ? 'غير متاح' : formatCurrency(metric(report.period_new_invoiced_amount));
  const collected = metric(report.approved_collected_amount);
  const outstanding = metric(report.current_outstanding_amount);
  const production = report.water_balance_has_production===true ? metric(report.production_m3) : null;
  const consumption = report.water_balance_has_consumption===true ? metric(report.recorded_consumption_m3) : null;
  const waterBalanceGap = metric(report.water_balance_gap_m3);
  const tankStorageDelta = report.tank_storage_adjusted===true ? metric(report.tank_storage_delta_m3) : null;
  const adjustedGap = metric(report.water_balance_adjusted_gap_m3);
  const tankStorageLabel = tankStorageDelta===null ? 'غير متاح — قياسات الحدود ناقصة' : showMetric(tankStorageDelta,' م³');
  const adjustedGapLabel = showMetric(adjustedGap,' م³');
  const waterBalanceComparable = report.data_quality?.water_balance_is_comparable===true;
  const waterGapPercent = metric(report.water_balance_gap_percent);
  const consumptionPercent = metric(report.consumption_to_production_percent);
  const collectionRate = metric(report.collection_efficiency_percent);
  const openFaults = metric(report.open_fault_count);
  const openWOs = metric(maintenanceReport?.work_orders_open_at_end ?? report.open_maintenance_count);
  const anomalies = metric(report.reading_anomaly_count);
  const periodReadings = metric(report.reading_count);
  const dataCoverage = metric(report.reading_coverage_percent);
  const startedInterruptions = metric(report.service_interruption_count);
  const coverageEquivalent = metric(report.coverage_equivalent_person_days);
  const openInterruptions = metric(report.open_service_interruption_count);
  const sourceLabel = governed ? reportSourceLabel(governed) : '';
  const projectName = governed?.report_snapshot.identity?.project_name ?? currentProject.name_ar;
  const outstandingLabel = governed?.report_source==='closed' ? 'الرصيد الملحوظ عند الإقفال' : 'الرصيد المستحق الحالي';
  const barWidth = (value: number | null) => value===null ? 0 : Math.min(Math.max(value,0),100);

  const printReport = (title: string, content: Pick<ReportPrintModel, 'cards' | 'sections'>) => {
    if (!governed || loading || error) return;
    const printWindow = window.open('', '_blank');
    if (!printWindow) { setError('تعذر فتح نافذة الطباعة. اسمح بالنوافذ المنبثقة ثم أعد المحاولة.'); return; }
    printWindow.opener = null;
    try {
      renderReportPrint(printWindow.document, {
        title, project: projectName, period: `${periodStart} → ${periodEnd}`,
        source: sourceLabel, closureId: governed.closure_id, observedAt: formatDateTime(governed.observed_at),
        issuedAt: formatDateTime(new Date().toISOString()), ...content,
      });
      printWindow.focus();
      printWindow.print();
    } catch {
      printWindow.close();
      setError('تعذر إعداد التقرير للطباعة.');
    }
  };

  const exportPDF = (type: 'full' | 'maintenance') => {
    if (!completeReport || loading || error) return;
    if (type === 'maintenance') {
      const m = maintenanceReport;
      printReport(`تقرير الصيانة - ${periodStart} → ${periodEnd}`, {
        cards: [
          ['أوامر الصيانة المنشأة', showMetric(metric(m?.work_orders_created))],
          ['المكتملة خلال الفترة', showMetric(metric(m?.work_orders_completed))],
          ['المغلقة', showMetric(metric(m?.work_orders_closed))],
          ['أوامر مفتوحة مسجلة قبل نهاية الفترة', showMetric(metric(m?.work_orders_open_at_end))],
          ['الأعطال المبلغ عنها', showMetric(metric(m?.faults_reported))],
          ['تكلفة الصيانة', metric(m?.total_maintenance_cost) === null ? 'غير متاح' : formatCurrency(metric(m?.total_maintenance_cost))],
          ['مدة أحداث الانقطاع المتداخلة', showMetric(metric(m?.total_downtime_hours), ' ساعة')],
          ['ساعات الانقطاعات داخل الفترة', showMetric(metric(m?.in_period_interruption_hours), ' ساعة')],
          ['متوسط زمن الحل', showMetric(metric(m?.average_resolution_hours), ' ساعة')],
        ],
        sections: [{
          title: 'تفاصيل دورة الصيانة خلال الفترة',
          headers: ['رقم الأمر', 'النوع', 'الأولوية', 'الحالة', 'المسؤول', 'الموعد', 'اكتمل', 'أُغلق'],
          rows: data.workOrders.map(w => [
            printText(w.work_order_number), workOrderTypeLabels[w.type] || 'غير محدد',
            workOrderPriorityLabels[w.priority] || 'غير محدد', workOrderStatusLabels[w.status] || 'غير محدد',
            printText(w.assigned_to), formatDate(w.scheduled_date), formatDate(w.completed_date), formatDate(w.closed_at),
          ]),
          emptyMessage: 'لا توجد حركة صيانة مسجلة لهذه الفترة.',
          note: 'المؤشرات الحسابية في هذا القسم صادرة من قاعدة البيانات وفق الفترة المختارة، وليست تقديرات واجهة.',
        }],
      });
      return;
    }
    printReport('التقرير التشغيلي الشامل', {
      cards: [
        ['معدل التحصيل', showMetric(collectionRate, '%')],
        ['الفجوة المائية', waterGapPercent === null ? '—' : formatNumber(waterGapPercent) + '%'],
        ['تغطية القراءات', showMetric(dataCoverage,'%')],
        ['الفواتير', showMetric(metric(report.invoice_count))],
        ['أعطال مفتوحة', showMetric(metric(report.open_fault_count))],
        ['أوامر صيانة مفتوحة', showMetric(metric(maintenanceReport?.work_orders_open_at_end ?? report.open_maintenance_count))],
      ],
      sections: [{
        title: 'ميزان المياه',
        rows: [
          ['الإنتاج خلال الفترة المسجل للآبار', showMetric(production,' م³')],
          ['الاستهلاك المسجل من القراءات', showMetric(consumption,' م³')],
          ['فجوة ميزان المياه', waterBalanceComparable ? formatNumber(waterBalanceGap) + ' م³' : 'غير متاحة — فترات القياس غير متطابقة أو البيانات ناقصة'],
          ['تغيّر مخزون الخزانات', tankStorageLabel],
          ['الفجوة المصححة', adjustedGapLabel],
          ['التصنيف', waterBalanceComparable ? 'فجوة ميزان المياه وليست NRW نهائياً' : 'غير مكتمل'],
        ],
      }, {
        title: 'الإيرادات والتحصيل',
        rows: [
          ['إجمالي الفواتير شاملاً المتأخرات', formatCurrency(totalRevenue)],
          ['صافي الاستحقاقات الجديدة للفترة', newInvoiced],
          ['التحصيل المعتمد', formatCurrency(collected)],
          [outstandingLabel, formatCurrency(outstanding)],
        ],
      }],
    });
  };

  const exportCSV = (type: string) => {
    if (!governed || !completeReport || loading || error) return;
    let rows: (string | number | null)[][] = [];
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
          rows.push([i.invoice_number, metric(i.total_amount), metric(i.grand_total), metric(i.amount_paid), metric(i.balance), i.status, formatDate(i.issue_date)]);
        });
        break;
      case 'customers':
        filename = 'customers_report';
        rows = [['عدد المشتركين', 'عدد العدادات', 'عدد الفواتير', 'عدد القراءات']];
        rows.push([data.customers, data.meters, metric(report.invoice_count), periodReadings]);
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
        data.interruptions.forEach((x:any) => rows.push([x.interruption_number,x.interruption_type||'',x.severity,x.status,formatDate(x.started_at),metric(x.affected_subscribers),metric(x.potentially_affected_production_m3)]));
        break;
      case 'assets':
        filename = 'assets_report';
        rows = [['الرمز', 'الاسم', 'التصنيف', 'الحالة', 'التكلفة']];
        data.assets.forEach((a: any) => {
          rows.push([a.asset_code, a.name_ar, a.category || '', a.status, metric(a.purchase_cost)]);
        });
        break;
      case 'quality':
        filename = 'data_quality_report';
        rows = [['عدد العدادات', 'عدد القراءات', 'قراءات شاذة', 'تغطية القراءات (%)']];
        rows.push([data.meters, periodReadings, anomalies, dataCoverage]);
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

    const csv = serializeCsv(rows.map((row,index) => index===0
      ? [...row,'مصدر التقرير','مرجع الإغلاق','وقت الملاحظة','بداية الفترة','نهاية الفترة الحصرية','معرّف المشروع','المنطقة الزمنية']
      : [...row,sourceLabel,governed.closure_id,governed.observed_at,governed.period_start,governed.period_end_exclusive,governed.project_id,governed.timezone]));
    downloadReport(governed, filename, 'csv', csv);
  };

  const exportJSON = () => {
    if (!governed || !completeReport || loading || error) return;
    try {
      downloadReport(governed, 'project_report', 'json', portableReport(governed));
    } catch {
      setError('تعذر إعداد نسخة التقرير للنقل.');
    }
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
        <p className="text-sm text-neutral-500 mt-1">{projectName}</p>
      </div>

      <div className="flex flex-wrap items-center gap-2 print:hidden">
        <button disabled={!validPeriod} onClick={() => void fetchData(true)} className="btn-primary flex items-center gap-2 disabled:opacity-50"><Activity size={16} /> تطبيق الفترة</button>
        <input aria-label="بداية الفترة" aria-invalid={!validPeriod} aria-describedby="report-period-error" dir="ltr" lang="en-US" type="date" className="input-field w-auto" value={periodStart} onChange={e=>setPeriodStart(e.target.value)} />
        <input aria-label="نهاية الفترة" aria-invalid={!validPeriod} aria-describedby="report-period-error" dir="ltr" lang="en-US" type="date" className="input-field w-auto" value={periodEnd} onChange={e=>setPeriodEnd(e.target.value)} />
        {!validPeriod && <p id="report-period-error" role="alert" className="basis-full text-sm text-error-700">يجب إدخال تاريخين صحيحين، وأن تكون نهاية الفترة مساوية للبداية أو بعدها.</p>}
        <button disabled={!completeReport || loading || Boolean(error)} onClick={() => exportPDF('full')} className="btn-secondary flex items-center gap-2"><FileText size={16} /> PDF للفترة</button>
        <button disabled={!completeReport || loading || Boolean(error)} onClick={() => exportPDF('maintenance')} className="btn-secondary flex items-center gap-2"><FileText size={16} /> PDF الصيانة</button>
        <button disabled={!completeReport || loading || Boolean(error)} onClick={exportJSON} className="btn-secondary flex items-center gap-2"><Download size={16} /> نسخة التقرير للنقل (JSON)</button>
      </div>

      {validPeriod && profile && (
        <PeriodClosure key={`${profile.id}:${currentProject.id}:${periodStart}:${periodEndExclusive}`}
          projectId={currentProject.id} periodStart={periodStart} periodEnd={periodEndExclusive}
          onClosed={() => {setLoaded(null); void fetchData(true);}}
          canClose={profile.role === 'project_manager' && profile.project_id === currentProject.id && currentProject.status === 'active'} />
      )}

      {error && <ErrorState message={error} onRetry={fetchData} />}
      {validPeriod && !error && (loading || !governed) && <LoadingSpinner label="جاري تحليل البيانات..." />}
      {governed && !loading && !error && <div role="status" className="card p-3">
        <strong>{sourceLabel}</strong>{governed.closure_id && <p>مرجع الإقفال <bdi>{governed.closure_id}</bdi></p>}
        <p>وقت الملاحظة: {formatDateTime(governed.observed_at)} · بتوقيت عدن</p>
        {governed.report_source==='closed_legacy' && <p>التفاصيل غير محفوظة في هذا الإصدار. تُعرض القيم المثبتة أعلاه دون إعادة حسابها.</p>}
      </div>}
      {completeReport && !loading && !error && <>
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="معدل التحصيل" value={showMetric(collectionRate,'%')} icon={Receipt} color={collectionRate === null ? 'neutral' : collectionRate > 60 ? 'success' : 'warning'} />
        <StatCard title="نسبة الفجوة المائية" value={waterGapPercent === null ? "غير متاح" : `${formatNumber(waterGapPercent)}%`} icon={TrendingDown} color={waterGapPercent === null ? "neutral" : "warning"} />
        <StatCard title="تغطية القراءات" value={showMetric(dataCoverage,'%')} icon={Activity} color={dataCoverage===null ? 'neutral' : dataCoverage > 80 ? 'success' : 'warning'} />
        <StatCard title="قراءات شاذة" value={formatNumber(anomalies)} icon={AlertTriangle} color={anomalies !== null && anomalies > 0 ? 'error' : 'neutral'} />
        <StatCard title="تغيّر مخزون الخزانات" value={tankStorageLabel} icon={Droplets} />
        <StatCard title="الفجوة المصححة بمخزون الخزانات" value={adjustedGapLabel} icon={TrendingDown} />
        <StatCard title="الانقطاعات التي بدأت خلال الفترة" value={formatNumber(startedInterruptions)} icon={AlertTriangle} color="neutral" />
        {coverageEquivalent !== null && <StatCard title="التغطية النظرية للانقطاعات التي بدأت خلال الفترة" value={`${formatNumber(coverageEquivalent)} شخص-يوم`} icon={Users} color="neutral" />}
        <StatCard title="توقفات مفتوحة" value={formatNumber(openInterruptions)} icon={AlertTriangle} color={openInterruptions !== null && openInterruptions > 0 ? 'warning' : 'success'} />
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
              <span className="font-bold text-neutral-800">{showMetric(production,' م³')}</span>
            </div>
            <div className="h-6 bg-neutral-100 rounded-lg overflow-hidden">
              <div role="progressbar" aria-label="الإنتاج المسجل خلال الفترة" aria-valuemin={0} aria-valuemax={100} aria-valuenow={production !== null && production>0 ? 100 : 0} className="h-full bg-primary-500 flex items-center justify-start px-2" style={{ width: production !== null && production>0 ? '100%' : '0%' }}>
                <span className="text-xs text-white font-medium">{production !== null && production>0 ? "100%" : "—"}</span>
              </div>
            </div>
          </div>
          <div>
            <div className="flex justify-between text-sm mb-1.5">
              <span className="text-neutral-600">الاستهلاك المسجل من القراءات خلال الفترة</span>
              <span className="font-bold text-neutral-800">{showMetric(consumption,' م³')}</span>
            </div>
            <div className="h-6 bg-neutral-100 rounded-lg overflow-hidden">
              <div role="progressbar" aria-label="نسبة الاستهلاك إلى الإنتاج" aria-valuemin={0} aria-valuemax={100} aria-valuenow={barWidth(consumptionPercent)} className="h-full bg-success-500 flex items-center justify-start px-2" style={{ width: `${barWidth(consumptionPercent)}%` }}>
                <span className="text-xs text-white font-medium">{showMetric(consumptionPercent,'%')}</span>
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
              <div role="progressbar" aria-label="نسبة فجوة ميزان المياه من الإنتاج" aria-valuemin={0} aria-valuemax={100} aria-valuenow={barWidth(waterGapPercent)} className="h-full bg-neutral-300 flex items-center justify-start px-2" style={{ width: `${barWidth(waterGapPercent)}%` }}>
                <span className="text-xs text-white font-medium">{showMetric(waterGapPercent,'%')}</span>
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
            <details key={selectionKey + governed?.observed_at}>
              <summary className="cursor-pointer text-primary-700">
                <span>صافي الاستحقاقات الجديدة للفترة</span> · {newInvoiced} · مصادر الفوترة
              </summary>
              <p className="my-2">{currentProject.name_ar} · <bdi>{currentProject.id}</bdi> · <bdi>{periodStart}</bdi> إلى <bdi>{periodEnd}</bdi></p>
              <p>{sourceLabel} · <bdi>{governed?.closure_id ?? formatDateTime(governed?.observed_at)}</bdi></p>
              <ul className="divide-y">
                {data.invoices.filter(invoice => invoice.status && invoice.status !== 'void').map(invoice =>
                  <li key={invoice.invoice_number} className="py-2">
                    <bdi>{invoice.invoice_number}</bdi> · <bdi>{formatDateTime(invoice.issue_date)}</bdi> · {formatCurrency(metric(invoice.total_amount))}
                  </li>)}
              </ul>
            </details>
            <div className="flex justify-between"><span className="text-neutral-400">المحصّل</span><span className="font-semibold text-success-600">{formatCurrency(collected)}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">{outstandingLabel}</span><span className="font-semibold text-error-600">{formatCurrency(outstanding)}</span></div>
            <div className="flex justify-between border-t border-neutral-100 pt-2"><span className="text-neutral-400">عدد الفواتير</span><span className="font-semibold text-neutral-700">{metric(report.invoice_count)}</span></div>
          </div>
        </div>
        <div className="card p-5">
          <div className="flex items-center gap-2 mb-3"><AlertTriangle size={18} className="text-error-600" /><h3 className="font-bold text-neutral-800">الأعطال والصيانة</h3></div>
          <div className="space-y-2 text-sm">
            <div className="flex justify-between"><span className="text-neutral-400">إجمالي الأعطال</span><span className="font-semibold text-neutral-700">{data.faultCount}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">أعطال مفتوحة</span><span className="font-semibold text-error-600">{showMetric(openFaults)}</span></div>
            <div className="flex justify-between"><span className="text-neutral-400">أوامر صيانة مفتوحة</span><span className="font-semibold text-warning-600">{showMetric(openWOs)}</span></div>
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
              تغطية القراءات: {showMetric(dataCoverage,'%')}. المجتمع المستهدف هو العدادات النشطة المرصودة وقت إعداد التقرير أو الإقفال؛ لا يعاد بناء حالة العدادات التاريخية.
              المؤشرات قد تكون غير دقيقة إذا كانت بيانات القراءات غير مكتملة. يُنصح بإتمام دورة قراءة العدادات لتحسين دقة المؤشرات.
            </p>
          </div>
        </div>
      </div>
      </>}
    </div>
  );
}
