import { createClient } from "@supabase/supabase-js";
import { supabase } from "@/lib/supabase";
import { idbAddQueue, idbAddQueueWithPhoto, idbDeleteQueuePhotoIfOwned, idbGetAllOwnedQueue, idbGetStrict, idbPutQueueIfOwned, requestPersistentStorage, STORE_BLOBS } from "./mirrorOfflineDb";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;
type UserBoundClient = ReturnType<typeof createClient<any, "public">>;

export type QueueStatus = "pending" | "syncing" | "synced" | "failed" | "conflict";

export interface PendingReading {
  clientId: string;
  /** Immutable local ownership binding. Missing only on pre-upgrade legacy rows. */
  ownerUserId?: string;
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
    throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
  }
  const client = createClient<any, "public">(supabaseUrl, supabaseAnonKey, {
    accessToken: async () => session.access_token,
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  const { data: verified, error: verifyError } = await supabase.auth.getUser(session.access_token);
  if (verifyError) throw verifyError;
  if (verified.user?.id !== ownerUserId) throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
  return client;
}

async function assertCurrentSessionOwner(ownerUserId: string): Promise<void> {
  if (await currentSessionUserId() !== ownerUserId) {
    throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
  }
}

function validImage(blob: Blob) {
  if (!["image/jpeg", "image/jpg", "image/png", "image/webp"].includes(blob.type)) throw new Error("صيغة صورة العداد غير مدعومة");
  if (!blob.size || blob.size > 25 * 1024 * 1024) throw new Error("حجم صورة العداد غير صالح");
}

export async function addPendingReading(
  input: Omit<PendingReading, "clientId" | "ownerUserId" | "status" | "attempts" | "createdAt" | "hasPhoto">,
  photo: Blob | null,
  expectedOwnerUserId?: string
) {
  if (!input.projectId || !input.meterId || !input.customerId) throw new Error("بيانات العداد أو المشروع غير مكتملة");
  if (photo) validImage(photo);
  const ownerUserId = await currentSessionUserId();
  if (expectedOwnerUserId && ownerUserId !== expectedOwnerUserId) throw new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH");
  await requestPersistentStorage();
  await assertCurrentSessionOwner(ownerUserId);
  const businessDate = new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Aden" }).format(new Date(input.readingDate));
  const duplicate = (await getPendingReadings()).find((queued) =>
    queued.meterId === input.meterId &&
    new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Aden" }).format(new Date(queued.readingDate)) === businessDate &&
    queued.status !== "synced"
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
  if (photo) await idbAddQueueWithPhoto(item as PendingReading & {ownerUserId:string}, photo);
  else await idbAddQueue(item as PendingReading & {ownerUserId:string});
  notify();
  return item;
}

export async function getPendingReadings(): Promise<PendingReading[]> {
  const ownerUserId = await currentSessionUserId();
  return (await idbGetAllOwnedQueue<PendingReading>(ownerUserId)).sort((a, b) => a.createdAt.localeCompare(b.createdAt));
}

async function uploadEvidence(item: PendingReading, blob: Blob, client: UserBoundClient, ownerUserId: string) {
  await assertCurrentSessionOwner(ownerUserId);
  const ext = blob.type.includes("png") ? "png" : blob.type.includes("webp") ? "webp" : "jpg";
  const path = item.projectId + "/" + item.meterId + "/" + item.clientId + "." + ext;
  const { error } = await client.storage.from("meter-readings").upload(path, blob, {
    contentType: blob.type || "image/jpeg",
    upsert: false,
  });
  const isExistingObjectConflict =
    typeof error === "object" &&
    error !== null &&
    "statusCode" in error &&
    (error as { statusCode?: unknown }).statusCode === "409";
  if (error && !isExistingObjectConflict) throw error;
  return path;
}

async function syncOne(item: PendingReading, client: UserBoundClient, ownerUserId: string) {
  await assertCurrentSessionOwner(ownerUserId);
  let imagePath: string | null = null;
  const blob = item.hasPhoto ? await idbGetStrict<Blob>(STORE_BLOBS, item.clientId) : null;
  if (item.readingSource === "OCR" && !blob) throw new Error("صورة القراءة غير موجودة محلياً");
  if (blob) imagePath = await uploadEvidence(item, blob, client, ownerUserId);

  if (item.readingSource === "OCR" && !item.detectedMeterSerialNumber?.trim()) {
    throw new Error("OCR_METER_IDENTITY_EVIDENCE_MISSING");
  }
  if (item.readingSource === "MANUAL" && !item.notes?.trim()) {
    throw new Error("MANUAL_EXCEPTION_REASON_REQUIRED");
  }

  await assertCurrentSessionOwner(ownerUserId);
  const { error } = await client.rpc("mrx_capture_meter_reading", {
    p_meter_id: item.meterId,
    p_reading_value: item.current,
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
  if (error) throw error;
}


export async function syncPendingReadings(force = false) {
  if (syncing || (typeof navigator !== "undefined" && !navigator.onLine)) return { synced: 0, failed: 0 };
  syncing = true;
  let synced = 0, failed = 0;
  try {
    const ownerUserId = await currentSessionUserId();
    const client = await createUserBoundClient(ownerUserId);
    for (const item of await getPendingReadings()) {
      if (item.status === "synced" || item.status === "conflict") continue;
      if (!force && item.status === "failed" && item.lastAttemptAt) {
        const wait = Math.min(15 * 60_000, 30_000 * 2 ** Math.min(item.attempts, 5));
        if (Date.now() - Date.parse(item.lastAttemptAt) < wait) continue;
      }
      try {
        await idbPutQueueIfOwned({ ...item, status: "syncing" }, ownerUserId);
        await syncOne(item, client, ownerUserId);
        const completed: PendingReading = { ...item, ownerUserId, status: "synced", syncedAt: new Date().toISOString(), lastError: undefined };
        await idbPutQueueIfOwned(completed, ownerUserId);
        if (item.hasPhoto) await idbDeleteQueuePhotoIfOwned(item.clientId, ownerUserId);
        synced++;
      } catch (error) {
        const lastError = errorMessage(error);
        const conflictReason = lastError.includes("READING_DECREASE_REQUIRES_EXCEPTION")
          ? "READING_DECREASE_REQUIRES_EXCEPTION" as const
          : undefined;
        await idbPutQueueIfOwned({
          ...item,
          ownerUserId,
          status: conflictReason ? "conflict" : "failed",
          conflictReason,
          attempts: item.attempts + 1,
          lastAttemptAt: new Date().toISOString(),
          lastError,
        }, ownerUserId);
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
