import { createHash } from 'node:crypto';
import { expect, test, type Page } from '@playwright/test';

test.beforeEach(async ({ context, baseURL }) => {
  const fixtureOrigin = new URL(baseURL!).origin;
  // Page-level API routes handle the mocked service before this fallback.
  await context.route('**/*', route => {
    if (new URL(route.request().url()).origin === fixtureOrigin) return route.continue();
    return route.abort();
  });
});

type Backend = {
  serverRows: Map<string, { id: string; client_capture_id: string }>;
  uploadedObjects: Map<string, { content: Uint8Array; sha256: string }>;
  uploadCalls: string[];
  loseFirstUploadResponse: boolean;
  lostUploadResponse: boolean;
  misleadingUploadError: boolean;
  rpcCalls: string[];
  rpcMethods: string[];
  loseFirstRpcResponse: boolean;
  lostRpcResponse: boolean;
  meterActive: boolean;
  rejectAsConflict: boolean;
};

async function installBackend(page: Page, options: { loseFirstRpcResponse?: boolean; loseFirstUploadResponse?: boolean; misleadingUploadError?: boolean; rejectAsConflict?: boolean } = {}) {
  const backend: Backend = {
    serverRows: new Map(),
    uploadedObjects: new Map(),
    uploadCalls: [],
    loseFirstUploadResponse: options.loseFirstUploadResponse ?? false,
    lostUploadResponse: false,
    misleadingUploadError: options.misleadingUploadError ?? false,
    rpcCalls: [],
    rpcMethods: [],
    loseFirstRpcResponse: options.loseFirstRpcResponse ?? false,
    lostRpcResponse: false,
    meterActive: true,
    rejectAsConflict: options.rejectAsConflict ?? false,
  };

  // F1 verifies duplicate uploads by downloading the committed bytes, even after
  // a lost response. Chromium can omit multipart files from request.postDataBuffer().
  // Observe the SDK's file part before fetch, leaving the actual request unchanged.
  const storagePrefix = 'https://test.supabase.co/storage/v1/object/meter-readings/';
  const pending = new Map<string, Uint8Array>();
  await page.exposeFunction('recordMeterUpload', (path: string, bytes: number[]) => {
    pending.set(path, Uint8Array.from(bytes));
  });
  await page.addInitScript(prefix => {
    const send = window.fetch.bind(window);
    window.fetch = async (input, init) => {
      const url = input instanceof Request ? input.url : String(input);
      if (url.startsWith(prefix) && (init?.method === 'POST' || init?.method === 'PUT')) {
        const body = init.body;
        const file = body instanceof FormData ? body.get('') : body;
        if (file instanceof Blob) {
          const capture = (window as Window & {
            recordMeterUpload: (path: string, bytes: number[]) => Promise<void>;
          }).recordMeterUpload;
          await capture(url.slice(prefix.length).split('?')[0], Array.from(new Uint8Array(await file.arrayBuffer())));
        }
      }
      return send(input, init);
    };
  }, storagePrefix);

  const corsHeaders = {
    "access-control-allow-origin": "*",
    "access-control-allow-headers": "*",
    "access-control-allow-methods": "GET,POST,PUT,PATCH,DELETE,OPTIONS",
  };
  await page.route('https://test.supabase.co/**', async (route) => {
    const request = route.request();
    const pathname = new URL(request.url()).pathname;
    if (request.method() === "OPTIONS") {
      await route.fulfill({ status: 204, headers: corsHeaders });
      return;
    }


    if (pathname === "/auth/v1/logout" && request.method() === "POST") {
      await route.fulfill({ status: 204, headers: corsHeaders });
      return;
    }
    if (pathname === "/auth/v1/user") {
      const authorization = request.headers()["authorization"] || "";
      const token = authorization.replace(/^Bearer\s+/i, "");
      const payloadPart = token.split(".")[1] || "";
      const normalized = payloadPart.replace(/-/g, "+").replace(/_/g, "/");
      const payload = JSON.parse(Buffer.from(normalized, "base64").toString("utf8")) as { sub?: string };
      await route.fulfill({ headers: corsHeaders,
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({ id: payload.sub, aud: "authenticated", role: "authenticated", email: String(payload.sub) + "@mrx.invalid" }),
      });
      return;
    }

    if (pathname.startsWith('/storage/v1/object/meter-readings/')) {
      const objectPath = pathname.slice('/storage/v1/object/meter-readings/'.length);
      const existing = backend.uploadedObjects.get(objectPath);
      if (request.method() === 'GET') {
        if (!existing) return route.fulfill({ headers: corsHeaders, status: 404, json: { message: 'Object not found' } });
        return route.fulfill({ headers: corsHeaders, status: 200,
          contentType: 'application/octet-stream', body: Buffer.from(existing.content) });
      }
      if (request.method() !== 'POST' && request.method() !== 'PUT') {
        return route.fulfill({ headers: corsHeaders, status: 405 });
      }
      const multipart = request.headers()['content-type']?.startsWith('multipart/form-data');
      const content = pending.get(objectPath) ?? (multipart ? null : request.postDataBuffer());
      pending.delete(objectPath);
      backend.uploadCalls.push(objectPath);
      if (backend.misleadingUploadError) {
        await route.fulfill({ headers: corsHeaders,
          status: 500,
          contentType: 'application/json',
          body: JSON.stringify({ statusCode: '500', error: 'InternalError', message: 'Storage service already exists in transient backend state' }),
        });
        return;
      }
      if (existing) {
        await route.fulfill({ headers: corsHeaders,
          status: 409,
          contentType: 'application/json',
          body: JSON.stringify({ statusCode: '409', error: 'Duplicate', message: 'The resource already exists',
            metadata: { sha256: existing.sha256 } }),
        });
        return;
      }
      if (!content) throw new Error('Missing meter evidence upload bytes');
      const sha256 = createHash('sha256').update(content).digest('hex');
      backend.uploadedObjects.set(objectPath, { content, sha256 });
      if (backend.loseFirstUploadResponse && !backend.lostUploadResponse) {
        backend.lostUploadResponse = true;
        await route.abort('failed');
        return;
      }
      await route.fulfill({ headers: corsHeaders,
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ Key: objectPath }),
      });
      return;
    }

    if (pathname === '/functions/v1/mizan-subscriber-capture') {
      const { capture: body, evidence_sha256 } = request.postDataJSON();
      const captureId = String(body.capture_id);
      backend.rpcCalls.push(captureId);
      backend.rpcMethods.push(String(body.reading_method));
      const receipt = (readingId: string) => ({
        ...body, status: 'accepted', reading_id: readingId, evidence_sha256,
      });
      if (body.reading_method === 'manual_exception' && (!body.notes?.trim() || body.ai_confidence != null)) {
        await route.fulfill({ headers: corsHeaders, status: 400, json: { error: 'EXCEPTION_REASON_REQUIRED' } });
        return;
      }

      let row = backend.serverRows.get(captureId);
      if (row) {
        // The authorized idempotency lookup must precede mutable meter-status checks.
        await route.fulfill({ headers: corsHeaders, status: 200, contentType: 'application/json', body: JSON.stringify(receipt(row.id)) });
        return;
      }
      if (!backend.meterActive) {
        await route.fulfill({ headers: corsHeaders,
          status: 400,
          contentType: 'application/json',
          body: JSON.stringify({ error: 'METER_NOT_ACTIVE' }),
        });
        return;
      }
      if (backend.rejectAsConflict) {
        await route.fulfill({ headers: corsHeaders,
          status: 400,
          contentType: 'application/json',
          body: JSON.stringify({ error: 'READING_DECREASE_REQUIRES_EXCEPTION' }),
        });
        return;
      }

      row = { id: '00000000-0000-4000-8000-' + String(backend.serverRows.size + 1).padStart(12, '0'), client_capture_id: captureId };
      backend.serverRows.set(captureId, row);
      if (backend.loseFirstRpcResponse && !backend.lostRpcResponse) {
        backend.lostRpcResponse = true;
        backend.meterActive = false;
        await route.abort('failed');
        return;
      }

      await route.fulfill({ headers: corsHeaders, status: 200, contentType: 'application/json', body: JSON.stringify(receipt(row.id)) });
      return;
    }

    await route.fulfill({ headers: corsHeaders, status: 404, contentType: 'application/json', body: JSON.stringify({ message: 'Unmocked test endpoint' }) });
  });

  return backend;
}

