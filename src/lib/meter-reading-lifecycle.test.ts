import { formatDate } from "./utils";
import { afterEach, describe, expect, mock, setSystemTime, test } from "bun:test";
import { classifyVerificationError, verificationFailureMessage } from "./meter-reading-lifecycle";
import "./water-production-reconcile.test";
import { EVIDENCE_IMAGE_MAX_BYTES, meterPhoto, meterPhotoInstant, validateEvidenceImage } from "./evidenceValidation";

async function readPageSource() {
  return Bun.file(new URL("../pages/ReadingsPage.tsx", import.meta.url)).text();
}

async function readOfflineDbSource() {
  return Bun.file(new URL("./mirrorOfflineDb.ts", import.meta.url)).text();
}

async function readSyncSource() {
  return Bun.file(new URL("./mirrorSync.ts", import.meta.url)).text();
}


type FakeQueueItem = {
  clientId: string;
  status: string;
  attempts: number;
  createdAt: string;
  lastAttemptAt?: string;
  [key: string]: unknown;
};

const originalNavigatorDescriptor = Object.getOwnPropertyDescriptor(globalThis, "navigator");

afterEach(() => {
  if (originalNavigatorDescriptor) Object.defineProperty(globalThis, "navigator", originalNavigatorDescriptor);
  else Reflect.deleteProperty(globalThis, "navigator");
});

const fakeSyncState: {
  queue: FakeQueueItem[];
  blobs: Map<string, Blob>;
  uploadedPaths: Map<string, Blob>;
  downloads: string[];
  duplicateStatus: number | undefined;
  uploadAttempts: string[];
  serverRows: Map<string, { id: string; client_capture_id: string }>;
  readingDates: unknown[];
  rpcCalls: string[];
  uploadResponseLost: boolean;
  rpcResponseLost: boolean;
  loseUploadResponse: boolean;
  loseRpcResponse: boolean;
  rpcStatus: number | null;
  refreshes: number;
  refreshFails: boolean;
  recoverAfterRefresh: boolean;
  substituteReceiptDigest: boolean;
} = {
  queue: [],
  blobs: new Map(),
  uploadedPaths: new Map(),
  downloads: [],
  duplicateStatus: undefined,
  uploadAttempts: [],
  serverRows: new Map(),
  readingDates: [],
  rpcCalls: [],
  uploadResponseLost: false,
  rpcResponseLost: false,
  loseUploadResponse: false,
  loseRpcResponse: false,
  rpcStatus: null, refreshes: 0, refreshFails: false, recoverAfterRefresh: false, substituteReceiptDigest: false,
};

mock.module("./mirrorOfflineDb", () => ({
  idbAddQueue: async (item: FakeQueueItem) => { fakeSyncState.queue.push({ ...item }); },
  idbAddQueueWithPhoto: async (item: FakeQueueItem, photo: Blob) => {
    fakeSyncState.queue.push({ ...item });
    fakeSyncState.blobs.set(item.clientId, photo);
  },
  idbDeleteQueuePhotoIfOwned: async (clientId: string, ownerUserId: string) => {
    const item = fakeSyncState.queue.find((queued) => queued.clientId === clientId);
    if (!item || item.ownerUserId !== ownerUserId) throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
    fakeSyncState.blobs.delete(clientId);
  },
  idbGetAllOwnedQueue: async (ownerUserId: string) =>
    fakeSyncState.queue.filter((item) => item.ownerUserId === ownerUserId).map((item) => ({ ...item })),
  idbGetStrict: async (_store: string, key: string) => fakeSyncState.blobs.get(key) ?? null,
  idbPutQueueIfOwned: async (item: FakeQueueItem, ownerUserId: string) => {
    const index = fakeSyncState.queue.findIndex((queued) => queued.clientId === item.clientId);
    if (index < 0 || fakeSyncState.queue[index]?.ownerUserId !== ownerUserId || item.ownerUserId !== ownerUserId) {
      throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
    }
    fakeSyncState.queue[index] = { ...item };
  },
  requestPersistentStorage: async () => true,
  STORE_BLOBS: "blobs",
}));

