export function formatNumber(n: number | null | undefined): string {
  if (n === null || n === undefined || isNaN(n)) return '—';
  return new Intl.NumberFormat('en-US', { numberingSystem: 'latn', maximumFractionDigits: 2 }).format(n);
}

export function formatCurrency(n: number | null | undefined): string {
  if (n === null || n === undefined || isNaN(n)) return '—';
  return new Intl.NumberFormat('en-US', { numberingSystem: 'latn', maximumFractionDigits: 0 }).format(n) + ' ر.ي';
}

const displayDate = new Intl.DateTimeFormat('en-US', {
  numberingSystem: 'latn', timeZone: 'Asia/Aden', year: 'numeric', month: '2-digit', day: '2-digit',
});
const displayTime = new Intl.DateTimeFormat('en-US', {
  numberingSystem: 'latn', timeZone: 'Asia/Aden', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
});

export function formatDate(value: string | null | undefined): string {
  if (!value) return '—';
  if (/^\d{4}-\d{2}-\d{2}$/.test(value)) return value;
  const date = new Date(value);
  if (!Number.isFinite(date.getTime())) return '—';
  const parts = displayDate.formatToParts(date);
  return ['year', 'month', 'day'].map(type => parts.find(part => part.type === type)?.value).join('-');
}

export const formatDateShort = formatDate;

export function formatDateTime(value: string | null | undefined): string {
  const day = formatDate(value);
  if (!value || day === '—' || /^\d{4}-\d{2}-\d{2}$/.test(value)) return day;
  return `${day} ${displayTime.format(new Date(value))}`;
}

export function formatRelativeTime(d: string | null | undefined): string {
  if (!d) return '—';
  const date = new Date(d);
  const now = new Date();
  const diffMs = now.getTime() - date.getTime();
  const diffMins = Math.floor(diffMs / 60000);
  const diffHours = Math.floor(diffMs / 3600000);
  const diffDays = Math.floor(diffMs / 86400000);
  if (diffMins < 1) return 'الآن';
  if (diffMins < 60) return `قبل ${diffMins} دقيقة`;
  if (diffHours < 24) return `قبل ${diffHours} ساعة`;
  if (diffDays < 30) return `قبل ${diffDays} يوم`;
  return formatDateShort(d);
}

export const customerTypeLabels: Record<string, string> = {
  residential: 'منزلي',
  commercial: 'تجاري',
  government: 'حكومي',
  school: 'مدرسة',
  health_center: 'مركز صحي',
  mosque: 'مسجد',
  institution: 'مؤسسة',
  other: 'أخرى',
};

// Display labels are separate from the editable customer type options.
export function displayLabel(labels: Record<string, string>, value: string | null | undefined) {
  return value && Object.prototype.hasOwnProperty.call(labels, value) ? labels[value] : 'غير محددة';
}

const classificationLabels = { ...customerTypeLabels, institutional: 'مؤسسي' };
export function customerClassification(value: string | null | undefined) {
  return displayLabel(classificationLabels, value);
}

export const projectStatusLabels: Record<string, string> = {
  active: 'نشط',
  inactive: 'غير نشط',
  suspended: 'موقف',
  under_construction: 'قيد الإنشاء',
  archived: 'مؤرشف',
};

export const meterStatusLabels: Record<string, string> = {
  active: 'نشط',
  inactive: 'غير نشط',
  faulty: 'تالف',
  replaced: 'مستبدل',
};

export const readingStatusLabels: Record<string, string> = {
  pending: 'قيد المعالجة',
  recorded: 'مسجلة',
  approved: 'مسجلة (تاريخية)',
  rejected: 'مرفوضة',
  anomaly: 'شاذة',
};

export const syncStatusLabels: Record<string, string> = {
  synced: 'متزامن',
  pending: 'بانتظار المزامنة',
  failed: 'فشل',
  conflict: 'تعارض',
};

export const invoiceStatusLabels: Record<string, string> = {
  unpaid: 'غير مدفوعة',
  paid: 'مدفوعة',
  overdue: 'متأخرة',
  partial: 'مدفوعة جزئياً',
  void: 'ملغاة',
};

export const faultStatusLabels: Record<string, string> = {
  reported: 'تم الإبلاغ',
  verified: 'تم التحقق',
  assigned: 'تم التعيين',
  in_progress: 'قيد المعالجة',
  resolved: 'تم الحل',
  closed: 'مغلقة',
};

export const workOrderTypeLabels: Record<string, string> = {
  corrective: 'تصحيحي', preventive: 'وقائي', emergency: 'طارئ', inspection: 'فحص',
};
export const workOrderPriorityLabels: Record<string, string> = {
  low: 'منخفضة', medium: 'متوسطة', high: 'مرتفعة', critical: 'حرجة', urgent: 'عاجلة',
};
export const workOrderStatusLabels: Record<string, string> = {
  open: 'مفتوح',
  in_progress: 'قيد التنفيذ',
  completed: 'مكتمل',
  closed: 'مغلق',
  review_required: 'يتطلب مراجعة',
  cancelled: 'ملغي',
  on_hold: 'موقف',
};

export const severityLabels: Record<string, string> = {
  low: 'منخفض',
  medium: 'متوسط',
  high: 'عالٍ',
  critical: 'حرج',
};

export function statusColor(status: string): string {
  const map: Record<string, string> = {
    active: 'bg-success-100 text-success-700',
    operational: 'bg-success-100 text-success-700',
    approved: 'bg-success-100 text-success-700',
    recorded: 'bg-primary-100 text-primary-700',
    paid: 'bg-success-100 text-success-700',
    resolved: 'bg-success-100 text-success-700',
    closed: 'bg-success-100 text-success-700',
    completed: 'bg-success-100 text-success-700',
    synced: 'bg-success-100 text-success-700',
    pending: 'bg-warning-100 text-warning-700',
    unpaid: 'bg-warning-100 text-warning-700',
    overdue: 'bg-error-100 text-error-700',
    in_progress: 'bg-primary-100 text-primary-700',
    assigned: 'bg-primary-100 text-primary-700',
    open: 'bg-primary-100 text-primary-700',
    reported: 'bg-warning-100 text-warning-700',
    verified: 'bg-primary-100 text-primary-700',
    anomaly: 'bg-error-100 text-error-700',
    faulty: 'bg-error-100 text-error-700',
    rejected: 'bg-error-100 text-error-700',
    failed: 'bg-error-100 text-error-700',
    conflict: 'bg-error-100 text-error-700',
    critical: 'bg-error-100 text-error-700',
    high: 'bg-error-100 text-error-700',
    medium: 'bg-warning-100 text-warning-700',
    low: 'bg-neutral-100 text-neutral-600',
    suspended: 'bg-error-100 text-error-700',
    inactive: 'bg-neutral-100 text-neutral-600',
  };
  return map[status] || 'bg-neutral-100 text-neutral-600';
}

export function generateNumber(prefix: string, count: number): string {
  return `${prefix}-${new Date().getFullYear()}-${String(count + 1).padStart(3, '0')}`;
}
