import { expect, test, type Page } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';

type Scope = { userId: string; projectId: string; offline: boolean };

declare global {
  interface Window {
    setFieldRosterScope: (scope: Scope) => void;
    fieldCacheReads: string[];
    fieldCacheWrites: string[];
    fieldRosterScope: Scope;
  }
}

const userA = 'field-user-a';
const userB = 'field-user-b';
const projectX = 'field-project-x';
const projectY = 'field-project-y';
const ownerAKey = `field-roster:${userA}:${projectX}`;
const ownerBKey = `field-roster:${userB}:${projectY}`;
const legacyKey = `field-roster:${projectX}`;
const customerA = 'مشترك الحساب الأول';
const customerB = 'مشترك الحساب الثاني';
const legacyCustomer = 'مشترك الذاكرة القديمة';

let server: ViteDevServer;
test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('cm-b04-test-key'),
    },
    plugins: [{
      name: 'field-cache-test',
      enforce: 'pre',
      transform(_code, id) {
        if (id.endsWith('/src/App.tsx')) {
          return "export { ReadingsPage as default } from './pages/ReadingsPage';";
        }
        if (id.endsWith('/src/context/AuthContext.tsx')) {
          return `
            import { useSyncExternalStore } from 'react';
            const listeners = new Set();
            const subscribe = listener => {
              listeners.add(listener);
              return () => listeners.delete(listener);
            };
            const readScope = () => window.fieldRosterScope;
            export const useFieldRosterScope = () => useSyncExternalStore(subscribe, readScope);
            window.setFieldRosterScope = (scope) => {
              window.fieldRosterScope = scope;
              for (const listener of listeners) listener();
            };
            export const useAuth = () => ({
              user: { id: useFieldRosterScope().userId }, profile: { role: 'meter_reader' }, loading: false,
            });
          `;
        }
        if (id.endsWith('/src/context/ProjectContext.tsx')) {
          return `
            import { useMemo } from 'react';
            import { useFieldRosterScope } from './AuthContext';
            export const useProject = () => {
              const { projectId } = useFieldRosterScope();
              const currentProject = useMemo(() => ({ id: projectId, name_ar: projectId }), [projectId]);
              return { currentProject };
            };
          `;
        }
      },
    }],
  });
  await server.listen();
});
test.afterAll(async () => { await server?.close(); });

function roster(customer: string, projectId: string) {
  return {
    meters: [{ id: `meter-${projectId}`, project_id: projectId, meter_number: 'M1', serial_number: 'SERIAL-1',
      customer_id: 'customer-1', last_reading: 10, customers: { name_ar: customer, phone: '' } }],
    readings: [{ id: 'reading-1', meter_id: `meter-${projectId}`, previous_reading: 0, reading_value: 10,
      consumption: 10, status: 'recorded', reading_date: '2026-12-20T05:00:00Z' }],
  };
}

async function mount(page: Page, waitForOldMeters?: Promise<void>) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  const requests: string[] = [];
  await page.addInitScript(scope => {
    window.fieldRosterScope = scope;
    window.fieldCacheReads = [];
    window.fieldCacheWrites = [];
    Object.defineProperty(navigator, 'onLine', { get: () => !window.fieldRosterScope.offline });
    const get = IDBObjectStore.prototype.get;
    const put = IDBObjectStore.prototype.put;
    IDBObjectStore.prototype.get = function (key) {
      if (this.name === 'cache') window.fieldCacheReads.push(String(key));
      return get.call(this, key);
    };
    IDBObjectStore.prototype.put = function (record, key) {
      if (this.name === 'cache') window.fieldCacheWrites.push(String(key));
      return put.call(this, record, key);
    };
  }, { userId: userA, projectId: projectX, offline: false });
  await page.route('**/*', async route => {
    const url = new URL(route.request().url());
    if (url.origin === origin) return route.continue();
    if (url.origin !== 'https://test.supabase.co' || route.request().method() !== 'GET') return route.abort();
    const project = url.searchParams.get('project_id');
    if (project !== 'eq.' + projectX && project !== 'eq.' + projectY) return route.abort();
    const oldProject = project === 'eq.' + projectX;
    const data = roster(oldProject ? customerA : customerB, oldProject ? projectX : projectY);
    if (url.pathname === '/rest/v1/meters') {
      requests.push('meters:' + project);
      if (oldProject && waitForOldMeters) await waitForOldMeters;
      return route.fulfill({ json: data.meters });
    }
    if (url.pathname === '/rest/v1/meter_readings') {
      requests.push('readings:' + project);
      return route.fulfill({ json: data.readings });
    }
    return route.abort();
  });
  await page.goto(origin);
  return requests;
}

