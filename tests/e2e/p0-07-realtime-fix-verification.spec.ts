import { expect, test, type APIRequestContext, type Page } from '@playwright/test';
import { randomUUID } from 'node:crypto';

// Disposable local A3 fixtures only. Each writer is independent of the observing browser.
const root = process.env.MIZAN_A3_SUPABASE_URL!;
const apikey = process.env.MIZAN_A3_SUPABASE_ANON_KEY!;
const alpha = '00000000-0000-4000-8000-000000000924';
const beta = '00000000-0000-4000-8000-000000000925';
const topic = 'realtime:mizan-dashboard:' + alpha;
const password = 'A3IsolatedOnly#Run463165#2026';
const manager = 'a3-project-manager@test.invalid';
type Headers = { apikey: string; Authorization: string };
let pm: Headers;
let operator: Headers;
let other: Headers;

async function session(request: APIRequestContext, email: string) {
  const result = await request.post(root + '/auth/v1/token?grant_type=password', {
    headers: { apikey }, data: { email, password },
  });
  expect(result.ok()).toBe(true);
  return { apikey, Authorization: 'Bearer ' + (await result.json()).access_token };
}

test.beforeAll(async ({ playwright }) => {
  expect(root).toMatch(/^http:\/\/127\.0\.0\.1:\d+$/);
  expect(apikey).toBeTruthy();
  const request = await playwright.request.newContext();
  try {
    pm = await session(request, manager);
    operator = await session(request, 'a3-alpha@test.invalid');
    other = await session(request, 'a3-beta-manager@test.invalid');
  } finally {
    await request.dispose();
  }
});

async function rpc(request: APIRequestContext, headers: Headers, name: string, data: object) {
  const r = await request.post(root + '/rest/v1/rpc/' + name, { headers, data });
  expect(r.ok(), name + ' HTTP ' + r.status()).toBe(true);
  return r.json();
}

async function toggle(request: APIRequestContext, status: 'suspended' | 'active', project = alpha) {
  const id = project === alpha ? '00000000-0000-4000-8000-000000000940' : '00000000-0000-4000-8000-000000000948';
  const result = await rpc(request, project === alpha ? pm : other, 'mizan_toggle_customer_status', {
    p_project_id: project, p_customer_id: id, p_status: status,
  });
  expect(result.customer).toMatchObject({ id, project_id: project, status });
}

function reportFault(request: APIRequestContext) {
  return rpc(request, operator, 'mizan_report_fault_with_impact', {
    p_project_id: alpha, p_fault_type: 'pump_failure', p_description: 'LIVE-' + randomUUID(),
    p_pump_id: '00000000-0000-4000-8000-000000000934', p_causes_service_interruption: false,
  });
}

function activeCount(page: Page) {
  return page.locator('section[aria-label="المشتركون النشطون"] strong');
}

function channelStates(page: Page) {
  return page.evaluate(async t => {
    const path = '/src/lib/supabase.ts';
    const { supabase } = await import(path);
    return supabase.getChannels().filter((c: { topic: string }) => c.topic === t)
      .map((c: { state: string }) => c.state);
  }, topic);
}

async function observe(page: Page) {
  const reads: string[] = [];
  const signals: Record<string, unknown>[] = [];
  const joins: boolean[] = [];
  let leaves = 0;
  page.on('request', request => {
    const url = new URL(request.url());
    if (url.origin === root && url.searchParams.get('project_id') === 'eq.' + alpha &&
        ['GET', 'HEAD'].includes(request.method())) reads.push(url.pathname.split('/').pop()!);
  });
  page.on('websocket', socket => {
    if (!socket.url().includes('/realtime/v1/')) return;
    socket.on('framesent', ({ payload }) => {
      const frame = JSON.parse(payload.toString());
      if (frame.topic !== topic) return;
      if (frame.event === 'phx_join') joins.push(frame.payload.config.private);
      if (frame.event === 'phx_leave') leaves++;
    });
    socket.on('framereceived', ({ payload }) => {
      const frame = JSON.parse(payload.toString());
      if (frame.topic === topic && frame.event === 'broadcast' && frame.payload.event === 'dashboard-changed') {
        signals.push(frame.payload.payload);
      }
    });
  });
  await page.goto('http://127.0.0.1:4174/');
  await page.locator('input[type="email"]').fill(manager);
  await page.locator('input[type="password"]').fill(password);
  await page.getByRole('button', { name: 'تسجيل الدخول' }).click();
  await expect(page.getByRole('heading', { name: /لوحة قيادة/ })).toBeVisible({ timeout: 45000 });
  await expect.poll(() => channelStates(page), { timeout: 20000 }).toEqual(['joined']);
  await expect(activeCount(page)).toHaveText('2', { timeout: 15000 });
  await page.waitForTimeout(1200); // exclude initial reads and the refresh on join
  expect(joins).toEqual([true]);
  reads.length = 0;
  return { reads, signals, joins, leaves: () => leaves };
}

