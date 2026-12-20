import { test, expect } from '@playwright/test';

test('P0-07 current project updates after a second session reports a fault', async ({ page, request }) => {
  const root = process.env.MIZAN_A3_SUPABASE_URL!;
  const apikey = process.env.MIZAN_A3_SUPABASE_ANON_KEY!;
  expect(root).toMatch(/^http:\/\/127\.0\.0\.1:\d+$/);
  expect(apikey).toBeTruthy();
  const password = 'A3IsolatedOnly#Run463165#2026';
  const project = '00000000-0000-4000-8000-000000000924';
  const manager = 'a3-project-manager@test.invalid';
  async function session(email: string) {
    const response = await request.post(root + '/auth/v1/token?grant_type=password', {
      headers: { apikey }, data: { email, password },
    });
    expect(response.ok()).toBe(true);
    return { apikey, Authorization: 'Bearer ' + (await response.json()).access_token };
  }
  const pm = await session(manager);
  const operator = await session('a3-alpha@test.invalid');
  const count = async () => {
    const response = await request.get(root + '/rest/v1/customers?select=id&status=eq.active&project_id=eq.' + project, { headers: pm });
    expect(response.ok()).toBe(true);
    return (await response.json()).length;
  };
  const reads: { table: string; status: number; range?: string }[] = [];
  page.on('response', response => {
    const table = new URL(response.url()).pathname.split('/').pop()!;
    if (['customers', 'faults', 'maintenance_work_orders'].includes(table) &&
        ['GET', 'HEAD'].includes(response.request().method()) && response.url().startsWith(root + '/rest/v1/')) {
      reads.push({ table, status: response.status(), range: response.headers()['content-range'] });
    }
  });
  await page.goto('http://127.0.0.1:4174/');
  await page.locator('input[type="email"]').fill(manager);
  await page.locator('input[type="password"]').fill(password);
  await page.getByRole('button', { name: 'تسجيل الدخول' }).click();
  await expect(page.getByRole('heading', { name: /لوحة قيادة/ })).toBeVisible({ timeout: 45000 });
  const channels = () => page.evaluate(async () => {
    const path = '/src/lib/supabase.ts';
    const { supabase } = await import(path);
    return supabase.getChannels().map((c: { topic: string; state: string }) => ({ topic: c.topic, state: c.state }));
  });
  await expect.poll(async () => (await channels()).filter((c: any) =>
    c.topic.endsWith(project) && c.state === 'joined').length, { timeout: 20000 }).toBeGreaterThanOrEqual(2);
  await page.waitForTimeout(1500); // let the subscription-triggered baseline refresh finish
  const before = await count();
  console.log('BASELINE', JSON.stringify({ channels: await channels(), reads, activeCustomers: before }));
  for (const table of ['customers', 'faults', 'maintenance_work_orders']) {
    expect(reads.some(r => r.table === table && r.status >= 200 && r.status < 300)).toBe(true);
  }
  reads.length = 0;
  const update = await request.post(root + '/rest/v1/rpc/mizan_toggle_customer_status', {
    headers: pm, data: { p_project_id: project, p_customer_id: '00000000-0000-4000-8000-000000000940', p_status: 'suspended' },
  });
  expect(update.ok(), await update.text()).toBe(true);
  const after = await count();
  expect(after).toBe(before - 1);
  await page.waitForTimeout(10000);
  const customerRefetched = reads.some(r => r.table === 'customers' && r.range?.endsWith('/' + after));
  console.log('CUSTOMERS', JSON.stringify({ status: update.status(), before, after, windowMs: 10000, reads, customerRefetched }));
  reads.length = 0;
  const report = await request.post(root + '/rest/v1/rpc/mizan_report_fault_with_impact', {
    headers: operator, data: { p_project_id: project, p_fault_type: 'pump_failure',
      p_pump_id: '00000000-0000-4000-8000-000000000934', p_causes_service_interruption: true,
      p_interruption_type: 'production_stop', p_production_meter_id: '00000000-0000-4000-8000-000000000936' },
  });
  expect(report.ok(), await report.text()).toBe(true);
  const { fault } = await report.json();
  const getRow = async (path: string) => {
    const response = await request.get(root + '/rest/v1/' + path, { headers: pm });
    expect(response.ok()).toBe(true);
    const rows = await response.json();
    expect(rows).toHaveLength(1);
    return rows[0];
  };
  const f = await getRow('faults?select=fault_number&id=eq.' + fault.id);
  const w = await getRow('maintenance_work_orders?select=work_order_number&fault_id=eq.' + fault.id);
  expect(f.fault_number).toBeTruthy();
  expect(w.work_order_number).toBeTruthy();
  const faultLabel = page.getByText(f.fault_number, { exact: true });
  const orderLabel = page.getByText(w.work_order_number, { exact: true });
  await page.waitForTimeout(10000);
  const live = { customerRefetched, faultVisible: await faultLabel.isVisible(), workOrderVisible: await orderLabel.isVisible() };
  console.log('LIVE', JSON.stringify({ status: report.status(), f, w, windowMs: 10000, channels: await channels(), reads, ...live }));
  reads.length = 0;
  // Positive control: identical observer session, same project and no navigation.
  await page.getByRole('button', { name: 'تحديث البيانات' }).click();
  await expect(faultLabel).toBeVisible({ timeout: 15000 });
  await expect(orderLabel).toBeVisible({ timeout: 15000 });
  console.log('CONTROL', JSON.stringify({ reads, faultVisible: await faultLabel.isVisible(), workOrderVisible: await orderLabel.isVisible() }));
  expect(reads.some(r => r.table === 'customers' && r.range?.endsWith('/' + after))).toBe(true);
  expect(live, 'Current state within the 10 s observation window, before manual refresh').toEqual({
    customerRefetched: true, faultVisible: true, workOrderVisible: true,
  });
});
