import { expect, test, type Page } from '@playwright/test';

// Exercise the real dashboard. Compare each isolated 500 to both populated and empty data.
async function setup(page: Page) {
  const base = 'http://127.0.0.1:4173';
  const user = { id: '00000000-0000-4000-8000-000000008000', email: 'g8-field@example.test',
    aud: 'authenticated', role: 'authenticated', app_metadata: {}, user_metadata: {} };
  const project = { id: '00000000-0000-4000-8000-000000008001', tenant_id: '00000000-0000-4000-8000-000000008002',
    status: 'active', name_ar: 'مشروع تجريبي' };
  await page.addInitScript(user => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify({ user, token_type: 'bearer',
      access_token: 'browser-test-access-token', refresh_token: 'browser-test-refresh-token',
      expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600 }));
  }, user);
  const fixtures: Record<string, unknown> = {
    user, projects: [project],
    profiles: { id: user.id, email: user.email, full_name: 'مدير الاختبار', role: 'project_manager',
      tenant_id: project.tenant_id, project_id: project.id, must_change_password: false },
    tenants: { id: project.tenant_id, tenant_type: 'sub_tenant' },
    mizan_operational_report: { current_outstanding_amount: 1284.5, invoiced_amount: 1800, period_new_invoiced_amount: 1250,
      production_m3: 200, recorded_consumption_m3: 100, water_balance_gap_m3: 100, water_balance_has_production: true,
      water_balance_has_consumption: true, data_quality: { water_balance_is_comparable: false } },
    mizan_billed_consumption: 100,
    faults: [{ id: 'fault-1', fault_number: 'FAULT-PROBE', status: 'open', severity: 'medium',
      description: 'عطل اختباري', reported_at: '2020-01-01T00:00:00Z' }],
    maintenance_work_orders: [{ id: 'wo-1', work_order_number: 'WO-PROBE', status: 'closed', description: 'صيانة اختبارية' }],
  };
  const counts: Record<string, number> = { customers: 317, meters: 428 };
  const targets = ['customers', 'meters', 'faults', 'maintenance_work_orders'];
  const messages = ['لا توجد أعطال مسجلة', 'لا توجد أوامر صيانة'];
  let target = '', fail = false;
  const requests: string[] = [];
  const seen = new Map<string, number>();
  await page.routeWebSocket('**/*', () => {});
  await page.route('**/*', async route => {
    const req = route.request(), url = new URL(req.url());
    if (url.origin === base) return route.continue();
    if (url.origin !== 'https://test.supabase.co') return route.abort();
    if (req.method() === 'OPTIONS') return route.fulfill({ status: 204 });
    const name = url.pathname.split('/').pop()!;
    const observed = targets.includes(name) && req.method() === (name in counts ? 'HEAD' : 'GET')
      && url.searchParams.get('project_id') === 'eq.' + project.id;
    const selected = observed && name === target;
    if (observed || name === 'mizan_operational_report') requests.push(req.url());
    if (observed || name === 'mizan_operational_report') seen.set(name, selected && fail ? 500 : 200);
    if (selected && fail) return route.fulfill({ status: 500, json: { message: 'isolated query failure' } });
    if (req.method() === 'HEAD') return route.fulfill({ status: 200, headers: {
      'content-range': '*/' + (selected ? 0 : counts[name] ?? 0), 'access-control-expose-headers': 'content-range',
    } });
    return route.fulfill({ json: selected ? [] : fixtures[name] ?? (url.pathname.includes('/rpc/') ? {} : []) });
  });
  const load = async (resource = '', inject = false) => {
    target = resource;
    fail = inject;
    seen.clear();
    await page.goto(base + '/');
    const main = page.locator('main');
    await expect(main.getByText('الرصيد المستحق الحالي', { exact: true }).or(main.getByText(/إعادة المحاولة/)).first()).toBeVisible();
    await expect(main.getByText('الرصيد المستحق الحالي', { exact: true })).toBeVisible();
    await expect(main.getByRole('status').filter({ hasText: 'جارٍ تحميل' })).toHaveCount(0);
    for (const key of [...targets, 'mizan_operational_report']) {
      expect(seen.get(key), key).toBe(inject && key === resource ? 500 : 200);
    }
    return (await main.innerText()).trim();
  };
  return { load, targets, messages, seen, requests, project, recover: () => { target = ''; fail = false; } };
}