const readCache = (page: Page, key: string): Promise<{ data: ReturnType<typeof roster> } | undefined> =>
  page.evaluate(async ({ path, key }) => (await import(path)).readFieldCache(key),
    { path: '/src/lib/mirrorOfflineDb.ts', key });

test('CM-T10 another user fails closed offline and the original owner can still read their roster', async ({ page }) => {
  const requests = await mount(page);
  const rowA = page.getByRole('row', { name: new RegExp(customerA) });
  await expect(rowA).toBeVisible();
  expect((await readCache(page, ownerAKey))?.data).toEqual(roster(customerA, projectX));
  await page.evaluate(async ({ path, key, data }) => (await import(path)).saveFieldCache(key, data),
    { path: '/src/lib/mirrorOfflineDb.ts', key: legacyKey, data: roster(legacyCustomer, projectX) });
  const requestCount = requests.length;

  await page.evaluate(scope => {
    window.fieldCacheReads.length = 0;
    window.setFieldRosterScope(scope);
  }, { userId: userB, projectId: projectX, offline: true });
  await expect(page.getByText(/لا توجد بيانات ميدانية محفوظة على الجهاز/)).toBeVisible();
  await expect(rowA).toHaveCount(0);
  await expect(page.getByText(legacyCustomer, { exact: true })).toHaveCount(0);
  expect(await page.evaluate(() => window.fieldCacheReads)).toEqual([`field-roster:${userB}:${projectX}`]);

  await page.evaluate(scope => window.setFieldRosterScope(scope), { userId: userA, projectId: projectX, offline: true });
  await expect(rowA).toBeVisible();
  await expect(page.getByText(legacyCustomer, { exact: true })).toHaveCount(0);
  expect(requests).toHaveLength(requestCount);
  expect(await page.evaluate(() => window.fieldCacheReads)).toEqual([`field-roster:${userB}:${projectX}`, ownerAKey]);

  await page.evaluate(scope => window.setFieldRosterScope(scope), { userId: '   ', projectId: projectX, offline: false });
  await expect(rowA).toHaveCount(0);
  await expect(page.getByRole('heading', { name: 'آخر القراءات' })).toBeVisible();
  expect(requests).toHaveLength(requestCount);
  expect(await page.evaluate(() => ({ reads: window.fieldCacheReads, writes: window.fieldCacheWrites }))).toEqual({
    reads: [`field-roster:${userB}:${projectX}`, ownerAKey], writes: [ownerAKey, legacyKey],
  });
});

test('a delayed roster response cannot replace the new user and project state or cache', async ({ page }) => {
  let releaseOldMeters!: () => void;
  const oldMetersGate = new Promise<void>(resolve => { releaseOldMeters = resolve; });
  try {
    const requests = await mount(page, oldMetersGate);
    await expect.poll(() => requests).toContain('meters:eq.' + projectX);
    await page.evaluate(scope => window.setFieldRosterScope(scope), { userId: userB, projectId: projectY, offline: false });
    const rowB = page.getByRole('row', { name: new RegExp(customerB) });
    await expect(rowB).toBeVisible();
    expect((await readCache(page, ownerBKey))?.data).toEqual(roster(customerB, projectY));

    const oldResponse = page.waitForResponse(response => {
      const url = new URL(response.url());
      return url.pathname === '/rest/v1/meters' && url.searchParams.get('project_id') === 'eq.' + projectX;
    });
    releaseOldMeters();
    expect(await (await oldResponse).finished()).toBeNull();
    await page.evaluate(() => new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
    await expect(rowB).toBeVisible();
    await expect(page.getByText(customerA, { exact: true })).toHaveCount(0);
    expect((await readCache(page, ownerBKey))?.data).toEqual(roster(customerB, projectY));
    expect(await readCache(page, ownerAKey)).toBeUndefined();
    expect(await page.evaluate(() => window.fieldCacheWrites)).toEqual([ownerBKey]);
  } finally {
    releaseOldMeters();
  }
});
