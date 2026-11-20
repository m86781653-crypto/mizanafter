import { expect, test, type Page } from '@playwright/test';

type Backend = {
  serverRows: Map<string, { id: string; client_capture_id: string }>;
  conflictRows: Map<string, { id: string; client_capture_id: string; status: string }>;
  uploadedObjects: Set<string>;
  uploadCalls: string[];
  loseFirstUploadResponse: boolean;
  lostUploadResponse: boolean;
  misleadingUploadError: boolean;
  rpcCalls: string[];
  conflictRpcCalls: string[];
  rpcMethods: string[];
  loseFirstRpcResponse: boolean;
  lostRpcResponse: boolean;
  meterActive: boolean;
  rejectAsConflict: boolean;
};

async function installBackend(page: Page, options: { loseFirstRpcResponse?: boolean; loseFirstUploadResponse?: boolean; misleadingUploadError?: boolean; rejectAsConflict?: boolean } = {}) {
  const backend: Backend = {
    serverRows: new Map(),
    conflictRows: new Map(),
    uploadedObjects: new Set(),
    uploadCalls: [],
    loseFirstUploadResponse: options.loseFirstUploadResponse ?? false,
    lostUploadResponse: false,
    misleadingUploadError: options.misleadingUploadError ?? false,
    rpcCalls: [],
    conflictRpcCalls: [],
    rpcMethods: [],
    loseFirstRpcResponse: options.loseFirstRpcResponse ?? false,
    lostRpcResponse: false,
    meterActive: true,
    rejectAsConflict: options.rejectAsConflict ?? false,
  };

  await page.route('https://test.supabase.co/**', async (route) => {
    const request = route.request();
    const pathname = new URL(request.url()).pathname;

    if (pathname.startsWith('/storage/v1/object/meter-readings/')) {
      const objectPath = pathname.slice('/storage/v1/object/meter-readings/'.length);
      backend.uploadCalls.push(objectPath);
      if (backend.misleadingUploadError) {
        await route.fulfill({
          status: 500,
          contentType: 'application/json',
          body: JSON.stringify({ statusCode: '500', error: 'InternalError', message: 'Storage service already exists in transient backend state' }),
        });
        return;
      }
      if (backend.uploadedObjects.has(objectPath)) {
        await route.fulfill({
          status: 400,
          contentType: 'application/json',
          body: JSON.stringify({ statusCode: '409', error: 'Duplicate', message: 'The resource already exists' }),
        });
        return;
      }
      backend.uploadedObjects.add(objectPath);
      if (backend.loseFirstUploadResponse && !backend.lostUploadResponse) {
        backend.lostUploadResponse = true;
        await route.abort('failed');
        return;
      }
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ Key: objectPath }),
      });
      return;
    }

    if (pathname === '/rest/v1/rpc/mrx_register_meter_reading_conflict') {
      const body = request.postDataJSON() as { p_client_capture_id?: string };
      const captureId = String(body.p_client_capture_id);
      backend.conflictRpcCalls.push(captureId);
      let conflict = backend.conflictRows.get(captureId);
      if (!conflict) {
        conflict = { id: `server-conflict-${backend.conflictRows.size + 1}`, client_capture_id: captureId, status: 'pending_operations_review' };
        backend.conflictRows.set(captureId, conflict);
      }
      await route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(conflict) });
      return;
    }

    if (pathname === '/rest/v1/rpc/mrx_capture_meter_reading') {
      const body = request.postDataJSON() as { p_client_capture_id?: string; p_reading_method?: string; p_notes?: string | null; p_ai_confidence?: number | null };
      const captureId = String(body.p_client_capture_id);
      backend.rpcCalls.push(captureId);
      backend.rpcMethods.push(String(body.p_reading_method));
      if (body.p_reading_method === 'manual_exception' && (!body.p_notes?.trim() || body.p_ai_confidence != null)) {
        await route.fulfill({ status: 400, contentType: 'application/json', body: JSON.stringify({ code: 'P0001', message: 'EXCEPTION_REASON_REQUIRED' }) });
        return;
      }

      let row = backend.serverRows.get(captureId);
      if (row) {
        // The authorized idempotency lookup must precede mutable meter-status checks.
        await route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(row) });
        return;
      }
      if (!backend.meterActive) {
        await route.fulfill({
          status: 400,
          contentType: 'application/json',
          body: JSON.stringify({ code: 'P0001', message: 'METER_NOT_ACTIVE', details: null, hint: null }),
        });
        return;
      }
      if (backend.rejectAsConflict) {
        await route.fulfill({
          status: 400,
          contentType: 'application/json',
          body: JSON.stringify({ code: 'P0001', message: 'READING_DECREASE_REQUIRES_EXCEPTION', details: null, hint: null }),
        });
        return;
      }

      row = { id: `server-reading-${backend.serverRows.size + 1}`, client_capture_id: captureId };
      backend.serverRows.set(captureId, row);
      if (backend.loseFirstRpcResponse && !backend.lostRpcResponse) {
        backend.lostRpcResponse = true;
        backend.meterActive = false;
        await route.abort('failed');
        return;
      }

      await route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(row) });
      return;
    }

    await route.fulfill({ status: 404, contentType: 'application/json', body: JSON.stringify({ message: 'Unmocked test endpoint' }) });
  });

  return backend;
}

