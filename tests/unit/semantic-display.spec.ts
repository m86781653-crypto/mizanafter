import { expect, test, type Page } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';

// Mount one page at a time with fixed contexts. Only the local Vite server is reachable.
let server: ViteDevServer;
test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('test-key'),
    },
  });
  await server.listen();
});
test.afterAll(async () => { await server.close(); });

async function mount(page: Page, component: 'ReportsPage' | 'WaterProductionPage', value: number | null = null) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  const project = { id: 'p', tenant_id: 't', name_ar: 'مشروع الاختبار' };
  const profile = { id: 'u', tenant_id: 't', project_id: 'p', role: 'viewer' };
  const cycles = ['completed', 'running', 'cancelled', 'review_required', 'future', null];
  await page.route('**/*', route => {
    const { origin: host, pathname } = new URL(route.request().url());
    const module = (body: string) => route.fulfill({ contentType: 'text/javascript', body });
    if (host === origin) {
      if (pathname === '/src/App.tsx') return module(`export { ${component} as default } from '/src/pages/${component}.tsx'`);
      if (pathname === '/src/context/ProjectContext.tsx') return module(`const currentProject = ${JSON.stringify(project)}; export const useProject = () => ({ currentProject })`);
      if (pathname === '/src/context/AuthContext.tsx') return module(`const profile = ${JSON.stringify(profile)}; export const useAuth = () => ({ profile, user: {id: profile.id} })`);
      return route.continue();
    }
    if (host !== 'https://test.supabase.co') return route.abort();
    if (pathname.endsWith('/water_production_meters')) return route.fulfill({ json: [{ id: 'm', meter_number: '1' }] });
    if (pathname.endsWith('/pump_operation_cycles')) return route.fulfill({ json: cycles.map((status, id) =>
      ({ id, status, production_meter_id: 'm', started_at: '2026-12-22T01:00:00Z' })) });
    if (!pathname.endsWith('/mizan_governed_report')) return route.fulfill({ json: [] });
    const { p_period_start, p_period_end } = route.request().postDataJSON();
    return route.fulfill({ json: {
      project_id: 'p', report_source: 'live', closure_id: null, snapshot_version: null,
      period_start: p_period_start, period_end_exclusive: p_period_end, timezone: 'Asia/Aden',
      observed_at: '2026-12-22T01:00:00Z', report_snapshot: {
        identity: { project_id: 'p', project_name: project.name_ar }, maintenance: {},
        operation: { project_id: 'p', invoice_count: value, water_balance_has_production: value !== null,
          production_m3: value, consumption_to_production_percent: value, water_balance_gap_percent: value },
        details: { customers: 0, meters: 0, readingCount: 0, faultCount: 0, wellCount: 0, pumpCount: 0,
          assetCount: 0, invoices: [], workOrders: [], faults: [], assets: [], interruptions: [] },
      },
    } });
  });
  await page.goto(origin);
  await expect(page.getByText(component === 'ReportsPage' ? 'عدد الفواتير' : 'آخر دورات التشغيل', { exact: true })).toBeVisible();
}

const invoiceCount = (page: Page) => page.getByText('عدد الفواتير', { exact: true }).locator('..').locator('span').last();

test('UX-05 missing measurements have no numeric progress semantics', async ({ page }) => {
  await mount(page, 'ReportsPage');
  expect(await page.getByRole('progressbar').evaluateAll(bars => bars.map(bar => bar.getAttribute('aria-valuenow')))).toEqual([]);
  for (const label of ['الإنتاج المسجل خلال الفترة', 'نسبة الاستهلاك إلى الإنتاج', 'نسبة فجوة ميزان المياه من الإنتاج']) {
    await expect(page.getByText(label + ' غير متاح', { exact: true })).toBeVisible();
  }
});

test('UX-23 cycle status and stop action reflect the actual state', async ({ page }) => {
  await mount(page, 'WaterProductionPage');
  const rows = page.getByRole('table').locator('tbody tr');
  expect(await rows.locator('td:nth-child(4)').allInnerTexts()).toEqual([
    'مكتملة', 'قيد التشغيل', 'ملغاة', 'تحتاج مراجعة', 'حالة غير محددة', 'حالة غير محددة',
  ]);
  await expect(rows.getByRole('button', { name: 'إيقاف', exact: true })).toHaveCount(1);
  await expect(rows.nth(1).getByRole('button', { name: 'إيقاف', exact: true })).toBeVisible();
});

test('UX-38 null invoice count is explicitly unavailable', async ({ page }) => {
  await mount(page, 'ReportsPage');
  expect(await invoiceCount(page).innerText()).toBe('غير متاح');
});

test('UX-05 / UX-38 measured zero remains numeric', async ({ page }) => {
  await mount(page, 'ReportsPage', 0);
  const bars = page.getByRole('progressbar');
  await expect(bars).toHaveCount(3);
  for (const bar of await bars.all()) await expect(bar).toHaveAttribute('aria-valuenow', '0');
  await expect(invoiceCount(page)).toHaveText('0');
});
