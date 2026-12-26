import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { expect, test, type Page, type Route } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';

const owner = 'cm-prod-owner';
const secondOwnerToken = 'cm-prod-user-b-token';
const project = 'cm-prod-project';
const meter = 'cm-prod-meter';
const pump = 'cm-prod-pump';
const scope = { owner_user_id: owner, project_id: project };
const fixture = 'tests/fixtures/production-meter-start.png';
const dbModule = '/src/lib/productionOfflineDb.ts';
const syncModule = '/src/lib/productionSync.ts';
let server: ViteDevServer;
let photoBytes: Buffer;

test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  photoBytes = await readFile(fixture);
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('cm-prod-test-key'),
    },
    plugins: [{
      name: 'production-sync-browser-test',
      enforce: 'pre',
      transform(_code, id) {
        if (id.endsWith('/src/App.tsx')) {
          return "export { WaterProductionPage as default } from './pages/WaterProductionPage';";
        }
        if (id.endsWith('/src/context/AuthContext.tsx')) {
          return `import { useSyncExternalStore } from 'react';
            let user = { id: ${JSON.stringify(owner)} };
            const listeners = new Set();
            const subscribe = listener => {
              listeners.add(listener);
              return () => listeners.delete(listener);
            };
            window.cmProdSwitchUser = id => {
              user = { id };
              for (const listener of listeners) listener();
            };
            export const useAuth = () => ({
              user: useSyncExternalStore(subscribe, () => user),
              profile: { role: 'operations_maintenance' },
            });`;
        }
        if (id.endsWith('/src/context/ProjectContext.tsx')) {
          return `const currentProject = { id: ${JSON.stringify(project)}, name_ar: 'مشروع الاختبار' };
            export const useProject = () => ({currentProject});`;
        }
        if (id.endsWith('/src/lib/meter-ocr.ts')) {
          return `export async function recognizeMeterImage() {
            return {
              readingValue: 1000, readingAmbiguous: false,
              readingConfidence: window.cmProdOcr.confidence,
              detectedMeterSerialNumber: window.cmProdOcr.serial,
            };
          }`;
        }
      },
    }],
  });
  await server.listen();
});
test.afterAll(async () => { await server?.close(); });

type BrowserFixture = Window & {
  cmProdOcr: { confidence: number | null; serial: string | null };
  cmProdSwitchUser: (id: string) => void;
};
type UploadCase = 'new' | 'match' | 'mismatch' | 'unreadable';

