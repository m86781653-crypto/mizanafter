import { createHash } from 'node:crypto';
import { test, expect, type Page } from '@playwright/test';

// Use the real queue, SDK, browser and readings UI. Only the HTTP boundary is simulated.
async function prepare(page: Page, mode: 'different' | 'same' | 'unreadable' | 'fresh') {
  const base = 'http://127.0.0.1:4173';
  const owner = 'browser-test-user';
  const project = { id: 'browser-test-project', tenant_id: 'tenant-1', name_ar: 'مشروع الاختبار', status: 'active' };
  const meter = { id: 'browser-test-meter', meter_number: 'M-TEST-1', serial_number: 'SERIAL-TEST-1',
    last_reading: 10, customer_id: 'browser-test-customer', customers: { name_ar: 'مشترك اختبار', phone: '' } };
  const fixtures: Record<string, unknown> = {
    user: { id: owner, aud: 'authenticated', role: 'authenticated', email: owner + '@mrx.invalid' },
    profiles: { id: owner, role: 'meter_reader', tenant_id: project.tenant_id, project_id: project.id, must_change_password: false },
    tenants: { id: project.tenant_id, tenant_type: 'sub_tenant' },
    projects: [project], meters: [meter],
    meter_readings: [{ id: 'reading-1', meter_id: meter.id, reading_value: 10, previous_reading: 5,
      consumption: 5, reading_date: '2020-01-02T10:00:00Z', status: 'recorded' }],
  };
  const objects = new Map<string, Buffer>();
  const writes: string[] = [];
  const downloads: string[] = [];
  const uploads: string[] = [];
  const context = page.context();
  let rpcStatus = 200;
  let upload: Buffer | undefined, responseStatus = 0;
  await context.routeWebSocket('**/*', () => {});
  await context.route('**/*', async route => {
    const req = route.request();
    const url = new URL(req.url());
    if (url.origin === base) return route.continue();
    if (url.origin !== 'https://test.supabase.co') return route.abort();
    if (req.method() === 'OPTIONS') return route.fulfill({ status: 204 });
    const key = url.pathname.split('/').pop()!;
    const prefix = '/storage/v1/object/meter-readings/';
    if (url.pathname.startsWith(prefix)) {
      const path = url.pathname.slice(prefix.length);
      if (req.method() === 'GET' && objects.has(path)) {
        downloads.push(path);
        if (mode === 'unreadable') return route.fulfill({ status: 403, json: { message: 'Access denied' } });
        return route.fulfill({ body: objects.get(path), contentType: 'image/png' });
      }
      if (req.method() !== 'POST') return route.abort();
      uploads.push(path);
      const bytes = await req.frame().page().evaluate(() => (window as any).__uploadBytes as number[]);
      if (bytes) upload = Buffer.from(bytes);
      if (objects.has(path)) {
        responseStatus = 409;
        return route.fulfill({ status: 409, json: { statusCode: '409', error: 'Duplicate', message: 'The resource already exists' } });
      }
      if (upload) objects.set(path, upload);
      return route.fulfill({ json: { Key: path } });
    }
    if (key === 'mrx_capture_meter_reading') {
      const body = req.postDataJSON();
      writes.push(body.p_image_url);
      if (rpcStatus !== 200) return route.fulfill({ status: rpcStatus, json: { message: 'temporarily unavailable' } });
      return route.fulfill({ json: { id: 'reading-2', client_capture_id: body.p_client_capture_id, image_url: body.p_image_url } });
    }
    return route.fulfill({ json: fixtures[key] ?? [] });
  });
  await context.addInitScript(() => {
    // Chromium's DevTools request payload can omit file bytes. Observe the actual
    // FormData passed to fetch without modifying the request or its response.
    const fetchImpl = window.fetch.bind(window);
    window.fetch = async (input, init) => {
      if (init?.body instanceof FormData) {
        init.body.forEach(value => {
          if (value instanceof Blob) (window as any).__uploadBlob = value;
        });
        const image = (window as any).__uploadBlob;
        if (image) (window as any).__uploadBytes = [...new Uint8Array(await image.arrayBuffer())];
      }
      return fetchImpl(input, init);
    };
  });
  await page.goto(base + '/tests/mrx-browser/harness.html');
  await page.waitForFunction(() => !!(window as any).mrxTest);
  const sample = await page.evaluate(async ({ owner, meter, project }) => {
    await (window as any).mrxTest.setTestUser(owner);
    const modulePath = '/src/lib/mirrorSync.ts';
    const { addPendingReading } = await import(modulePath);
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d')!;
    const png = async (color: string) => {
      ctx.fillStyle = color;
      ctx.fillRect(0, 0, canvas.width, canvas.height);
      return (await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, 'image/png')))!;
    };
    const a = await png('red'), b = await png('blue');
    const queued = await addPendingReading({
      customerId: meter.customer_id, meterId: meter.id, meterNumber: meter.meter_number, meterSerialNumber: meter.serial_number,
      projectId: project.id, current: 123, readingDate: new Date().toISOString(), readingSource: 'OCR',
      aiExtractedValue: 123, aiConfidence: 99, aiModel: 'browser-runtime-test', detectedMeterSerialNumber: meter.serial_number, notes: null,
    }, b, owner);
    return { id: queued.clientId, a: [...new Uint8Array(await a.arrayBuffer())], b: [...new Uint8Array(await b.arrayBuffer())] };
  }, { owner, meter, project });
  const path = [project.id, meter.id, sample.id + '.png'].join('/');
  const a = Buffer.from(sample.a), b = Buffer.from(sample.b);
  expect(a.equals(b)).toBe(false);
  if (mode !== 'fresh') objects.set(path, Buffer.from(mode === 'same' ? b : a));
  const localB = () => page.evaluate(async ({ id, b }) => {
    const modulePath = '/src/lib/mirrorOfflineDb.ts';
    const { idbGetStrict, STORE_BLOBS } = await import(modulePath);
    const blob = await idbGetStrict(STORE_BLOBS, id);
    return !!blob && JSON.stringify([...new Uint8Array(await blob.arrayBuffer())]) === JSON.stringify(b);
  }, sample);
  expect(await localB()).toBe(true);
  const sync = (tab = page) => tab.evaluate(async () => {
    const api = (window as any).mrxTest;
    const counts = await api.sync(true);
    const [row] = await api.list();
    return { ...counts, status: row.status, conflictReason: row.conflictReason ?? null };
  });
  const row = () => page.evaluate(async () => (await (window as any).mrxTest.list())[0]);
  return { base, owner, project, objects, writes, path, uploads, downloads, a, b, localB, sync, row, sample,
    get responseStatus() { return responseStatus; }, get upload() { return upload; },
    setRpcStatus(status: number) { rpcStatus = status; },
  };
}

