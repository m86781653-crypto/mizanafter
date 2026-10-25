export interface AuthoritativeQueryResult {
  error?: unknown;
}

/** Returns a stable failure code instead of allowing partial AI analysis. */
export function getCopilotDataFailure(
  results: readonly AuthoritativeQueryResult[],
  operationalReport: unknown,
): 'AUTHORITATIVE_DATA_QUERY_FAILED' | 'OPERATIONAL_REPORT_UNAVAILABLE' | null {
  if (results.some((result) => result?.error != null)) {
    return 'AUTHORITATIVE_DATA_QUERY_FAILED';
  }
  if (!isOperationalReportAvailable(operationalReport)) {
    return 'OPERATIONAL_REPORT_UNAVAILABLE';
  }
  return null;
}

/** A missing/null/empty report is unavailable evidence, not a report of zero activity. */
export function isOperationalReportAvailable(report: unknown): boolean {
  if (report == null) return false;
  if (Array.isArray(report)) return report.length > 0 && report[0] != null;
  if (typeof report !== 'object') return false;
  return Object.keys(report).length > 0;
}

/** Regular Copilot users may analyze only active projects. */
export function isCopilotProjectActive(status: unknown): boolean {
  return status === 'active';
}
