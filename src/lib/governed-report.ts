import { getExclusiveDateEnd, isValidIsoDate, toYemenBoundaryUtc } from './report-utils';

type Row = Record<string, any>;
export type ReportDetails = {
  customers: number; meters: number; readingCount: number; faultCount: number;
  wellCount: number; pumpCount: number; assetCount: number;
  invoices: Row[]; faults: Row[]; workOrders: Row[]; assets: Row[]; interruptions: Row[];
};
export type ReportSource = 'live' | 'closed' | 'closed_legacy';
export type GovernedReport = {
  project_id: string;
  report_source: ReportSource;
  closure_id: string | null;
  snapshot_version: number | null;
  observed_at: string;
  period_start: string; period_end_exclusive: string;
  timezone: 'Asia/Aden';
  report_snapshot: {
    operation: Row; maintenance: Row | null; details: ReportDetails | null;
    identity: { project_id: string; project_name: string } | null;
  };
};

function record(value: unknown): value is Row {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
// RPC envelopes use an exclusive end. Nested operation/maintenance metrics
// use period_end = p_period_end - 1. Older snapshots can omit those fields.
export function matchesReportScope(row: unknown, projectId: string, start: string, endExclusive: string): boolean {
  if (!record(row)) return false;
  return (!('project_id' in row) || row.project_id === projectId)
    && (!('period_start' in row) || row.period_start === start)
    && (!('period_end_exclusive' in row) || row.period_end_exclusive === endExclusive)
    && (!('period_end' in row) || (typeof row.period_end === 'string' && isValidIsoDate(row.period_end)
      && getExclusiveDateEnd(row.period_end) === endExclusive))
    && (!('timezone' in row) || row.timezone === 'Asia/Aden');
}

export function matchesPortfolioScope(
  rows: unknown, projects: readonly { id: string }[], start: string, endExclusive: string,
): boolean {
  if (!Array.isArray(rows)) return false;
  const remaining = new Set(projects.map(project => project.id));
  // Each authorized project may contribute at most one row to an aggregate.
  return rows.every(row => record(row) && remaining.delete(row.project_id)
    && matchesReportScope(row, row.project_id, start, endExclusive)
    && matchesReportScope(row.operation, row.project_id, start, endExclusive));
}

function validDetails(value: unknown, projectId: string, start: string, endExclusive: string): value is ReportDetails {
  if (!record(value) || !matchesReportScope(value, projectId, start, endExclusive)) return false;
  const from = Date.parse(toYemenBoundaryUtc(start));
  const until = Date.parse(toYemenBoundaryUtc(endExclusive));
  // Compare timestamped events as instants. Calendar-only fields belong to Aden.
  function instant(date: unknown) {
    if (typeof date !== 'string') return NaN;
    if (isValidIsoDate(date)) return Date.parse(toYemenBoundaryUtc(date));
    return /T.*(?:Z|[+-]\d\d:\d\d)$/.test(date) ? Date.parse(date) : NaN;
  }
  function inPeriod(date: unknown) {
    const time = instant(date);
    return time >= from && time < until;
  }
  const checks: Record<string, (row: Row) => boolean> = {
    invoices: row => inPeriod(row.issue_date),
    faults: row => inPeriod(row.reported_at),
    workOrders: row => [row.created_at, row.completed_date, row.closed_at].some(inPeriod),
    assets: () => true, // inventory at observation time
    // Overlap is not the started-in-period KPI. The current projection omits restored_at.
    interruptions: row => instant(row.started_at) < until
      && (row.restored_at == null || instant(row.restored_at) >= from),
  };
  return ['customers','meters','readingCount','faultCount','wellCount','pumpCount','assetCount']
    .every(key => Number.isSafeInteger(value[key]) && value[key]>=0)
    && Object.entries(checks).every(([key, check]) =>
      Array.isArray(value[key]) && value[key].every((row: unknown) =>
        record(row) && matchesReportScope(row, projectId, start, endExclusive) && check(row)));
}
export function parseGovernedReport(value: unknown, projectId: string, start: string, endExclusive: string): GovernedReport | null {
  if (!record(value) || !isValidIsoDate(start) || !isValidIsoDate(endExclusive) || start>=endExclusive ||
    value.project_id!==projectId || value.period_start!==start || value.period_end_exclusive!==endExclusive || value.timezone!=='Asia/Aden' ||
    typeof value.observed_at!=='string' || !Number.isFinite(Date.parse(value.observed_at))) return null;
  const { report_source: source, closure_id: id, snapshot_version: version, report_snapshot: snap }=value;
  if (!record(snap) || !matchesReportScope(snap.operation, projectId, start, endExclusive)) return null;
  if (source==='closed_legacy') {
    if (version!==1 || typeof id!=='string' || !id || snap.details!==null || snap.maintenance!==null) return null;
  } else {
    if (source==='live') {
      if (id!==null || version!==null) return null;
    } else if (source==='closed') {
      if (version!==2 || typeof id!=='string' || !id) return null;
    } else return null;
    if (!record(snap.identity) || snap.identity.project_id!==projectId || typeof snap.identity.project_name!=='string'
      || snap.operation.project_id!==projectId || !matchesReportScope(snap.maintenance, projectId, start, endExclusive)
      || !validDetails(snap.details, projectId, start, endExclusive)) return null;
  }
  return value as GovernedReport;
}

export function reportSourceLabel(report: Pick<GovernedReport,'report_source'|'closure_id'|'snapshot_version'>): string {
  if (report.report_source==='live') return 'بيانات حية — ليست لقطة إغلاق معتمدة';
  if (report.report_source==='closed_legacy') return 'لقطة إغلاق تاريخية (v1) — الحقول المحفوظة فقط';
  if(report.report_source==='closed') return 'نتيجة دورة تشغيل مغلقة ومعتمدة (v2)';
  return 'مصدر التقرير غير محدد';
}