test('SYNC-01: identical 409 retry compares both objects before acknowledging one reading', async ({ page }) => {
  const probe = await prepare(page, 'same');
  expect(await probe.sync()).toMatchObject({ synced: 1, failed: 0 });
  expect(await probe.sync()).toMatchObject({ synced: 0, failed: 0 });
  expect(probe.downloads).toEqual([probe.path]);
  expect(probe.writes).toEqual([probe.path]);
  const hash = createHash('sha256').update(probe.b).digest('hex');
  expect((await probe.row()).evidenceChecks).toEqual([
    expect.objectContaining({ result: 'matched', localSha256: hash, remoteSha256: hash }),
  ]);
  expect(await probe.localB()).toBe(false);
});

test('SYNC-02: mismatch is durable, owner-bound and never replayed', async ({ page }) => {
  const p = await prepare(page, 'different');
  expect(await p.sync()).toMatchObject({ synced: 0, failed: 1, status: 'conflict' });
  await page.reload();
  await page.waitForFunction(() => !!(window as any).mrxTest);
  expect(await p.sync()).toMatchObject({ synced: 0, failed: 0 });
  expect(p.uploads).toEqual([p.path]);
  expect(p.writes).toEqual([]);
  expect(await p.localB()).toBe(true);
  const entry = await p.row();
  expect(entry.evidenceState).toBe('conflict_requires_review');
  expect(entry.evidenceChecks).toEqual([{
    action: 'verify_storage_409', result: 'conflict_requires_review', capture_id: p.sample.id,
    user_id: p.owner, project_id: p.project.id, path: p.path, timestamp: expect.any(String),
    localSha256: createHash('sha256').update(p.b).digest('hex'),
    remoteSha256: createHash('sha256').update(p.a).digest('hex'),
  }]);
  expect(Number.isFinite(Date.parse(entry.evidenceChecks[0].timestamp))).toBe(true);
});

