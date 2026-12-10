import { idbDeleteOwnedQueueWithPhoto } from '../../src/lib/mirrorOfflineDb';
import { addPendingReading, getPendingReadings, startMeterReadingSync, syncPendingReadings } from '../../src/lib/mirrorSync';
import { supabase } from '../../src/lib/supabase';
import { queueMRXCapture, listPendingMRXCaptures, syncMRXCapture, type MRXCapture } from '../../src/lib/mrxOfflineQueue';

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

async function queueCaptureForExpectedOwner(expectedOwnerUserId: string) {
  try {
    await addPendingReading(
      captureInput(),
      new Blob(['browser test meter evidence'], { type: 'image/jpeg' }),
      expectedOwnerUserId,
    );
    return { rejected: false, message: '' };
  } catch (error) {
    return { rejected: true, message: error instanceof Error ? error.message : String(error) };
  }
}

async function queueCapture() {
  const item = await addPendingReading(
    captureInput(),
    new Blob(['browser test meter evidence'], { type: 'image/jpeg' }),
  );
  return item.clientId;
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



async function seedLegacyUnownedReading(): Promise<void> {
  const db = await new Promise<IDBDatabase>((resolve, reject) => {
    const request = indexedDB.open("mizan-offline", 1);
    request.onupgradeneeded = () => {
      const database = request.result;
      if (!database.objectStoreNames.contains("queue")) database.createObjectStore("queue", { keyPath: "clientId" });
      if (!database.objectStoreNames.contains("blobs")) database.createObjectStore("blobs");
      if (!database.objectStoreNames.contains("cache")) database.createObjectStore("cache");
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  try {
    await new Promise<void>((resolve, reject) => {
      const transaction = db.transaction("queue", "readwrite");
      transaction.objectStore("queue").put({
        clientId: "legacy-unowned-reading",
        customerId: "legacy-customer",
        meterId: "legacy-meter",
        meterNumber: "LEGACY-1",
        meterSerialNumber: "LEGACY-SERIAL",
        projectId: "legacy-project",
        current: 77,
        readingDate: "2026-11-25T08:00:00.000Z",
        readingSource: "MANUAL",
        hasPhoto: false,
        status: "pending",
        attempts: 0,
        createdAt: "2026-11-25T08:00:00.000Z",
      });
      transaction.oncomplete = () => resolve();
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error ?? new Error("Legacy reading seed aborted"));
    });
  } finally {
    db.close();
  }
}

async function readAllPendingReadings(): Promise<Array<{clientId:string;ownerUserId?:string;status:string}>> {
  const db = await new Promise<IDBDatabase>((resolve, reject) => {
    const request = indexedDB.open("mizan-offline", 1);
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  try {
    return await new Promise((resolve, reject) => {
      const request = db.transaction("queue", "readonly").objectStore("queue").getAll();
      request.onsuccess = () => resolve(request.result as Array<{clientId:string;ownerUserId?:string;status:string}>);
      request.onerror = () => reject(request.error);
    });
  } finally {
    db.close();
  }
}

function createMRXCapture(id: string): Omit<MRXCapture, 'owner_user_id'> {
  return {
    client_capture_id: id,
    meter_id: 'mrx-meter-' + id,
    project_id: 'mrx-project-' + id,
    reading_value: 100,
    reading_date: '2026-11-26T08:00:00.000Z',
    reading_method: 'photo',
    status: 'pending',
  };
}

function encodeJwtPart(value: Record<string, unknown>): string {
  return btoa(JSON.stringify(value)).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

async function setTestUser(userId: string): Promise<void> {
  localStorage.setItem(`mizan_permissions_${userId}`,JSON.stringify(['meter.capture','meter.exception']));
  const now = Math.floor(Date.now() / 1000);
  const accessToken = [
    encodeJwtPart({ alg: 'HS256', typ: 'JWT' }),
    encodeJwtPart({ sub: userId, aud: 'authenticated', role: 'authenticated', iat: now, exp: now + 86_400, email: userId + '@mrx.invalid' }),
    'browser-test-signature',
  ].join('.');
  const { error } = await supabase.auth.setSession({ access_token: accessToken, refresh_token: 'refresh-' + userId });
  if (error) throw error;
}

async function seedLegacyUnownedCapture(): Promise<void> {
  const db = await new Promise<IDBDatabase>((resolve, reject) => {
    const request = indexedDB.open('mizan-mrx', 1);
    request.onupgradeneeded = () => {
      const database = request.result;
      if (!database.objectStoreNames.contains('captures')) {
        const store = database.createObjectStore('captures', { keyPath: 'client_capture_id' });
        store.createIndex('status', 'status', { unique: false });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  try {
    await new Promise<void>((resolve, reject) => {
      const transaction = db.transaction('captures', 'readwrite');
      transaction.objectStore('captures').put({
        client_capture_id: 'legacy-unowned-capture',
        meter_id: 'legacy-meter',
        project_id: 'legacy-project',
        reading_value: 50,
        reading_date: '2026-11-25T08:00:00.000Z',
        reading_method: 'photo',
        status: 'pending',
      });
      transaction.oncomplete = () => resolve();
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error ?? new Error('Legacy seed transaction aborted'));
    });
  } finally {
    db.close();
  }
}

async function readAllMRXCaptures(): Promise<MRXCapture[]> {
  const db = await new Promise<IDBDatabase>((resolve, reject) => {
    const request = indexedDB.open('mizan-mrx', 2);
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  try {
    return await new Promise<MRXCapture[]>((resolve, reject) => {
      const request = db.transaction('captures', 'readonly').objectStore('captures').getAll();
      request.onsuccess = () => resolve(request.result as MRXCapture[]);
      request.onerror = () => reject(request.error);
    });
  } finally {
    db.close();
  }
}

async function queueOwnedMRXCapture(id: string): Promise<void> {
  await queueMRXCapture(createMRXCapture(id));
}

declare global {
  interface Window {
    mrxTest: {
      queueCapture: typeof queueCapture;
      queueCaptureForExpectedOwner: typeof queueCaptureForExpectedOwner;
      queueManualCapture: typeof queueManualCapture;
      queueWithInjectedTransactionAbort: typeof queueWithInjectedTransactionAbort;
      list: typeof getPendingReadings;
      sync: typeof syncPendingReadings;
      startSync: typeof startMeterReadingSync;
      hasPhoto: typeof hasPhoto;
      deleteOwned: typeof idbDeleteOwnedQueueWithPhoto;
      setTestUser: typeof setTestUser;
      seedLegacyUnownedReading: typeof seedLegacyUnownedReading;
      readAllPendingReadings: typeof readAllPendingReadings;
      seedLegacyUnownedCapture: typeof seedLegacyUnownedCapture;
      queueOwnedMRXCapture: typeof queueOwnedMRXCapture;
      listOwnedMRX: typeof listPendingMRXCaptures;
      readAllMRXCaptures: typeof readAllMRXCaptures;
      syncMRXOne: typeof syncMRXCapture;
    };
  }
}

window.mrxTest = {
  queueCapture,
  queueCaptureForExpectedOwner,
  queueManualCapture,
  queueWithInjectedTransactionAbort,
  list: getPendingReadings,
  sync: syncPendingReadings,
  startSync: startMeterReadingSync,
  hasPhoto,
  deleteOwned: idbDeleteOwnedQueueWithPhoto,
  setTestUser,
  seedLegacyUnownedReading,
  readAllPendingReadings,
  seedLegacyUnownedCapture,
  queueOwnedMRXCapture,
  listOwnedMRX: listPendingMRXCaptures,
  readAllMRXCaptures,
  syncMRXOne: syncMRXCapture,
};
