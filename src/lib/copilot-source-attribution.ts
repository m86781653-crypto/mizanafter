export const COPILOT_SOURCE_LABELS = {
  mizan_operational_report: 'التقرير التشغيلي المعتمد',
  customers: 'سجلات المشتركين',
  meters: 'سجلات العدادات',
  faults: 'سجلات الأعطال',
  service_interruptions: 'سجلات انقطاعات الخدمة',
  meter_readings: 'سجلات قراءات العدادات',
  wells: 'سجلات الآبار',
} as const;

export type CopilotSourceId = keyof typeof COPILOT_SOURCE_LABELS;

export interface CopilotSourceAttribution {
  period_start: string;
  period_end: string;
  timezone: 'Asia/Aden';
  generated_at: string;
  sources: CopilotSourceId[];
  water_balance_comparable: boolean;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isIsoDate(value: unknown): value is string {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const parsed = new Date(value + 'T00:00:00.000Z');
  return Number.isFinite(parsed.getTime()) && parsed.toISOString().slice(0, 10) === value;
}

/** Validate server-provided provenance before presenting it as trusted UI metadata. */
export function parseCopilotSourceAttribution(value: unknown): CopilotSourceAttribution | null {
  if (!isRecord(value)) return null;

  const { period_start, period_end, timezone, generated_at, sources, water_balance_comparable } = value;
  if (!isIsoDate(period_start) || !isIsoDate(period_end) || period_end < period_start) return null;
  if (timezone !== 'Asia/Aden') return null;
  if (
    typeof generated_at !== 'string' ||
    !/^\d{4}-\d{2}-\d{2}T.+(?:Z|[+-]\d{2}:\d{2})$/.test(generated_at) ||
    !Number.isFinite(Date.parse(generated_at))
  ) return null;
  if (typeof water_balance_comparable !== 'boolean' || !Array.isArray(sources) || sources.length === 0) return null;

  const validSources = sources.filter(
    (source): source is CopilotSourceId =>
      typeof source === 'string' && Object.prototype.hasOwnProperty.call(COPILOT_SOURCE_LABELS, source),
  );
  if (validSources.length !== sources.length) return null;

  return {
    period_start,
    period_end,
    timezone,
    generated_at,
    sources: [...new Set(validSources)],
    water_balance_comparable,
  };
}

export function getCopilotSourceLabels(attribution: CopilotSourceAttribution): string[] {
  return attribution.sources.map((source) => COPILOT_SOURCE_LABELS[source]);
}
