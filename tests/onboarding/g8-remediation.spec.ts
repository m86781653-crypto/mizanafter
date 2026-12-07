import { expect, test, type Page } from '@playwright/test';

const user = {
  id: '00000000-0000-4000-8000-000000008000',
  aud: 'authenticated', role: 'authenticated', email: 'g8-field@example.test',
  app_metadata: {}, user_metadata: {},
};
const project = {
  id: '00000000-0000-4000-8000-000000008001',
  tenant_id: '00000000-0000-4000-8000-000000008002',
  status: 'active', name_ar: 'مشروع تجريبي',
};
const session = {
  access_token: 'browser-test-access-token', refresh_token: 'browser-test-refresh-token',
  expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600,
  token_type: 'bearer', user,
};
const workOrder = {
  id: 'synthetic-work-order', work_order_number: 'G8-001',
  type: 'corrective', priority: 'medium', status: 'closed', description: 'إصلاح المضخة',
  closed_at: '2026-12-05T20:59:59.000Z', created_at: '2026-11-30T18:00:00.000Z',
};

async function routeFieldApi(page: Page, beforeProfile?: Promise<void>) {
  await page.route('https://test.supabase.co/**', async route => {
    const url = new URL(route.request().url());
    const resource = url.pathname.split('/').pop();
    if (resource === 'token') return route.fulfill({ json: session });
    if (resource === 'profiles') {
      await beforeProfile;
      return route.fulfill({ json: {
        id: user.id, email: user.email, full_name: 'مدير الاختبار',
        role: 'project_manager', tenant_id: project.tenant_id, project_id: project.id,
        must_change_password: false,
      } });
    }
    if (resource === 'tenants') return route.fulfill({ json: { id: project.tenant_id, tenant_type: 'sub_tenant' } });
    if (resource === 'projects') return route.fulfill({ json: [project] });
    if (resource === 'mizan_water_balance') return route.fulfill({ json: [
      { project_id: project.id, period_date: '2026-12-05', production_m3: 0,
        recorded_consumption_m3: 0, unaccounted_gap_m3: 0, has_production: false, has_consumption: true },
    ] });
    if (url.pathname.includes('/rpc/')) return route.fulfill({ json: {} });
    if (route.request().method() === 'HEAD') {
      return route.fulfill({ status: 200, headers: { 'content-range': '*/0' } });
    }
    const window = url.searchParams.get('or')?.match(/closed_at\.gte\.([^,]+),closed_at\.lt\.([^)]+)/);
    const includesLastOrder = !url.searchParams.has('or') ||
      (window && Date.parse(window[1]) <= Date.parse(workOrder.closed_at) &&
        Date.parse(workOrder.closed_at) < Date.parse(window[2]));
    const rows = resource === 'maintenance_work_orders' && includesLastOrder ? [workOrder] : [];
    return route.fulfill({ json: rows, headers: { 'content-range': rows.length ? '0-0/1' : '*/0', 'access-control-expose-headers': 'content-range' } });
  });
}

async function openFieldHome(page: Page) {
  await page.addInitScript(value => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(value));
  }, session);
  await routeFieldApi(page);
  await page.goto('/');
  await expect(page.getByRole('button', { name: 'لوحة القيادة', exact: true })).toBeVisible();
}

type RealtimeFrame = { event: string; topic: string; payload?: { access_token?: string } };
type RealtimeWindow = Window & { g8Connections: string[]; g8Frames: RealtimeFrame[] };