test('SYNC-03: two tabs syncing one capture produce one upload and one RPC', async ({ page }) => {
  const p = await prepare(page, 'same');
  const other = await page.context().newPage();
  await other.goto(p.base + '/tests/mrx-browser/harness.html');
  await other.waitForFunction(() => !!(window as any).mrxTest);
  const results = await Promise.all([p.sync(), p.sync(other)]);
  expect(results.map(r => r.synced).sort()).toEqual([0, 1]);
  expect(results.map(r => r.failed)).toEqual([0, 0]);
  expect(p.uploads).toEqual([p.path]);
  expect(p.writes).toEqual([p.path]);
  expect(p.objects.get(p.path)?.equals(p.b)).toBe(true);
  expect((await p.row()).status).toBe('synced');
});

test('SYNC-04: unreadable remote image remains unresolved with B intact', async ({ page }) => {
  const p = await prepare(page, 'unreadable');
  expect(await p.sync()).toMatchObject({ synced: 0, failed: 1 });
  expect(p.writes).toEqual([]);
  expect(p.downloads).toEqual([p.path]);
  expect(await p.localB()).toBe(true);
  expect(await p.row()).toMatchObject({
    evidenceState: 'unresolved', evidenceChecks: [{ action: 'verify_storage_409', result: 'unresolved' }],
  });
});

test('SYNC-05: persist B through RPC failure and remove it only after verified retry succeeds', async ({ page }) => {
  const p = await prepare(page, 'fresh');
  p.setRpcStatus(503);
  expect(await p.sync()).toMatchObject({ synced: 0, failed: 1 });
  expect(await p.localB()).toBe(true);
  p.setRpcStatus(200);
  expect(await p.sync()).toMatchObject({ synced: 1, failed: 0, status: 'synced' });
  expect(p.downloads).toEqual([p.path]);
  expect(await p.localB()).toBe(false);
});

test('SYNC-06 F1: a collision with different evidence must preserve B and surface a conflict', async ({ page }) => {
  const p = await prepare(page, 'different');
  const result = await p.sync();
  const { base, responseStatus, upload, b, a, localB, objects, path, writes } = p;
  expect(responseStatus).toBe(409);
  expect(upload?.equals(b)).toBe(true);
  const retained = await localB();
  await page.goto(base + '/');
  await expect(page.getByRole('heading', { name: 'آخر القراءات' })).toBeVisible();
  const panel = page.getByRole('region', { name: 'حالة مزامنة القراءات المحلية' });
  await expect(panel).toBeVisible();
  await expect(panel).toContainText('تتطلب مراجعة قبل الإرسال');
  const ui = await panel.innerText();
  const observation = { ...result, storage409: responseStatus, uploadedB: true, originalAIntact: objects.get(path)?.equals(a),
    retainedB: retained, rpcUsedPath: writes.includes(path), conflictVisible: /تعارض|تتطلب مراجعة: [1-9١-٩]/.test(ui) };
  console.log('F1', JSON.stringify(observation), JSON.stringify(ui));
  expect(observation).toMatchObject({ synced: 0, originalAIntact: true, retainedB: true, rpcUsedPath: false, conflictVisible: true });
});