async function openHarness(page: Page) {
  await page.goto('/tests/mrx-browser/harness.html');
  await expect(page.locator('#ready')).toHaveText('ready');
  await page.waitForFunction(() => Boolean((window as Window & { mrxTest?: unknown }).mrxTest));
  await page.evaluate(async () => {
    const api = (window as Window & { mrxTest: { setTestUser: (id: string) => Promise<void> } }).mrxTest;
    await api.setTestUser('browser-test-user');
  });
}

async function getDatabaseCounts(page: Page) {
  return page.evaluate(async () => {
    const db = await new Promise<IDBDatabase>((resolve, reject) => {
      const request = indexedDB.open('mizan-offline', 1);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    try {
      return await new Promise<{ queue: number; blobs: number }>((resolve, reject) => {
        const transaction = db.transaction(['queue', 'blobs'], 'readonly');
        const queueRequest = transaction.objectStore('queue').count();
        const blobRequest = transaction.objectStore('blobs').count();
        let queue = 0;
        let blobs = 0;
        queueRequest.onsuccess = () => { queue = queueRequest.result; };
        blobRequest.onsuccess = () => { blobs = blobRequest.result; };
        transaction.oncomplete = () => resolve({ queue, blobs });
        transaction.onerror = () => reject(transaction.error);
        transaction.onabort = () => reject(transaction.error ?? new Error('Count transaction aborted'));
      });
    } finally {
      db.close();
    }
  });
}

test('real browser IndexedDB preserves photo and stable id across reload after committed RPC response is lost', async ({ page }) => {
  const backend = await installBackend(page, { loseFirstRpcResponse: true });
  await openHarness(page);

  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 0, failed: 1 });
  expect(backend.serverRows.size).toBe(1);
  expect(backend.meterActive).toBe(false);
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  await page.reload();
  await page.waitForFunction(() => Boolean((window as Window & { mrxTest?: unknown }).mrxTest));
  const persisted = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(persisted).toHaveLength(1);
  expect(persisted[0].clientId).toBe(captureId);
  expect(persisted[0].status).toBe('failed');

  const second = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(second).toEqual({ synced: 1, failed: 0 });
  expect(backend.rpcCalls).toEqual([captureId, captureId]);
  expect(backend.serverRows.size).toBe(1);
  expect(backend.uploadedObjects.size).toBe(1);
  expect(backend.uploadCalls).toHaveLength(2);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(false);
  const completed = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(completed[0]).toMatchObject({ clientId: captureId, status: 'synced' });
});

