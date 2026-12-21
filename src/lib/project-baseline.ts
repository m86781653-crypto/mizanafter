import { matchesReportScope } from './governed-report';
import { isValidIsoDate } from './report-utils';
import { capacityForPeriod, metric } from './supervisory-reports';

export type Cycle = {
  closure_id: string;
  period_start: string;
  period_end_exclusive: string;
  snapshot_version: 1 | 2;
};

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === 'object' && !Array.isArray(value);
}

// A corrupt or ambiguous history must not silently move the baseline forward.
export function projectCycles(value: unknown, project: string): Cycle[] {
  if (!Array.isArray(value)) throw new Error('INVALID_CYCLES');
  const seen = new Set<string>();
  const cycles = value.map((item): Cycle => {
    if (!record(item) || ('project_id' in item && item.project_id !== project)) throw new Error('INVALID_SCOPE');
    const { closure_id, period_start, period_end_exclusive, snapshot_version } = item;
    if (typeof closure_id !== 'string' || !closure_id.trim() || seen.has(closure_id)
      || typeof period_start !== 'string' || !isValidIsoDate(period_start)
      || typeof period_end_exclusive !== 'string' || !isValidIsoDate(period_end_exclusive)
      || period_end_exclusive <= period_start || (snapshot_version !== 1 && snapshot_version !== 2)) {
      throw new Error('INVALID_CYCLE');
    }
    seen.add(closure_id);
    return { closure_id, period_start, period_end_exclusive, snapshot_version };
  }).sort((a,b) => a.period_start.localeCompare(b.period_start));
  if (cycles.some((item,i) => i && item.period_start < cycles[i-1].period_end_exclusive)) {
    throw new Error('OVERLAPPING_CYCLES');
  }
  return cycles;
}

// The central role receives a reduced certified snapshot, without project-level details.
export function certifiedBaseline(value: unknown, project: string, cycle: Cycle) {
  const { period_start: start, period_end_exclusive: end, closure_id, snapshot_version } = cycle;
  if (!record(value) || value.project_id !== project || value.period_start !== start
    || value.period_end_exclusive !== end || value.timezone !== 'Asia/Aden'
    || value.closure_id !== closure_id || value.snapshot_version !== snapshot_version
    || value.report_source !== (snapshot_version === 2 ? 'closed' : 'closed_legacy')
    || !record(value.report_snapshot)) throw new Error('INVALID_CERTIFICATE');
  const { identity, operation, supervisory } = value.report_snapshot;
  if (!record(operation) || !matchesReportScope(operation, project, start, end)) throw new Error('INVALID_OPERATION');
  if (snapshot_version === 1) return { design: null, actual: null, pumps: null };
  if (!record(identity) || identity.project_id !== project || operation.project_id !== project) {
    throw new Error('INVALID_IDENTITY');
  }
  const days = (Date.parse(end) - Date.parse(start)) / 86400000;
  const { design, actual } = capacityForPeriod(identity.design_capacity_m3_day, null, days, operation);
  const pumps = record(supervisory) && Array.isArray(supervisory.assets) ? metric(supervisory.assets[1]?.total) : null;
  return { design, actual, pumps: pumps !== null && Number.isSafeInteger(pumps) && pumps >= 0 ? pumps : null };
}
