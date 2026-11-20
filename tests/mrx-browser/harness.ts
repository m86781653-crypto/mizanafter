import { addPendingReading, getPendingReadings, startMeterReadingSync, syncPendingReadings } from '../../src/lib/mirrorSync';
import { supabase } from '../../src/lib/supabase';

let currentUserId = 'browser-test-user';
const authMock = supabase.auth as unknown as { getUser: () => Promise<{ data: { user: { id: string } | null }; error: null }> };
authMock.getUser = async () => ({ data: { user: { id: currentUserId } }, error: null });

function setCurrentUser(userId: string) { currentUserId = userId; }

const DB_NAME = 'mizan-offline';
const STORE_BLOBS = 'blobs';

function openOfflineDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, 1);
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

async function hasPhoto(clientId: string): Promise<boolean> {
  const db = await openOfflineDb();
  try {
    return await new Promise((resolve, reject) => {
      const transaction = db.transaction(STORE_BLOBS, 'readonly');
      const request = transaction.objectStore(STORE_BLOBS).get(clientId);
      let exists = false;
      request.onsuccess = () => { exists = request.result instanceof Blob; };
      request.onerror = () => reject(request.error);
      transaction.oncomplete = () => resolve(exists);
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error ?? new Error('Photo read transaction aborted'));
    });
  } finally {
    db.close();
  }
}

function captureInput() {
  return {
    createdByUserId: currentUserId,
    customerId: 'browser-test-customer',
    meterId: 'browser-test-meter',
    meterNumber: 'M-TEST-1',
    meterSerialNumber: 'SERIAL-TEST-1',
    projectId: 'browser-test-project',
    current: 123,
    readingDate: new Date().toISOString(),
    readingSource: 'OCR' as const,
    aiExtractedValue: 123,
    aiConfidence: 99,
    aiModel: 'browser-runtime-test',
    detectedMeterSerialNumber: 'SERIAL-TEST-1',
    notes: null,
  };
}

async function queueCapture() {
  const item = await addPendingReading(
    captureInput(),
    new Blob(['browser test meter evidence'], { type: 'image/jpeg' }),
  );
  return item.clientId;
}
async function queueLegacyCapture() {
  const item = await queueCapture();
  const db = await openOfflineDb();
  try {
    await new Promise<void>((resolve, reject) => {
      const transaction = db.transaction('queue', 'readwrite');
      const store = transaction.objectStore('queue');
      const request = store.get(item);
      request.onsuccess = () => {
        const legacy = request.result as Record<string, unknown>;
        delete legacy.createdByUserId;
        store.put(legacy);
      };
      request.onerror = () => reject(request.error);
      transaction.oncomplete = () => resolve();
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error ?? new Error('Legacy queue transaction aborted'));
    });
  } finally { db.close(); }
  return item;
}

async function queueManualCapture() {
  const item = await addPendingReading(
    {
      ...captureInput(),
      readingSource: 'MANUAL',
      aiExtractedValue: null,
      aiConfidence: null,
      aiModel: null,
      detectedMeterSerialNumber: null,
      notes: 'OCR unavailable; human verified meter identity and reading',
    },
    new Blob(['browser test manually verified meter evidence'], { type: 'image/jpeg' }),
  );
  return item.clientId;
}

async function queueWithInjectedTransactionAbort() {
  const originalTransaction = IDBDatabase.prototype.transaction;
  let abortScheduled = false;

  IDBDatabase.prototype.transaction = function (...args: Parameters<IDBDatabase['transaction']>) {
    const transaction = originalTransaction.apply(this, args);
    const names = args[0];
    if (Array.isArray(names) && names.includes('queue') && names.includes(STORE_BLOBS) && args[1] === 'readwrite') {
      const originalObjectStore = transaction.objectStore.bind(transaction);
      transaction.objectStore = ((name: string) => {
        const store = originalObjectStore(name);
        const originalPut = store.put.bind(store);
        store.put = ((...putArgs: Parameters<IDBObjectStore['put']>) => {
          const request = originalPut(...putArgs);
          if (!abortScheduled) {
            abortScheduled = true;
            request.addEventListener('success', () => {
              try { transaction.abort(); } catch { /* transaction already inactive */ }
            }, { once: true });
          }
          return request;
        }) as IDBObjectStore['put'];
        return store;
      }) as IDBTransaction['objectStore'];
    }
    return transaction;
  };

  try {
    await addPendingReading(
      captureInput(),
      new Blob(['must not persist partially'], { type: 'image/jpeg' }),
    );
    return { rejected: false, message: 'unexpected success' };
  } catch (error) {
    return { rejected: true, message: error instanceof Error ? error.message : String(error) };
  } finally {
    IDBDatabase.prototype.transaction = originalTransaction;
  }
}

declare global {
  interface Window {
    mrxTest: {
      queueCapture: typeof queueCapture;
      queueManualCapture: typeof queueManualCapture;
      queueLegacyCapture: typeof queueLegacyCapture;
      setCurrentUser: typeof setCurrentUser;
      queueWithInjectedTransactionAbort: typeof queueWithInjectedTransactionAbort;
      list: typeof getPendingReadings;
      sync: typeof syncPendingReadings;
      startSync: typeof startMeterReadingSync;
      hasPhoto: typeof hasPhoto;
    };
  }
}

window.mrxTest = {
  queueCapture,
  queueManualCapture,
  queueLegacyCapture,
  setCurrentUser,
  queueWithInjectedTransactionAbort,
  list: getPendingReadings,
  sync: syncPendingReadings,
  startSync: startMeterReadingSync,
  hasPhoto,
};
