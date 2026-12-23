import { createClient, type Session } from '@supabase/supabase-js';
import { supabase } from '@/lib/supabase';
import { FieldError } from '@/lib/arabic-error';
import { validateEvidenceImage } from '@/lib/evidenceValidation';
import { requestPersistentStorage } from '@/lib/mirrorOfflineDb';
import {
  addProductionCapture, deleteSyncedProductionPhoto, listProductionCaptures, readProductionEvidence, recordProductionOutcome,
  type ProductionCapture, type ProductionEvidence, type ProductionResult, type ProductionScope,
} from '@/lib/productionOfflineDb';

export function validProductionConfidence(confidence: number | null | undefined): confidence is number {
  return typeof confidence === 'number' && Number.isFinite(confidence) && confidence >= 70 && confidence <= 100;
}

async function sha256(photo: Blob) {
  return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', await photo.arrayBuffer())),
    byte => byte.toString(16).padStart(2, '0')).join('');
}

export async function prepareProductionEvidence(photo: Blob): Promise<ProductionEvidence> {
  const validation = validateEvidenceImage(photo);
  if (!validation.valid) throw new FieldError(validation.error ?? 'صورة عداد الإنتاج غير صالحة.');
  const client_capture_id = crypto.randomUUID();
  const evidence_sha256 = await sha256(photo);
  const extension = photo.type === 'image/png' ? 'png' : photo.type === 'image/webp' ? 'webp' : 'jpg';
  return { client_capture_id, evidence_sha256, extension };
}

async function ownerSession(scope: ProductionScope): Promise<Session> {
  const { data, error } = await supabase.auth.getSession();
  if (error) throw error;
  if (!data.session?.access_token || data.session.user.id !== scope.owner_user_id) {
    throw new FieldError('تغيّرت جلسة المستخدم. افتح المشروع بالحساب الذي حفظ القراءة.');
  }
  return data.session;
}

export async function queueProductionCapture(
  capture: Omit<ProductionCapture, 'status' | 'result'>, photo: Blob, isCurrent: () => boolean,
) {
  if (!validProductionConfidence(capture.ai_confidence) || !capture.detected_serial.trim() ||
      !Number.isFinite(capture.reading_value) || capture.reading_value < 0) {
    throw new FieldError('تحقق من القراءة والرقم التسلسلي وثقة الاستخراج قبل الحفظ.');
  }
  await ownerSession(capture);
  if (!(await requestPersistentStorage())) {
    console.warn('Persistent storage was not granted; locally queued production captures remain subject to browser eviction.');
  }
  await ownerSession(capture);
  if (!isCurrent()) throw new FieldError('تغيّر سياق الصورة قبل الحفظ.');
  await addProductionCapture(capture, photo);
}

function createOwnerClient(session: Session) {
  return createClient(import.meta.env.VITE_SUPABASE_URL, import.meta.env.VITE_SUPABASE_ANON_KEY, {
    accessToken: async () => session.access_token,
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}

type Outcome = Parameters<typeof recordProductionOutcome>[2];

function isResult(value: unknown): value is ProductionResult {
  if (!value || typeof value !== 'object') return false;
  const result = value as Partial<ProductionResult>;
  return typeof result.reading_id === 'string' && !!result.reading_id &&
    typeof result.cycle_id === 'string' && !!result.cycle_id &&
    (result.production_m3 === null || (typeof result.production_m3 === 'number' && Number.isFinite(result.production_m3)));
}

async function submitCapture(
  capture: ProductionCapture, photo: Blob, isCurrent: () => boolean,
): Promise<Outcome> {
  const localHash = await sha256(photo);
  if (localHash !== capture.evidence_sha256) return { status: 'conflict_review' };
  const session = await ownerSession(capture);
  if (!isCurrent()) return { status: 'unresolved' };
  const client = createOwnerClient(session);
  const bucket = client.storage.from('meter-readings');
  const path = `${capture.project_id}/production/${capture.meter_id}/${capture.client_capture_id}.${capture.extension}`;
  const upload = await bucket.upload(path, photo, { upsert: false, contentType: photo.type });
  if (upload.error) {
    const failure = upload.error as { status?: number | string; statusCode?: number | string };
    if (Number(failure.statusCode) !== 409 && Number(failure.status) !== 409) return { status: 'unresolved' };
    await ownerSession(capture);
    if (!isCurrent()) return { status: 'unresolved' };
    const remote = await bucket.download(path);
    if (remote.error || !remote.data) return { status: 'unresolved' };
    if (await sha256(remote.data) !== localHash) return { status: 'conflict_review' };
  }
  await ownerSession(capture);
  if (!isCurrent()) return { status: 'unresolved' };
  const { data, error } = await client.rpc('mizan_submit_production_capture_v2', {
    p_client_capture_id: capture.client_capture_id,
    p_project_id: capture.project_id,
    p_production_meter_id: capture.meter_id,
    p_pump_id: capture.pump_id,
    p_cycle_id: capture.cycle_id,
    p_capture_phase: capture.phase,
    p_reading_value: capture.reading_value,
    p_captured_at: capture.device_captured_at,
    p_image_url: path,
    p_evidence_sha256: capture.evidence_sha256,
    p_gps_lat: capture.gps.lat,
    p_gps_lng: capture.gps.lng,
    p_gps_accuracy: capture.gps.accuracy,
    p_detected_serial_number: capture.detected_serial,
    p_ai_confidence: capture.ai_confidence,
    p_ai_model: 'local-tesseract',
  });
  if (error) {
    return { status: ['22023', '42501', '23505'].includes(error.code) ? 'rejected_durable' : 'unresolved' };
  }
  return isResult(data) ? { status: 'synced', result: data } : { status: 'unresolved' };
}

export async function syncProductionCaptures(scope: ProductionScope, isCurrent: () => boolean, retryUnresolved = false) {
  if (!isCurrent() || !navigator.onLine) return 0;
  if (!navigator.locks) throw new FieldError('تعذرت المزامنة الآمنة على هذا المتصفح. القراءة محفوظة محلياً.');
  return navigator.locks.request(`mizan-production-sync:${scope.owner_user_id}:${scope.project_id}`, async () => {
    let synced = 0;
    for (const capture of await listProductionCaptures(scope)) {
      if (!isCurrent() || !navigator.onLine) break;
      if (capture.status !== 'pending' && !(retryUnresolved && capture.status === 'unresolved')) continue;
      await ownerSession(scope);
      const photo = await readProductionEvidence(scope, capture.client_capture_id);
      if (!isCurrent()) break;
      const outcome = photo
        ? await submitCapture(capture, photo, isCurrent).catch((): Outcome => ({ status: 'unresolved' }))
        : { status: 'unresolved' as const };
      if (!isCurrent()) break;
      await recordProductionOutcome(scope, capture.client_capture_id, outcome);
      if (outcome.status === 'synced') {
        synced += 1;
        try {
          await deleteSyncedProductionPhoto(scope, capture.client_capture_id);
        } catch {
          console.warn('Synced production photo cleanup failed', { client_capture_id: capture.client_capture_id });
        }
      }
    }
    return synced;
  });
}