test('real browser IndexedDB recovers after storage commits an upload but its response is lost', async ({ page }) => {
  const backend = await installBackend(page, { loseFirstUploadResponse: true });
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 0, failed: 1 });
  expect(backend.lostUploadResponse).toBe(true);
  expect(backend.uploadedObjects.size).toBe(1);
  expect(backend.rpcCalls).toEqual([]);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  await page.reload();
  await page.waitForFunction(() => Boolean((window as Window & { mrxTest?: unknown }).mrxTest));
  const persisted = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(persisted).toHaveLength(1);
  expect(persisted[0]).toMatchObject({ clientId: captureId, status: 'failed' });

  const second = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(second).toEqual({ synced: 1, failed: 0 });
  expect(backend.uploadCalls).toHaveLength(2);
  expect(backend.uploadedObjects.size).toBe(1);
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(false);
});

test('a non-conflict storage error mentioning already exists is not treated as a successful upload', async ({ page }) => {
  const backend = await installBackend(page, { misleadingUploadError: true });
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const result = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(result).toEqual({ synced: 0, failed: 1 });
  expect(backend.uploadCalls).toHaveLength(1);
  expect(backend.uploadedObjects.size).toBe(0);
  expect(backend.rpcCalls).toEqual([]);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
});

test('decreasing meter reading returned as HTTP 400 enters durable rejection and is not automatically resubmitted', async ({ page }) => {
  const backend = await installBackend(page, { rejectAsConflict: true });
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 0, failed: 1 });
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  await page.reload();
  await page.waitForFunction(() => Boolean((window as Window & { mrxTest?: unknown }).mrxTest));
  const conflict = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string; lastError?: string; conflictReason?: string }>> } }).mrxTest.list());
  expect(conflict[0]).toMatchObject({
    clientId: captureId,
    status: 'rejected',
    lastError: 'READING_DECREASE_REQUIRES_EXCEPTION',
    conflictReason: 'READING_DECREASE_REQUIRES_EXCEPTION',
    client_capture_id: captureId,
    lifecycle: 'rejected_durable',
    error_class: 'permanent_rejection',
    retry_count: 1,
  });

  const second = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(second).toEqual({ synced: 0, failed: 0 });
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
});

test('manual fallback capture syncs through the governed exception method with required human reason and retained photo', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueManualCapture: () => Promise<string> } }).mrxTest.queueManualCapture());

  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const result = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));

  expect(result).toEqual({ synced: 1, failed: 0 });
  expect(backend.rpcMethods).toEqual(['manual_exception']);
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(1);
  expect(backend.uploadedObjects.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(false);
  const completed = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(completed[0]).toMatchObject({ clientId: captureId, status: 'synced' });
});

test('real browser IndexedDB retains evidence after a persistent meter-state rejection without fabricating success', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());
  backend.meterActive = false;

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 0, failed: 1 });
  expect(backend.serverRows.size).toBe(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  const second = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(second).toEqual({ synced: 0, failed: 0 });
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const persisted = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(persisted[0]).toMatchObject({ clientId: captureId, status: 'rejected' });
});

