export function getYemenBusinessDate(now: Date = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Aden',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

function parseIsoDate(date: string): [number, number, number] | null {
  if (!/^\\d{4}-\\d{2}-\\d{2}$/.test(date)) return null;
  const [year, month, day] = date.split('-').map(Number);
  const parsed = new Date(Date.UTC(year, month - 1, day));
  if (parsed.getUTCFullYear() !== year || parsed.getUTCMonth() !== month - 1 || parsed.getUTCDate() !== day) {
    throw new RangeError(`Invalid calendar date: ${date}`);
  }
  return [year, month, day];
}

export function getExclusiveDateEnd(date: string): string {
  const parts = parseIsoDate(date);
  if (!parts) return date;
  const [year, month, day] = parts;
  return new Date(Date.UTC(year, month - 1, day + 1)).toISOString().slice(0, 10);
}

export function toYemenBoundaryUtc(date: string): string {
  if (!parseIsoDate(date)) return date;
  return new Date(`${date}T00:00:00+03:00`).toISOString();
}

export function serializeCsv(rows: ReadonlyArray<ReadonlyArray<string | number | null | undefined>>): string {
  const escapeCell = (value: string | number | null | undefined): string => {
    const text = String(value ?? '');
    // Spreadsheet formula injection is relevant to untrusted text, not numeric values.
    const safeText = typeof value === 'string' && /^[\\u0000-\\u0020]*[=+\\-@]/.test(text)
      ? `'${text}`
      : text;
    return `"${safeText.replace(/"/g, '""')}"`;
  };
  return '\\ufeff' + rows.map((row) => row.map(escapeCell).join(',')).join('\\r\\n');
}