test('F3: distinguish query failure from a confirmed empty result', async ({ page }) => {
  const { load, targets, seen, messages } = await setup(page);
  const baseline = await load();
  expect(baseline).toContain('FAULT-PROBE');
  expect(baseline).toContain('WO-PROBE');
  console.log('F3 baseline', JSON.stringify(Object.fromEntries(seen)));
  const indistinguishable: string[] = [];
  for (const resource of targets) {
    const empty = await load(resource);
    const failure = await load(resource, true);
    const emptyLabels = messages.filter(message => failure.includes(message));
    console.log('F3', JSON.stringify({ resource, http: seen.get(resource), report: seen.get('mizan_operational_report'),
      emptyEqualsBaseline: empty === baseline, failureEqualsEmpty: failure === empty, emptyLabels,
      newLines: failure.split('\n').filter(line => !empty.split('\n').includes(line)) }));
    if (failure === empty || emptyLabels.length) indistinguishable.push(resource);
  }
  expect(indistinguishable, 'HTTP 500 must be visibly distinct from a successful empty query').toEqual([]);
});

test('FAIL-01: failed faults query never reports a successful empty list', async ({ page }) => {
  const { load } = await setup(page);
  const text = await load('faults', true);
  await expect(page.getByRole('alert').filter({ hasText: 'تعذر تحميل الأعطال' })).toBeVisible();
  expect(text).not.toContain('لا توجد أعطال مسجلة');
  expect(text).not.toContain('isolated query failure');
  expect(text).not.toContain('لا توجد إشارة حرجة');
});

test('FAIL-02: a successful empty faults response renders the empty state', async ({ page }) => {
  const { load } = await setup(page);
  const text = await load('faults');
  expect(text).toContain('لا توجد أعطال مسجلة');
  expect(text).not.toContain('تعذر تحميل الأعطال');
});

test('FAIL-03: operational report and independent panels survive faults failure', async ({ page }) => {
  const { load } = await setup(page);
  const text = await load('faults', true);
  expect(text).toContain('WO-PROBE');
  await expect(page.getByRole('region', { name: 'المشتركون النشطون' })).toContainText('317');
  await expect(page.getByRole('region', { name: 'العدادات النشطة' })).toContainText('428');
  await expect(page.getByText('الرصيد المستحق الحالي', { exact: true }).locator('..')).toContainText('1,285');
});

test('FAIL-04: retry recovers the same project without requesting a different reporting period', async ({ page }) => {
  const { load, requests, recover, project } = await setup(page);
  await load('faults', true);
  const prior = requests.find(url => new URL(url).pathname.endsWith('/faults'))!;
  expect(new URL(prior).searchParams.get('project_id')).toBe('eq.' + project.id);
  const before = requests.length;
  recover();
  await page.getByRole('alert').filter({ hasText: 'تعذر تحميل الأعطال' }).getByRole('button', { name: 'إعادة المحاولة' }).click();
  await expect(page.getByText('FAULT-PROBE', { exact: true })).toBeVisible();
  expect(requests.slice(before)).toEqual([prior]);
  await expect(page.getByText('تعذر تحميل الأعطال', { exact: false })).toHaveCount(0);
});

for (const [id, resource, label] of [
  ['FAIL-05', 'customers', 'المشتركون النشطون'],
  ['FAIL-06', 'meters', 'العدادات النشطة'],
]) {
  test(id + ': ' + resource + ' shows an error instead of a false zero', async ({ page }) => {
    const { load } = await setup(page);
    await load(resource);
    const panel = page.getByRole('region', { name: label });
    await expect(panel.locator('strong')).toHaveText('0');
    await load(resource, true);
    await expect(panel.locator('strong')).toHaveText('—');
    await expect(panel.getByRole('alert')).toContainText('تعذر تحميل');
    await expect(panel.getByRole('button', { name: 'إعادة المحاولة' })).toBeVisible();
  });
}

test('FAIL-07: work order failure displays a safe error and leaves faults visible', async ({ page }) => {
  const { load } = await setup(page);
  const text = await load('maintenance_work_orders', true);
  expect(text).not.toContain('لا توجد أوامر صيانة');
  expect(text).not.toContain('isolated query failure');
  expect(text).toContain('FAULT-PROBE');
  await expect(page.getByRole('alert').filter({ hasText: 'تعذر تحميل أوامر الصيانة' })).toBeVisible();
});
