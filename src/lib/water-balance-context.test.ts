import { describe, expect, test } from 'bun:test';
import { buildWaterBalanceContext } from '../../supabase/functions/_shared/water-balance-context.ts';

describe('buildWaterBalanceContext', () => {
  test('returns the authoritative gap only when both data sources are available and comparable', () => {
    expect(buildWaterBalanceContext({
      water_balance_has_production: true,
      water_balance_has_consumption: true,
      water_balance_gap_m3: 12.5,
      data_quality: { water_balance_is_comparable: true },
    })).toEqual({
      water_balance_gap_m3: 12.5,
      data_quality: {
        production_data_available: true,
        consumption_data_available: true,
        water_balance_comparable: true,
      },
    });
  });

  test('does not convert missing production evidence into a zero gap', () => {
    expect(buildWaterBalanceContext({
      water_balance_has_production: false,
      water_balance_has_consumption: true,
      water_balance_gap_m3: 0,
      data_quality: { water_balance_is_comparable: false },
    })).toEqual({
      water_balance_gap_m3: null,
      data_quality: {
        production_data_available: false,
        consumption_data_available: true,
        water_balance_comparable: false,
      },
    });
  });

  test('does not emit a gap when accepted-consumption evidence is absent', () => {
    const result = buildWaterBalanceContext({
      water_balance_has_production: true,
      water_balance_has_consumption: false,
      water_balance_gap_m3: 4,
      data_quality: { water_balance_is_comparable: false },
    });
    expect(result.water_balance_gap_m3).toBeNull();
    expect(result.data_quality.water_balance_comparable).toBe(false);
  });

  test('does not emit a gap when the report comparability flag is false', () => {
    const result = buildWaterBalanceContext({
      water_balance_has_production: true,
      water_balance_has_consumption: true,
      water_balance_gap_m3: 4,
      data_quality: { water_balance_is_comparable: false },
    });
    expect(result.water_balance_gap_m3).toBeNull();
    expect(result.data_quality.water_balance_comparable).toBe(false);
  });

  test('does not emit null, nonnumeric, or non-finite gaps as measured values', () => {
    for (const gap of [null, undefined, '', 'not-a-number', Number.NaN, Number.POSITIVE_INFINITY]) {
      const result = buildWaterBalanceContext({
        water_balance_has_production: true,
        water_balance_has_consumption: true,
        water_balance_gap_m3: gap,
        data_quality: { water_balance_is_comparable: true },
      });
      expect(result.water_balance_gap_m3).toBeNull();
      expect(result.data_quality.water_balance_comparable).toBe(false);
    }
  });
});
