import { formatDateTime } from './utils';
import { describe, expect, test } from 'bun:test';
import { assertReportRowsComplete, getCurrentOutstandingAmount, getExclusiveDateEnd, getYemenBusinessDate, parseAdenLocalTime, reportInstant, isValidDateRange, isValidIsoDate, serializeCsv, toYemenBoundaryUtc } from './report-utils';

describe('report date and export utilities', () => {
  test('Aden midnight splits consecutive instants independently of device timezone', () => {
    const before = '2026-12-21T20:59:59Z';
    const midnight = '2026-12-21T21:00:00Z';
    expect(getYemenBusinessDate(new Date(before))).toBe('2026-12-21');
    expect(getYemenBusinessDate(new Date(midnight))).toBe('2026-12-22');
    expect(formatDateTime(before)).toBe('2026-12-21 23:59');
    expect(formatDateTime(midnight)).toBe('2026-12-22 00:00');
    expect(parseAdenLocalTime('2026-12-21T23:59:59').getTime()).toBe(Date.parse(before));
    expect(parseAdenLocalTime('2026-12-22T00:00').getTime()).toBe(Date.parse(midnight));
    expect(reportInstant('2026-12-22')).toBe(Date.parse(midnight));
    expect(reportInstant('2026-12-22T00:00:00+03:00')).toBe(Date.parse(midnight));
  });

  test('wall-clock inputs and timestamps from reports have distinct contracts', () => {
    for (const invalid of ['2026-02-29T08:00', '2026-12-21T24:00', '2026-12-21T21:00Z']) {
      expect(Number.isNaN(parseAdenLocalTime(invalid).getTime())).toBe(true);
    }
    expect(formatDateTime('2026-12-21T21:00:00')).toBe('—');
    expect(formatDateTime('2026-02-29T21:00:00Z')).toBe('—');
  });

  test('validates real calendar dates and ordered report periods', () => {
    expect(isValidIsoDate('2024-02-29')).toBe(true);
    expect(isValidIsoDate('2026-02-30')).toBe(false);
    expect(isValidIsoDate('not-a-date')).toBe(false);
    expect(isValidDateRange('2026-12-01', '2026-12-05')).toBe(true);
    expect(isValidDateRange('2026-12-05', '2026-12-01')).toBe(false);
  });
  test('fails closed when an API row limit truncates a report dataset', () => {
    expect(() => assertReportRowsComplete([{ id: 1 }], 1001, 'الفواتير')).toThrow(/اكتمال بيانات/);
    expect(() => assertReportRowsComplete([{ id: 1 }], null, 'الأصول')).toThrow(/اكتمال بيانات/);
    expect(() => assertReportRowsComplete([{ id: 1 }], 1, 'الفواتير')).not.toThrow();
  });
  test('uses the Asia/Aden business date rather than the runtime UTC date', () => {
    expect(getYemenBusinessDate(new Date('2026-12-04T22:30:00.000Z'))).toBe('2026-12-05');
  });

  test('computes an exclusive end boundary across month and year transitions', () => {
    expect(getExclusiveDateEnd('2026-12-31')).toBe('2027-01-01');
    expect(getExclusiveDateEnd('2024-02-29')).toBe('2024-03-01');
  });

  test('rejects impossible calendar dates instead of silently normalizing them', () => {
    expect(() => getExclusiveDateEnd('2026-02-30')).toThrow(RangeError);
  });

  test('converts Yemen midnight to the matching UTC instant', () => {
    expect(toYemenBoundaryUtc('2026-12-05')).toBe('2026-12-04T21:00:00.000Z');
  });

  test('keeps invalid or incomplete date strings unchanged for caller validation', () => {
    expect(getExclusiveDateEnd('')).toBe('');
    expect(toYemenBoundaryUtc('not-a-date')).toBe('not-a-date');
  });

  test('quotes delimiters, escapes quotes, and neutralizes spreadsheet formulas in text cells', () => {
    const csv = serializeCsv([['name', 'value'], ['=HYPERLINK("https://example.invalid")', 12], ['line,break', -3], ['  =2+2', 'safe text']]);
    expect(csv).toBe("﻿\"name\",\"value\"\r\n\"'=HYPERLINK(\"\"https://example.invalid\"\")\",\"12\"\r\n\"line,break\",\"-3\"\r\n\"'  =2+2\",\"safe text\"");
  });
});

test('uses the governed live balance and preserves zero versus an unavailable report', () => {
  expect(getCurrentOutstandingAmount({ current_outstanding_amount: '1284.50' })).toBe(1284.5);
  expect(getCurrentOutstandingAmount({ current_outstanding_amount: 0 })).toBe(0);
  expect(getCurrentOutstandingAmount({})).toBeNull();
  expect(getCurrentOutstandingAmount({ current_outstanding_amount: null })).toBeNull();
  expect(getCurrentOutstandingAmount({ current_outstanding_amount: ' ' })).toBeNull();
  expect(getCurrentOutstandingAmount({ current_outstanding_amount: 'invalid' })).toBeNull();
});