mock.module("@/lib/supabase", () => ({
  supabase: {
    auth: {
      getSession: async () => ({
        data: { session: { user: { id: "owner-1" }, access_token: "test-access-token" } },
        error: null,
      }),
      refreshSession: async () => {
        fakeSyncState.refreshes++;
        return fakeSyncState.refreshFails ? { data: { session: null }, error: new Error("expired") }
          : { data: { session: { user: { id: "owner-1" } } }, error: null };
      },
      getUser: async (jwt?: string) => ({
        data: { user: { id: jwt === "test-access-token" ? "owner-1" : "owner-1" } },
        error: null,
      }),
    },
  },
}));

mock.module("@supabase/supabase-js", () => ({
  createClient: () => ({
    auth: { getUser: async () => ({ data: { user: { id: "owner-1" } }, error: null }) },
    storage: {
      from: () => ({
        // A lost response can leave a committed object. A retry must verify its actual bytes.
        download: async (path: string) => {
          fakeSyncState.downloads.push(path);
          const data = fakeSyncState.uploadedPaths.get(path);
          return data ? { data, error: null } : { data: null, error: { status: 404 } };
        },
        upload: async (path: string, blob: Blob) => {
          fakeSyncState.uploadAttempts.push(path);
          if (fakeSyncState.uploadedPaths.has(path)) {
            return { error: { message: "The resource already exists", status: fakeSyncState.duplicateStatus, statusCode: "409" } };
          }
          fakeSyncState.uploadedPaths.set(path, blob.slice(0, blob.size, blob.type));
          if (fakeSyncState.loseUploadResponse && !fakeSyncState.uploadResponseLost) {
            fakeSyncState.uploadResponseLost = true;
            return { error: { message: "Network timeout" } };
          }
          return { error: null };
        },
      }),
    },
    functions: {
      invoke: async (name: string, options: { body: { capture: Record<string, unknown>; evidence_sha256: string } }) => {
        expect(name).toBe("mizan-subscriber-capture");
        const { capture, evidence_sha256 } = options.body;
        const captureId = String(capture.capture_id);
        fakeSyncState.rpcCalls.push(captureId);
        fakeSyncState.readingDates.push(capture.reading_date);
        if (fakeSyncState.rpcStatus && !(fakeSyncState.refreshes && fakeSyncState.recoverAfterRefresh)) {
          return { data: null, error: { context: Response.json({ error: "test RPC rejection" }, { status: fakeSyncState.rpcStatus }) } };
        }
        let row = fakeSyncState.serverRows.get(captureId);
        if (!row) {
          row = { id: "00000000-0000-4000-8000-" + String(fakeSyncState.serverRows.size + 1).padStart(12, "0"), client_capture_id: captureId };
          fakeSyncState.serverRows.set(captureId, row);
          if (fakeSyncState.loseRpcResponse && !fakeSyncState.rpcResponseLost) {
            fakeSyncState.rpcResponseLost = true;
            return { data: null, error: { message: "request timed out" } };
          }
        }
        return {
          data: { ...capture, status: "accepted", reading_id: row.id, evidence_sha256: fakeSyncState.substituteReceiptDigest ? "0".repeat(64) : evidence_sha256 },
          error: null,
        };
      },
    },
  }),
}));

const syncModulePromise = import("./mirrorSync");

