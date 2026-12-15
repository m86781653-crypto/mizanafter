import { expect, test } from 'bun:test';
import { readOfficialNumber, verifyCopilotNumbers } from '../../supabase/functions/_shared/copilot-numeric-verification.ts';

const reference = {
  customers: 10, meters: 9, ocr_readings: 7, anomalies: 0, low_confidence: 2,
  production_m3_period: 130.5, consumption_m3: 98,
  water_balance_gap_m3: null, total_billed: 1500,
  period_new_invoiced_amount: 1000, approved_collected: 650, outstanding: 850,
  open_faults: 4, open_interruptions: 2,
};

test('renders only verified figures with server-owned labels, including net invoices and measured zero', () => {
  expect(verifyCopilotNumbers(
    '[{"metric":"period_new_invoiced_amount","value":1000},{"metric":"anomalies","value":0}]', reference,
  )).toBe('صافي الاستحقاقات الجديدة (ر.ي): 1,000\nالقراءات الشاذة: 0');
});

test('fails closed if any numeric claim is wrong, missing, relabelled, or accompanied by model prose', () => {
  for (const reply of [
    '[{"metric":"period_new_invoiced_amount","value":1500}]',
    '[{"metric":"water_balance_gap_m3","value":0}]',
    '[{"metric":"anomalies","value":"0"}]',
    '[{"metric":"unverified","value":1000}]',
    '[{"metric":"customers","value":10,"narrative":"ورد ألف خطأ"}]',
    '[{"metric":"customers","value":10},{"metric":"customers","value":10}]',
    '[{"metric":"customers","value":10},{"metric":"total_billed","value":780}]',
    'ألف فاتورة',
  ]) expect(verifyCopilotNumbers(reply, reference)).toBeNull();
  expect(verifyCopilotNumbers('[]', reference)).toBe('لا تتوفر بيانات رقمية موثّقة للإجابة عن هذا السؤال.');
});

test('does not fabricate zero from an absent or invalid database value', () => {
  expect(readOfficialNumber('0')).toBe(0);
  expect(readOfficialNumber('1500.25')).toBe(1500.25);
  for (const value of [undefined, null, '', ' ', false, NaN, Infinity, 'invalid']) {
    expect(readOfficialNumber(value)).toBeNull();
  }
});

test('DEEP-T23 a missing frozen metric cannot be presented as recorded zero',()=>{
 expect(verifyCopilotNumbers('[{"metric":"water_balance_gap_m3","value":0}]',reference)).toBeNull();
 expect(verifyCopilotNumbers('[{"metric":"anomalies","value":0}]',reference)).not.toBeNull();
});