async function openHarness(page: Page) {
  await page.goto('/tests/mrx-browser/harness.html');
  await expect(page.locator('#ready')).toHaveText('ready');
  await page.waitForFunction(() => Boolean((window as Window & { mrxTest?: unknown }).mrxTest));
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

test('decreasing meter reading enters a durable conflict state and is not automatically resubmitted', async ({ page }) => {
  const backend = await installBackend(page, { rejectAsConflict: true });
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  const first = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(first).toEqual({ synced: 1, failed: 0 });
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.conflictRpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(backend.conflictRows.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);

  const conflict = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string; lastError?: string; conflictReason?: string }>> } }).mrxTest.list());
  expect(conflict[0]).toMatchObject({
    clientId: captureId,
    status: 'conflict',
    conflictReason: 'READING_DECREASE_REQUIRES_EXCEPTION',
    serverConflictId: 'server-conflict-1',
    serverConflictStatus: 'pending_operations_review',
  });

  const second = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(second).toEqual({ synced: 0, failed: 0 });
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(backend.conflictRpcCalls).toEqual([captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(backend.conflictRows.size).toBe(1);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
});

test('shared-device user switch blocks another user from syncing the original creator queue', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueCapture: () => Promise<string> } }).mrxTest.queueCapture());

  await page.evaluate(() => (window as Window & { mrxTest: { setCurrentUser: (id: string) => void } }).mrxTest.setCurrentUser('different-user'));
  const blocked = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(blocked).toEqual({ synced: 0, failed: 1 });
  expect(backend.uploadCalls).toHaveLength(0);
  expect(backend.rpcCalls).toHaveLength(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const held = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string; lastError?: string }>> } }).mrxTest.list());
  expect(held[0]).toMatchObject({ clientId: captureId, status: 'identity_conflict', lastError: 'CAPTURE_OWNER_MISMATCH' });

  await page.evaluate(() => (window as Window & { mrxTest: { setCurrentUser: (id: string) => void } }).mrxTest.setCurrentUser('browser-test-user'));
  const resumed = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(resumed).toEqual({ synced: 1, failed: 0 });
  expect(backend.uploadCalls).toHaveLength(1);
  expect(backend.rpcCalls).toEqual([captureId]);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(false);
});

test('legacy offline queue without creator identity is quarantined without uploading or discarding evidence', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueLegacyCapture: () => Promise<string> } }).mrxTest.queueLegacyCapture());

  const result = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));
  expect(result).toEqual({ synced: 0, failed: 1 });
  expect(backend.uploadCalls).toHaveLength(0);
  expect(backend.rpcCalls).toHaveLength(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const held = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string; lastError?: string }>> } }).mrxTest.list());
  expect(held[0]).toMatchObject({ clientId: captureId, status: 'identity_conflict', lastError: 'CAPTURE_CREATOR_UNVERIFIED_LEGACY_QUEUE' });
});

test('manual fallback capture syncs through the governed exception method with required human reason and retained photo', async ({ page }) => {
  const backend = await installBackend(page);
  await openHarness(page);
  const captureId = await page.evaluate(() => (window as Window & { mrxTest: { queueManualCapture: () => Promise<string> } }).mrxTest.queueManualCapture());

  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const result = await page.evaluate(() => (window as Window & { mrxTest: { sync: (force: boolean) => Promise<{ synced: number; failed: number }> } }).mrxTest.sync(true));

  expect(result).toEqual({ synced: 1, failed: 0 });
  expect(backend.rpcMethods).toEqual(['manual_exception']);
  expect(backend.uploadCalls[0]).toContain('/exceptions/');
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
  expect(second).toEqual({ synced: 0, failed: 1 });
  expect(backend.rpcCalls).toEqual([captureId, captureId]);
  expect(backend.serverRows.size).toBe(0);
  expect(await page.evaluate((id) => (window as Window & { mrxTest: { hasPhoto: (key: string) => Promise<boolean> } }).mrxTest.hasPhoto(id), captureId)).toBe(true);
  const persisted = await page.evaluate(() => (window as Window & { mrxTest: { list: () => Promise<Array<{ clientId: string; status: string }>> } }).mrxTest.list());
  expect(persisted[0]).toMatchObject({ clientId: captureId, status: 'failed' });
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
  await openHarness(page);
  const result = await page.evaluate(() => (window as Window & { mrxTest: { queueWithInjectedTransactionAbort: () => Promise<{ rejected: boolean; message: string }> } }).mrxTest.queueWithInjectedTransactionAbort());
  expect(result.rejected).toBe(true);
  const counts = await getDatabaseCounts(page);
  expect(counts).toEqual({ queue: 0, blobs: 0 });
});
