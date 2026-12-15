import { expect, test } from 'bun:test';
import { renderInvoicePrint } from './invoice-print';
import type { Invoice } from '../types';

const invoice = {
  invoice_number: 'W-7', issue_date: '2026-01-02', due_date: '2026-02-01', total_amount: 10, previous_balance: 2,
} as Invoice;

test('legacy print keeps the stored due date and flags unavailable historical identities', () => {
  const html = renderInvoicePrint(invoice, '');
  expect(html).toContain('فاتورة سابقة لحفظ اللقطة التاريخية');
  expect(html).toContain('2026-02-01');
  expect(html).toContain('استحقاق الفترة');
  expect(html).toContain('المتأخرات السابقة');
});

test('historical print escapes snapshot identity and includes authoritative tier details', () => {
  const html = renderInvoicePrint({ ...invoice, print_identity_snapshot: {
    issuer_snapshot: { authority: 'هيئة', project: 'مشروع', district: 'مديرية ٣', organization: null, phone: null, email: null, address: null },
    customer_snapshot: { name: '<img src=x>', number: 'C-١', address: 'حي ۲', classification: 'residential', household_members: 5 },
    meter_snapshot: { operational_number: 'M-1', physical_serial: 'SERIAL-1' },
    tariff_snapshot: [{
      tariff_name: 'تعرفة', tariff_version: 2, start_date: '2026-01-01', end_date: '2026-01-02',
      included_m3: 4, base_price_per_m3: 1, base_fee: 4, tiered_fee: 6, fixed_fee: 0,
      tier_lines: [{ from_m3: 10, to_m3: null, quantity_m3: 3, price_per_m3: 2, amount: 6 }],
    }],
    due_date: '2026-02-03',
  }}, '');
  expect(html).toContain('&lt;img src=x&gt;');
  expect(html).not.toContain('<img src=x>');
  expect(html).toContain('SERIAL-1');
  expect(html).toContain('هيئة مياه الريف — محافظة تعز');
  expect(html).toContain('فاتورة استهلاك مياه');
  expect(html).toContain('مديرية 3');
  expect(html).toContain('حي 2');
  expect(html).toContain('أكثر من 10 م³');
  expect(html).not.toMatch(/[٠-٩۰-۹]/);
  expect(html).toContain('القيمة قبل التقريب');
  expect(html).toContain('غير محفوظة قبل التقريب');
  expect(html).toContain('بعد التقريب · التعرفة الأساسية 4 ر.ي · الشرائح 6 ر.ي');
  expect(html).toContain('2026-02-03');
  expect(html).toContain('size:A4 portrait');
});

test('DEEP-T19 invoice logo markup and hostile title cannot execute',()=>{
 const html=renderInvoicePrint({...invoice,invoice_number:'</title><script>alert(1)</script>'},'<img src=x onerror=alert(1)>');
 expect(html).not.toContain('<script>');expect(html).not.toContain('<img');expect(html).toContain('&lt;/title&gt;');
});
