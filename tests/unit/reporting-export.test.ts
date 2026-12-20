/// <reference types="vitest/globals" />
import { parseGovernedReport, matchesPortfolioScope, matchesReportScope } from '../../src/lib/governed-report';
import { portableReport, canRequestProjectReport } from '../../src/lib/report-export';
import { serializeCsv, getExclusiveDateEnd, toYemenBoundaryUtc } from '../../src/lib/report-utils';
import { verifyCopilotNumbers } from '../../supabase/functions/_shared/copilot-numeric-verification';

const project = { id: 'alpha', tenant_id: 'tenant' };
const profile = { id: 'u', role: 'viewer' as const, project_id: project.id, tenant_id: project.tenant_id };
const start = '2024-02-29', end = '2024-03-01';
const first = '2024-02-28T21:00:00.000Z', until = '2024-02-29T21:00:00.000Z';
const last = '2024-02-29T20:59:59.999999Z';
const previous = '2024-02-28T20:59:59.999Z';
const scope = { project_id: project.id, period_start: start, period_end: start };
const identity = { project_id: project.id, project_name: 'مشروع الوادي' };
const operation = { ...scope, service_interruption_count: 1, water_balance_has_production: true,
  production_m3: 0, recorded_consumption_m3: 0, water_balance_gap_m3: 0, internal: 'SECRET' };
const details = { customers: 1, meters: 1, wellCount: 0, pumpCount: 0, assetCount: 0, readingCount: 0, faultCount: 1,
  faults: [{ reported_at: first }], invoices: [{ issue_date: last }],
  assets: [{ asset_code: 'أ, "ب"\r\nج', purchase_cost: null, token: 'SECRET' }],
  workOrders: [{ created_at: previous, completed_date: last }],
  interruptions: [{ started_at: previous, potentially_affected_production_m3: 44 }, { started_at: first }],
};
function parse(rows = {}, overrides = {}) {
  return parseGovernedReport({
    project_id: project.id, period_start: start, period_end_exclusive: end, timezone: 'Asia/Aden',
    observed_at: until, report_source: 'closed', closure_id: 'cycle', snapshot_version: 2,
    report_snapshot: { identity, operation, maintenance: scope, details: { ...details, ...rows }, ...overrides },
  }, project.id, start, end);
}

test('§8.4 Aden leap day uses an inclusive display end and exclusive RPC end', () => {
  expect(getExclusiveDateEnd(start)).toBe(end);
  expect(toYemenBoundaryUtc(start)).toBe(first);
  expect(toYemenBoundaryUtc(end)).toBe(until);
  expect(parse()?.report_snapshot.details?.invoices[0].issue_date).toBe(last);
  expect(parse({ invoices: [{ issue_date: until }] })).toBeNull();
  expect(parse({ faults: [{ reported_at: previous }] })).toBeNull();
  expect(parse({ faults: [{ reported_at: '2024-02-29T18:00:00' }] })).toBeNull();
  expect(parse({ workOrders: [{ created_at: previous, closed_at: until }] })).toBeNull();
});

test('§8.4 started KPI differs from carry-in details, without recounting or clipping', () => {
  const snapshot = parse()!.report_snapshot;
  expect(snapshot.operation.service_interruption_count).toBe(1);
  expect(snapshot.details?.interruptions).toHaveLength(2);
  expect(parse({ interruptions: [{ started_at: previous, restored_at: previous }] })).toBeNull();
  expect(parse({ interruptions: [{ started_at: until }] })).toBeNull();
});

test('§8.4 reject contradictory scope in either metric set, including timezone', () => {
  for (const invalid of [{ period_start: end }, { period_end: end }, { period_end_exclusive: start },
    { timezone: 'UTC' }, { project_id: 'beta' }]) {
    expect(matchesReportScope(invalid, project.id, start, end)).toBe(false);
    for (const key of ['maintenance', 'operation']) {
      expect(parse({}, { [key]: { ...scope, ...invalid } })).toBeNull();
    }
  }
});

