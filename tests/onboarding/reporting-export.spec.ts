import { expect, test, type Page } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { parseGovernedReport } from '../../src/lib/governed-report';
import { portableReport } from '../../src/lib/report-export';

const project = {
  id: '00000000-0000-4000-8000-000000009003', name_ar: 'مشروع الوادي',
  tenant_id: '00000000-0000-4000-8000-000000009002', status: 'active',
};
const hostile = '\u200b=1+1,"المضخة"\r\nسطر';
const transfer = /نسخة التقرير للنقل|JSON/i;
const reports = 'التقارير والتحليلات';
const user = { id: '00000000-0000-4000-8000-000000009001', aud: 'authenticated',
  email: 'export@example.test', role: 'authenticated', app_metadata: {}, user_metadata: {} };

async function open(page: Page, mode: 'ok' | 'foreign' | 'denied' | 'role' | 'period' = 'ok') {
  const requests: Record<string, string>[] = [];
  let lastPayload: unknown;
  await page.addInitScript(value => localStorage.setItem('sb-test-auth-token', JSON.stringify(value)), {
    access_token: 'browser-test-access-token', refresh_token: 'browser-test-refresh-token',
    expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600, token_type: 'bearer', user,
  });
  await page.route('https://test.supabase.co/**', async route => {
    const request = route.request();
    const resource = new URL(request.url()).pathname.split('/').pop();
    const reply = (json: unknown) => route.fulfill({ json });
    if (resource === 'profiles') return reply({ id: user.id, full_name: 'مشرف', email: user.email,
      role: mode === 'role' ? 'operations_maintenance' : 'project_manager',
      tenant_id: project.tenant_id, project_id: project.id, must_change_password: false });
    if (resource === 'tenants') return reply({ id: project.tenant_id, tenant_type: 'sub_tenant' });
    if (resource === 'projects') return reply([project]);
    if (resource === 'mizan_operational_report') return reply({ project_id: project.id });
    if (resource !== 'mizan_governed_report') return reply([]);
    const args = request.postDataJSON();
    requests.push(args);
    if (mode === 'denied') return route.fulfill({ status: 403, json: { message: 'REPORT_ACCESS_FORBIDDEN' } });
    const { p_period_start: start, p_period_end: end } = args;
    const first = Date.parse(start + 'T00:00:00+03:00');
    const until = Date.parse(end + 'T00:00:00+03:00');
    lastPayload = { project_id: project.id, report_source: 'live', closure_id: null, snapshot_version: null,
      observed_at: new Date(until).toISOString(), period_start: start, period_end_exclusive: end, timezone: 'Asia/Aden',
      report_snapshot: {
        identity: { project_id: project.id, project_name: project.name_ar },
        operation: { project_id: project.id, period_start: start, period_end: new Date(until - 1).toISOString().slice(0, 10),
          service_interruption_count: 1, production_m3: 30, water_balance_has_production: true },
        maintenance: { period_start: mode === 'period' ? end : start },
        details: { customers: 1, meters: 1, readingCount: 0, faultCount: 0, wellCount: 0, pumpCount: 0,
          assetCount: 1, invoices: [], workOrders: [], faults: [],
          assets: [{ project_id: mode === 'foreign' ? 'other' : project.id, asset_code: 'A-1',
            name_ar: hostile, token: 'PRIVATE-FIELD', purchase_cost: 0 }],
          interruptions: [
            { interruption_number: 'PREVIOUS', started_at: new Date(first - 1000).toISOString(), potentially_affected_production_m3: 7543 },
            { interruption_number: 'IN-PERIOD', started_at: new Date(until - 1).toISOString(), potentially_affected_production_m3: 0 },
          ] },
      } };
    return reply(lastPayload);
  });
  await page.goto('/');
  if ((page.viewportSize()?.width ?? 1024) < 1024) {
    await page.getByRole('button', { name: 'فتح قائمة التنقل' }).click();
  }
  await expect(page.getByRole('button', { name: 'لوحة القيادة', exact: true })).toBeVisible();
  if (mode !== 'role') await page.getByRole('button', { name: reports, exact: true }).click();
  // Check the serializer against the same response without exposing a download in the UI.
  function serialize() {
    const { p_period_start, p_period_end } = requests.at(-1)!;
    const report = parseGovernedReport(lastPayload, project.id, p_period_start, p_period_end);
    expect(report).not.toBeNull();
    return portableReport(report!);
  }
  return { requests, serialize };
}

async function expectNoJsonButton(page: Page) {
  await expect(page.getByRole('button', { name: transfer, includeHidden: true })).toHaveCount(0);
  await expect(page.locator('button').filter({ hasText: transfer })).toHaveCount(0);
}

async function download(page: Page, name: RegExp) {
  const event = page.waitForEvent('download');
  await page.getByRole('button', { name }).click();
  const file = await event;
  expect(file.suggestedFilename()).toContain(project.id);
  return readFile(await file.path(), 'utf8');
}

