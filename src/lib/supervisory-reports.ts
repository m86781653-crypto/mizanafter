import { formatNumber } from './utils';

export type SupervisoryRow = {
  project_id: string; project_name: string; district: string | null; days: number;
  design_capacity_m3_day: number | null; billed_consumption_m3: number | null;
  portfolio_summary?: Record<string, number | null>;
  operation: Record<string, unknown>; mttr_hours: number | null; period_closed: boolean;
  assets: { active: number; down: number; total: number }[];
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
  const input = production !== null && delta !== null ? production - delta : null;
  const quality = report.data_quality as { water_balance_is_comparable?: boolean } | undefined;
  // Require both synchronized physical measurements and matching billed volume.
  const billed = metric(row.billed_consumption_m3);
  if ('nrw_m3' in report) {
    const gap = metric(report.nrw_m3);
    return { production, delta, input: metric(report.system_input_m3), billed, gap,
      nrw: metric(report.nrw_percent), comparable: gap !== null };
  }
  const comparable = quality?.water_balance_is_comparable === true && billed !== null
    && billed === metric(report.recorded_consumption_m3) && input !== null && input > 0;
  const gap = comparable && input !== null && billed !== null ? input - billed : null;
  return { production, delta, input, billed, gap, nrw: percent(gap, input), comparable };
}

export function showMetric(value: number | null, suffix = '') {
  return value === null ? 'غير متاح' : `${formatNumber(value)}${suffix}`;
}
