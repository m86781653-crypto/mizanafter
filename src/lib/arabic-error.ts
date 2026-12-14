// Only fixed messages reach the UI. Never echo a backend message, hint or SQL detail.
const network = 'تعذر الاتصال بالخادم. تحقق من توفر الإنترنت ثم أعد المحاولة.';
const session = 'انتهت صلاحية الجلسة. يرجى تسجيل الدخول مرة أخرى.';
const denied = 'ليس لديك صلاحية لتنفيذ هذه العملية.';
const unexpected = 'تعذر إتمام العملية حالياً. يرجى المحاولة مرة أخرى.';

const fieldMessages = new Map<string, string>([
  ['METER_NOT_ACTIVE', 'العداد غير نشط. راجع مدير المشروع.'],
  ['METER_IDENTITY_MISMATCH', 'هوية العداد لا تطابق الصورة. تحقّق من رقم العداد.'],
  ['READING_DECREASE_REQUIRES_EXCEPTION', 'القراءة أقل من السابقة. اطلب مراجعة مدير المشروع.'],
  ['READING_ALREADY_EXISTS_FOR_DATE', 'سُجّلت قراءة لهذا العداد في هذا التاريخ. لا تكرر الإدخال.'],
  ['READING_ALREADY_QUEUED_FOR_DATE', 'توجد قراءة لهذا العداد في هذا التاريخ بانتظار المزامنة.'],
  ['READING_MUST_MATCH_OCR', 'القراءة لا تطابق الصورة. راجع القيمة قبل الحفظ.'],
  ['OCR_METER_IDENTITY_EVIDENCE_MISSING', 'تعذر التحقق من هوية العداد من الصورة.'],
  ['MANUAL_EXCEPTION_REASON_REQUIRED', 'اذكر سبب الإدخال اليدوي.'],
  ['MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH', denied],
  ['OWNER_MISMATCH', denied],
  ['MIZAN_AUTHENTICATED_USER_REQUIRED', session],
  ['EMAIL_NOT_AVAILABLE', 'البريد الإلكتروني غير متاح'],
  ['PAYMENT_EXCEEDS_AVAILABLE_BALANCE', 'مبلغ التحصيل يتجاوز الرصيد المتاح. راجع الفاتورة.'],
  ['INVALID_PAYMENT_AMOUNT', 'مبلغ التحصيل غير صالح.'],
  ['PAYMENT_REFERENCE_REUSED', 'استُخدم مرجع الدفع من قبل. راجع التحصيل السابق.'],
  ['PAYMENT_IDEMPOTENCY_KEY_REUSED', 'تختلف بيانات الدفعة عن المحاولة السابقة. راجع سجل التحصيل.'],
]);

// Only for validation and reconciliation messages authored by the UI.
export class FieldError extends Error {}

function translate(error: unknown): string {
  if (error instanceof FieldError) return error.message;
  const data = error && typeof error === 'object' ? error as Record<string, unknown> : {};
  const message = typeof error === 'string' ? error.trim()
    : typeof data.message === 'string' ? data.message.trim() : '';
  const code = typeof data.code === 'string' ? data.code : '';
  const status = data.status ?? data.statusCode ?? data.code ?? error;
  const reasons = Array.isArray(data.reasons) ? data.reasons : [];
  const reason = [data.name, code, message].filter(value => typeof value === 'string').join(' ');

  if (/QuotaExceededError/i.test(reason)) return 'مساحة التخزين في الهاتف ممتلئة. يرجى تفريغ مساحة ثم المحاولة.';
  if (/invalid login|invalid_credentials/i.test(reason)) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  if (/current password|current_password/i.test(reason)) return 'تحقق من كلمة المرور الحالية.';
  if (/same_password|new password should be different/i.test(reason)) return 'اختر كلمة مرور مختلفة عن الحالية.';
  if (reasons.includes('pwned') || /leaked|pwned/i.test(reason)) return 'ظهرت كلمة المرور في تسريب سابق. اختر كلمة مرور أخرى.';
  if (/password should be|weak_password|AuthWeakPasswordError/i.test(reason)) return 'كلمة المرور لا تستوفي شروط الأمان. اختر كلمة مرور أقوى.';

  const field = fieldMessages.get(message) ?? fieldMessages.get(code);
  if (field) return field;
  if (status === 401 || status === '401' || /\b401\b|jwt|session|not authenticated|AUTH_REQUIRED/i.test(reason)) return session;
  if (status === 403 || status === '403' || /\b403\b|42501|permission denied|row[- ]level security|not authorized|forbidden|access_denied/i.test(reason)) return denied;
  if (/failed to fetch|networkerror|network error|load failed/i.test(reason)) return network;
  if (message === 'صورة القراءة غير موجودة محلياً') return 'صورة القراءة غير موجودة على الهاتف. راجع مدير المشروع.';
  if (message === 'تعذر تحميل جميع سجلات الفوترة.') return 'تعذر تحميل جميع سجلات الفوترة.';
  if (message === 'صورة العداد فارغة. أعد التصوير.') return 'صورة العداد فارغة. أعد التصوير.';
  if (message === 'اختر صورة بتنسيق JPEG أو PNG أو WebP.') return 'نوع الصورة غير مدعوم. أعد التصوير بكاميرا الهاتف.';
  if (message === 'حجم الصورة يتجاوز 10 ميغابايت. خفّض دقة التصوير ثم أعد المحاولة.') return 'حجم الصورة أكبر من 10 ميغابايت. خفّض دقة التصوير.';
  if (data.name === 'MeterReadingTimeoutError') return 'انتهت مهلة قراءة العداد. أعد التصوير.';
  if (message.startsWith('عذراً، تعذر إثبات رقم العداد المرتبط')) return 'أعد تصوير رقم العداد كاملاً وبوضوح.';
  return unexpected;
}

export function toArabicError(error: unknown, options: { savedLocally?: boolean } = {}): string {
  const message = translate(error);
  if (!options.savedLocally) return message;
  const detail = message === network ? 'تعذر الاتصال بالخادم.' : message === unexpected ? '' : message;
  return ['حُفظت القراءة والصورة على الهاتف. لم يتأكد الإرسال. لا تُدخل القراءة مجدداً.', detail].filter(Boolean).join(' ');
}