async function mount(
  page: Page, uploadCase: UploadCase = 'new',
  handleMeterQuery?: (route: Route, headers: Record<string, string>) => Promise<void>,
) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  const uploads: Array<{ path: string; upsert: string | undefined; parentStatus: string; hasPhoto: boolean }> = [];
  const submissions: Record<string, unknown>[] = [];
  const downloads: string[] = [];
  await page.addInitScript(ownerId => {
    (window as BrowserFixture).cmProdOcr = { confidence: 95, serial: 'CM-PROD-SERIAL' };
    localStorage.setItem('sb-test-auth-token', JSON.stringify({
      user: { id: ownerId, aud: 'authenticated', role: 'authenticated' },
      token_type: 'bearer', access_token: 'cm-prod-local-token', refresh_token: 'cm-prod-local-refresh',
      expires_at: Math.floor(Date.now() / 1000) + 3600, expires_in: 3600,
    }));
    Object.defineProperty(navigator.mediaDevices, 'getUserMedia', {
      value: () => Promise.reject(new DOMException('Use fixture file input', 'NotAllowedError')),
    });
    Object.defineProperty(navigator.geolocation, 'getCurrentPosition', {
      value: (_success: PositionCallback, failure: PositionErrorCallback) =>
        failure({ code: 1, message: 'Permission denied' } as GeolocationPositionError),
    });
  }, owner);
  await page.route('**/*', async route => {
    const request = route.request();
    const url = new URL(request.url());
    if (url.origin === origin) return route.continue();
    if (url.origin !== 'https://test.supabase.co') return route.abort();
    const headers = {
      'access-control-allow-origin': '*',
      'access-control-allow-headers': '*',
      'access-control-allow-methods': 'GET, POST, OPTIONS',
    };
    if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers });
    if (url.pathname === '/rest/v1/water_production_meters') {
      if (handleMeterQuery) return handleMeterQuery(route, headers);
      return route.fulfill({ headers, json: [{
        id: meter, project_id: project, pump_id: pump, well_id: 'well',
        meter_number: 'CM-PROD-M', serial_number: 'CM-PROD-SERIAL', initial_reading: 0, status: 'active',
      }] });
    }
    if (url.pathname === '/rest/v1/pump_operation_cycles') {
      const hasRunningCycle = submissions.length > 0 && request.headers().authorization !== `Bearer ${secondOwnerToken}`;
      return route.fulfill({ headers, json: hasRunningCycle ? [{
        id: 'cycle', production_meter_id: meter, pump_id: pump, started_at: '2026-12-22T00:00:00Z', status: 'running',
      }] : [] });
    }
    if (url.pathname === '/rest/v1/pumps' || url.pathname === '/rest/v1/wells') return route.fulfill({ headers, json: [] });
    if (url.pathname.startsWith('/storage/v1/object/meter-readings/')) {
      if (request.method() === 'POST') {
        const stored = await snapshot(page);
        uploads.push({
          path: url.pathname, upsert: request.headers()['x-upsert'],
          parentStatus: stored[0]?.status, hasPhoto: stored[0]?.hasPhoto,
        });
        return uploadCase === 'new'
          ? route.fulfill({ headers, json: { Key: url.pathname } })
          : route.fulfill({ headers, status: 409, json: { statusCode: '409', message: 'Object already exists' } });
      }
      downloads.push(url.pathname);
      if (uploadCase === 'unreadable') return route.fulfill({ headers, status: 403, json: { message: 'Access denied' } });
      return route.fulfill({ headers, contentType: 'application/octet-stream',
        body: uploadCase === 'match' ? photoBytes : Buffer.from('different evidence'),
      });
    }
    if (url.pathname === '/functions/v1/mizan-subscriber-capture') {
      const body = request.postDataJSON();
      submissions.push(body);
      return route.fulfill({ headers, json: {
        reading_id: 'reading', cycle_id: 'cycle', production_m3: null,
        capture_id: body.capture.capture_id, project_id: body.capture.project_id,
        meter_id: body.capture.meter_id, evidence_sha256: body.evidence_sha256,
      } });
    }
    return route.abort();
  });
  await page.goto(origin, { waitUntil: 'domcontentloaded' });
  await expect(page.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness', 'ready');
  return { uploads, downloads, submissions };
}

const start = (page: Page) => page.getByRole('button', { name: 'بدء دورة التشغيل', exact: true });

async function capture(page: Page, confidence: number | null, serial: string | null = 'CM-PROD-SERIAL') {
  await page.evaluate(value => { (window as BrowserFixture).cmProdOcr = value; }, { confidence, serial });
  await page.getByTestId('meter-camera-mounted').locator('input[type=file]').setInputFiles(fixture);
}

async function snapshot(page: Page, requestedScope = scope) {
  return page.evaluate(async ({ path, requestedScope }) => {
    const db = await import(path);
    const rows = await db.listProductionCaptures(requestedScope);
    return Promise.all(rows.map(async (row: { client_capture_id: string; status: string }) => ({
      ...row,
      hasPhoto: row.status === 'pending' || row.status === 'unresolved'
        ? !!await db.readProductionEvidence(requestedScope, row.client_capture_id)
        : undefined,
    })));
  }, { path: dbModule, requestedScope });
}

