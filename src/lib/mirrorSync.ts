import { getYemenBusinessDate, reportInstant } from "./report-utils";
import { captureFailure, canReplayCapture, type CaptureMetadata } from "./reading-governance";
import { createClient } from "@supabase/supabase-js";
import { supabase } from "@/lib/supabase";
import { validateEvidenceImage } from "./evidenceValidation";
import { idbAddQueue, idbAddQueueWithPhoto, idbDeleteQueuePhotoIfOwned, idbGetAllOwnedQueue, idbGetStrict, idbPutQueueIfOwned, requestPersistentStorage, STORE_BLOBS } from "./mirrorOfflineDb";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;
type UserBoundClient = ReturnType<typeof createClient<any, "public">>;

export type QueueStatus = "pending" | "syncing" | "synced" | "failed" | "rejected" | "conflict";

type EvidenceCheck = {
  action: "verify_storage_409";
  result: "matched" | "conflict_requires_review" | "unresolved";
  timestamp: string;
  capture_id: string;
  project_id: string;
  user_id: string;
  path: string;
  localSha256?: string;
  remoteSha256?: string;
};

export interface PendingReading extends Partial<CaptureMetadata> {
  clientId: string;
  /** Immutable local ownership binding. Missing only on pre-upgrade legacy rows. */
  ownerUserId?: string;
  customerId: string;
  meterId: string;
  meterNumber: string;
  meterSerialNumber: string;
  meterRevision?: string;
  customerRevision?: string;
  projectId: string;
  current: number;
  readingDate: string;
  latitude?: number | null;
  longitude?: number | null;
  accuracy?: number | null;
  readingSource: "OCR" | "MANUAL";
  aiExtractedValue?: number | null;
  aiConfidence?: number | null;
  aiModel?: string | null;
  detectedMeterSerialNumber?: string | null;
  notes?: string | null;
  hasPhoto: boolean;
  photoType?: string;
  status: QueueStatus;
  attempts: number;
  createdAt: string;
  lastError?: string;
  conflictReason?: "READING_DECREASE_REQUIRES_EXCEPTION";
  /** Owner-bound audit trail. Never persist response bodies, URLs with credentials or image bytes here. */
  evidenceChecks?: EvidenceCheck[];
  evidenceState?: EvidenceCheck["result"];
  lastAttemptAt?: string;
  syncedAt?: string;
}

const EVENT = "mizan-mrx-queue-updated";
let syncing = false;

function notify() {
  if (typeof window !== "undefined") window.dispatchEvent(new Event(EVENT));
}

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (typeof error === "object" && error !== null && "message" in error) {
    const message = (error as { message?: unknown }).message;
    if (typeof message === "string" && message.trim()) return message;
  }
  return String(error);
}


// Durable queue diagnostics accept only fixed labels, never a response body.
const safeQueueErrors = new Set([
  "READING_DECREASE_REQUIRES_EXCEPTION",
  "READING_ALREADY_EXISTS_FOR_DATE",
  "READING_ALREADY_QUEUED_FOR_DATE",
  "METER_NOT_ACTIVE",
  "METER_IDENTITY_MISMATCH",
  "READING_MUST_MATCH_OCR",
  "OCR_METER_IDENTITY_EVIDENCE_MISSING",
  "MANUAL_EXCEPTION_REASON_REQUIRED",
  "OWNER_MISMATCH",
  "MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH",
  "MIZAN_AUTHENTICATED_USER_REQUIRED",
  "صورة القراءة غير موجودة محلياً",
  "صورة العداد فارغة. أعد التصوير.",
  "اختر صورة بتنسيق JPEG أو PNG أو WebP.",
  "حجم الصورة يتجاوز 10 ميغابايت. خفّض دقة التصوير ثم أعد المحاولة.",
]);

function queueErrorLabel(error: unknown, message: string, conflict: boolean): string {
  if (conflict) return "READING_DECREASE_REQUIRES_EXCEPTION";
  const label = message.trim();
  if (safeQueueErrors.has(label)) return label;
  const code = label.match(/^[A-Z][A-Z_]+(?=$|[\s:;,.])/u)?.[0];
  if (code && safeQueueErrors.has(code)) return code;
  const status = errorStatus(error);
  if (status === 401 || label === "SESSION_REFRESH_FAILED") return "MIZAN_AUTHENTICATED_USER_REQUIRED";
  if (status === 403) return "403";
  if (/failed to fetch|networkerror|network error|load failed/i.test(label)) return "network error";
  return "SYNC_FAILED";
}