function resetFakeSync(mode: "rpc-timeout" | "upload-timeout" | "definitive-rejection") {
  Object.defineProperty(globalThis, "navigator", { configurable: true, value: { onLine: true } });
  const clientId = "stable-capture-id";
  fakeSyncState.queue = [{
    clientId,
    ownerUserId: "owner-1",
    customerId: "customer-1",
    meterId: "meter-1",
    meterNumber: "M-1",
    meterSerialNumber: "SERIAL-1",
    projectId: "project-1",
    current: 123,
    readingDate: "2026-10-18T10:00:00.000Z",
    readingSource: "OCR",
    aiExtractedValue: 123,
    aiConfidence: 95,
    aiModel: "test-model",
    detectedMeterSerialNumber: "SERIAL-1",
    hasPhoto: true,
    photoType: "image/jpeg",
    status: "pending",
    attempts: 0,
    createdAt: "2026-10-18T10:00:00.000Z",
  }];
  fakeSyncState.blobs = new Map([[clientId, new Blob(["meter evidence"], { type: "image/jpeg" })]]);
  fakeSyncState.uploadedPaths = new Map();
  fakeSyncState.downloads = [];
  fakeSyncState.duplicateStatus = undefined;
  fakeSyncState.uploadAttempts = [];
  fakeSyncState.serverRows = new Map();
  fakeSyncState.rpcCalls = [];
  fakeSyncState.readingDates = [];
  fakeSyncState.uploadResponseLost = false;
  fakeSyncState.rpcResponseLost = false;
  fakeSyncState.loseUploadResponse = mode === "upload-timeout";
  fakeSyncState.loseRpcResponse = mode === "rpc-timeout";
  fakeSyncState.rpcStatus = mode === "definitive-rejection" ? 400 : null;
  fakeSyncState.refreshes = 0;
  fakeSyncState.refreshFails = false;
  fakeSyncState.recoverAfterRefresh = false;
}

function section(source: string, startMarker: string, endMarker: string) {
  const start = source.indexOf(startMarker);
  const end = source.indexOf(endMarker, start);
  if (start < 0 || end < 0) throw new Error(`Source contract markers not found: ${startMarker} / ${endMarker}`);
  return source.slice(start, end);
}