test('production OCR rejects 69, 101, null and a missing serial before queueing or uploading', async ({ page }) => {
  const backend = await mount(page);
  for (const confidence of [69, 101, null]) {
    await capture(page, confidence);
    await expect(page.getByText(/ثقة استخراج قراءة الإنتاج يجب أن تكون بين 70 و100/)).toBeVisible();
    await expect(start(page)).toBeDisabled();
    await page.getByRole('button', { name: 'إعادة الالتقاط' }).click();
  }
  await capture(page, 95, null);
  await expect(page.getByText(/تعذر استخراج الرقم التسلسلي لعداد الإنتاج/)).toBeVisible();
  await expect(start(page)).toBeDisabled();
  expect(await snapshot(page)).toEqual([]);
  expect(backend.uploads).toEqual([]);
});

for (const [uploadCase, expectedStatus, confidence] of [
  ['new', 'synced', 70], ['match', 'synced', 100], ['mismatch', 'conflict_review', 95], ['unreadable', 'unresolved', 95],
] as const) {
  test(`production upload ${uploadCase} finalizes as ${expectedStatus}`, async ({ page }) => {
    const backend = await mount(page, uploadCase);
    await capture(page, confidence);
    await expect(start(page)).toBeEnabled();
    await start(page).click();
    await expect.poll(async () => (await snapshot(page))[0]?.status).toBe(expectedStatus);
    const [record] = await snapshot(page);
    const path = `${project}/production/${meter}/${record.client_capture_id}.png`;
    expect(backend.uploads).toEqual([{
      path: '/storage/v1/object/meter-readings/' + path, upsert: 'false', parentStatus: 'pending', hasPhoto: true,
    }]);
    expect(backend.downloads).toHaveLength(uploadCase === 'new' ? 0 : 1);
    if (expectedStatus === 'synced') {
      expect(backend.submissions).toHaveLength(1);
      expect(backend.submissions[0]).toMatchObject({
        kind: 'production', evidence_sha256: createHash('sha256').update(photoBytes).digest('hex'),
        capture: { capture_id: record.client_capture_id, project_id: project, meter_id: meter,
          extension: 'png', ai_confidence: confidence, gps_lat: null, gps_lng: null, gps_accuracy: null },
      });
    } else {
      expect(backend.submissions).toHaveLength(0);
      if (expectedStatus === 'unresolved') expect(record.hasPhoto).toBe(true);
      expect(await photoCount(page)).toBe(1);
    }
  });
}

test('a start receipt with a stop volume keeps the capture and evidence unresolved', async ({ page }) => {
  const backend = await mount(page);
  await page.route('https://test.supabase.co/functions/v1/mizan-subscriber-capture', async route => {
    const headers = {
      'access-control-allow-origin': '*',
      'access-control-allow-headers': '*',
      'access-control-allow-methods': 'POST, OPTIONS',
    };
    if (route.request().method() === 'OPTIONS') return route.fulfill({ status: 204, headers });
    const body = route.request().postDataJSON();
    backend.submissions.push(body);
    return route.fulfill({
      headers,
      json: { reading_id: 'reading', cycle_id: 'cycle', production_m3: 12.5,
        capture_id: body.capture.capture_id, project_id: body.capture.project_id,
        meter_id: body.capture.meter_id, evidence_sha256: body.evidence_sha256 },
    });
  });
  await capture(page, 95);
  await start(page).click();
  await expect.poll(async () => (await snapshot(page))[0]).toMatchObject({
    status: 'unresolved',
    phase: 'start',
    hasPhoto: true,
  });
  expect(backend.submissions).toHaveLength(1);
  expect(await photoCount(page)).toBe(1);
});

async function photoCount(page: Page) {
  return page.evaluate(() => new Promise<number>((resolve, reject) => {
    const open = indexedDB.open('mizan-production-offline', 1);
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      const tx = db.transaction('photos', 'readonly');
      const count = tx.objectStore('photos').count();
      tx.oncomplete = () => { resolve(count.result); db.close(); };
      tx.onabort = () => { reject(tx.error); db.close(); };
    };
  }));
}