test('G8 Realtime waits for authenticated bootstrap and unsubscribes on sign out', async ({ page }) => {
  let releaseProfile!: () => void;
  const profilePending = new Promise<void>(resolve => { releaseProfile = resolve; });
  await page.addInitScript(value => {
    const fixtureWindow = window as RealtimeWindow;
    fixtureWindow.g8Connections = [];
    fixtureWindow.g8Frames = [];
    localStorage.setItem('sb-test-auth-token', JSON.stringify(value));

    // The browser runs the actual Supabase client and its channel serializer.
    // Respond at the WebSocket API boundary without relying on a connection to the mock hostname.
    const NativeSocket = window.WebSocket;
    class RealtimeSocket {
      readyState: number = NativeSocket.CONNECTING;
      onopen: (() => void) | null = null;
      onmessage: ((message: MessageEvent<string>) => void) | null = null;
      onclose: ((event: CloseEvent) => void) | null = null;

      constructor(url: string) {
        fixtureWindow.g8Connections.push(url);
        queueMicrotask(() => {
          this.readyState = NativeSocket.OPEN;
          this.onopen?.();
        });
      }

      send(message: string) {
        const { join_ref, ref, topic, event, payload } = JSON.parse(message);
        fixtureWindow.g8Frames.push({ topic, event, payload });
        const response = event === 'phx_join'
          ? { postgres_changes: payload.config.postgres_changes.map((change: object, id: number) => ({ ...change, id })) }
          : {};
        queueMicrotask(() => this.onmessage?.(new MessageEvent('message', {
          data: JSON.stringify({ join_ref, ref, topic, event: 'phx_reply', payload: { status: 'ok', response } }),
        })));
      }

      close() {
        this.readyState = NativeSocket.CLOSED;
        this.onclose?.(new CloseEvent('close', { code: 1000 }));
      }
    }

    window.WebSocket = new Proxy(NativeSocket, {
      construct(target, args) {
        return new URL(args[0]).hostname === 'test.supabase.co'
          ? new RealtimeSocket(args[0])
          : Reflect.construct(target, args);
      },
    });
  }, session);
  await routeFieldApi(page, profilePending);
  const profileRequested = page.waitForRequest(request => request.url().includes('/rest/v1/profiles'));
  try {
    await page.goto('/');
    await profileRequested;
    expect(await page.evaluate(() => (window as RealtimeWindow).g8Connections)).toEqual([]);
  } finally {
    releaseProfile();
  }
  await expect(page.getByRole('heading', { name: `لوحة قيادة ${project.name_ar}` })).toBeVisible();
  const socketFrames = () => page.evaluate(() => (window as RealtimeWindow).g8Frames);
  await expect.poll(async () => (await socketFrames()).find(frame => frame.event === 'phx_join'))
    .toMatchObject({ topic: `realtime:dashboard-${project.id}`, payload: { access_token: session.access_token } });
  await page.getByRole('button', { name: 'قائمة المستخدم' }).click();
  await page.getByRole('button', { name: 'تسجيل الخروج' }).click();
  await expect(page.locator('input[type=email]')).toBeVisible();
  await expect.poll(async () => (await socketFrames()).some(
    frame => frame.event === 'phx_leave' && frame.topic === `realtime:dashboard-${project.id}`
  )).toBe(true);
});

test('G8 loss analysis uses measurement flags even when both numbers are zero', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'تحليل الفاقد', exact: true }).click();
  await expect(page.getByText('بيانات قياس ناقصة', { exact: true })).toBeVisible();
  await expect(page.getByText('متطابقة', { exact: true })).toHaveCount(0);
});

test('G8 report details include the last second of the selected Aden business day', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  await page.getByLabel('بداية الفترة').fill('2026-12-01');
  const details = page.waitForRequest(request => {
    const url = new URL(request.url());
    return url.pathname.endsWith('/maintenance_work_orders') &&
      (url.searchParams.get('or') || '').includes('closed_at.lt.2026-12-05T21:00:00.000Z');
  });
  await page.getByLabel('نهاية الفترة').fill('2026-12-05');
  const filters = new URL((await details).url()).searchParams.get('or')!;
  expect(filters).toContain('closed_at.gte.');
  const afterLoad = page.getByRole('button', { name: /PDF.*الصيانة|الصيانة.*PDF/ });
  const popupPromise = page.waitForEvent('popup');
  await afterLoad.click();
  await expect((await popupPromise).getByText(workOrder.work_order_number)).toBeVisible();
});

test('G8 maintenance cards and printed memos display Arabic enum labels', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'التشغيل والصيانة', exact: true }).click();
  await page.getByRole('button', { name: 'أوامر الصيانة', exact: true }).click();
  await expect(page.getByText('أولوية متوسطة')).toBeVisible();
  const popupPromise = page.waitForEvent('popup');
  await page.evaluate(() => {
    const open = window.open.bind(window);
    window.open = (...args) => {
      const popup = open(...args);
      if (popup) popup.print = () => {};
      return popup;
    };
  });
  await page.getByRole('button', { name: 'مذكرة صيانة' }).click();
  const popup = await popupPromise;
  await expect(popup.locator('body')).toContainText('النوع: تصحيحي');
  await expect(popup.locator('body')).toContainText('الأولوية: متوسطة');
  await expect(popup.locator('body')).not.toContainText(/corrective|medium/);
});
