// Run with vitest run --globals tests/unit/supervisory-capacity.test.ts
/// <reference types="vitest/globals" />
import { capacityForPeriod, capacityLabel } from '../../src/lib/supervisory-reports';

const measured = { has_production_measurement: true, production_m3: 75 };

test('P1-02 uses measured volume and calendar days, not the declared operating rate', () => {
  expect(capacityForPeriod(100, 80, 3, measured))
    .toEqual({ design: 100, operational: 80, actual: 25, utilization: 25 });
});

test('P1-02 a confirmed zero is distinct from a missing or incomplete measurement', () => {
  const zero = { ...measured, production_m3: 0 };
  expect(capacityForPeriod(40, 0, 1, zero))
    .toEqual({ design: 40, operational: null, actual: 0, utilization: 0 });
  for (const op of [{ ...zero, has_production_measurement: false },
    { ...measured, production_m3: null }, { production_m3: 0 }, undefined]) {
    expect(capacityForPeriod(40, 0, 1, op)).toMatchObject({ actual: null, utilization: null });
  }
});

test('P1-02 invalid denominators and provision defaults never fabricate a percentage', () => {
  expect(capacityForPeriod(0, 0, 3, measured))
    .toEqual({ design: null, operational: null, actual: 25, utilization: null });
  for (const days of [0, -1, 1.5, NaN]) {
    expect(capacityForPeriod(40, 30, days, measured)).toMatchObject({ actual: null, utilization: null });
  }
});

test('P1-02 renders units, period, measured zero and missing declaration distinctly', () => {
  expect(capacityLabel(0, '2026-01-05')).toBe('0 م³/يوم · 2026-01-05');
  expect(capacityLabel(null, 'المسجلة حالياً')).toBe('— · المسجلة حالياً');
  expect(capacityLabel(12.5, 'خط الأساس')).toBe('12.5 م³/يوم · خط الأساس');
});