test('LIVE-01 active customer count follows a second manager session', async ({ page, request }) => {
  await observe(page);
  await toggle(request, 'suspended');
  await expect(activeCount(page)).toHaveText('1', { timeout: 10000 });
  await toggle(request, 'active');
  await expect(activeCount(page)).toHaveText('2', { timeout: 10000 });
});

test('LIVE-02 a new fault appears without focus or manual refresh', async ({ page, request }) => {
  await observe(page);
  const { fault } = await reportFault(request);
  expect(fault.fault_number).toBeTruthy();
  await expect(page.getByText(fault.fault_number, { exact: true })).toBeVisible({ timeout: 10000 });
});

test('LIVE-03 a standalone work order appears without a fault event', async ({ page, request }) => {
  await observe(page);
  const order = await rpc(request, pm, 'mizan_create_work_order', {
    p_project_id: alpha, p_description: 'LIVE-' + randomUUID(),
  });
  expect(order.work_order_number).toBeTruthy();
  await expect(page.getByText(order.work_order_number, { exact: true })).toBeVisible({ timeout: 10000 });
});

test('LIVE-04 project B cannot be joined by A and its updates never refresh A', async ({ page, request }) => {
  const { signals, reads } = await observe(page);
  const denied = await page.evaluate(async id => {
    const path = '/src/lib/supabase.ts';
    const { supabase } = await import(path);
    const channel = supabase.channel('mizan-dashboard:' + id, { config: { private: true } })
      .on('broadcast', { event: 'dashboard-changed' }, () => {});
    const result = await new Promise<string>(resolve => channel.subscribe((status: string) => resolve(status)));
    await supabase.removeChannel(channel);
    return result;
  }, beta);
  expect(denied).toBe('CHANNEL_ERROR');
  await toggle(request, 'suspended', beta);
  await toggle(request, 'active', beta);
  await page.waitForTimeout(2000);
  expect(signals).toEqual([]);
  expect(reads).toEqual([]);
  await expect(activeCount(page)).toHaveText('2');
  expect(await channelStates(page)).toEqual(['joined']);
});

test('LIVE-05 reconnect reads the change missed while disconnected', async ({ page, request }) => {
  const { joins, signals } = await observe(page);
  await page.context().setOffline(true);
  await page.evaluate(async () => {
    const path = '/src/lib/supabase.ts';
    const { supabase } = await import(path);
    supabase.realtime.conn?.close();
  });
  await expect.poll(() => channelStates(page)).not.toContain('joined');
  await page.waitForTimeout(500);
  await toggle(request, 'suspended');
  expect(signals).toEqual([]);
  await page.context().setOffline(false);
  await expect.poll(() => joins.length, { timeout: 30000 }).toBeGreaterThan(1);
  await expect.poll(() => channelStates(page), { timeout: 30000 }).toEqual(['joined']);
  await expect(activeCount(page)).toHaveText('1', { timeout: 15000 });
  await toggle(request, 'active');
  await expect(activeCount(page)).toHaveText('2', { timeout: 10000 });
});

test('LIVE-06 sign-out removes the dashboard subscription', async ({ page }) => {
  const { leaves } = await observe(page);
  await page.getByRole('button', { name: 'قائمة المستخدم' }).click();
  await page.getByRole('button', { name: 'تسجيل الخروج' }).click();
  await expect(page.locator('input[type=email]')).toBeVisible({ timeout: 15000 });
  await expect.poll(() => channelStates(page)).toEqual([]);
  await expect.poll(leaves).toBe(1);
});

test('LIVE-07 broadcast carries no row data or business identifiers', async ({ page, request }) => {
  const { signals } = await observe(page);
  const description = 'PRIVATE-' + randomUUID();
  const order = await rpc(request, pm, 'mizan_create_work_order', { p_project_id: alpha, p_description: description });
  await expect(page.getByText(order.work_order_number, { exact: true })).toBeVisible({ timeout: 10000 });
  expect(signals).toHaveLength(1);
  // realtime.send generates transport metadata even when called with {}.
  const { id, ...businessData } = signals[0];
  expect(businessData).toEqual({});
  if (id !== undefined) {
    expect(id).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i);
    expect([alpha, order.id]).not.toContain(id);
  }
  console.log('LIVE-07 payload keys', Object.keys(signals[0]));
});

test('LIVE-08 paired fault and order signals share one subscription and one refresh', async ({ page, request }) => {
  const { signals, reads, joins } = await observe(page);
  const { fault } = await reportFault(request);
  await expect(page.getByText(fault.fault_number, { exact: true })).toBeVisible({ timeout: 10000 });
  await expect.poll(() => signals.length).toBe(2);
  await page.waitForTimeout(1000);
  expect(joins).toEqual([true]);
  expect(await channelStates(page)).toEqual(['joined']);
  for (const table of ['customers', 'faults', 'maintenance_work_orders']) {
    expect(reads.filter(name => name === table), table).toHaveLength(1);
  }
});