test('IndexedDB evidence read failures are reported as storage failures, not missing photos', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const result = await page.evaluate(async () => {
    const originalTransaction = IDBDatabase.prototype.transaction;
    let abortInjected = false;
    IDBDatabase.prototype.transaction = function (...args: Parameters<IDBDatabase['transaction']>) {
      const transaction = originalTransaction.apply(this, args);
      if (args[0] === 'blobs' && args[1] === 'readonly') {
        const originalObjectStore = transaction.objectStore.bind(transaction);
        transaction.objectStore = ((name: string) => {
          const store = originalObjectStore(name);
          const originalGet = store.get.bind(store);
          store.get = ((...getArgs: Parameters<IDBObjectStore['get']>) => {
            const request = originalGet(...getArgs);
            request.addEventListener('success', () => {
              if (abortInjected) return;
              abortInjected = true;
              try { transaction.abort(); } catch { /* transaction already inactive */ }
            }, { once: true });
            return request;
          }) as IDBObjectStore['get'];
          return store;
        }) as IDBTransaction['objectStore'];
      }
      return transaction;
    };
    try {
      const sync = await (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true);
      return { sync, abortInjected };
    } finally {
      IDBDatabase.prototype.transaction = originalTransaction;
    }
  });

  expect(result).toEqual({ sync: { synced: 0, failed: 1 }, abortInjected: true });
  const persisted = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string; lastError?: string }>> } }).mrxTest.list());
  expect(persisted[0]).toMatchObject({ clientId: captureId, status: 'failed' });
  expect(persisted[0].lastError).not.toContain('صورة القراءة غير موجودة محلياً');
  expect(backend.rpcCalls).toEqual([]);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
});

test('online reconnection automatically retries the durable capture with the same id', async ({ page, context }) => {
  const backend = await installBackend(page, { loseFirstRpcResponse: true });
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 0, failed: 1 });
  expect(backend.serverRows.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  await context.setOffline(true);
  await page.evaluate(() => (window as Window & { mrxTest: { startSync: () => () => void } }).mrxTest.startSync());
  await context.setOffline(false);

  await expect.poll(async () => {
    const rows = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
    return rows.find((row) => row.clientId === captureId)?.status;
  }, { timeout: 10_000 }).toBe('synced');

  expect(backend.rpcCalls).toEqual([captureId, captureId]);
  expect(backend.serverRows.size).toBe(1);
  expect(backend.uploadedObjects.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(false);
});

test('real browser IndexedDB abort rolls back queue and photo as one transaction', async ({ page }) => {
  await installBackend(page);
  await openHarness(page);
  const result = await page.evaluate(() => (window as Window & { mrxTest: { queueWithInjectedTransactionAbort: () => Promise<{ rejected: boolean; message: string }> } }).mrxTest.queueWithInjectedTransactionAbort());
  expect(result.rejected).toBe(true);
  const counts = await getDatabaseCounts(page);
  expect(counts).toEqual({ queue: 0, blobs: 0 });
});


test('MRX IndexedDB upgrade preserves legacy captures unassigned and isolates new captures by authenticated user', async ({ page }) => {
  await installBackend(page);
  await openHarness(page);
  const result = await page.evaluate(async () => {
    const api = (window as Window & { mrxTest: {
      setTestUser: (id: string) => Promise<void>;
      seedLegacyUnownedCapture: () => Promise<void>;
      queueOwnedMRXCapture: (id: string) => Promise<void>;
      listOwnedMRX: () => Promise<Array<{ client_capture_id: string; owner_user_id?: string }>>;
      readAllMRXCaptures: () => Promise<Array<{ client_capture_id: string; owner_user_id?: string }>>;
      syncMRXOne: (capture: { client_capture_id: string; owner_user_id?: string; meter_id: string; project_id: string; reading_value: number; reading_date: string; reading_method: string }) => Promise<unknown>;
    } }).mrxTest;

    await api.seedLegacyUnownedCapture();
    await api.setTestUser('user-a');
    await api.queueOwnedMRXCapture('capture-user-a');
    const userAItems = await api.listOwnedMRX();
    const userACapture = userAItems.find((item) => item.client_capture_id === 'capture-user-a');
    if (!userACapture) throw new Error('USER_A_CAPTURE_NOT_VISIBLE_TO_OWNER');

    await api.setTestUser('user-b');
    await api.queueOwnedMRXCapture('capture-user-b');
    const userBItems = await api.listOwnedMRX();
    const userBForeignVisible = userBItems.some((item) => item.client_capture_id === 'capture-user-a');
    let foreignSyncError = '';
    try {
      await api.syncMRXOne({ ...userACapture, owner_user_id: 'user-b' } as never);
    } catch (error) {
      foreignSyncError = error instanceof Error ? error.message : String(error);
    }

    const allRows = await api.readAllMRXCaptures();
    return {
      userAIds: userAItems.map((item) => item.client_capture_id),
      userBIds: userBItems.map((item) => item.client_capture_id),
      userBForeignVisible,
      foreignSyncError,
      allRows: allRows.map((item) => ({ id: item.client_capture_id, owner: item.owner_user_id ?? null })).sort((a, b) => a.id.localeCompare(b.id)),
    };
  });

  expect(result.userAIds).toEqual(['capture-user-a']);
  expect(result.userBIds).toEqual(['capture-user-b']);
  expect(result.userBForeignVisible).toBe(false);
  expect(result.foreignSyncError).toBe('MRX_CAPTURE_OWNER_MISMATCH');
  expect(result.allRows).toEqual([
    { id: 'capture-user-a', owner: 'user-a' },
    { id: 'capture-user-b', owner: 'user-b' },
    { id: 'legacy-unowned-capture', owner: null },
  ]);
});


