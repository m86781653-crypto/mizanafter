export const EVIDENCE_IMAGE_MAX_BYTES = 10 * 1024 * 1024;
export const EVIDENCE_IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;

export function validateEvidenceImage(blob: Blob): { valid: boolean; error?: string } {
  if (!EVIDENCE_IMAGE_TYPES.some(type => type === blob.type)) {
    return { valid: false, error: 'اختر صورة بتنسيق JPEG أو PNG أو WebP.' };
  }
  if (blob.size <= 0) return { valid: false, error: 'صورة العداد فارغة. أعد التصوير.' };
  if (blob.size > EVIDENCE_IMAGE_MAX_BYTES) {
    return { valid: false, error: 'حجم الصورة يتجاوز 10 ميغابايت. خفّض دقة التصوير ثم أعد المحاولة.' };
  }
  return { valid: true };
}