const MAX_ATTEMPTS = 5;

function errorStatus(error: unknown): number | undefined {
  if (typeof error !== "object" || error === null) return;
  const { status, statusCode } = error as { status?: unknown; statusCode?: unknown };
  for (const value of [status, statusCode]) {
    if ((typeof value === "string" && /^\d{3}$/.test(value)) || typeof value === "number") {
      const code = Number(value);
      if (code >= 100 && code <= 599) return code;
    }
  }
}

class RejectedReading extends Error {}

export function classifyError(error: unknown): "retryable" | "rejected" {
  if (error instanceof RejectedReading) return "rejected";
  const status = errorStatus(error);
  if (status === 401) return "retryable";
  return captureFailure(errorMessage(error), status) === "permanent_rejection" ? "rejected" : "retryable";
}

// Derive the persisted envelope for legacy rows without ever inferring an owner from the session.
function envelope(item: PendingReading): CaptureMetadata {
  const terminal = item.status === "rejected" || item.status === "conflict";
  const errorClass = item.error_class ?? (item.lastError ? captureFailure(item.lastError) : null);
  return {
    client_capture_id: item.client_capture_id ?? item.clientId,
    owner_user_id: item.owner_user_id ?? item.ownerUserId ?? "",
    project_id: item.project_id ?? item.projectId,
    retry_count: item.attempts,
    error_class: errorClass,
    lifecycle: terminal || errorClass === "permanent_rejection" ? "rejected_durable" :
      item.lifecycle ?? (item.status === "synced" ? "synced" : "pending"),
  };
}

async function currentSessionUserId(): Promise<string> {
  const { data, error } = await supabase.auth.getSession();
  if (error) throw error;
  const userId = data.session?.user?.id;
  if (!userId) throw new Error("MIZAN_AUTHENTICATED_USER_REQUIRED");
  return userId;
}