test('an aborted evidence transaction leaves neither the capture nor the photo', async ({ page }) => {
  const backend = await mount(page);
  await page.evaluate(() => {
    const add = IDBObjectStore.prototype.add;
    IDBObjectStore.prototype.add = function (...args) {
      const request = add.apply(this, args);
      if (this.name === 'photos') request.addEventListener('success', () => this.transaction.abort(), { once: true });
      return request;
    };
  });
  await capture(page, 95);
  await start(page).click();
  await expect(start(page)).toBeEnabled();
  expect(await snapshot(page)).toEqual([]);
  expect(await photoCount(page)).toBe(0);
  expect(backend.uploads).toEqual([]);
});

test('storage persistence denial saves offline and the outbox is isolated by authenticated owner and project', async ({ page, context }) => {
  const backend = await mount(page);
  await page.evaluate(() => {
    Object.defineProperty(navigator.storage, 'persisted', { value: async () => false });
    Object.defineProperty(navigator.storage, 'persist', { value: async () => false });
  });
  await capture(page, 95);
  await expect(start(page)).toBeEnabled();
  await context.setOffline(true);
  const warning = page.waitForEvent('console', { predicate: message =>
    message.type() === 'warning' && message.text().includes('locally queued production captures remain subject to browser eviction'),
  });
  await Promise.all([start(page).click(), warning]);
  await expect.poll(async () => (await snapshot(page))[0]?.hasPhoto).toBe(true);
  expect(await snapshot(page, { ...scope, owner_user_id: 'other' })).toEqual([]);
  expect(await snapshot(page, { ...scope, project_id: 'other' })).toEqual([]);
  expect(backend.uploads).toEqual([]);
});

test('post-sync photo deletion failure preserves the result and prevents replay', async ({ page }) => {
  const backend = await mount(page);
  await page.evaluate(() => {
    const remove = IDBObjectStore.prototype.delete;
    IDBObjectStore.prototype.delete = function (key) {
      const request = remove.call(this, key);
      if (this.name === 'photos') request.addEventListener('success', () => this.transaction.abort(), { once: true });
      return request;
    };
  });
  const warning = page.waitForEvent('console', { predicate: message =>
    message.type() === 'warning' && message.text().startsWith('Synced production photo cleanup failed'),
  });
  await capture(page, 95);
  await start(page).click();
  const message = await warning;
  const [row] = await snapshot(page);
  expect(row).toMatchObject({ status: 'synced', result: { reading_id: 'reading', cycle_id: 'cycle' } });
  expect(await photoCount(page)).toBe(1);
  expect(await message.args()[1].jsonValue()).toEqual({ client_capture_id: row.client_capture_id });
  expect(await page.evaluate(async ({ path, scope }) => {
    const sync = await import(path);
    return sync.syncProductionCaptures(scope, () => true, true);
  }, { path: syncModule, scope })).toBe(0);
  expect(backend.submissions).toHaveLength(1);
  expect(backend.uploads).toHaveLength(1);
});

test('F01 quarantines altered local evidence before contacting Storage or RPC', async ({ page, context }) => {
  const backend = await mount(page);
  await capture(page, 95);
  await expect(start(page)).toBeEnabled();
  await context.setOffline(true);
  await start(page).click();
  await expect.poll(async () => (await snapshot(page))[0]?.status).toBe('pending');
  const [pending] = await snapshot(page);
  expect(pending.hasPhoto).toBe(true);
  expect(pending.evidence_sha256).toBe(createHash('sha256').update(photoBytes).digest('hex'));
  const changedBytes = 'altered local photo bytes';
  expect(createHash('sha256').update(changedBytes).digest('hex')).not.toBe(pending.evidence_sha256);
  await page.evaluate(({ id, bytes }) => new Promise<void>((resolve, reject) => {
    const open = indexedDB.open('mizan-production-offline', 1);
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      const tx = db.transaction('photos', 'readwrite');
      tx.objectStore('photos').put(new Blob([bytes], { type: 'image/png' }), id);
      tx.oncomplete = () => { db.close(); resolve(); };
      tx.onabort = () => { db.close(); reject(tx.error); };
    };
  }), { id: pending.client_capture_id, bytes: changedBytes });

  await context.setOffline(false);
  await expect.poll(async () => (await snapshot(page))[0]?.status).toBe('conflict_review');
  expect((await snapshot(page))[0].evidence_sha256).toBe(pending.evidence_sha256);
  expect(backend.uploads).toEqual([]);
  expect(backend.downloads).toEqual([]);
  expect(backend.submissions).toEqual([]);
  expect(await photoCount(page)).toBe(1);
});