test("PendingReading queue isolates users and preserves legacy rows without assigning an owner", async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const result = await page.evaluate(async () => {
    const api = (window as Window & { mrxTest: {
      setTestUser: (id: string) => Promise<void>;
      seedLegacyUnownedReading: () => Promise<void>;
      queueCapture: () => Promise<string>;
      queueCaptureForExpectedOwner: (expectedOwnerUserId: string) => Promise<{ rejected: boolean; message: string }>;
      list: () => Promise<Array<{ clientId: string; ownerUserId?: string; status: string }>>;
      readAllPendingReadings: () => Promise<Array<{ clientId: string; ownerUserId?: string; status: string }>>;
      sync: (force: boolean) => Promise<{ synced: number; failed: number }>;
    } }).mrxTest;

    await api.seedLegacyUnownedReading();
    await api.setTestUser("user-a");
    const userAId = await api.queueCapture();
    const userAItems = await api.list();

    await api.setTestUser("user-b");
    const staleOwnerAttempt = await api.queueCaptureForExpectedOwner("user-a");
    const userBId = await api.queueCapture();
    const userBItems = await api.list();
    const userBSync = await api.sync(true);
    const userBAfterSync = await api.list();
    const allRows = await api.readAllPendingReadings();

    return {
      userAId,
      userBId,
      staleOwnerAttempt,
      userAIds: userAItems.map((item) => item.clientId),
      userBIds: userBItems.map((item) => item.clientId),
      userBAfterSync: userBAfterSync.map((item) => ({ id: item.clientId, status: item.status })),
      userBSync,
      allRows: allRows.map((item) => ({ id: item.clientId, owner: item.ownerUserId ?? null, status: item.status })).sort((a, b) => a.id.localeCompare(b.id)),
    };
  });

  expect(result.userAIds).toEqual([result.userAId]);
  expect(result.staleOwnerAttempt).toEqual({ rejected: true, message: "MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH" });
  expect(result.userBIds).toEqual([result.userBId]);
  expect(result.userBSync).toEqual({ synced: 1, failed: 0 });
  expect(result.userBAfterSync).toEqual([{ id: result.userBId, status: "synced" }]);
  expect(backend.rpcCalls).toEqual([result.userBId]);
  expect(result.allRows).toEqual([
    { id: "legacy-unowned-reading", owner: null, status: "pending" },
    { id: result.userAId, owner: "user-a", status: "pending" },
    { id: result.userBId, owner: "user-b", status: "synced" },
  ].sort((a, b) => a.id.localeCompare(b.id)));

  await page.evaluate(async () => {
    const api = (window as Window & { mrxTest: { setTestUser: (id: string) => Promise<void>; sync: (force: boolean) => Promise<unknown> } }).mrxTest;
    await api.setTestUser("user-a");
    await api.sync(true);
  });
  expect(backend.rpcCalls).toEqual([result.userBId, result.userAId]);
});

test('a rejected record and photo survive wrong-owner deletion and transaction abort, then delete together', async ({ page }) => {
  const backend = await installBackend(page);
  backend.meterActive = false;
  await openHarness(page);
  const result = await page.evaluate(async () => {
    const api = window.mrxTest;
    const id = await api.queueCapture();
    await api.sync(true);
    const [item] = await api.list();
    if (item?.status !== 'rejected') throw new Error('Expected a rejected capture');

    const denied = await api.deleteOwned(id, 'different-owner').then(() => false, () => true);
    const afterDenied = { status:(await api.list())[0]?.status, photo:await api.hasPhoto(id) };
    const originalDelete = IDBObjectStore.prototype.delete;
    let abortInjected = false;
    IDBObjectStore.prototype.delete = function(key) {
      const request = originalDelete.call(this, key);
      if (this.name === 'queue') {
        request.addEventListener('success', () => {
          abortInjected = true;
          this.transaction.abort();
        }, { once:true });
      }
      return request;
    };
    try {
      await api.deleteOwned(id,'browser-test-user').then(
        () => { throw new Error('Aborted deletion resolved'); },
        () => {},
      );
    } finally {
      IDBObjectStore.prototype.delete = originalDelete;
    }
    const afterAbort = { status:(await api.list())[0]?.status, photo:await api.hasPhoto(id) };
    await api.deleteOwned(id, 'browser-test-user');
    return { denied, afterDenied, abortInjected, afterAbort };
  });
  expect(result).toEqual({
    denied:true, afterDenied:{status:'rejected',photo:true},
    abortInjected:true, afterAbort:{status:'rejected',photo:true},
  });
  expect(await getDatabaseCounts(page)).toEqual({queue:0, blobs:0});
  expect(backend.uploadCalls).toHaveLength(1);
  expect(backend.rpcCalls).toHaveLength(1);
});

