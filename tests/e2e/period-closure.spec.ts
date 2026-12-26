import { randomUUID, createHash } from 'node:crypto';
import { expect, test, type APIRequestContext } from '@playwright/test';
import { readFile, writeFile } from 'node:fs/promises';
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
  const textAssignment = await request.post(`${root}/rest/v1/rpc/mizan_assign_work_order`, {
    headers: manager, data: { p_work_order_id: order.id, p_assigned_to: 'Closure operator' },
  });
  expect(textAssignment.status()).toBe(403);
  expect(await textAssignment.json()).toMatchObject({ code: '42501', message: 'WORK_ORDER_TEXT_ASSIGNMENT_DISABLED' });
  const operatorId = '00000000-0000-4000-8000-000000007807';
  const assigned = await rpc(manager, 'mizan_assign_work_order', {
    p_work_order_id: order.id, p_assigned_user_id: operatorId,
  });
  expect(assigned).toMatchObject({ id: order.id, assigned_user_id: operatorId, status: 'in_progress' });
  const executed = await rpc(operator, 'mizan_record_work_order_execution', {
    p_work_order_id: order.id, p_downtime_hours: 2, p_cost: 5,
  });
  expect(executed.status).toBe('completed');
  expect((await report(first, next)).open_service_interruption_count).toBe(1);
  const selfRestore = await request.post(`${root}/rest/v1/rpc/mizan_restore_service_interruption`, {
    headers: operator, data: { p_interruption_id: fault.interruption.id },
  });
  expect(selfRestore.status()).toBe(403);
  expect(await selfRestore.json()).toMatchObject({ code: '42501', message: 'INTERRUPTION_RESTORE_FORBIDDEN' });
  expect((await report(first, next)).open_service_interruption_count).toBe(1);
  const premature = await request.post(`${root}/rest/v1/rpc/mizan_close_work_order`, {
    headers: manager, data: { p_work_order_id: order.id },
  });
  expect(await premature.json()).toMatchObject({ code: '55000', message: 'SERVICE_RESTORATION_REQUIRED' });
  async function evidence(phase: 'stop' | 'restart') {
    const image = await readFile('tests/fixtures/governed-interruption.png');
    const intent = await rpc(operator, 'mizan_create_interruption_evidence_upload_intent', {
      p_interruption_id: fault.interruption.id, p_evidence_phase: phase, p_idempotency_key: randomUUID(),
      p_expected_size: image.length, p_expected_content_type: 'image/png', p_reading_value: 500,
      p_detected_serial_number: 'SEC6PROD', p_ai_confidence: 95, p_ai_model: 'isolated-fixture',
    });
    const payload = { p_intent_id: intent.id };
    await rpc(operator, 'mizan_mark_interruption_evidence_upload_started', payload);
    const file = await request.post(`${root}/storage/v1/object/meter-readings/${intent.object_path}`, {
      headers: { ...operator, 'Content-Type': 'image/png' }, data: image,
    });
    expect(file.ok(), await file.text()).toBe(true);
    const old = await request.post(`${root}/rest/v1/rpc/mizan_finalize_interruption_evidence_upload_intent`, {
      headers: operator, data: payload,
    });
    expect(old.status()).toBe(403);
    const verified = await request.post(`${root}/functions/v1/mizan-subscriber-capture`, {
      headers: operator, data: { kind: 'interruption', intent_id: intent.id },
    });
    expect(verified.status(), 'governed interruption finalization').toBe(200);
    return verified.json();
  }
  await evidence('stop');
  const restart = await evidence('restart');
  const restored = await rpc(manager, 'mizan_restore_service_interruption', {
    p_interruption_id: fault.interruption.id, p_restart_reading_id: restart.reading_id,
  });
  expect(restored.status).toBe('restored');
  expect((await report(first, next)).open_service_interruption_count).toBe(0);
  expect((await rpc(manager, 'mizan_close_work_order', { p_work_order_id: order.id })).status).toBe('closed');
  const followUp = { p_project_id: project, p_description: 'Check asset next period', p_pump_id: pump };
  const manual = await request.post(`${root}/rest/v1/rpc/mizan_create_work_order`, {
    headers: operator, data: followUp,
  });
  expect(manual.status()).toBe(403);
  expect(await manual.json()).toMatchObject({ code: '42501', message: 'WORK_ORDER_CREATE_FORBIDDEN_MANUAL' });
  const continuing = await rpc(manager, 'mizan_create_work_order', followUp);
  expect(continuing.status).toBe('open');

  const clientId = randomUUID();
  const path = `${project}/${meter}/${clientId}.png`;
  const subscriberImage = await readFile('tests/fixtures/governed-subscriber.png');
  const upload = await request.post(`${root}/storage/v1/object/meter-readings/${path}`, {
    headers: { ...reader, 'Content-Type': 'image/png' }, data: subscriberImage,
  });
  expect(upload.ok()).toBe(true);
  // Preserve a bounded reproduction of the previous HTTP failure and verify the
  // explicit project-scoped relationship already used by ReadingsPage.
  const legacyMeterResult = await request.get(`${root}/rest/v1/meters?id=eq.${meter}&select=id,customer_id,subscriber_capture_revision,customers(subscriber_capture_revision)`, {headers: reader});
  const legacyError = await legacyMeterResult.json().catch(() => null);
  const legacyCode = typeof legacyError?.code === 'string' && /^[A-Z0-9]{5,12}$/.test(legacyError.code) ? legacyError.code : null;
  const meterResult = await request.get(`${root}/rest/v1/meters?id=eq.${meter}&project_id=eq.${project}&select=id,project_id,customer_id,subscriber_capture_revision,customers!fk_meters_project_customer!inner(id,project_id,subscriber_capture_revision)`, {headers: reader});
  const rows = await meterResult.json().catch(() => null);
  const correctedCode = typeof rows?.code === 'string' && /^[A-Z0-9]{5,12}$/.test(rows.code) ? rows.code : null;
  if (process.env.GITHUB_ACTIONS === 'true' && process.env.RUNNER_TEMP) {
    await writeFile(`${process.env.RUNNER_TEMP}/mizan-evidence/closure-meter-query.json`, JSON.stringify({
      legacy_status: legacyMeterResult.status(), legacy_error_code: legacyCode,
      qualified_status: meterResult.status(), qualified_error_code: correctedCode,
      qualified_row_count: Array.isArray(rows) ? rows.length : null,
    }, null, 2));
  }
  expect(legacyMeterResult.status(), 'ambiguous unqualified relationship reproduction').toBe(300);
  expect(legacyCode).toBe('PGRST201');
  expect(meterResult.ok(), 'explicit project-scoped customer relationship').toBe(true);
  expect(rows).toHaveLength(1);
  const [meterRow] = rows;
  expect(meterRow).toMatchObject({ id: meter, project_id: project, customers: { id: meterRow.customer_id, project_id: project } });
  expect(meterRow.subscriber_capture_revision).toBeTruthy();
  expect(meterRow.customers.subscriber_capture_revision).toBeTruthy();
  const capture = await request.post(`${root}/functions/v1/mizan-subscriber-capture`, {
    headers: reader, data: { evidence_sha256: createHash('sha256').update(subscriberImage).digest('hex'),
      capture: { capture_id: clientId, project_id: project, meter_id: meter, customer_id: meterRow.customer_id,
        meter_revision: meterRow.subscriber_capture_revision, customer_revision: meterRow.customers.subscriber_capture_revision,
        extension: 'png', reading_value: 100, reading_date: `${first}T16:00:00+03:00`,
        reading_method: 'photo', ai_extracted_value: 100, ai_confidence: 98,
        ai_model: 'isolated-fixture', detected_serial: 'SEC6SERIAL' } },
  });
  expect(capture.status(), 'governed subscriber capture').toBe(200);
  const receipt = await capture.json();
  expect(receipt).toMatchObject({status: 'accepted', capture_id: clientId, project_id: project, meter_id: meter});
  const readingResult = await request.get(`${root}/rest/v1/meter_readings?id=eq.${receipt.reading_id}&select=id,quality_review_status`, {headers: manager});
  expect(readingResult.ok()).toBe(true);
  const [reading] = await readingResult.json();
  expect(reading.quality_review_status).toBe('not_required');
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
  await end.fill(next);
  await start.fill(first);
  await expect(page.getByText('لا يمكن إقفال الفترة قبل نهايتها بتوقيت عدن.')).toBeVisible();
  await expect(page.getByRole('button', { name: 'إقفال الفترة وتثبيت النتيجة' })).toBeDisabled();
  await end.fill(first);
  await start.fill(first);
  await page.getByRole('button', { name: 'إقفال الفترة وتثبيت النتيجة' }).click();
  await page.getByRole('button', { name: 'تأكيد الإقفال' }).click();
  await expect(page.getByRole('heading', { name: 'اللقطة التاريخية المثبتة' })).toBeVisible();

  const frozen = (await historical(first)).closure;
  await expect(page.locator('p').filter({ hasText: `من ${first} إلى ${first} شاملًا` })).toBeVisible();
  const details = page.locator('details').filter({ hasText: 'تفاصيل الإقفال' });
  await expect(details.locator('p').filter({ hasText: 'نهاية حصرية' })).toBeHidden();
  await details.locator('summary').click();
  await expect(details.locator('p').filter({ hasText: `نهاية حصرية ${next}` })).toBeVisible();
  await expect(details).toContainText(frozen.id);
  await expect(page.getByText('الرصيد الجاري الآن', { exact: true })).toBeVisible();
  expect(frozen.period_end).toBe(next);
  expect(frozen.snapshot_version).toBe(2);
  const governed=()=>rpc(manager,'mizan_governed_report',{p_project_id:project,p_period_start:first,p_period_end:next});
  expect(await governed()).toMatchObject({report_source:'closed',closure_id:frozen.id,snapshot_version:2,report_snapshot:frozen.closing_result.report_snapshot});
  // Independent HTTP requests exercise concurrent idempotent retries against the same closure.
  const retry=()=>rpc(manager,'mizan_close_project_period',{p_project_id:project,p_period_start:first,p_period_end:next});
  const [retryA,retryB]=await Promise.all([retry(),retry()]);
  expect(retryA).toEqual(frozen);expect(retryB).toEqual(frozen);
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
  expect((await governed()).report_snapshot).toEqual(frozen.closing_result.report_snapshot);

  await end.fill(next);
  await start.fill(next);
  await expect(page.getByTestId('opening-closure-id')).toHaveText(frozen.id);
  await expect(page.getByTestId('opening-closure-id')).toBeHidden();
  await page.getByText('مرجع الإقفال السابق', { exact: true }).click();
  await expect(page.getByTestId('opening-closure-id')).toBeVisible();
  expect((await historical(next)).opening).toEqual({
    previous_closure_id: frozen.id, period_start: next, state: frozen.carry_forward,
  });
});
