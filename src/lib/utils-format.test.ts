import { expect, test } from 'bun:test';
import { formatCurrency, formatDate, formatDateTime, formatNumber } from './utils';

test('formats currencies, percentages and numeric display with Western digits', () => {
  expect(formatNumber(0) + '%').toBe('0%');
  expect(formatNumber(1234.5)).toBe('1,234.5');
  expect(formatCurrency(1275)).toBe('1,275 ر.ي');
});

test('keeps date-only values and uses the project business date for timestamps', () => {
  expect(formatDate('2026-12-05')).toBe('2026-12-05');
  expect(formatDate('2026-12-05T21:15:00Z')).toBe('2026-12-06');
  expect(formatDateTime('2026-12-05T21:15:00Z')).toBe('2026-12-06 00:15');
  expect(formatDate('invalid')).toBe('—');
});