const fieldProject = { id: 'browser-test-project', tenant_id: 'tenant-1', name_ar: 'مشروع الاختبار', status: 'active' };

async function installFieldRole(page: Page, role: 'meter_reader' | 'project_manager' | 'data_exception_officer' | 'tenant_manager') {
  const permissionRequests: string[] = [];
  await page.route('https://test.supabase.co/rest/v1/**', async route => {
    const resource = new URL(route.request().url()).pathname.split('/').at(-1) ?? '';
    if (resource === 'mizan_role_permissions') permissionRequests.push(resource);
    const fixtures: Record<string, unknown> = {
      profiles: {
        id: 'browser-test-user', role, tenant_id: fieldProject.tenant_id,
        project_id: fieldProject.id, must_change_password: false,
      },
      tenants: { id: fieldProject.tenant_id, tenant_type: 'sub_tenant' },
      projects: [fieldProject],
      meters: [{ id: 'browser-test-meter', meter_number: 'M-TEST-1', serial_number: 'SERIAL-TEST-1', last_reading: 10,
        customer_id: 'browser-test-customer', customers: { name_ar: 'مشترك اختبار', phone: '' } }],
      meter_readings: [{ id: 'reading-1', meter_id: 'browser-test-meter', reading_value: 10, previous_reading: 5,
        consumption: 5, reading_date: '2020-01-02T10:00:00Z', status: 'recorded' }],
    };
    if (resource in fixtures) await route.fulfill({ json: fixtures[resource] });
    else await route.fallback();
  });
  return permissionRequests;
}

async function openFieldReadings(page: Page, role: string) {
  await page.goto('/', { waitUntil: 'domcontentloaded' });
  if (role !== 'meter_reader') {
    await page.getByRole('navigation').getByRole('button', { name: 'قراءة العدادات', exact: true }).click();
  }
  await expect(page.getByRole('heading', { name: 'آخر القراءات' })).toBeVisible();
  await expect(page.getByRole('row', { name: /SERIAL-TEST-1/ })).toBeVisible();
}

async function installSuccessfulOcr(page: Page) {
  // Isolate OCR output; use the real capture form, IndexedDB, upload and sync path.
  await page.route(/\/src\/lib\/meter-ocr\.ts(?:\?.*)?$/, async route => {
    await route.fulfill({ contentType: 'text/javascript', body: `
export const recognizeMeterImage = async () => ({
  readingAmbiguous: false, readingValue: 123, readingConfidence: 95,
  meterNumberMatch: true, detectedMeterSerialNumber: 'SERIAL-TEST-1',
});` });
  });
}

test('authorized manual exception retains the photo and requires a reason for an OCR discrepancy', async ({page}) => {
  const backend = await installBackend(page);
  await installFieldRole(page, 'tenant_manager');
  await installSuccessfulOcr(page);
  await openHarness(page);
  await openFieldReadings(page, 'tenant_manager');
  await page.getByPlaceholder(/ابحث باسم المشترك/).fill('مشترك اختبار');
  await page.getByRole('button', {name: /مشترك اختبار/}).click();
  const save = page.getByRole('button', {name: 'حفظ القراءة', exact:true});
  await page.locator('input[type=file]').setInputFiles('tests/fixtures/production-meter-start.png');
  await expect(save).toBeEnabled();
  const value = page.getByLabel('القراءة الحالية',{exact:true});
  await value.fill('124');
  await expect(save).toBeDisabled();
  await page.getByRole('button', {name:'الانتقال إلى الإدخال اليدوي الاستثنائي'}).click();
  await value.fill('124');
  await expect(save).toBeDisabled();
  await page.getByPlaceholder(/وثّق سبب/).fill('تأكدت من الرقم التسلسلي والقراءة مباشرة من الصورة');
  await save.click();
  await expect.poll(() => backend.rpcMethods).toEqual(['manual_exception']);
  expect(backend.uploadCalls).toHaveLength(1);
});

test('meter_reader captures an image, saves once, and syncs through Storage and the RPC', async ({ page }) => {
  const backend = await installBackend(page);
  const permissionRequests = await installFieldRole(page, 'meter_reader');
  await installSuccessfulOcr(page);
  await openHarness(page);
  await openFieldReadings(page, 'meter_reader');
  await page.getByPlaceholder(/ابحث باسم المشترك/).fill('مشترك اختبار');
  await page.getByRole('button', { name: /مشترك اختبار/ }).click();
  await expect(page.getByRole('heading', { name: 'تصوير العداد والتحقق' })).toBeVisible();
  const save = page.getByRole('button', { name: 'حفظ القراءة', exact: true });
  await expect(save).toBeVisible();
  await expect(save).toBeDisabled();
  await page.locator('input[type=file]').setInputFiles('tests/fixtures/production-meter-start.png');
  await expect(save).toBeEnabled();
  const current = page.getByLabel('القراءة الحالية', {exact:true});
  await current.fill('123.02');
  await expect(page.getByRole('alert').filter({hasText:'0.01'})).toBeVisible();
  await expect(save).toBeDisabled();
  await expect(page.getByRole('button', { name: 'الانتقال إلى الإدخال اليدوي الاستثنائي' })).toHaveCount(0);
  await current.fill('123');
  await expect(save).toBeEnabled();
  await expect(page.getByRole('button', { name: 'الانتقال إلى الإدخال اليدوي الاستثنائي' })).toHaveCount(0);
  await save.click();
  await expect.poll(() => getDatabaseCounts(page)).toEqual({ queue: 1, blobs: 0 });
  expect(backend.rpcMethods).toEqual(['photo']);
  expect(backend.uploadCalls).toHaveLength(1);
  expect(backend.serverRows.size).toBe(1);
  expect(permissionRequests).toEqual([]);
});