test('F02 clears the old owner view and ignores their delayed meter response on the same project', async ({ page }) => {
  let holdFirstOwnerReload = false;
  let releaseFirstOwner!: () => void;
  let releaseSecondOwner!: () => void;
  const firstOwnerGate = new Promise<void>(resolve => { releaseFirstOwner = resolve; });
  const secondOwnerGate = new Promise<void>(resolve => { releaseSecondOwner = resolve; });
  const isMeterQuery = (url: string) => new URL(url).pathname === '/rest/v1/water_production_meters';
  try {
    await mount(page, 'new', async (route, headers) => {
      const second = route.request().headers().authorization === `Bearer ${secondOwnerToken}`;
      const stale = !second && holdFirstOwnerReload;
      if (second) await secondOwnerGate;
      if (stale) await firstOwnerGate;
      await route.fulfill({ headers, json: [{
        id: second ? 'cm-prod-meter-b' : meter, project_id: project, pump_id: pump, well_id: 'well',
        meter_number: second ? 'OWNER-B' : stale ? 'OWNER-A-STALE' : 'OWNER-A',
        serial_number: 'CM-PROD-SERIAL', initial_reading: 0, status: 'active',
      }] });
    });
    await expect(page.getByRole('option', { name: /^OWNER-A ·/ })).toBeAttached();
    await capture(page, 95);
    await expect(start(page)).toBeEnabled();
    holdFirstOwnerReload = true;
    const firstOwnerRequest = page.waitForRequest(request =>
      isMeterQuery(request.url()) && request.headers().authorization === 'Bearer cm-prod-local-token');
    await start(page).click();
    const delayed = await firstOwnerRequest;
    await expect(page.getByRole('option', { name: /^OWNER-A ·/ })).toBeAttached();

    const secondOwnerRequest = page.waitForRequest(request =>
      isMeterQuery(request.url()) && request.headers().authorization === `Bearer ${secondOwnerToken}`);
    await page.evaluate(token => {
      const stored = JSON.parse(localStorage.getItem('sb-test-auth-token')!);
      stored.user.id = 'cm-prod-owner-b';
      stored.access_token = token;
      localStorage.setItem('sb-test-auth-token', JSON.stringify(stored));
      (window as BrowserFixture).cmProdSwitchUser(stored.user.id);
    }, secondOwnerToken);
    await secondOwnerRequest;
    await expect(page.getByRole('option', { name: /^OWNER-A/ })).toHaveCount(0);
    await expect(page.getByTestId('meter-camera-mounted')).toHaveCount(0);
    releaseSecondOwner();
    await expect(page.getByRole('option', { name: /^OWNER-B ·/ })).toBeAttached();

    releaseFirstOwner();
    const delayedResponse = await delayed.response();
    expect(delayedResponse?.ok()).toBe(true);
    expect(await delayedResponse?.finished()).toBeNull();
    await page.evaluate(() => new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
    await expect(page.getByRole('option', { name: /^OWNER-B ·/ })).toBeAttached();
    await expect(page.getByRole('option', { name: /^OWNER-A/ })).toHaveCount(0);
  } finally {
    releaseFirstOwner();
    releaseSecondOwner();
  }
});
