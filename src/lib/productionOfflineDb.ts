export type ProductionScope = { owner_user_id: string; project_id: string };
export type ProductionStatus = 'pending' | 'unresolved' | 'synced' | 'rejected_durable' | 'conflict_review';
export type ProductionResult = { reading_id: string; cycle_id: string; production_m3: number | null };
export type ProductionEvidence = {
  client_capture_id: string;
  evidence_sha256: string;
  extension: 'png' | 'jpg' | 'webp';
};
export type ProductionCapture = ProductionScope & ProductionEvidence & {
  meter_id: string;
  pump_id: string;
  cycle_id: string | null;
  phase: 'start' | 'stop';
  device_captured_at: string;
  reading_value: number;
  detected_serial: string;
  ai_confidence: number;
  gps: { lat: number | null; lng: number | null; accuracy: number | null };
  status: ProductionStatus;
  result?: ProductionResult;
};

const captures = 'captures';
const photos = 'photos';
const scopeIndex = 'scope';
let connection: Promise<IDBDatabase> | undefined;

function openDatabase() {
  if (!connection) {
    connection = new Promise<IDBDatabase>((resolve, reject) => {
      const request = indexedDB.open('mizan-production-offline', 1);
      request.onupgradeneeded = () => {
        const db = request.result;
        db.createObjectStore(captures, { keyPath: 'client_capture_id' })
          .createIndex(scopeIndex, ['owner_user_id', 'project_id']);
        db.createObjectStore(photos);
      };
      request.onsuccess = () => {
        const db = request.result;
        db.onversionchange = () => { db.close(); connection = undefined; };
        resolve(db);
      };
      request.onerror = () => reject(request.error);
    }).catch(error => { connection = undefined; throw error; });
  }
  return connection;
}

async function transact<T>(
  stores: string[], mode: IDBTransactionMode, run: (tx: IDBTransaction, setResult: (value: T) => void) => void,
): Promise<T> {
  const db = await openDatabase();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(stores, mode);
    let result: T;
    tx.oncomplete = () => resolve(result);
    tx.onabort = () => reject(tx.error ?? new Error('PRODUCTION_CAPTURE_TRANSACTION_ABORTED'));
    tx.onerror = () => reject(tx.error ?? new Error('PRODUCTION_CAPTURE_STORAGE_FAILED'));
    try {
      run(tx, value => { result = value; });
    } catch (error) {
      tx.abort();
      reject(error);
    }
  });
}

function scopeKey(scope: ProductionScope): [string, string] {
  if (!scope.owner_user_id.trim() || !scope.project_id.trim()) throw new Error('PRODUCTION_CAPTURE_SCOPE_REQUIRED');
  return [scope.owner_user_id, scope.project_id];
}

function inScope(record: ProductionCapture | undefined, scope: ProductionScope): record is ProductionCapture {
  return !!record && record.owner_user_id === scope.owner_user_id && record.project_id === scope.project_id;
}

export function canSyncProductionCapture(status: ProductionStatus) {
  return status === 'pending' || status === 'unresolved';
}

export async function addProductionCapture(record: Omit<ProductionCapture, 'status' | 'result'>, file: Blob) {
  scopeKey(record);
  await transact<void>([captures, photos], 'readwrite', tx => {
    tx.objectStore(captures).add({ ...record, status: 'pending' });
    tx.objectStore(photos).add(file, record.client_capture_id);
  });
}

export async function listProductionCaptures(scope: ProductionScope) {
  const key = scopeKey(scope);
  return transact<ProductionCapture[]>([captures], 'readonly', (tx, done) => {
    const request = tx.objectStore(captures).index(scopeIndex).getAll(key);
    request.onsuccess = () => done(request.result);
  });
}

export async function readProductionEvidence(scope: ProductionScope, id: string) {
  scopeKey(scope);
  return transact<Blob | undefined>([captures, photos], 'readonly', (tx, done) => {
    const row = tx.objectStore(captures).get(id);
    row.onsuccess = () => {
      const record: ProductionCapture | undefined = row.result;
      if (!inScope(record, scope) || !canSyncProductionCapture(record.status)) return done(undefined);
      const evidence = tx.objectStore(photos).get(id);
      evidence.onsuccess = () => done(evidence.result);
    };
  });
}

export async function recordProductionOutcome(
  scope: ProductionScope,
  id: string,
  outcome: { status: 'synced'; result: ProductionResult } | { status: Exclude<ProductionStatus, 'pending' | 'synced'> },
) {
  scopeKey(scope);
  const stores = outcome.status === 'synced' ? [captures, photos] : [captures];
  await transact<void>(stores, 'readwrite', tx => {
    const store = tx.objectStore(captures);
    const existing = store.get(id);
    existing.onsuccess = () => {
      const record: ProductionCapture | undefined = existing.result;
      if (!inScope(record, scope) || !canSyncProductionCapture(record.status)) return tx.abort();
      if (outcome.status === 'synced') {
        const { reading_id, cycle_id, production_m3 } = outcome.result;
        store.put({ ...record, status: outcome.status, result: { reading_id, cycle_id, production_m3 } });
        // Commit the receipt and release its local photo together.
        tx.objectStore(photos).delete(id);
      } else {
        store.put({ ...record, status: outcome.status });
      }
    };
  });
}

export async function deleteSyncedProductionPhoto(scope: ProductionScope, id: string) {
  scopeKey(scope);
  await transact<void>([captures, photos], 'readwrite', tx => {
    const existing = tx.objectStore(captures).get(id);
    existing.onsuccess = () => {
      const record: ProductionCapture | undefined = existing.result;
      if (!inScope(record, scope) || record.status !== 'synced') return tx.abort();
      tx.objectStore(photos).delete(id);
    };
  });
}
