import { portableReport } from './report-export';
import {expect,test} from 'bun:test';
import {parseGovernedReport,reportSourceLabel} from './governed-report';
const project='p1',start='2025-01-01',end='2025-01-08';
const base={project_id:project,period_start:start,period_end_exclusive:end,timezone:'Asia/Aden',observed_at:'2025-01-09T00:00:00Z'};
const snap={identity:{project_id:project,project_name:'test'},operation:{project_id:project,reading_coverage_percent:0},maintenance:{total_maintenance_cost:null},details:{customers:0,meters:0,readingCount:0,faultCount:0,wellCount:0,pumpCount:0,assetCount:0,invoices:[],faults:[],workOrders:[],assets:[],interruptions:[]}};
test('report details and portable export preserve Aden boundaries and original instants', () => {
  const from = '2026-12-21', until = '2026-12-22';
  const read = (reported_at: string, observed_at = '2026-12-22T08:00:00Z') =>
    parseGovernedReport({
      ...base, period_start: from, period_end_exclusive: until, observed_at,
      report_source: 'live', closure_id: null, snapshot_version: null,
      report_snapshot: { ...snap, details: { ...snap.details, faultCount: 1, faults: [{ reported_at }] } },
    }, project, from, until);
  const event = '2026-12-21T20:59:59Z';
  expect(read('2026-12-20T21:00:00Z')).not.toBeNull();
  expect(read('2026-12-20T20:59:59Z')).toBeNull();
  expect(read('2026-12-21T21:00:00Z')).toBeNull();
  expect(read(event, '2026-12-22T08:00:00')).toBeNull();
  const result = JSON.parse(portableReport(read(event)!));
  expect(result.timezone).toBe('Asia/Aden');
  expect(result.period_end_exclusive).toBe(until);
  expect(result.details.faults[0].reported_at).toBe(event);
  expect(result.observed_at).toBe('2026-12-22T08:00:00Z');
});

test('DEEP-T25 parses v2 and v1 without filling missing legacy details',()=>{
  const v2=parseGovernedReport({...base,report_source:'closed',closure_id:'c2',snapshot_version:2,report_snapshot:snap},project,start,end);
  expect(v2?.report_snapshot.maintenance?.total_maintenance_cost).toBeNull();
  expect(v2?.report_snapshot.operation.reading_coverage_percent).toBe(0);
  expect(reportSourceLabel(v2!)).toContain('v2');
  const v1=parseGovernedReport({...base,report_source:'closed_legacy',closure_id:'c1',snapshot_version:1,report_snapshot:{identity:null,operation:{production_m3:5},maintenance:null,details:null}},project,start,end);
  expect(v1?.report_snapshot.details).toBeNull();expect(v1?.report_snapshot.operation.production_m3).toBe(5);
});
test('DEEP-T12 rejects mismatched project, range, version and incomplete detail arrays',()=>{
  const v2={...base,report_source:'closed',closure_id:'c2',snapshot_version:2,report_snapshot:snap};
  expect(parseGovernedReport(v2,'other',start,end)).toBeNull();
  expect(parseGovernedReport(v2,project,start,'2025-01-09')).toBeNull();
  expect(parseGovernedReport({...v2,snapshot_version:1},project,start,end)).toBeNull();
  expect(parseGovernedReport({...v2,report_snapshot:{...snap,details:{...snap.details,invoices:null}}},project,start,end)).toBeNull();
});
