import { describe, expect, test } from 'bun:test';
import {
  getCopilotSourceLabels,
  parseCopilotSourceAttribution,
} from './copilot-source-attribution';

const validAttribution = {
  period_start: '2026-01-01',
  period_end: '2026-12-04',
  timezone: 'Asia/Aden',
  generated_at: '2026-12-04T22:30:00.000Z',
  sources: ['mizan_operational_report', 'meter_readings', 'faults'],
  water_balance_comparable: false,
};

describe('Copilot source attribution', () => {
  test('accepts valid provenance and maps source IDs to Arabic labels', () => {
    const result = parseCopilotSourceAttribution(validAttribution);
    expect(result).not.toBeNull();
    expect(result?.period_start).toBe('2026-01-01');
    expect(result?.period_end).toBe('2026-12-04');
    expect(getCopilotSourceLabels(result!)).toEqual([
      'التقرير التشغيلي المعتمد',
      'سجلات قراءات العدادات',
      'سجلات الأعطال',
    ]);
  });

  test('rejects absent, malformed, or reversed reporting periods', () => {
    expect(parseCopilotSourceAttribution(null)).toBeNull();
    expect(parseCopilotSourceAttribution({ ...validAttribution, period_start: '2026-02-30' })).toBeNull();
    expect(parseCopilotSourceAttribution({ ...validAttribution, period_end: '2025-12-31' })).toBeNull();
  });

  test('rejects unknown timezone, invalid freshness timestamp, and unknown sources', () => {
    expect(parseCopilotSourceAttribution({ ...validAttribution, timezone: 'UTC' })).toBeNull();
    expect(parseCopilotSourceAttribution({ ...validAttribution, generated_at: 'not-a-time' })).toBeNull();
    expect(parseCopilotSourceAttribution({ ...validAttribution, sources: ['unapproved_source'] })).toBeNull();
  });

  test('requires an explicit water-balance comparability state and source list', () => {
    expect(parseCopilotSourceAttribution({ ...validAttribution, water_balance_comparable: null })).toBeNull();
    expect(parseCopilotSourceAttribution({ ...validAttribution, sources: [] })).toBeNull();
  });

  test('deduplicates known sources without changing their order', () => {
    const result = parseCopilotSourceAttribution({
      ...validAttribution,
      sources: ['faults', 'faults', 'customers'],
    });
    expect(result?.sources).toEqual(['faults', 'customers']);
  });
});
