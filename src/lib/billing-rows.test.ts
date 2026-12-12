import { expect, test } from 'bun:test';
import { billingOutstanding, isCollectible, loadBillingRows } from './billing-rows';

test('billing reads all pages and carries opening arrears only once per account', async () => {
  const charge = { customer_id: 'A', previous_balance: 30, grand_total: 100, amount_paid: 0, status: 'unpaid' };
  const rows = [
    { ...charge, status: 'void', previous_balance: 999 },
    charge,
    { ...charge, customer_id: 'B', grand_total: 40, amount_paid: 50 },
    { ...charge, previous_balance: 100, grand_total: 150, amount_paid: 10 },
  ];
  const invoices = await loadBillingRows<typeof charge>(async from => ({
    data: rows.slice(from, from + 2), count: rows.length, error: null,
  }), () => true);
  expect(invoices).toEqual(rows);
  expect(billingOutstanding(invoices)).toBe(140);
  expect(billingOutstanding([])).toBe(0);
});

test('a later page error cannot produce a partial financial total', async () => {
  const result = loadBillingRows(async from => from === 0
    ? { data: [1], count: 2, error: null }
    : { data: null, count: null, error: new Error('offline') }, () => true);
  await expect(result).rejects.toThrow('offline');
});

test('billing has no operational report dependency and scopes the invoice request', async () => {
  const source = await Bun.file(new URL('../pages/BillingPage.tsx', import.meta.url)).text();
  expect(source).not.toContain('mizan_operational_report');
  const query = source.slice(source.indexOf("from('invoices')"), source.indexOf("from('payments')"));
  expect(query).toContain(".eq('project_id', projectId)");
  expect(query).toContain('customers!fk_invoices_project_customer(');
  expect(query).toContain('meters!fk_invoices_project_meter(meter_number)');
});

test('collection requires an open balance and excludes void invoices even with a balance', () => {
  expect(isCollectible({ status: 'void', balance: 100 })).toBe(false);
  expect(isCollectible({ status: 'paid', balance: 100 })).toBe(false);
  expect(isCollectible({ status: 'unpaid', balance: 0 })).toBe(false);
  expect(isCollectible({ status: 'unknown', balance: 100 })).toBe(false);
  for (const status of ['unpaid', 'partial', 'overdue']) {
    expect(isCollectible({ status, balance: 100 })).toBe(true);
  }
});