test('project_manager can read and recover a rejected capture without capture controls', async ({ page }) => {
  const backend = await installBackend(page);
  const permissionRequests = await installFieldRole(page, 'project_manager');
  backend.meterActive = false;
  await openHarness(page);
  await page.evaluate(async () => {
    await window.mrxTest.queueCapture();
    await window.mrxTest.sync(true);
  });
  expect(await getDatabaseCounts(page)).toEqual({ queue: 1, blobs: 1 });
  await openFieldReadings(page, 'project_manager');
  await expect(page.getByText('وضع الاطلاع فقط — تسجيل القراءات محصور في قارئ العدادات')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'تصوير العداد والتحقق' })).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'حفظ القراءة' })).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'الانتقال إلى الإدخال اليدوي الاستثنائي' })).toHaveCount(0);

  const rejected = page.getByRole('region', { name: 'القراءات المرفوضة' });
  await expect(rejected.getByText('العداد غير نشط. راجع مدير المشروع.')).toBeVisible();
  await expect(rejected.getByRole('button', { name: 'حفظ نسخة من بيانات القراءة' })).toHaveCount(0);
  page.once('dialog', dialog => dialog.dismiss());
  await rejected.getByRole('button', { name: 'حذف السجل' }).click();
  expect(await getDatabaseCounts(page)).toEqual({ queue: 1, blobs: 1 });
  page.once('dialog', dialog => dialog.accept());
  await rejected.getByRole('button', { name: 'حذف السجل' }).click();
  await expect(rejected).toHaveCount(0);
  expect(await getDatabaseCounts(page)).toEqual({ queue: 0, blobs: 0 });
  expect(backend.rpcCalls).toHaveLength(1);
  expect(permissionRequests).toEqual([]);
});

test('data_exception_officer sees the exception action and its missing capture prerequisite', async ({ page }) => {
  await installBackend(page);
  const permissionRequests = await installFieldRole(page, 'data_exception_officer');
  await openHarness(page);
  await openFieldReadings(page, 'data_exception_officer');
  const exception = page.getByRole('button', { name: 'الانتقال إلى الإدخال اليدوي الاستثنائي' });
  await expect(exception).toBeVisible();
  await expect(exception).toBeDisabled();
  await expect(exception).toHaveAccessibleDescription('يتطلب تسجيل قراءة يدوية جديدة صلاحية التقاط القراءات وصلاحية الاستثناء معاً.');
  await expect(page.getByRole('heading', { name: 'تصوير العداد والتحقق' })).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'حفظ القراءة' })).toHaveCount(0);
  expect(permissionRequests).toEqual([]);
});

for (const change of ['reset', 'reselect', 'retake', 'sign out'] as const) {
  test(`late OCR cannot restore evidence after ${change}`, async ({ page }) => {
    const backend = await installBackend(page);
    await installFieldRole(page, 'meter_reader');
    await page.route(/\/src\/lib\/meter-ocr\.ts(?:\?.*)?$/, async route => {
      await route.fulfill({ contentType: 'text/javascript', body: `
let attempt = 0;
export const recognizeMeterImage = async () => {
  const current = ++attempt;
  if (current === 1) await new Promise(resolve => { window.releaseFirstOcr = resolve; });
  return { readingAmbiguous: false, readingValue: current === 1 ? 123 : 456,
    readingConfidence: 95, meterNumberMatch: true, detectedMeterSerialNumber: 'SERIAL-TEST-1' };
};` });
    });
    await openHarness(page);
    await openFieldReadings(page, 'meter_reader');
    const select = async () => {
      await page.getByPlaceholder(/ابحث باسم المشترك/).fill('مشترك');
      await page.getByRole('button', { name: /مشترك اختبار/ }).click();
    };
    await select();
    const file = page.locator('input[type=file]');
    const value = page.locator('#reading-current');
    const save = page.getByRole('button', { name: 'حفظ القراءة', exact: true });
    await file.setInputFiles('tests/fixtures/production-meter-start.png');
    await page.waitForFunction(() => 'releaseFirstOcr' in window);
    if (change === 'sign out') {
      await page.evaluate(async () => {
        const modulePath = '/src/lib/supabase.ts';
        const { supabase } = await import(modulePath);
        const { error } = await supabase.auth.signOut({ scope: 'local' });
        if (error) throw error;
      });
      await expect(page.getByRole('button', { name: 'تسجيل الدخول', exact: true })).toBeVisible();
    } else if (change === 'reselect') {
      await select();
    } else {
      await page.getByRole('button', { name: 'إعادة الالتقاط' }).click();
      await expect(value).toHaveValue('');
      await expect(save).toBeDisabled();
      if (change === 'retake') {
        await file.setInputFiles('tests/fixtures/production-meter-stop.png');
        await expect(value).toHaveValue('456');
      }
    }
    await page.evaluate(async () => {
      (window as Window & { releaseFirstOcr: () => void }).releaseFirstOcr();
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    });
    if (change === 'sign out') {
      await expect(save).toHaveCount(0);
    } else {
      await expect(value).toHaveValue(change === 'retake' ? '456' : '');
      if (change === 'retake') await expect(save).toBeEnabled();
      else await expect(save).toBeDisabled();
    }
    await expect(page.getByAltText('معاينة صورة العداد')).toHaveCount(change === 'retake' ? 1 : 0);
    expect(await getDatabaseCounts(page)).toEqual({ queue: 0, blobs: 0 });
    expect(backend.uploadCalls).toEqual([]);
    expect(backend.rpcCalls).toEqual([]);
  });
}

