import { randomUUID } from 'node:crypto';
import { expect, test, type APIRequestContext } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import { getYemenBusinessDate } from '../../src/lib/report-utils';

const root = process.env.MIZAN_CLOSURE_SUPABASE_URL;
const key = process.env.MIZAN_CLOSURE_SUPABASE_ANON_KEY;
const password = 'Section6IsolatedOnly#2026';
const project = '00000000-0000-4000-8000-000000007803';
const pump = '00000000-0000-4000-8000-000000007809';
const meter = '00000000-0000-4000-8000-000000007811';

function dayOffset(date: string, delta: number) {
  return new Date(Date.parse(date) + delta * 86_400_000).toISOString().slice(0, 10);
}

async function session(request: APIRequestContext, actor: string) {
  const response = await request.post(`${root}/auth/v1/token?grant_type=password`, {
    headers: { apikey: key! }, data: { email: `section6-${actor}@test.invalid`, password },
  });
  expect(response.ok(), `Local sign-in for ${actor}`).toBe(true);
  return { apikey: key!, Authorization: `Bearer ${(await response.json()).access_token}` };
}

test('report UI closes a period and opens the next from the frozen operational and financial state', async ({ page, request }) => {
  expect(['127.0.0.1', 'localhost', '[::1]']).toContain(new URL(root!).hostname);
  expect(key).toBeTruthy();
  const [operator, manager, reader, collector] = await Promise.all(
    ['operator', 'manager', 'reader', 'collector'].map((actor) => session(request, actor)),
  );
  async function rpc(headers: Record<string, string>, name: string, data: Record<string, unknown>) {
    const response = await request.post(`${root}/rest/v1/rpc/${name}`, { headers, data });
    if (!response.ok()) throw new Error(`${name}: ${response.status()} ${(await response.json()).message}`);
    return response.json();
  }
  const next = getYemenBusinessDate();
  const first = dayOffset(next, -1);
  const tomorrow = dayOffset(next, 1);
  const report = (start: string, end: string) => rpc(manager, 'mizan_operational_report', {
    p_project_id: project, p_period_start: start, p_period_end: end,
  });
  const historical = (start: string) => rpc(manager, 'mizan_get_project_period_closure', {
    p_project_id: project, p_period_start: start,
  });

  const fault = await rpc(operator, 'mizan_report_fault_with_impact', {
    p_project_id: project, p_fault_type: 'Closure pump fault', p_pump_id: pump,
    p_causes_service_interruption: true, p_started_at: `${first}T12:00:00+03:00`,
    p_start_time_reason: 'Observed start in isolated fixture',
  });
  expect(fault.interruption.fault_id).toBe(fault.fault.id);
  const workOrders = await request.get(`${root}/rest/v1/maintenance_work_orders?fault_id=eq.${fault.fault.id}&select=id,status`, {
    headers: manager,
  });
  expect(workOrders.ok()).toBe(true);
  const [order] = await workOrders.json();
  expect(order.status).toBe('open');
  await rpc(manager, 'mizan_assign_work_order', { p_work_order_id: order.id, p_assigned_to: 'Closure operator' });
  const executed = await rpc(operator, 'mizan_record_work_order_execution', {
    p_work_order_id: order.id, p_downtime_hours: 2, p_cost: 5,
  });
  expect(executed.status).toBe('completed');
  expect((await report(first, next)).open_service_interruption_count).toBe(1);
  const restored = await rpc(operator, 'mizan_restore_service_interruption', { p_interruption_id: fault.interruption.id });
  expect(restored.status).toBe('restored');
  expect((await report(first, next)).open_service_interruption_count).toBe(0);
  expect((await rpc(manager, 'mizan_close_work_order', { p_work_order_id: order.id })).status).toBe('closed');
  const continuing = await rpc(operator, 'mizan_create_work_order', {
    p_project_id: project, p_description: 'Check asset next period', p_pump_id: pump,
  });

  const clientId = randomUUID();
  const path = `${project}/${meter}/${clientId}.png`;
  const upload = await request.post(`${root}/storage/v1/object/meter-readings/${path}`, {
    headers: { ...reader, 'Content-Type': 'image/png' },
    data: await readFile('tests/fixtures/production-meter-start.png'),
  });
  expect(upload.ok()).toBe(true);
  const reading = await rpc(reader, 'mrx_capture_meter_reading', {
    p_meter_id: meter, p_reading_value: 100, p_reading_date: `${first}T16:00:00+03:00`,
    p_reading_method: 'photo', p_image_url: path, p_ai_extracted_value: 100,
    p_ai_confidence: 98, p_ai_model: 'isolated-fixture', p_detected_meter_number: 'SEC6SERIAL',
    p_client_capture_id: clientId,
  });
  const invoiceResponse = await request.get(`${root}/rest/v1/invoices?source_reading_id=eq.${reading.id}&select=id,balance`, {
    headers: manager,
  });
  expect(invoiceResponse.ok()).toBe(true);
  const [invoice] = await invoiceResponse.json();
  expect(invoice.balance).toBeGreaterThan(20);
  const payment = await rpc(collector, 'mizan_record_payment', {
    p_invoice_id: invoice.id, p_amount: 10, p_client_payment_id: '00000000-0000-4000-8000-000000007814',
  });
  expect(payment.approval_status).toBe('pending');
  const selfApproval = await request.post(`${root}/rest/v1/rpc/mizan_review_payment`, {
    headers: collector, data: { p_payment_id: payment.id, p_decision: 'approved' },
  });
  expect(selfApproval.ok()).toBe(false);
  expect((await selfApproval.json()).message).toBe('PAYMENT_APPROVAL_FORBIDDEN');
  expect((await report(next, tomorrow)).approved_collected_amount).toBe(0);
  expect((await rpc(manager, 'mizan_review_payment', { p_payment_id: payment.id, p_decision: 'approved' })).approval_status).toBe('approved');
  const approved = await report(next, tomorrow);
  expect(approved.approved_collected_amount).toBe(10);
  expect(approved.current_outstanding_amount).toBeCloseTo(invoice.balance - 10, 2);

  await page.goto('/');
  await page.locator('input[type="email"]').fill('section6-manager@test.invalid');
  await page.locator('input[type="password"]').fill(password);
  await page.getByRole('button', { name: 'تسجيل الدخول' }).click();
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  const start = page.getByLabel('بداية الفترة');
  const end = page.getByLabel('نهاية الفترة');
  await end.fill(first);
  await start.fill(first);
  await page.getByRole('button', { name: 'إقفال الفترة وتثبيت النتيجة' }).click();
  await page.getByRole('button', { name: 'تأكيد الإقفال' }).click();
  await expect(page.getByRole('heading', { name: 'اللقطة التاريخية المثبتة' })).toBeVisible();

  const frozen = (await historical(first)).closure;
  expect(frozen.period_end).toBe(next);
  expect(frozen.closing_result.recorded_consumption_m3).toBe(100);
  expect(frozen.closing_result.service_interruption_count).toBe(1);
  expect(frozen.carry_forward.interruptions).toEqual([]);
  expect(frozen.carry_forward.work_orders.map((item: {source_work_order_id: string}) => item.source_work_order_id))
    .toEqual([continuing.id]);
  expect(frozen.carry_forward.receivables).toEqual([expect.objectContaining({
    source_invoice_id: invoice.id, balance: approved.current_outstanding_amount,
  })]);

  const laterPayment = await rpc(collector, 'mizan_record_payment', {
    p_invoice_id: invoice.id, p_amount: 10, p_client_payment_id: '00000000-0000-4000-8000-000000007815',
  });
  await rpc(manager, 'mizan_review_payment', { p_payment_id: laterPayment.id, p_decision: 'approved' });
  expect((await report(next, tomorrow)).current_outstanding_amount).toBeCloseTo(invoice.balance - 20, 2);
  expect((await historical(first)).closure).toEqual(frozen);

  await end.fill(next);
  await start.fill(next);
  await expect(page.getByTestId('opening-closure-id')).toHaveText(frozen.id);
  expect((await historical(next)).opening).toEqual({
    previous_closure_id: frozen.id, period_start: next, state: frozen.carry_forward,
  });
});
