/// <reference types="vitest/globals" />
import { certifiedBaseline, projectCycles } from '../../src/lib/project-baseline';

const first = { period_start: '2024-02-28', period_end_exclusive: '2024-03-01', closure_id: 'A', snapshot_version: 2 as const };
const next = { ...first, period_start: '2024-03-01', period_end_exclusive: '2024-03-03', closure_id: 'B' };
const operation = { project_id: 'P', production_m3: 12, has_production_measurement: true };
const report_snapshot = { operation, identity: { project_id: 'P', design_capacity_m3_day: 18 },
  supervisory: { assets: [{}, {total: 0}] } };
const cert = { ...first, project_id: 'P', report_source: 'closed', timezone: 'Asia/Aden', report_snapshot };

test('P1-01 selects the oldest available closure regardless of order, without fabricating history', () => {
  expect(projectCycles([next, first], 'P')).toEqual([first, next]);
  expect(projectCycles([], 'P')).toEqual([]);
  for (const invalid of [null, [first,first], [{...first, project_id:'Q'}], [first, {...next,period_start:'2024-02-29'}],
    [{ ...first, period_end_exclusive:'2024-02-30' }], [{ ...first, snapshot_version:9 }]]) {
    expect(() => projectCycles(invalid, 'P')).toThrow();
  }
});
test('P1-01 preserves frozen design, zero and exclusive-end daily measurements', () => {
  expect(certifiedBaseline(cert,'P',first)).toEqual({design:18, actual:6, pumps:0});
  const actual = (patch: object) => certifiedBaseline({ ...cert, report_snapshot: { ...report_snapshot,
    operation: {...operation, ...patch} } },'P',first).actual;
  expect(actual({production_m3:0})).toBe(0);
  expect(actual({has_production_measurement:false})).toBeNull();
  expect(actual({production_m3:null})).toBeNull();
});
test('P1-01 never substitutes current values for legacy evidence', () => {
  expect(certifiedBaseline({...cert,report_source:'closed_legacy',snapshot_version:1,
    report_snapshot:{operation:{production_m3:0},identity:null}},'P',{...first,snapshot_version:1}))
    .toEqual({design:null, actual:null, pumps:null});
});
test('P1-01 rejects cross-project, substituted and out-of-period evidence', () => {
  for (const patch of [{project_id:'Q'}, {closure_id:'B'}, {period_start:next.period_start}, {report_source:'live'},
    {report_snapshot:{...report_snapshot,identity:{project_id:'Q'}}},
    {report_snapshot:{...report_snapshot,operation:{...operation,project_id:'Q'}}}]) {
    expect(() => certifiedBaseline({...cert,...patch},'P',first)).toThrow();
  }
});
