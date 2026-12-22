export const ADEN_TIME_ZONE = 'Asia/Aden';
const businessDate = new Intl.DateTimeFormat('en-US', {
  timeZone: ADEN_TIME_ZONE, numberingSystem: 'latn',
  year: 'numeric', month: '2-digit', day: '2-digit',
});

export function getYemenBusinessDate(now: Date = new Date()): string {
  const parts = businessDate.formatToParts(now);
  return ['year', 'month', 'day'].map(type => parts.find(part => part.type === type)?.value).join('-');
}

// Only datetime-local inputs represent Aden wall time. API instants must carry an offset.
export function parseAdenLocalTime(value: string): Date {
  return /^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d{1,3})?)?$/.test(value)
    && isValidIsoDate(value.slice(0, 10)) ? new Date(value + '+03:00') : new Date(NaN);
}

export function reportInstant(value: unknown): number {
  if (typeof value !== 'string') return NaN;
  if (isValidIsoDate(value)) return Date.parse(toYemenBoundaryUtc(value));
  return /^\d{4}-\d{2}-\d{2}T.+(?:Z|[+-]\d{2}:\d{2})$/.test(value)
    && isValidIsoDate(value.slice(0, 10)) ? Date.parse(value) : NaN;
}

function parseIsoDate(date: string): [number, number, number] | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return null;
  const [year, month, day] = date.split('-').map(Number);
  const parsed = new Date(Date.UTC(year, month - 1, day));
  if (parsed.getUTCFullYear() !== year || parsed.getUTCMonth() !== month - 1 || parsed.getUTCDate() !== day) {
    throw new RangeError(`Invalid calendar date: ${date}`);
  }
  return [year, month, day];
}

export function isValidIsoDate(date: string): boolean {
  try { return parseIsoDate(date) !== null; } catch { return false; }
}
export function isValidDateRange(start: string, end: string): boolean {
  return isValidIsoDate(start) && isValidIsoDate(end) && end >= start;
}
export function assertReportRowsComplete<T>(rows: readonly T[] | null, exactCount: number | null, reportName: string): asserts rows is T[] {
  if (exactCount === null || rows === null || exactCount !== rows.length) {
    throw new Error(`تعذر ضمان اكتمال بيانات ${reportName}. ضيّق الفترة أو راجع حجم التقرير ثم أعد المحاولة.`);
  }
}
export function getExclusiveDateEnd(date: string): string {
  const parts = parseIsoDate(date);
  if (!parts) return date;
  const [year, month, day] = parts;
  return new Date(Date.UTC(year, month - 1, day + 1)).toISOString().slice(0, 10);
}

export function toYemenBoundaryUtc(date: string): string {
  if (!parseIsoDate(date)) return date;
  return parseAdenLocalTime(date + 'T00:00:00').toISOString();
}

export function serializeCsv(rows: ReadonlyArray<ReadonlyArray<string | number | null | undefined>>): string {
  const escapeCell = (value: string | number | null | undefined): string => {
    const text = String(value ?? '');
    // Check the serialized cell, including compatibility forms and invisible prefixes.
    // Keep original text intact and negative numeric cells numeric.
    const prefix = text.normalize('NFKC');
    const safeText = typeof value !== 'number' && /^[\s\p{Cf}\p{Cc}]*[=+@\-\t\r\n]/u.test(prefix)
      ? `'${text}`
      : text;
    return `"${safeText.replace(/"/g, '""')}"`;
  };
  return '\ufeff' + rows.map((row) => row.map(escapeCell).join(',')).join('\r\n');
}

export function getCurrentOutstandingAmount(report: { current_outstanding_amount?: number | string | null }): number | null {
  const value = report.current_outstanding_amount;
  if (value == null || (typeof value === 'string' && !value.trim())) return null;
  const amount = Number(value);
  return Number.isFinite(amount) ? amount : null;
}