test('§8.4 + P1-14 validate portfolio members before aggregating', () => {
  const row = { project_id: project.id, operation };
  expect(matchesPortfolioScope([row], [project], start, end)).toBe(true);
  expect(matchesPortfolioScope([row, row], [project], start, end)).toBe(false);
  expect(matchesPortfolioScope([row], [{ id: 'beta' }], start, end)).toBe(false);
  expect(matchesPortfolioScope([{ ...row, operation: { ...operation, period_start: end } }], [project], start, end)).toBe(false);
});

test('P1-14 reject a foreign project inside any detail collection', () => {
  for (const [key, rows] of Object.entries(details)) {
    if (Array.isArray(rows)) expect(parse({ [key]: [{ ...rows[0], project_id: 'beta' }] })).toBeNull();
  }
});

test('P1-14 require current user, local reporting role, tenant and project together', () => {
  for (const role of ['project_manager', 'tenant_manager', 'data_exception_officer', 'viewer'] as const) {
    expect(canRequestProjectReport('u', { ...profile, role }, project)).toBe(true);
  }
  for (const role of ['meter_reader', 'platform_admin', 'central_governance', 'operations_maintenance'] as const) {
    expect(canRequestProjectReport('u', { ...profile, role }, project)).toBe(false);
  }
  expect(canRequestProjectReport('other', profile, project)).toBe(false);
  expect(canRequestProjectReport('u', profile, { ...project, tenant_id: 'other' })).toBe(false);
  expect(canRequestProjectReport('u', profile, { ...project, id: 'other' })).toBe(false);
});

test('P1-14 guard serialized formulas, compatibility forms, controls and escaped separators', () => {
  for (const text of ['=1', '+1', '-1', '@A', '＝1', '＋1', '－1', '＠A', '\u200b=1', '\u202e  =1', '\0=1', '\tA', '\rA', '\nA']) {
    expect(serializeCsv([[text]])).toBe("\ufeff\"'" + text + '"');
  }
  expect(serializeCsv([[['=1'] as unknown as string]])).toBe("\ufeff\"'=1\"");
  expect(serializeCsv([['أ",=1\r\nب', -1, 0, null]])).toBe('\ufeff"أ"",=1\r\nب","-1","0",""');
});

test('P1-14 closed v2 transfer retains exact scalar data and provenance, no new RPC fields', () => {
  const json = portableReport(parse()!);
  const data = JSON.parse(json);
  expect(json).not.toContain('SECRET');
  expect(data).toMatchObject({ schema: 'mizan.project-report.v1', project_id: project.id, period_start: start,
    period_end_exclusive: end, timezone: 'Asia/Aden', closure_id: 'cycle', snapshot_version: 2, report_source: 'closed',
    operation: { production_m3: 0, recorded_consumption_m3: null, water_balance_gap_m3: null } });
  expect(data.details.assets[0].asset_code).toBe(details.assets[0].asset_code);
  expect(data.details.invoices[0].issue_date).toBe(last);
  expect(data.details.interruptions[0].potentially_affected_production_m3).toBe(44);
  expect(data.semantics.potentially_affected_production_m3).toBe('estimate');
  expect(() => portableReport(parse({ assets: [{ asset_code: { nested: 'SECRET' } }] })!)).toThrow();
});

test('§7.9 Copilot rejects unsupported loss claims and cannot relabel an official number', () => {
  const kpis = { water_balance_gap_m3: 44 };
  for (const metric of ['estimated_water_loss_m3', 'potentially_affected_production_m3', 'actual_water_loss_m3', 'nrw_m3']) {
    expect(verifyCopilotNumbers(JSON.stringify([{ metric, value: 44 }]), kpis)).toBeNull();
  }
  expect(verifyCopilotNumbers('[{"metric":"water_balance_gap_m3","value":44,"label":"فاقد فعلي"}]', kpis)).toBeNull();
  expect(verifyCopilotNumbers('[{"metric":"water_balance_gap_m3","value":44}]', kpis))
    .toBe('فجوة الميزان المائي (م³): 44');
});
