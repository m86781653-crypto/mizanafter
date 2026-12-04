import { describe, expect, test } from 'bun:test';
import { getExclusiveDateEnd, getYemenBusinessDate, serializeCsv, toYemenBoundaryUtc } from './report-utils';

describe('report date and export utilities', () => {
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