/** Pin network operations to the token that owns this offline capture. */
async function createUserBoundClient(ownerUserId: string): Promise<UserBoundClient> {
  const { data, error } = await supabase.auth.getSession();
  if (error) throw error;
  const session = data.session;
  if (!session?.access_token || session.user.id !== ownerUserId) {
    throw new RejectedReading("OWNER_MISMATCH");
  }
  const client = createClient<any, "public">(supabaseUrl, supabaseAnonKey, {
    accessToken: async () => session.access_token,
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  const { data: verified, error: verifyError } = await supabase.auth.getUser(session.access_token);
  if (verifyError) throw verifyError;
  if (verified.user?.id !== ownerUserId) throw new RejectedReading("OWNER_MISMATCH");
  return client;
}

async function assertCurrentSessionOwner(ownerUserId: string): Promise<void> {
  if (await currentSessionUserId() !== ownerUserId) {
    throw new RejectedReading("OWNER_MISMATCH");
  }
}

export async function addPendingReading(
  input: Omit<PendingReading, keyof CaptureMetadata | "evidenceChecks" | "evidenceState" | "clientId" | "ownerUserId" | "status" | "attempts" | "createdAt" | "hasPhoto">,
  photo: Blob | null,
  expectedOwnerUserId?: string
) {
  if (!input.projectId || !input.meterId || !input.customerId) throw new Error("بيانات العداد أو المشروع غير مكتملة");
  if (photo) {
    const validation = validateEvidenceImage(photo);
    if (!validation.valid) throw new RejectedReading(validation.error);
  }
  const ownerUserId = await currentSessionUserId();
  if (expectedOwnerUserId && ownerUserId !== expectedOwnerUserId) throw new RejectedReading("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
  const persisted = await requestPersistentStorage();
  if (!persisted) {
    console.warn("Persistent storage was not granted; locally queued readings remain subject to browser eviction.");
  }
  await assertCurrentSessionOwner(ownerUserId);
  const businessDate = getYemenBusinessDate(new Date(reportInstant(input.readingDate)));
  const duplicate = (await getPendingReadings()).find((queued) =>
    queued.meterId === input.meterId &&
    getYemenBusinessDate(new Date(reportInstant(queued.readingDate))) === businessDate &&
    queued.status !== "synced" && queued.status !== "rejected"
  );
  if (duplicate) throw new Error("READING_ALREADY_QUEUED_FOR_DATE");
  const item: PendingReading = {
    ...input,
    clientId: crypto.randomUUID(),
    ownerUserId,
    status: "pending",
    attempts: 0,
    createdAt: new Date().toISOString(),
    hasPhoto: !!photo,
    photoType: photo?.type,
  };
  await assertCurrentSessionOwner(ownerUserId);
  Object.assign(item, envelope(item));
  if (photo) await idbAddQueueWithPhoto(item as PendingReading & {ownerUserId:string}, photo);
  else await idbAddQueue(item as PendingReading & {ownerUserId:string});
  notify();
  return item;
}

export async function getPendingReadings(): Promise<PendingReading[]> {
  const ownerUserId = await currentSessionUserId();
  return (await idbGetAllOwnedQueue<PendingReading>(ownerUserId)).sort((a, b) => a.createdAt.localeCompare(b.createdAt));
}

async function sha256(blob: Blob) {
  const hash = await crypto.subtle.digest("SHA-256", await blob.arrayBuffer());
  return Array.from(new Uint8Array(hash), byte => byte.toString(16).padStart(2, "0")).join("");
}

class EvidenceNotVerified extends Error {
  constructor(readonly result: "conflict_requires_review" | "unresolved") {
    super(result);
  }
}

async function verifyExistingEvidence(
  item: PendingReading, blob: Blob, client: UserBoundClient, ownerUserId: string, path: string,
) {
  const check: EvidenceCheck = {
    action: "verify_storage_409", result: "unresolved", timestamp: new Date().toISOString(),
    capture_id: item.clientId, project_id: item.projectId, user_id: ownerUserId, path,
  };
  try {
    await assertCurrentSessionOwner(ownerUserId);
    check.localSha256 = await sha256(blob);
    const { data, error } = await client.storage.from("meter-readings").download(path);
    if (!error && data) {
      check.remoteSha256 = await sha256(data);
      check.result = check.localSha256 === check.remoteSha256 ? "matched" : "conflict_requires_review";
    }
  } catch {
    // Neither a read failure nor an unavailable digest proves the object is identical.
    check.result = "unresolved";
  }

  item.evidenceState = check.result;
  item.evidenceChecks = [...(item.evidenceChecks ?? []), check];
  if (check.result !== "matched") throw new EvidenceNotVerified(check.result);
  // Record the match before the RPC, including when its acknowledgement is lost.
  await idbPutQueueIfOwned({ ...item, status: "syncing", lifecycle: "syncing" }, ownerUserId);
}

async function uploadEvidence(item: PendingReading, blob: Blob, client: UserBoundClient, ownerUserId: string) {
  await assertCurrentSessionOwner(ownerUserId);
  const ext = blob.type.includes("png") ? "png" : blob.type.includes("webp") ? "webp" : "jpg";
  const path = item.projectId + "/" + item.meterId + "/" + item.clientId + "." + ext;
  const { error } = await client.storage.from("meter-readings").upload(path, blob, {
    contentType: blob.type || "image/jpeg",
    upsert: false,
  });
  if (error) {
    // Supabase may wrap a 409 Duplicate in an HTTP 400 response.
    if (errorStatus(error) !== 409 && !("statusCode" in error && String(error.statusCode) === "409")) throw error;
    await verifyExistingEvidence(item, blob, client, ownerUserId, path);
  } else {
    item.evidenceState = undefined;
  }
  return path;
}

async function sendReading(item: PendingReading, ownerUserId: string, blob: Blob | null) {
  if (!blob) throw new RejectedReading("CAPTURE_EVIDENCE_REQUIRED");
  const validation = validateEvidenceImage(blob);
  if (!validation.valid) throw new RejectedReading(validation.error);
  const client = await createUserBoundClient(ownerUserId);
  const imagePath = await uploadEvidence(item, blob, client, ownerUserId);
  const evidenceSha256 = await sha256(blob);
  await assertCurrentSessionOwner(ownerUserId);
  const { data, error } = await client.functions.invoke("mizan-subscriber-capture", {
    body: {
      evidence_sha256: evidenceSha256,
      capture: {
        capture_id: item.clientId,
        project_id: item.projectId,
        meter_id: item.meterId,
        customer_id: item.customerId,
        meter_revision: item.meterRevision ?? null,
        customer_revision: item.customerRevision ?? null,
        extension: imagePath.slice(imagePath.lastIndexOf(".") + 1),
        reading_value: item.current,
        reading_date: item.readingDate,
        reading_method: item.readingSource === "OCR" ? "photo" : "manual_exception",
        gps_lat: item.latitude ?? null,
        gps_lng: item.longitude ?? null,
        gps_accuracy: item.accuracy ?? null,
        ai_extracted_value: item.aiExtractedValue ?? null,
        ai_confidence: item.aiConfidence ?? null,
        ai_model: item.aiModel ?? null,
        notes: item.notes ?? null,
        detected_serial: item.detectedMeterSerialNumber ?? null,
      },
    },
  });
  if (error) {
    const response = error.context;
    if (!(response instanceof Response)) throw error;
    const body = await response.json().catch(() => null);
    throw { message: typeof body?.error === "string" ? body.error : error.message, status: response.status };
  }
  if (data?.status === "conflict_requires_review" && data.capture_id === item.clientId) {
    throw new EvidenceNotVerified("conflict_requires_review");
  }
  if (data?.status !== "accepted" || data.capture_id !== item.clientId ||
      data.project_id !== item.projectId || data.meter_id !== item.meterId ||
      data.customer_id !== item.customerId || data.evidence_sha256 !== evidenceSha256 ||
      typeof data.reading_id !== "string" || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(data.reading_id)) {
    throw new EvidenceNotVerified("unresolved");
  }
  await assertCurrentSessionOwner(ownerUserId);
}

async function syncOne(item: PendingReading, ownerUserId: string) {
  if (item.ownerUserId !== ownerUserId) throw new RejectedReading("OWNER_MISMATCH");
  if (item.attempts >= MAX_ATTEMPTS) throw new RejectedReading(item.lastError ?? "MAX_ATTEMPTS");
  const blob = item.hasPhoto ? await idbGetStrict<Blob>(STORE_BLOBS, item.clientId) : undefined;
  if ((item.hasPhoto || item.readingSource === "OCR") && !blob) {
    throw new RejectedReading("صورة القراءة غير موجودة محلياً");
  }
  if (item.readingSource === "OCR" && !item.detectedMeterSerialNumber?.trim()) {
    throw new RejectedReading("OCR_METER_IDENTITY_EVIDENCE_MISSING");
  }
  if (item.readingSource === "MANUAL" && !item.notes?.trim()) {
    throw new RejectedReading("MANUAL_EXCEPTION_REASON_REQUIRED");
  }
  // Validate old queue entries before binding a client or making a request.
  if (blob) {
    const validation = validateEvidenceImage(blob);
    if (!validation.valid) throw new RejectedReading(validation.error);
  }
  try {
    await sendReading(item, ownerUserId, blob ?? null);
  } catch (error) {
    if (errorStatus(error) !== 401) throw error;
    await assertCurrentSessionOwner(ownerUserId);
    try {
      const { data, error: refreshError } = await supabase.auth.refreshSession();
      if (refreshError || !data.session) throw new RejectedReading("SESSION_REFRESH_FAILED");
      if (data.session.user.id !== ownerUserId) throw new RejectedReading("OWNER_MISMATCH");
    } catch (refreshError) {
      if (refreshError instanceof RejectedReading) throw refreshError;
      throw new RejectedReading("SESSION_REFRESH_FAILED");
    }
    try {
      await sendReading(item, ownerUserId, blob ?? null);
    } catch (retryError) {
      if (errorStatus(retryError) === 401) throw new RejectedReading("SESSION_REFRESH_FAILED");
      throw retryError;
    }
  }
}

export async function syncPendingReadings(force = false) {
  if (syncing || globalThis.navigator?.onLine === false) return { synced: 0, failed: 0 };
  syncing = true;
  try {
    const ownerUserId = await currentSessionUserId();
    const sync = async () => {
      // A different session may have become active while waiting for another tab.
      await assertCurrentSessionOwner(ownerUserId);
      return syncOwnedQueue(ownerUserId, force);
    };
    const locks = globalThis.navigator?.locks;
    if (typeof locks?.request === "function") {
      return await locks.request("mizan-meter-sync:" + ownerUserId, sync);
    }
    // Never substitute a process-local lock for a browser or a shared IndexedDB queue.
    if (typeof window !== "undefined" || typeof location !== "undefined" || typeof indexedDB !== "undefined") {
      throw new Error("MIZAN_METER_SYNC_LOCK_UNAVAILABLE");
    }
    // An in-memory queue in a non-browser runtime is local to this module.
    // Await completion before releasing the single-flight guard in finally.
    return await sync();
  } finally {
    syncing = false;
    notify();
  }
}

async function syncOwnedQueue(ownerUserId: string, force: boolean) {
  let synced = 0, failed = 0;
  // Read only the captured session owner's rows; never rewrite a foreign queue record.
  for (const item of await idbGetAllOwnedQueue<PendingReading>(ownerUserId)) {
    if (item.evidenceState === "conflict_requires_review" || (item.evidenceState === "unresolved" && !force)) continue;
    const meta = envelope(item);
    if (item.ownerUserId !== ownerUserId || meta.client_capture_id !== item.clientId ||
        meta.owner_user_id !== ownerUserId || meta.project_id !== item.projectId || item.status === "synced") continue;
    if (!canReplayCapture(meta, ownerUserId, item.projectId)) {
      if (meta.lifecycle === "rejected_durable" && item.lifecycle !== "rejected_durable") {
        await idbPutQueueIfOwned({ ...item, ...meta, status: "rejected" }, ownerUserId);
      }
      continue;
    }
    if (!force && item.status === "failed" && item.lastAttemptAt) {
      const wait = Math.min(15 * 60_000, 30_000 * 2 ** Math.min(item.attempts, 5));
      if (Date.now() - Date.parse(item.lastAttemptAt) < wait) continue;
    }
    try {
      await idbPutQueueIfOwned({ ...item, ...meta, status: "syncing", lifecycle: "syncing" }, ownerUserId);
      await syncOne(item, ownerUserId);
      const completed: PendingReading = { ...item, ...meta, ownerUserId, lifecycle: "synced", error_class: null, status: "synced", syncedAt: new Date().toISOString(), lastError: undefined };
      await idbPutQueueIfOwned(completed, ownerUserId);
    } catch (error) {
      if (error instanceof EvidenceNotVerified) {
        const conflict = error.result === "conflict_requires_review";
        await idbPutQueueIfOwned({
          ...item, ...meta,
          status: conflict ? "conflict" : "failed",
          lifecycle: conflict ? "rejected_durable" : "pending",
          error_class: conflict ? "permanent_rejection" : "transient_network_error",
          lastAttemptAt: new Date().toISOString(),
          lastError: undefined,
        }, ownerUserId);
        failed++;
        continue;
      }
      const message = errorMessage(error);
      const conflictReason = message.includes("READING_DECREASE_REQUIRES_EXCEPTION")
        ? "READING_DECREASE_REQUIRES_EXCEPTION" as const
        : undefined;
      const attempts = Math.min(item.attempts + 1, MAX_ATTEMPTS);
      const permanent = classifyError(error) === "rejected";
      const rejected = permanent || attempts >= MAX_ATTEMPTS;
      await idbPutQueueIfOwned({
        ...item,
        ...meta,
        ownerUserId,
        retry_count: attempts,
        error_class: permanent ? "permanent_rejection" : "transient_network_error",
        lifecycle: rejected ? "rejected_durable" : "pending",
        status: rejected ? "rejected" : "failed",
        conflictReason,
        attempts,
        lastAttemptAt: new Date().toISOString(),
        lastError: queueErrorLabel(error, message, conflictReason !== undefined),
      }, ownerUserId);
      failed++;
      continue;
    }

    synced++;
    // The synced row has committed. Photo cleanup is independent of that result.
    if (item.hasPhoto) {
      try {
        await idbDeleteQueuePhotoIfOwned(item.clientId, ownerUserId);
      } catch {
        console.warn("Synced reading photo cleanup failed", { clientId: item.clientId });
      }
    }
  }
  return { synced, failed };
}

export function startMeterReadingSync() {
  if (typeof window === "undefined") return () => {};
  const retry = (force = false) => {
    if (navigator.onLine) void syncPendingReadings(force).catch(() => { /* The page subscription re-reads the queue and surfaces storage errors. */ });
  };
  // Resume queued work immediately after connectivity returns. Focus and periodic
  // retries respect the existing backoff to avoid repeatedly hammering a failing API.
  const retryOnReconnect = () => retry(true);
  const retryWithBackoff = () => retry();
  window.addEventListener("online", retryOnReconnect);
  window.addEventListener("focus", retryWithBackoff);
  const timer = window.setInterval(retryWithBackoff, 60_000);
  retryWithBackoff();
  return () => {
    window.removeEventListener("online", retryOnReconnect);
    window.removeEventListener("focus", retryWithBackoff);
    window.clearInterval(timer);
  };
}

export function subscribeToMeterQueue(onChange: () => void) {
  if (typeof window === "undefined") return () => {};
  window.addEventListener(EVENT, onChange);
  return () => window.removeEventListener(EVENT, onChange);
}