test('§8.4 + §7.9 distinguish period starts and overlap through UI, CSV and portable JSON', async ({ page }) => {
  const { requests, serialize } = await open(page);
  await page.getByLabel('بداية الفترة').fill('2024-02-29');
  await page.getByLabel('نهاية الفترة').fill('2024-02-29');
  await expect(page.getByText('الانقطاعات التي بدأت خلال الفترة', { exact: true }).locator('..')).toContainText('1');
  await expect(page.getByText('PREVIOUS', { exact: true })).toBeVisible();
  await expect(page.getByText('IN-PERIOD', { exact: true })).toBeVisible();
  expect(requests.at(-1)).toMatchObject({ p_period_start: '2024-02-29', p_period_end: '2024-03-01', p_project_id: project.id });
  const csv = await download(page, /تصدير تقرير التوقفات/);
  expect(csv).toContain('الإنتاج المحتمل المتأثر');
  expect(csv).toContain('PREVIOUS');
  expect(csv).toContain('IN-PERIOD');
  expect(csv).toContain('"7543"');
  expect(csv).not.toMatch(/فاقد|مقاس/);
  await expectNoJsonButton(page);
  expect(csv).toContain('"2024-02-29","2024-03-01","' + project.id + '","Asia/Aden"');
  const portable = JSON.parse(serialize());
  expect(portable).toMatchObject({ project_id: project.id, period_start: '2024-02-29', period_end_exclusive: '2024-03-01',
    timezone: 'Asia/Aden', operation: { service_interruption_count: 1 } });
  expect(portable.details.interruptions).toHaveLength(2);
  expect(portable.details.interruptions[1].started_at).toBe('2024-02-29T20:59:59.999Z');
});

test('P1-14 real CSV download escapes formulas, preserves project scope and round-trips raw JSON', async ({ page }) => {
  const { serialize } = await open(page);
  const csv = await download(page, /تصدير تقرير الأصول/);
  expect(csv.startsWith('\ufeff')).toBe(true);
  expect(csv).toContain("\"'\u200b=1+1,\"\"المضخة\"\"\r\nسطر\"");
  expect(csv).toContain('"' + project.id + '","Asia/Aden"');
  await expectNoJsonButton(page);
  const json = serialize();
  expect(csv + json).not.toContain('PRIVATE-FIELD');
  expect(JSON.parse(json).details.assets[0]).toMatchObject({ name_ar: hostile, purchase_cost: 0 });
  await page.getByLabel('نهاية الفترة').fill('');
  await expectNoJsonButton(page);
  await expect(page.getByRole('button', { name: 'PDF للفترة' })).toBeDisabled();
  await expect(page.getByRole('button', { name: /تصدير تقرير الأصول/ })).toHaveCount(0);
});

for (const mode of ['foreign', 'period', 'denied'] as const) {
  test('P1-14 no CSV, JSON or PDF for ' + mode + ' report', async ({ page }) => {
    await open(page, mode);
    await expect(page.getByRole('button', { name: 'إعادة المحاولة' })).toBeVisible();
    await expectNoJsonButton(page);
    await expect(page.getByRole('button', { name: 'PDF للفترة' })).toBeDisabled();
    await expect(page.getByRole('button', { name: /تصدير.*CSV/ })).toHaveCount(0);
    await expect(page.locator('body')).not.toContainText('REPORT_ACCESS_FORBIDDEN');
  });
}

test('P1-14 field operations role has no project reporting route or RPC', async ({ page }) => {
  const { requests } = await open(page, 'role');
  await expect(page.getByRole('button', { name: reports })).toHaveCount(0);
  await expectNoJsonButton(page);
  expect(requests).toHaveLength(0);
});

test('mobile report dates and print actions are separate and JSON is absent', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await open(page);
  await expect(page.getByText(/وقت إعداد البيانات/)).toBeVisible();
  const dates = page.getByRole('group', { name: 'فترة التقرير', exact: true });
  const actions = page.getByRole('group', { name: 'الطباعة والحفظ' });
  await expect(dates.getByLabel('بداية الفترة')).toBeVisible();
  await expect(dates.getByLabel('نهاية الفترة')).toBeVisible();
  await expect(dates.getByRole('button', { name: 'تطبيق الفترة' })).toBeEnabled();
  for (const name of ['PDF للفترة', 'PDF الصيانة']) {
    await expect(actions.getByRole('button', { name })).toBeEnabled();
  }
  const dateBox = (await dates.boundingBox())!;
  expect((await actions.boundingBox())!.y).toBeGreaterThan(dateBox.y + dateBox.height);
  await expectNoJsonButton(page);
});

test('§7.9 neither print variant presents the outage estimate as measured loss', async ({ page }) => {
  await open(page);
  await expect(page.getByText('PREVIOUS', { exact: true })).toBeVisible();
  await page.evaluate(() => {
    const original = window.open.bind(window);
    window.open = (...args) => { const w = original(...args); if (w) w.print = () => {}; return w; };
  });
  for (const name of ['PDF للفترة', 'PDF الصيانة']) {
    const opened = page.waitForEvent('popup');
    await page.getByRole('button', { name, exact: true }).click();
    const popup = await opened;
    await popup.emulateMedia({ media: 'print' });
    await expect(popup.locator('.meta')).toContainText(project.name_ar);
    const text = await popup.locator('body').innerText();
    expect(text).not.toMatch(/فاقد|7,?543/);
    const pdf = await popup.pdf({ preferCSSPageSize: true });
    const extracted = execFileSync('pdftotext', ['-layout', '-', '-'], { input: pdf, encoding: 'utf8' });
    expect(extracted).toContain('مشروع');
    expect(extracted).not.toMatch(/فاقد|7,?543/);
    await popup.close();
  }
});
