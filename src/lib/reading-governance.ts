/** Mirror the numeric OCR tolerance without binary rounding at the 0.01 boundary. */
export function differsFromOcr(value: number, extracted: number | null | undefined) {
  if (!Number.isFinite(value) || extracted == null || !Number.isFinite(extracted)) return true;
  return Math.abs(value - extracted) > 0.01 + Number.EPSILON * Math.max(1,Math.abs(value),Math.abs(extracted));
}

export type CaptureFailure = 'permanent_rejection' | 'transient_network_error';

export function captureFailure(message: string, status?: number): CaptureFailure {
  const clientError = status != null && status >= 400 && status < 500;
  const businessError = /READING_DECREASE|READING_ALREADY_EXISTS_FOR_DATE|READING_MUST_MATCH_OCR|STALE_READING|CONFLICT|DUPLICATE|METER_INACTIVE|PROJECT_ACCESS|UNAUTHORIZED|FORBIDDEN|IDENTITY|VALIDATION|CONFIDENCE|OCR_READING_NOT_DETECTED|OCR_READING_INVALID|OCR_IMAGE_MISSING|EXCEPTION_REASON_REQUIRED|EXCEPTION_EVIDENCE_REQUIRED|PHOTO_OCR_REQUIRED/i;
  if (clientError || businessError.test(message) ||
      /row[- ]level security|access denied|permission denied/i.test(message) ||
      (/invalid/i.test(message) && /reading/i.test(message))) return 'permanent_rejection';
  return 'transient_network_error';
}

export interface CaptureMetadata {
  client_capture_id: string;
  owner_user_id: string;
  project_id: string;
  retry_count: number;
  error_class: CaptureFailure | null;
  lifecycle: 'pending' | 'syncing' | 'rejected_durable' | 'synced';
}

export function canReplayCapture(row: CaptureMetadata, userId: string, projectId: string): boolean {
  return Boolean(userId && projectId && row.client_capture_id && row.owner_user_id === userId &&
    row.project_id === projectId && row.error_class !== 'permanent_rejection' &&
    (row.lifecycle === 'pending' || row.lifecycle === 'syncing'));
}
