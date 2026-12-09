const metrics = {
  customers: 'المشتركون النشطون',
  meters: 'العدادات النشطة',
  ocr_readings: 'قراءات التعرّف الضوئي',
  anomalies: 'القراءات الشاذة',
  low_confidence: 'القراءات منخفضة الثقة',
  production_m3_period: 'الإنتاج المقاس (م³)',
  consumption_m3: 'الاستهلاك المسجّل (م³)',
  water_balance_gap_m3: 'فجوة الميزان المائي (م³)',
  tank_storage_delta_m3: 'تغيّر مخزون الخزانات (م³)',
  water_balance_adjusted_gap_m3: 'الفجوة المصححة بمخزون الخزانات (م³)',
  total_billed: 'إجمالي الفواتير شاملاً المتأخرات (ر.ي)',
  period_new_invoiced_amount: 'صافي الاستحقاقات الجديدة (ر.ي)',
  approved_collected: 'التحصيل المعتمد (ر.ي)',
  outstanding: 'الرصيد المستحق الحالي (ر.ي)',
  open_faults: 'الأعطال المفتوحة',
  open_interruptions: 'الانقطاعات المفتوحة',
} as const;

type Metric = keyof typeof metrics;

export function readOfficialNumber(value: unknown): number | null {
  if (typeof value !== 'number' && (typeof value !== 'string' || !value.trim())) return null;
  const number = Number(value);
  return Number.isFinite(number) ? number : null;
}

/**
 * The model selects facts using metric/value pairs. Reject the entire reply if
 * any claim fails. Render only server-owned labels and values, so extra prose,
 * numeric words, and correct numbers attached to the wrong label cannot leak.
 */
export function verifyCopilotNumbers(reply: string, reference: Partial<Record<Metric, number | null>>): string | null {
  let claims: unknown;
  try {
    claims = JSON.parse(reply);
  } catch {
    return null;
  }
  if (!Array.isArray(claims) || claims.length > Object.keys(metrics).length) return null;
  const seen = new Set<Metric>();
  const answer: string[] = [];
  const format = new Intl.NumberFormat('en-US', { numberingSystem: 'latn', maximumFractionDigits: 20 });
  for (const claim of claims) {
    if (!claim || typeof claim !== 'object' || Array.isArray(claim) ||
        Object.keys(claim).length !== 2 || typeof claim.metric !== 'string' ||
        typeof claim.value !== 'number' || !Object.prototype.hasOwnProperty.call(metrics, claim.metric)) return null;
    const metric = claim.metric as Metric;
    const official = reference[metric];
    if (official == null || !Number.isFinite(official) || claim.value !== official || seen.has(metric)) return null;
    seen.add(metric);
    answer.push(`${metrics[metric]}: ${format.format(official)}`);
  }
  return answer.length ? answer.join('\n') : 'لا تتوفر بيانات رقمية موثّقة للإجابة عن هذا السؤال.';
}