test('failed identity check blocks ordinary save and requires a reason with the same photo', async ({ page }) => {
  const backend = await installBackend(page);
  await installFieldRole(page, 'tenant_manager');
  await page.route(/\/src\/lib\/meter-ocr\.ts(?:\?.*)?$/, async route => {
    await route.fulfill({ contentType: 'text/javascript', body: `
export const recognizeMeterImage = async file => {
  const digest = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
  window.ocrPhotoDigest = Array.from(new Uint8Array(digest), x => x.toString(16).padStart(2, '0')).join('');
  return { readingAmbiguous: false, readingValue: 123, readingConfidence: 99, meterNumberMatch: false };
};` });
  });
  await openHarness(page);
  await openFieldReadings(page, 'tenant_manager');
  await page.getByPlaceholder(/ابحث باسم المشترك/).fill('مشترك اختبار');
  await page.getByRole('button', { name: /مشترك اختبار/ }).click();
  await page.locator('input[type=file]').setInputFiles('tests/fixtures/production-meter-start.png');
  const manual = page.getByRole('button', { name: 'الانتقال إلى الإدخال اليدوي الاستثنائي' });
  await expect(manual).toBeVisible();
  const save = page.getByRole('button', { name: 'حفظ القراءة', exact: true });
  await expect(save).toBeDisabled();
  await manual.click();
  await page.locator('#reading-current').fill('124');
  const reason = page.getByPlaceholder(/وثّق سبب/);
  await reason.fill('   ');
  await expect(save).toBeDisabled();
  expect(await getDatabaseCounts(page)).toEqual({ queue: 0, blobs: 0 });
  expect(backend.uploadCalls).toEqual([]);
  expect(backend.rpcCalls).toEqual([]);
  await reason.fill('تحققت من الرقم التسلسلي والقراءة من الصورة مباشرة');
  await save.click();
  await expect.poll(() => backend.rpcMethods).toEqual(['manual_exception']);
  const digest = await page.evaluate(() => (window as Window & { ocrPhotoDigest: string }).ocrPhotoDigest);
  expect([...backend.uploadedObjects.values()].map(object => object.sha256)).toEqual([digest]);
});

test('an initialized reader can capture after disconnect and sync once on reconnect', async ({ page, context }) => {
  const backend = await installBackend(page);
  await installFieldRole(page, 'meter_reader');
  await installSuccessfulOcr(page);
  await openHarness(page);
  await openFieldReadings(page, 'meter_reader');
  await context.setOffline(true);
  await page.waitForFunction(() => !navigator.onLine);
  await page.getByPlaceholder(/ابحث باسم المشترك/).fill('مشترك اختبار');
  await page.getByRole('button', { name: /مشترك اختبار/ }).click();
  await page.locator('input[type=file]').setInputFiles('tests/fixtures/production-meter-start.png');
  await page.getByRole('button', { name: 'حفظ القراءة', exact: true }).click();
  await expect.poll(() => getDatabaseCounts(page)).toEqual({ queue: 1, blobs: 1 });
  expect(backend.uploadCalls).toEqual([]);
  expect(backend.rpcCalls).toEqual([]);
  await context.setOffline(false);
  await expect.poll(() => getDatabaseCounts(page)).toEqual({ queue: 1, blobs: 0 });
  expect(backend.uploadCalls).toHaveLength(1);
  expect(backend.rpcMethods).toEqual(['photo']);
  expect(backend.serverRows.size).toBe(1);
});
