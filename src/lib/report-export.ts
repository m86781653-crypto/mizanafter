import type { Profile, Project } from '../types';
import type { GovernedReport } from './governed-report';
import { roleAccess } from './page-access';

// Mirror the project report route. The SECURITY INVOKER RPC remains authoritative.
export function canRequestProjectReport(
  userId: string | undefined,
  profile: Pick<Profile, 'id' | 'role' | 'tenant_id' | 'project_id'> | null,
  project: Pick<Project, 'id' | 'tenant_id'> | null,
): boolean {
  return Boolean(userId && profile && profile.id === userId && project && profile.tenant_id
    && project.tenant_id === profile.tenant_id && project.id === profile.project_id
    && profile.role !== 'central_governance' && roleAccess[profile.role]?.includes('reports'));
}

// The transfer format is independent of display language, CSV escaping and RPC internals.
// Do not spread a snapshot into an export. Future RPC fields are private by default.
function fields(row: Record<string, unknown>, names: string[]) {
  return Object.fromEntries(names.map(name => {
    const value = row[name];
    if (value == null || typeof value === 'string' || typeof value === 'boolean' ||
        (typeof value === 'number' && Number.isFinite(value))) return [name, value ?? null];
    throw new TypeError('Invalid report field');
  }));
}

export function portableReport(report: GovernedReport): string {
  const { operation, maintenance, details, identity } = report.report_snapshot;
  if (report.report_source === 'closed_legacy' || !details || !maintenance || !identity) {
    throw new TypeError('Incomplete report');
  }
  const comparable = operation.data_quality?.water_balance_is_comparable === true;
  const measured = operation.water_balance_has_production === true;
  const recorded = operation.water_balance_has_consumption === true;
  return JSON.stringify({
    schema: 'mizan.project-report.v1',
    project_id: report.project_id,
    project_name: identity.project_name,
    period_start: report.period_start,
    period_end_exclusive: report.period_end_exclusive,
    timezone: report.timezone,
    report_source: report.report_source,
    observed_at: report.observed_at,
    closure_id: report.closure_id,
    snapshot_version: report.snapshot_version,
    semantics: {
      service_interruption_count: 'started_in_period',
      interruptions: 'overlapping_period',
      potentially_affected_production_m3: 'estimate',
    },
    operation: {
      ...fields(operation, [
        'period_new_invoiced_amount', 'invoiced_amount', 'approved_collected_amount',
        'current_outstanding_amount', 'collection_efficiency_percent', 'invoice_count',
        'reading_count', 'reading_anomaly_count', 'reading_coverage_percent', 'open_fault_count',
        'open_maintenance_count', 'service_interruption_count', 'open_service_interruption_count',
        'coverage_equivalent_person_days', 'system_input_m3', 'billed_consumption_m3',
        'nrw_m3', 'nrw_percent', 'water_balance_adjusted_gap_m3',
      ]),
      water_balance_is_comparable: comparable,
      ...fields({
        production_m3: measured ? operation.production_m3 : null,
        recorded_consumption_m3: recorded ? operation.recorded_consumption_m3 : null,
        water_balance_gap_m3: comparable ? operation.water_balance_gap_m3 : null,
        tank_storage_delta_m3: operation.tank_storage_adjusted === true ? operation.tank_storage_delta_m3 : null,
      }, ['production_m3', 'recorded_consumption_m3', 'water_balance_gap_m3', 'tank_storage_delta_m3']),
    },
    maintenance: fields(maintenance, [
      'work_orders_created', 'work_orders_completed', 'work_orders_closed', 'work_orders_open_at_end',
      'faults_reported', 'total_maintenance_cost', 'total_downtime_hours', 'in_period_interruption_hours',
      'average_resolution_hours',
    ]),
    details: {
      ...fields(details, ['customers', 'meters', 'readingCount', 'faultCount', 'wellCount', 'pumpCount', 'assetCount']),
      invoices: details.invoices.map(row => fields(row, [
        'invoice_number', 'issue_date', 'total_amount', 'grand_total', 'amount_paid', 'balance', 'status',
      ])),
      faults: details.faults.map(row => fields(row, ['fault_number', 'reported_at', 'fault_type', 'severity', 'status'])),
      workOrders: details.workOrders.map(row => fields(row, [
        'work_order_number', 'type', 'priority', 'status', 'assigned_to', 'created_at', 'scheduled_date', 'completed_date', 'closed_at',
      ])),
      assets: details.assets.map(row => fields(row, ['asset_code', 'name_ar', 'category', 'status', 'purchase_cost'])),
      interruptions: details.interruptions.map(row => fields(row, [
        'interruption_number', 'started_at', 'interruption_type', 'severity', 'status',
        'affected_subscribers', 'potentially_affected_production_m3', 'coverage_equivalent_person_days',
      ])),
    },
  });
}

export function downloadReport(report: GovernedReport, name: string, format: 'csv' | 'json', content: string) {
  const type = format === 'csv' ? 'text/csv' : 'application/json';
  const url = URL.createObjectURL(new Blob([content], { type: type + ';charset=utf-8' }));
  try {
    const link = document.createElement('a');
    link.href = url;
    link.download = [name, report.project_id, report.period_start, 'until', report.period_end_exclusive].join('_') + '.' + format;
    link.click();
  } finally {
    URL.revokeObjectURL(url);
  }
}
