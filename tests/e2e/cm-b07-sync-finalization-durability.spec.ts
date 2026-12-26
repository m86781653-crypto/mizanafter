import { expect, test, type Page } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';
import type { PendingReading } from '../../src/lib/mirrorSync';

type HarnessWindow = Window & {
  mrxTest: {
    setTestUser: (id: string) => Promise<void>;
    queueCapture: () => Promise<string>;
    sync: (force: boolean) => Promise<{ synced: number; failed: number }>;
    list: () => Promise<PendingReading[]>;
    hasPhoto: (id: string) => Promise<boolean>;
  };
};

const owner = 'cm-b07-test-owner';
let server: ViteDevServer;
test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('cm-b07-test-key'),
    },
  });
  await server.listen();
});
test.afterAll(async () => { await server?.close(); });

async function openHarness(page: Page) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  const uploadPaths: string[] = [];
  const captures: Array<{ capture_id: string }> = [];
  await page.route('**/*', route => {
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
    if (url.pathname === '/auth/v1/user' && request.method() === 'GET') {
      return route.fulfill({ headers, json: { id: owner, aud: 'authenticated', role: 'authenticated' } });
    }
    if (url.pathname.startsWith('/storage/v1/object/meter-readings/') && request.method() === 'POST') {
      uploadPaths.push(url.pathname);
      return route.fulfill({ headers, json: { Key: url.pathname } });
    }
    if (url.pathname === '/functions/v1/mizan-subscriber-capture' && request.method() === 'POST') {
      const { capture, evidence_sha256 } = request.postDataJSON();
      captures.push(capture);
      return route.fulfill({ headers, json: { ...capture, status: 'accepted', reading_id: '00000000-0000-4000-8000-000000000099', evidence_sha256 } });
    }
    return route.abort();
  });
  await page.goto(origin + '/tests/mrx-browser/harness.html');
  await expect(page.locator('#ready')).toHaveText('ready');
  await page.evaluate(id => (window as HarnessWindow).mrxTest.setTestUser(id), owner);
  return { uploadPaths, captures };
}

test('CM-T13 a photo cleanup abort preserves the synced reading and successful sync count', async ({ page }) => {
  const { uploadPaths, captures } = await openHarness(page);
  const warning = page.waitForEvent('console', { predicate: message =>
    message.type() === 'warning' && message.text().startsWith('Synced reading photo cleanup failed'),
  });
  const [outcome, cleanupWarning] = await Promise.all([
    page.evaluate(async () => {
      const api = (window as HarnessWindow).mrxTest;
      const clientId = await api.queueCapture();
      const originalDelete = IDBObjectStore.prototype.delete;
      const originalTransaction = IDBDatabase.prototype.transaction;
      let cleanupAborts = 0;
      let queueWrites = 0;
      let stateAtCleanup: { status: string; lifecycle: string } | undefined;
      IDBDatabase.prototype.transaction = function (...args: Parameters<IDBDatabase['transaction']>) {
        if (this.name === 'mizan-offline' && args[0] === 'queue' && args[1] === 'readwrite') queueWrites++;
        return originalTransaction.apply(this, args);
      };
      IDBObjectStore.prototype.delete = function (key) {
        const request = originalDelete.call(this, key);
        if (this.name === 'blobs' && key === clientId) {
          const transaction = this.transaction;
          request.addEventListener('success', () => {
            const row = transaction.objectStore('queue').get(clientId);
            row.addEventListener('success', () => {
              stateAtCleanup = { status: row.result.status, lifecycle: row.result.lifecycle };
              cleanupAborts++;
              transaction.abort();
            }, { once: true });
          }, { once: true });
        }
        return request;
      };

      try {
        const syncResult = await api.sync(true);
        const rows = await api.list();
        const photoRetained = await api.hasPhoto(clientId);
        const nextSyncResult = await api.sync(true);
        return { clientId, syncResult, nextSyncResult, rows, photoRetained, cleanupAborts, queueWrites, stateAtCleanup };
      } finally {
        IDBObjectStore.prototype.delete = originalDelete;
        IDBDatabase.prototype.transaction = originalTransaction;
      }
    }),
    warning,
  ]);

  expect(outcome.stateAtCleanup).toEqual({ status: 'synced', lifecycle: 'synced' });
  expect(outcome.cleanupAborts).toBe(1);
  expect(outcome.queueWrites).toBe(2); // syncing, then synced
  expect(outcome.syncResult).toEqual({ synced: 1, failed: 0 });
  expect(outcome.nextSyncResult).toEqual({ synced: 0, failed: 0 });
  expect(outcome.rows).toMatchObject([{
    clientId: outcome.clientId, status: 'synced', lifecycle: 'synced', attempts: 0, error_class: null,
  }]);
  expect(outcome.photoRetained).toBe(true);
  expect(uploadPaths).toHaveLength(1);
  expect(captures).toHaveLength(1);
  expect(captures[0].capture_id).toBe(outcome.clientId);
  expect(await Promise.all(cleanupWarning.args().map(arg => arg.jsonValue()))).toEqual([
    'Synced reading photo cleanup failed', { clientId: outcome.clientId },
  ]);
});

test('CMP-10 denied persistent storage emits a warning and still queues the reading and photo offline', async ({ page, context }) => {
  const { uploadPaths, captures } = await openHarness(page);
  await context.setOffline(true);
  const warning = page.waitForEvent('console', { predicate: message =>
    message.type() === 'warning' && message.text().startsWith('Persistent storage was not granted'),
  });
  const [outcome, persistenceWarning] = await Promise.all([
    page.evaluate(async () => {
      let persistenceRequests = 0;
      Object.defineProperty(navigator.storage, 'persisted', { value: async () => false });
      Object.defineProperty(navigator.storage, 'persist', {
        value: async () => { persistenceRequests++; return false; },
      });
      const api = (window as HarnessWindow).mrxTest;
      const clientId = await api.queueCapture();
      return {
        clientId, rows: await api.list(), photoPresent: await api.hasPhoto(clientId),
        persistenceRequests, offline: !navigator.onLine,
      };
    }),
    warning,
  ]);

  expect(outcome.offline).toBe(true);
  expect(outcome.persistenceRequests).toBe(1);
  expect(outcome.rows).toMatchObject([{
    clientId: outcome.clientId, ownerUserId: owner, status: 'pending', lifecycle: 'pending', hasPhoto: true,
  }]);
  expect(outcome.photoPresent).toBe(true);
  expect(persistenceWarning.text()).toBe(
    'Persistent storage was not granted; locally queued readings remain subject to browser eviction.',
  );
  expect(uploadPaths).toEqual([]);
  expect(captures).toEqual([]);
});