describe("meter reading lifecycle contracts", () => {
  test("a December photo saved and synced in January keeps its original reading date", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = null;
    fakeSyncState.queue = [];
    fakeSyncState.blobs.clear();
    const { addPendingReading, syncPendingReadings } = await syncModulePromise;
    const instant = "2026-12-31T20:59:59.000Z";
    const capturedAt = Date.parse(instant);
    try {
      setSystemTime(new Date("2026-12-31T21:00:02.000Z"));
      const photo = meterPhoto(new Blob(["frame"], { type: "image/jpeg" }), "meter.jpg", capturedAt);
      const input = {
        customerId: "customer-1", meterId: "meter-1", meterNumber: "M-1", meterSerialNumber: "SERIAL-1",
        projectId: "project-1", current: 123, readingSource: "OCR" as const, readingDate: meterPhotoInstant(photo),
        detectedMeterSerialNumber: "SERIAL-1", aiExtractedValue: 123, aiConfidence: 95, aiModel: "local-ocr",
      };
      const queued = await addPendingReading(input, photo, "owner-1");
      expect(queued.readingDate).toBe(instant);
      expect(formatDate(queued.readingDate)).toBe("2026-12-31");
      expect(formatDate(queued.createdAt)).toBe("2027-01-01");
      await expect(addPendingReading({ ...input, readingDate: "2026-12-30T21:00:00Z" }, photo, "owner-1"))
        .rejects.toThrow("READING_ALREADY_QUEUED_FOR_DATE");
      setSystemTime(new Date("2027-01-01T09:00:00Z"));
      expect(await syncPendingReadings(true)).toEqual({ synced: 1, failed: 0 });
      expect(fakeSyncState.readingDates).toEqual([instant]);
      expect(formatDate(String(fakeSyncState.queue[0].syncedAt))).toBe("2027-01-01");
      expect(fakeSyncState.queue[0].readingDate).toBe(instant);
    } finally {
      setSystemTime();
    }
  });

  test("concurrent callers share one in-memory sync when Web Locks are unavailable", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = null;
    const { syncPendingReadings } = await syncModulePromise;
    const results = await Promise.all([syncPendingReadings(), syncPendingReadings(true)]);
    expect(results).toEqual([{ synced: 1, failed: 0 }, { synced: 0, failed: 0 }]);
    expect(fakeSyncState.uploadAttempts).toHaveLength(1);
    expect(fakeSyncState.rpcCalls).toEqual(["stable-capture-id"]);
  });

  test("shared storage requires a lock and a rejected owner lock never falls back to an unlocked sync", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = null;
    const { syncPendingReadings } = await syncModulePromise;
    const original = Object.getOwnPropertyDescriptor(globalThis, "indexedDB");
    try {
      Object.defineProperty(globalThis, "indexedDB", { configurable: true, value: {} });
      await expect(syncPendingReadings(true)).rejects.toThrow("MIZAN_METER_SYNC_LOCK_UNAVAILABLE");
      const request = mock(async (_name: string) => { throw new Error("LOCK_DENIED"); });
      Object.defineProperty(globalThis, "navigator", { configurable: true, value: { onLine: true, locks: { request } } });
      await expect(syncPendingReadings(true)).rejects.toThrow("LOCK_DENIED");
      expect(request.mock.calls[0]?.[0]).toBe("mizan-meter-sync:owner-1");
      expect(fakeSyncState.uploadAttempts).toEqual([]);
      expect(fakeSyncState.rpcCalls).toEqual([]);
      expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);
      expect(fakeSyncState.queue[0]?.status).toBe("pending");
    } finally {
      if (original) Object.defineProperty(globalThis, "indexedDB", original);
      else Reflect.deleteProperty(globalThis, "indexedDB");
    }
  });

  test("HTTP 400 wrapping storage 409 compares bytes and preserves conflicting evidence without RPC", async () => {
    resetFakeSync("upload-timeout");
    const { syncPendingReadings } = await syncModulePromise;
    expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 1 });
    const path = fakeSyncState.uploadAttempts[0];
    const local = fakeSyncState.blobs.get("stable-capture-id");
    fakeSyncState.uploadedPaths.set(path, new Blob(["other evidence"], { type: "image/jpeg" }));
    fakeSyncState.duplicateStatus = 400;
    expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 1 });
    expect(fakeSyncState.downloads).toEqual([path]);
    expect(fakeSyncState.queue[0]).toMatchObject({ status: "conflict", evidenceState: "conflict_requires_review" });
    expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 0 });
    expect(fakeSyncState.blobs.get("stable-capture-id")).toBe(local);
    expect(await fakeSyncState.uploadedPaths.get(path)?.text()).toBe("other evidence");
    expect(fakeSyncState.rpcCalls).toEqual([]);
  });

  test("commit followed by RPC timeout retries the same capture without deleting evidence early", async () => {
    resetFakeSync("rpc-timeout");
    const { syncPendingReadings } = await syncModulePromise;
    const first = await syncPendingReadings(true);
    expect(first.failed).toBe(1);
    expect(fakeSyncState.queue[0]?.status).toBe("failed");
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);
    expect(fakeSyncState.serverRows.size).toBe(1);

    const second = await syncPendingReadings(true);
    expect(second.synced).toBe(1);
    expect(fakeSyncState.serverRows.size).toBe(1);
    expect(fakeSyncState.rpcCalls).toEqual(["stable-capture-id", "stable-capture-id"]);
    expect(fakeSyncState.uploadedPaths.size).toBe(1);
    expect(fakeSyncState.queue[0]?.status).toBe("synced");
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(false);
  });

  test("a receipt for different evidence cannot acknowledge the queue or delete the photo", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = null;
    fakeSyncState.substituteReceiptDigest = true;
    try {
      const { syncPendingReadings } = await syncModulePromise;
      expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 1 });
      expect(fakeSyncState.queue[0]?.status).toBe("failed");
      expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);
    } finally {
      fakeSyncState.substituteReceiptDigest = false;
    }
  });

  test("definitive business rejection retains local evidence for controlled recovery", async () => {
    resetFakeSync("definitive-rejection");
    const { syncPendingReadings } = await syncModulePromise;
    const first = await syncPendingReadings(true);
    expect(first.failed).toBe(1);
    expect(fakeSyncState.serverRows.size).toBe(0);
    expect(fakeSyncState.queue[0]?.status).toBe("rejected");
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);

    fakeSyncState.rpcStatus = null;
    expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 0 });
    expect(fakeSyncState.rpcCalls).toEqual(["stable-capture-id"]);
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);
  });

  test("a 409 RPC response persists the original scope and never replays on reconnect or forced sync", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = 409;
    const { syncPendingReadings } = await syncModulePromise;
    expect(await syncPendingReadings(true)).toEqual({ synced: 0, failed: 1 });
    expect(fakeSyncState.queue[0]).toMatchObject({
      owner_user_id: "owner-1", project_id: "project-1", client_capture_id: "stable-capture-id",
      status: "rejected", lifecycle: "rejected_durable", retry_count: 1, error_class: "permanent_rejection",
    });
    fakeSyncState.rpcStatus = null;
    await syncPendingReadings();
    await syncPendingReadings(true);
    expect(fakeSyncState.rpcCalls).toEqual(["stable-capture-id"]);
  });

  test("permanent failures reject and temporary failures retry", async () => {
    const { classifyError } = await syncModulePromise;
    for (const error of [new Error("violates row-level security"), { status: 403 }, { statusCode: "400" },
      { status: 422 }, "access denied", "permission denied", "invalid meter reading"]) {
      expect(classifyError(error)).toBe("rejected");
    }
    for (const error of [{ status: 500 }, { statusCode: "401" }, "Network error", "fetch failed"]) {
      expect(classifyError(error)).toBe("retryable");
    }
  });

  test("the fifth retryable failure is terminal even during manual retry", async () => {
    resetFakeSync("definitive-rejection");
    fakeSyncState.rpcStatus = 500;
    const { syncPendingReadings } = await syncModulePromise;
    for (let attempt = 1; attempt <= 5; attempt++) {
      await syncPendingReadings(true);
      expect(fakeSyncState.queue[0]).toMatchObject({ status: attempt < 5 ? "failed" : "rejected", attempts: attempt });
    }
    await syncPendingReadings(true);
    expect(fakeSyncState.rpcCalls).toHaveLength(5);
  });

  test("invalid stored evidence rejects before upload or RPC", async () => {
    const { syncPendingReadings } = await syncModulePromise;
    resetFakeSync("definitive-rejection");
    fakeSyncState.blobs.set("stable-capture-id", new Blob(["bad"], { type: "image/jpg" }));
    await syncPendingReadings(true);
    expect(fakeSyncState.queue[0]?.status).toBe("rejected");
    expect(fakeSyncState.uploadAttempts).toEqual([]);
    expect(fakeSyncState.rpcCalls).toEqual([]);

  });

  test("401 refreshes once, then either synchronizes or rejects", async () => {
    const { syncPendingReadings } = await syncModulePromise;
    for (const outcome of ["success", "repeated-401", "refresh-failed"]) {
      resetFakeSync("definitive-rejection");
      fakeSyncState.rpcStatus = 401;
      fakeSyncState.recoverAfterRefresh = outcome === "success";
      fakeSyncState.refreshFails = outcome === "refresh-failed";
      await syncPendingReadings(true);
      expect(fakeSyncState.refreshes).toBe(1);
      expect(fakeSyncState.rpcCalls).toHaveLength(outcome === "refresh-failed" ? 1 : 2);
      expect(fakeSyncState.queue[0]?.status).toBe(outcome === "success" ? "synced" : "rejected");
    }
  });

  test("evidence accepts only nonempty JPEG, PNG, or WebP up to 10 MiB", () => {
    const atLimit = new Uint8Array(EVIDENCE_IMAGE_MAX_BYTES);
    for (const type of ["image/jpeg", "image/png", "image/webp"]) {
      expect(validateEvidenceImage(new Blob([atLimit], { type })).valid).toBe(true);
    }
    expect(validateEvidenceImage(new Blob([atLimit, "x"], { type: "image/jpeg" })).valid).toBe(false);
    expect(validateEvidenceImage(new Blob(["x"], { type: "image/jpg" })).valid).toBe(false);
    expect(validateEvidenceImage(new Blob([], { type: "image/png" })).valid).toBe(false);
  });

  test("lost upload response retries the same object path before recording once", async () => {
    resetFakeSync("upload-timeout");
    const { syncPendingReadings } = await syncModulePromise;
    const first = await syncPendingReadings(true);
    expect(first.failed).toBe(1);
    expect(fakeSyncState.rpcCalls).toEqual([]);
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(true);

    const second = await syncPendingReadings(true);
    expect(second.synced).toBe(1);
    expect(fakeSyncState.uploadedPaths.size).toBe(1);
    expect(fakeSyncState.uploadAttempts).toHaveLength(2);
    expect(fakeSyncState.uploadAttempts[0]).toBe(fakeSyncState.uploadAttempts[1]);
    expect(fakeSyncState.downloads).toEqual([fakeSyncState.uploadAttempts[0]]);
    expect(fakeSyncState.queue[0]?.evidenceState).toBe("matched");
    expect(fakeSyncState.serverRows.size).toBe(1);
    expect(fakeSyncState.rpcCalls).toEqual(["stable-capture-id"]);
    expect(fakeSyncState.queue[0]?.status).toBe("synced");
    expect(fakeSyncState.blobs.has("stable-capture-id")).toBe(false);
  });

  test("IndexedDB writes resolve only after the transaction commits", async () => {
    const source = await readOfflineDbSource();
    const implementation = section(source, "function tx<T>", "export async function idbGet<T>");
    expect(implementation).toContain("transaction.oncomplete=()=>");
    expect(implementation).toContain("resolve(result)");
    expect(implementation).not.toContain("request.onsuccess=()=>resolve(request.result)");
  });

  test("IndexedDB queue read errors are not converted into an empty queue", async () => {
    const source = await readOfflineDbSource();
    const implementation = section(source, "export async function idbGetAll", "/** الكتابة الحرجة");
    expect(implementation).toContain("idbGetAll<T>(store:string):Promise<T[]>{return");
    expect(implementation).not.toContain("catch");
  });

  test("readings page exposes local queue status and manual retry", async () => {
    const source = await readPageSource();
    expect(source).toContain("subscribeToMeterQueue");
    expect(source).toContain("queueReadError");
    expect(source).toContain("syncPendingReadings(true)");
    expect(source).toContain("بانتظار المزامنة");
  });

  test("readings page releases the meter sync scheduler on unmount and identity change", async () => {
    const page = await readPageSource();
    const schedulerCall = page.indexOf("return startMeterReadingSync();");
    const effectStart = page.lastIndexOf("useEffect(() => {", schedulerCall);
    const effectEnd = page.indexOf("}, [user?.id]);", effectStart);
    expect(effectStart).toBeGreaterThanOrEqual(0);
    expect(effectEnd).toBeGreaterThan(effectStart);
    const syncSource = await readSyncSource();
    const scheduler = section(syncSource, "export function startMeterReadingSync()", "export function subscribeToMeterQueue");
    expect(scheduler).toContain('window.removeEventListener("online", retryOnReconnect);');
    expect(scheduler).toContain('window.removeEventListener("focus", retryWithBackoff);');
    expect(scheduler).toContain("window.clearInterval(timer);");
  });

  test("network reconnection retries immediately while focus and interval retries respect backoff", async () => {
    const source = await Bun.file(new URL("./mirrorSync.ts", import.meta.url)).text();
    expect(source).toContain("const retryOnReconnect = () => retry(true);");
    expect(source).toContain("const retryWithBackoff = () => retry();");
    expect(source).toContain('window.addEventListener("online", retryOnReconnect);');
    expect(source).toContain('window.addEventListener("focus", retryWithBackoff);');
    expect(source).toContain("window.setInterval(retryWithBackoff, 60_000);");
  });

  test("identity mismatch has an explicit Arabic user-facing message", () => {
    expect(verificationFailureMessage("IDENTITY_FAILED")).toContain("رقم العداد غير مطابق");
  });

  test("capture clears stale OCR fields before recognition and rejects ambiguous or mismatched identity", async () => {
    const source = await readPageSource();
    const capture = section(source, "const handleCapture = async", "const save = async");
    const empty = section(source, "const emptyReadingForm =", "// Catalog grants");
    expect(empty).toContain("reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: ''");
    const reset = section(source, "const clearCapture =", "useLayoutEffect(() =>");
    expect(reset).toContain("captureGeneration.current += 1");
    expect(reset).toContain("setCapturedPhoto(null)");
    expect(reset).toContain("...emptyReadingForm");
    expect(reset).toContain("setOcrFailed(false)");
    expect(reset).toContain("setOcrProcessing(false)");
    const clearOldResult = capture.indexOf("generation: clearCapture(true)");
    const runOcr = capture.indexOf("recognizeMeterImage(file");
    expect(clearOldResult).toBeGreaterThanOrEqual(0);
    expect(runOcr).toBeGreaterThan(clearOldResult);
    expect(capture).toContain("if (result.readingAmbiguous || result.readingValue == null)");
    expect(capture).toContain("if (!result.meterNumberMatch)");
    expect(capture).toContain("setFormError(toArabicError(err))");
    expect(capture).toContain("finally");
    expect(capture).toContain("setOcrProcessing(false)");
  });

  test("the capture and save handlers guard the role and manual exception before persistence", async () => {
    const source = await readPageSource();
    expect(source).toContain("const canCapture = role === 'meter_reader'");
    const capture = section(source, "const handleCapture = async", "const save = async");
    const guard = section(capture, "if (!canCapture || !selectedMeter || !projectId || !userId || activeCaptureContext.current !== captureContext)", "const binding =");
    expect(guard).toContain("return;");
    expect(capture.indexOf(guard)).toBeLessThan(capture.indexOf("recognizeMeterImage(file"));
    const save = section(source, "const save = async", "const reviewReading = async");
    expect(save).toContain("if (!canCapture || (manualEntry && !canException)");
    expect(save.indexOf("if (!canCapture")).toBeLessThan(save.indexOf("await addPendingReading"));
  });

  test("save validates photo, value, confidence, identity, and monotonic reading before persistence", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    const setSaving = save.indexOf("setSaving(true)");
    const lastValidation = save.indexOf("if (value < selectedMeter.last_reading)");
    expect(save).toContain("if (alreadyReadToday)");
    expect(save).toContain("if (!capturedPhoto || !isCurrentCapture(capturedPhoto))");
    expect(save.indexOf("if (!capturedPhoto || !isCurrentCapture(capturedPhoto))")).toBeLessThan(setSaving);
    expect(save).toContain("if (!Number.isFinite(value) || value < 0)");
    expect(save).toContain("if (!Number.isFinite(confidence) || confidence < 70)");
    expect(save).toContain("if (!form.detected_meter_serial)");
    expect(lastValidation).toBeGreaterThanOrEqual(0);
    expect(setSaving).toBeGreaterThan(lastValidation);
  });

  test("offline save queues the reading with the captured photo and identity evidence", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    expect(save).toContain("if (!navigator.onLine)");
    expect(save).toContain("await addPendingReading({");
    expect(save).toContain("readingSource: manualEntry ? 'MANUAL' : 'OCR'");
    expect(save).toContain("detectedMeterSerialNumber: manualEntry ? null : form.detected_meter_serial");
    expect(save).toContain("}, capturedPhoto.file, user.id);");
    const syncSource = await readSyncSource();
    expect(syncSource).toContain("expectedOwnerUserId?: string");
    expect(syncSource).toContain("if (expectedOwnerUserId && ownerUserId !== expectedOwnerUserId)");
  });

  test("OCR failure preserves the captured photo and offers a permission-gated manual fallback", async () => {
    const source = await readPageSource();
    const capture = section(source, "const handleCapture = async", "const save = async");
    const save = section(source, "const save = async", "const reviewReading = async");
    expect(capture).toContain("setCapturedPhoto({ ...binding, file })");
    expect(capture.indexOf("setCapturedPhoto({ ...binding, file })")).toBeLessThan(capture.indexOf("recognizeMeterImage(file"));
    const failure = section(capture, "} catch (err)", "} finally");
    expect(failure).toContain("if (!isCurrentCapture(binding)) return;");
    expect(failure).not.toContain("setCapturedPhoto(null)");
    expect(failure).not.toContain("clearCapture(");
    expect(source).toContain("canException && ((ocrFailed && capturedPhoto && !manualEntry)");
    expect(capture).toContain("setOcrFailed(true)");
    expect(source).toContain("ocrFailed && capturedPhoto && !manualEntry");
    expect(source).toContain("الانتقال إلى الإدخال اليدوي الاستثنائي");
    expect(source).toContain("يتحقق الخادم من الصلاحية قبل التسجيل");
    expect(save).toContain("if (manualEntry)");
    expect(save).toContain("الإدخال اليدوي الاستثنائي يتطلب توثيق سبب الإدخال");
    expect(save).toContain("readingSource: manualEntry ? 'MANUAL' : 'OCR'");
    expect(save).toContain("notes: form.notes || null");
    expect(save).toContain("}, capturedPhoto.file, user.id);");
    const syncSource = await readSyncSource();
    expect(syncSource).toContain("expectedOwnerUserId?: string");
    expect(syncSource).toContain("if (expectedOwnerUserId && ownerUserId !== expectedOwnerUserId)");
    expect(save).toContain("if (value < selectedMeter.last_reading)");
  });

  test("online and offline captures persist one local queue item before any network sync", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    const persist = save.indexOf("await addPendingReading({");
    const sync = save.indexOf("await syncPendingReadings(true)");
    expect(persist).toBeGreaterThanOrEqual(0);
    expect(sync).toBeGreaterThan(persist);
    expect(save).toContain("const queued = await addPendingReading({");
    expect(save).toContain("if (!navigator.onLine)");
    expect(save).toContain("find((item) => item.clientId === queued.clientId)");
    expect(save).not.toContain("supabase.rpc('mrx_capture_meter_reading'");
    expect(save).not.toContain("supabase.storage.from('meter-readings').upload");
    expect(save).not.toContain("supabase.storage.from('meter-readings').remove");
  });

  test("retry reuses the durable queue id for evidence path and governed capture RPC", async () => {
    const source = await readSyncSource();
    const upload = section(source, "async function uploadEvidence", "async function sendReading");
    const sendReading = section(source, "async function sendReading", "async function syncOne");
    expect(upload).toContain('item.projectId + "/" + item.meterId + "/" + item.clientId + "." + ext');
    expect(upload).toContain("upload(path, blob");
    expect(upload).toContain('if (errorStatus(error) !== 409 && !("statusCode" in error && String(error.statusCode) === "409")) throw error;');
    expect(upload).toContain("await verifyExistingEvidence(item, blob, client, ownerUserId, path)");
    expect(sendReading).toContain("capture_id: item.clientId");
    expect(sendReading).toContain('client.functions.invoke("mizan-subscriber-capture"');
    expect(sendReading).toContain("data.evidence_sha256 !== evidenceSha256");
    expect(sendReading).not.toContain("supabase.storage.from('meter-readings').remove");
  });

  test("server and timeout errors are classified separately", () => {
    expect(classifyVerificationError(new Error("server error"))).toBe("SERVER_ERROR");
    expect(classifyVerificationError(new Error("request timed out"))).toBe("TIMEOUT");
  });
});
