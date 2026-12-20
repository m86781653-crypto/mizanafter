import { formatNumber } from './utils';

export type SupervisoryRow = {
  project_id: string; project_name: string; district: string | null; days: number;
  design_capacity_m3_day: number | null; billed_consumption_m3: number | null;
  portfolio_summary?: Record<string, number | null>;
  operation: Record<string, unknown>; mttr_hours: number | null; period_closed: boolean;
  report_source?: 'live' | 'closed' | 'closed_legacy';
  closure_id?: string | null; snapshot_version?: number | null; observed_at?: string;
  capacity_utilization_percent?: number | null;
  assets: { active: number | null; down: number | null; total: number | null }[];
};

export function metric(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

export function percent(numerator: number | null, denominator: number | null) {
  return numerator !== null && denominator !== null && denominator > 0 ? numerator / denominator * 100 : null;
}

export function waterMetrics(row: SupervisoryRow) {
  const report = row.operation;
  const production = report.water_balance_has_production === true ? metric(report.production_m3) : null;
  const delta = report.tank_storage_adjusted === true ? metric(report.tank_storage_delta_m3) : null;
  const gap = metric(report.nrw_m3);
  return { production, delta, input: metric(report.system_input_m3), billed: metric(row.billed_consumption_m3), gap,
    nrw: metric(report.nrw_percent), comparable: gap !== null };

}

export function showMetric(value: number | null, suffix = '') {
  return value === null ? 'غير متاح' : `${formatNumber(value)}${suffix}`;
}

/** Provisioning stores zero even without a declaration. Only measured zeros are evidence. */
export function declaredCapacity(value: unknown) {
  const n = metric(value);
  return n !== null && n > 0 ? n : null;
}

export function capacityForPeriod(design: unknown, operational: unknown, days: number,
  operation?: Record<string, unknown>) {
  const baseline = declaredCapacity(design);
  const volume = metric(operation?.production_m3);
  const actual = operation?.has_production_measurement === true &&
    volume !== null && volume >= 0 && Number.isSafeInteger(days) && days > 0
    ? volume / days : null;
  return { design: baseline, operational: declaredCapacity(operational), actual,
    utilization: percent(actual, baseline) };
}

export function capacityLabel(value: number | null, period: string) {
  return (value === null ? '—' : formatNumber(value) + ' م³/يوم') + ' · ' + period;
}
