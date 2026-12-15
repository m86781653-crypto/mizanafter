import { isValidIsoDate } from './report-utils';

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
function validDetails(value: unknown): value is ReportDetails {
  if (!record(value)) return false;
  return ['customers','meters','readingCount','faultCount','wellCount','pumpCount','assetCount']
    .every(key => Number.isSafeInteger(value[key]) && value[key]>=0)
    && ['invoices','faults','workOrders','assets','interruptions'].every(key =>
      Array.isArray(value[key]) && value[key].every(record));
}
export function parseGovernedReport(value: unknown, projectId: string, start: string, endExclusive: string): GovernedReport | null {
  if (!record(value) || !isValidIsoDate(start) || !isValidIsoDate(endExclusive) || start>=endExclusive ||
    value.project_id!==projectId || value.period_start!==start || value.period_end_exclusive!==endExclusive || value.timezone!=='Asia/Aden' ||
    typeof value.observed_at!=='string' || !Number.isFinite(Date.parse(value.observed_at))) return null;
  const { report_source: source, closure_id: id, snapshot_version: version, report_snapshot: snap }=value;
  if (!record(snap) || !record(snap.operation)) return null;
  if (source==='closed_legacy') {
    if (version!==1 || typeof id!=='string' || !id || snap.details!==null || snap.maintenance!==null) return null;
  } else {
    if (source==='live') {
      if (id!==null || version!==null) return null;
    } else if (source==='closed') {
      if (version!==2 || typeof id!=='string' || !id) return null;
    } else return null;
    if (!record(snap.identity) || snap.identity.project_id!==projectId || typeof snap.identity.project_name!=='string'
      || snap.operation.project_id!==projectId || !record(snap.maintenance) || !validDetails(snap.details)) return null;
  }
  return value as GovernedReport;
}

export function reportSourceLabel(report: Pick<GovernedReport,'report_source'|'closure_id'|'snapshot_version'>): string {
  if (report.report_source==='live') return 'بيانات حية — ليست لقطة إغلاق معتمدة';
  if (report.report_source==='closed_legacy') return 'لقطة إغلاق تاريخية (v1) — الحقول المحفوظة فقط';
  if(report.report_source==='closed') return 'نتيجة دورة تشغيل مغلقة ومعتمدة (v2)';
  return 'مصدر التقرير غير محدد';
}
