import { supabase } from "@/lib/supabase";
import { idbDelete, idbGetAll, idbGetStrict, idbPut, idbPutQueueWithPhoto, requestPersistentStorage, STORE_BLOBS, STORE_QUEUE } from "./mirrorOfflineDb";

export type QueueStatus = "pending" | "syncing" | "synced" | "failed" | "conflict" | "identity_conflict";

export interface PendingReading {
  clientId: string;
  createdByUserId: string;
  customerId: string;
  meterId: string;
  meterNumber: string;
  meterSerialNumber: string;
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
  lastAttemptAt?: string;
  syncedAt?: string;
  serverReadingId?: string;
  serverStatus?: string;
  serverQualityReviewStatus?: string;
  serverConflictId?: string;
  serverConflictStatus?: string;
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

function validImage(blob: Blob) {
  if (!["image/jpeg", "image/jpg", "image/png", "image/webp"].includes(blob.type)) throw new Error("صيغة صورة العداد غير مدعومة");
  if (!blob.size || blob.size > 25 * 1024 * 1024) throw new Error("حجم صورة العداد غير صالح");
}

export async function addPendingReading(
  input: Omit<PendingReading, "clientId" | "status" | "attempts" | "createdAt" | "hasPhoto">,
  photo: Blob | null
) {
  if (!input.projectId || !input.meterId || !input.customerId) throw new Error("بيانات العداد أو المشروع غير مكتملة");
  if (!input.createdByUserId) throw new Error("CAPTURE_CREATOR_REQUIRED");
  if (photo) validImage(photo);
  await requestPersistentStorage();
  const businessDate = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Aden' }).format(new Date(input.readingDate));
  const duplicate = (await getPendingReadings()).find((queued) => queued.meterId === input.meterId && new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Aden' }).format(new Date(queued.readingDate)) === businessDate && queued.status !== 'synced');
  if (duplicate) throw new Error('READING_ALREADY_QUEUED_FOR_DATE');
  const item: PendingReading = {
    ...input,
    clientId: crypto.randomUUID(),
    status: "pending",
    attempts: 0,
    createdAt: new Date().toISOString(),
    hasPhoto: !!photo,
    photoType: photo?.type,
  };
  if (photo) await idbPutQueueWithPhoto(item, photo);
  else await idbPut(STORE_QUEUE, item);
  notify();
  return item;
}

export async function getPendingReadings() {
  return (await idbGetAll<PendingReading>(STORE_QUEUE)).sort((a, b) => a.createdAt.localeCompare(b.createdAt));
}

async function uploadEvidence(item: PendingReading, blob: Blob) {
  const ext = blob.type.includes("png") ? "png" : blob.type.includes("webp") ? "webp" : "jpg";
  const path = item.readingSource === "MANUAL"
    ? `${item.projectId}/${item.meterId}/exceptions/${item.clientId}.${ext}`
    : `${item.projectId}/${item.meterId}/${item.clientId}.${ext}`;
  const { error } = await supabase.storage.from("meter-readings").upload(path, blob, {
    contentType: blob.type || "image/jpeg",
    upsert: false,
  });
  // Supabase Storage JS 2.12.1 exposes the response body's statusCode on
  // StorageApiError. Only its explicit 409 conflict is safe to treat as an
  // already-uploaded object after an ambiguous upload response; message text
  // alone is not a reliable success signal.
  const isExistingObjectConflict =
    typeof error === "object" &&
    error !== null &&
    "statusCode" in error &&
    (error as { statusCode?: unknown }).statusCode === "409";
  if (error && !isExistingObjectConflict) throw error;
  return path;
}

async function syncOne(item: PendingReading) {
  let imagePath: string | null = null;
  const blob = item.hasPhoto ? await idbGetStrict<Blob>(STORE_BLOBS, item.clientId) : null;
  if (item.readingSource === "OCR" && !blob) throw new Error("صورة القراءة غير موجودة محلياً");
  if (blob) imagePath = await uploadEvidence(item, blob);

  if (item.readingSource === "OCR" && !item.detectedMeterSerialNumber?.trim()) {
    throw new Error("OCR_METER_IDENTITY_EVIDENCE_MISSING");
  }
  if (item.readingSource === "MANUAL" && !item.notes?.trim()) {
    throw new Error("MANUAL_EXCEPTION_REASON_REQUIRED");
  }

  const { data, error } = await supabase.rpc("mrx_capture_meter_reading", {
    p_meter_id: item.meterId,
    p_reading_value: item.current,
    p_capture_user_id: item.createdByUserId,
    p_reading_date: item.readingDate,
    p_reading_method: item.readingSource === "OCR" ? "photo" : "manual_exception",
    p_image_url: imagePath,
    p_gps_lat: item.latitude ?? null,
    p_gps_lng: item.longitude ?? null,
    p_gps_accuracy: item.accuracy ?? null,
    p_ai_extracted_value: item.aiExtractedValue ?? null,
    p_ai_confidence: item.aiConfidence ?? null,
    p_ai_model: item.aiModel ?? null,
    p_notes: item.notes ?? null,
    p_client_capture_id: item.clientId,
    p_detected_meter_number: item.detectedMeterSerialNumber ?? null,
  });
  if (error) {
    const message = error.message || String(error);
    if (message.includes('READING_DECREASE_REQUIRES_EXCEPTION')) {
      const { data: conflict, error: conflictError } = await supabase.rpc('mrx_register_meter_reading_conflict', {
        p_meter_id: item.meterId,
        p_reading_value: item.current,
        p_reading_date: item.readingDate,
        p_reading_method: item.readingSource === 'MANUAL' ? 'manual_exception' : 'photo',
        p_image_url: imagePath,
        p_notes: item.notes,
        p_client_capture_id: item.clientId,
        p_capture_user_id: item.createdByUserId,
      });
      if (conflictError) throw conflictError;
      return { kind: 'conflict', conflictId: conflict.id, status: conflict.status } as const;
    }
    throw error;
  }

  // A quality/exception capture can be durably accepted by the server while
  // remaining pending review; persist the server state before deleting local evidence.
  return { kind: 'reading', reading: data as { id?: string; status?: string; quality_review_status?: string } | null } as const;
}

export async function syncPendingReadings(force = false) {
  if (syncing || (typeof navigator !== "undefined" && !navigator.onLine)) return { synced: 0, failed: 0 };
  syncing = true;
  let synced = 0, failed = 0;
  try {
    const { data: authData, error: authError } = await supabase.auth.getUser();
    if (authError) throw authError;
    const currentUserId = authData.user?.id;
    if (!currentUserId) return { synced: 0, failed: 0 };

    for (const item of await getPendingReadings()) {
      // A business conflict is not a transient transport failure. Never resubmit it
      // automatically; preserve the capture and require an explicit review workflow.
      if (item.status === "synced" || item.status === "conflict") continue;
      if (!item.createdByUserId || item.createdByUserId !== currentUserId) {
        const lastError = !item.createdByUserId ? "CAPTURE_CREATOR_UNVERIFIED_LEGACY_QUEUE" : "CAPTURE_OWNER_MISMATCH";
        await idbPut(STORE_QUEUE, { ...item, status: "identity_conflict", lastError });
        failed++;
        continue;
      }
      if (!force && item.status === "failed" && item.lastAttemptAt) {
        const wait = Math.min(15 * 60_000, 30_000 * 2 ** Math.min(item.attempts, 5));
        if (Date.now() - Date.parse(item.lastAttemptAt) < wait) continue;
      }
      await idbPut(STORE_QUEUE, { ...item, status: "syncing" });
      try {
        const serverResult = await syncOne(item);
        if (serverResult.kind === 'conflict') {
          // The server has durably registered the conflict and retained its evidence path.
          // Keep the local image until the operational case is reviewed.
          await idbPut(STORE_QUEUE, {
            ...item,
            status: 'conflict',
            lastError: undefined,
            serverConflictId: serverResult.conflictId,
            serverConflictStatus: serverResult.status,
            conflictReason: 'READING_DECREASE_REQUIRES_EXCEPTION',
          });
          synced++;
          continue;
        }
        const serverReading = serverResult.reading;
        // Persist server acknowledgement and review state locally before deleting the only local photo copy.
        // If the queue write fails, the queued photo remains available for safe retry/recovery.
        await idbPut(STORE_QUEUE, {
          ...item,
          status: "synced",
          syncedAt: new Date().toISOString(),
          lastError: undefined,
          serverReadingId: serverReading?.id,
          serverStatus: serverReading?.status,
          serverQualityReviewStatus: serverReading?.quality_review_status,
        });
        if (item.hasPhoto) await idbDelete(STORE_BLOBS, item.clientId);
        synced++;
      } catch (error) {
        const lastError = errorMessage(error);
        const conflictReason = lastError.includes("READING_DECREASE_REQUIRES_EXCEPTION")
          ? "READING_DECREASE_REQUIRES_EXCEPTION" as const
          : undefined;
        await idbPut(STORE_QUEUE, {
          ...item,
          status: conflictReason ? "conflict" : "failed",
          conflictReason,
          attempts: item.attempts + 1,
          lastAttemptAt: new Date().toISOString(),
          lastError,
        });
        failed++;
      }
    }
  } finally {
    syncing = false;
    notify();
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
