export interface OperationalWaterBalanceReport {
  water_balance_has_production?: unknown;
  water_balance_has_consumption?: unknown;
  water_balance_gap_m3?: unknown;
  data_quality?: {
    water_balance_is_comparable?: unknown;
  } | null;
}

export interface WaterBalanceContext {
  water_balance_gap_m3: number | null;
  data_quality: {
    production_data_available: boolean;
    consumption_data_available: boolean;
    water_balance_comparable: boolean;
  };
}

/**
 * Prevents the model from treating missing production/consumption evidence as a
 * measured zero gap. The gap is emitted only when the authoritative report says
 * the period is comparable and provides a finite numeric gap.
 */
export function buildWaterBalanceContext(report: OperationalWaterBalanceReport): WaterBalanceContext {
  const productionDataAvailable = report.water_balance_has_production === true;
  const consumptionDataAvailable = report.water_balance_has_consumption === true;
  const rawGap = report.water_balance_gap_m3;
  const parsedGap =
    typeof rawGap === 'number'
      ? rawGap
      : typeof rawGap === 'string' && rawGap.trim() !== ''
        ? Number(rawGap)
        : Number.NaN;
  const comparable =
    productionDataAvailable &&
    consumptionDataAvailable &&
    report.data_quality?.water_balance_is_comparable === true &&
    Number.isFinite(parsedGap);

  return {
    water_balance_gap_m3: comparable ? parsedGap : null,
    data_quality: {
      production_data_available: productionDataAvailable,
      consumption_data_available: consumptionDataAvailable,
      water_balance_comparable: comparable,
    },
  };
}
