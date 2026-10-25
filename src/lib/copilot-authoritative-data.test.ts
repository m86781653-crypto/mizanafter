import { describe, expect, test } from 'bun:test';
import {
  getCopilotDataFailure,
  isCopilotProjectActive,
} from '../../supabase/functions/_shared/copilot-authoritative-data.ts';

describe('Copilot authoritative-data fail-closed contracts', () => {
  test('fails the whole analysis when any authoritative query fails', () => {
    const results = [{ error: null }, { error: new Error('simulated query failure') }, { error: null }];
    expect(getCopilotDataFailure(results, { production_m3: 0 })).toBe('AUTHORITATIVE_DATA_QUERY_FAILED');
  });

  test('does not turn a missing operational report into zero-valued KPIs', () => {
    for (const report of [null, undefined, [], {}]) {
      expect(getCopilotDataFailure([{ error: null }], report)).toBe('OPERATIONAL_REPORT_UNAVAILABLE');
    }
  });

  test('accepts a present operational report even when measured values are zero', () => {
    expect(getCopilotDataFailure([{ error: null }], { production_m3: 0, recorded_consumption_m3: 0 }))
      .toBeNull();
  });

  test('rejects archived, inactive, missing, and unknown project statuses', () => {
    for (const status of ['archived', 'inactive', null, undefined, 'unknown']) {
      expect(isCopilotProjectActive(status)).toBe(false);
    }
    expect(isCopilotProjectActive('active')).toBe(true);
  });
});
