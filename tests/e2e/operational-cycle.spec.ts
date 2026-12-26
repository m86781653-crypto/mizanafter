import { test, expect, type Page, type APIRequestContext } from '@playwright/test';
import { randomUUID, createHash } from 'node:crypto';
import { access, readFile, writeFile } from 'node:fs/promises';

const apiUrl = process.env.MIZAN_A3_SUPABASE_URL;
const anonKey = process.env.MIZAN_A3_SUPABASE_ANON_KEY;
const password = 'A3IsolatedOnly#Run463165#2026';

const ids = {
  alphaProject: '00000000-0000-4000-8000-000000000924',
  betaProject: '00000000-0000-4000-8000-000000000925',
  outsideProject: '00000000-0000-4000-8000-000000000938',
  alphaMeter: '00000000-0000-4000-8000-000000000936',
  betaMeter: '00000000-0000-4000-8000-000000000937',
};

const users = {
  alpha: 'a3-alpha@test.invalid',
  beta: 'a3-beta@test.invalid',
  alphaManager: 'a3-project-manager@test.invalid',
  betaManager: 'a3-beta-manager@test.invalid',
  central: 'a3-central@test.invalid',
};

function requireRuntimeConfig(): asserts apiUrl is string {
  if (!apiUrl || !anonKey) {
    throw new Error('A3 isolated Supabase runtime configuration is incomplete');
  }
}

function authHeaders(token: string) {
  return { apikey: anonKey as string, Authorization: `Bearer ${token}` };
}

async function signIn(request: APIRequestContext, email: string): Promise<string> {
  const response = await request.post(`${apiUrl}/auth/v1/token?grant_type=password`, {
    headers: { apikey: anonKey as string, 'Content-Type': 'application/json' },
    data: { email, password },
  });
  if (!response.ok()) throw new Error(`A3 Auth password grant failed for isolated fixture user (HTTP ${response.status()})`);
  const body = await response.json() as { access_token?: string };
  if (!body.access_token) throw new Error('A3 Auth password grant returned no access token');
  return body.access_token;
}

async function restGet(request: APIRequestContext, token: string, path: string) {
  const response = await request.get(`${apiUrl}/rest/v1/${path}`, { headers: authHeaders(token) });
  if (!response.ok()) throw new Error(`A3 authenticated REST read failed (HTTP ${response.status()})`);
  return await response.json() as Array<Record<string, unknown>>;
}

async function report(request: APIRequestContext, token: string, projectId: string, start: string, end: string) {
  return request.post(`${apiUrl}/rest/v1/rpc/mizan_operational_report`, {
    headers: { ...authHeaders(token), 'Content-Type': 'application/json' },
    data: { p_project_id: projectId, p_period_start: start, p_period_end: end },
  });
}

type FailureType = 'TIMEOUT' | 'PLAYWRIGHT_ERROR' | 'ERROR' | 'UNKNOWN_ERROR' | 'NOT_APPLICABLE';

function classifyFailure(error: unknown): FailureType {
  if (error instanceof Error && (error.name === 'TimeoutError' || error.message.toLowerCase().includes('timeout'))) return 'TIMEOUT';
  if (error instanceof Error && error.name === 'PlaywrightError') return 'PLAYWRIGHT_ERROR';
  if (error instanceof Error) return 'ERROR';
  return 'UNKNOWN_ERROR';
}

type FailureScope = 'TEST_TIMEOUT' | 'LOCATOR_TIMEOUT' | 'PLAYWRIGHT_ERROR' | 'OTHER_ERROR' | 'NON_ERROR';

function classifyFailureScope(error: unknown): FailureScope {
  if (!(error instanceof Error)) return 'NON_ERROR';
  const message = error.message.toLowerCase();
  if (message.includes('test timeout')) return 'TEST_TIMEOUT';
  if (message.includes('timeout')) return 'LOCATOR_TIMEOUT';
  if (error.name === 'PlaywrightError') return 'PLAYWRIGHT_ERROR';
  return 'OTHER_ERROR';
}

async function safeVisibility(page: Page, selector: string): Promise<boolean | 'unavailable'> {
  try {
    return await page.locator(selector).first().isVisible();
  } catch {
    return 'unavailable';
  }
}

async function safeCount(page: Page, selector: string): Promise<number | 'unavailable'> {
  try {
    return await page.locator(selector).count();
  } catch {
    return 'unavailable';
  }
}

async function writeFailureContext(
  checkpoint: 'A3_LOGIN_UI_FAILURE' | 'A3_FILE_INPUT_SET_INPUT_FILES_FAILURE' | 'A3_TEST_FAILURE_UNCLASSIFIED' | 'A3_PRODUCTION_QUERY_DIAGNOSTIC',
  failureType: FailureType,
  page: Page,
  diagnostics: Record<string, boolean | number | string>,
): Promise<void> {
  const outputPath = process.env.MIZAN_A3_FAILURE_CONTEXT_PATH;
  if (!outputPath) return;

  const lines = [
    '# MIZAN A3 E2E failure context',
    'schema_version: 1',
    'checkpoint: ' + checkpoint,
    'failure_type: ' + failureType,
    'page_closed: ' + String(page.isClosed()),
    ...Object.entries(diagnostics).map(([key, value]) => key + ': ' + String(value)),
    '',
  ];
  await writeFile(outputPath, lines.join('\n'), { encoding: 'utf8', flag: 'w' });
}

async function loginFailureSnapshot(page: Page) {
  return {
    emailInputVisible: await safeVisibility(page, 'input[type="email"]'),
    passwordInputVisible: await safeVisibility(page, 'input[type="password"]'),
    loginButtonVisible: await safeVisibility(page, 'button:has-text("تسجيل الدخول")'),
    dashboardButtonVisible: await safeVisibility(page, 'button:has-text("لوحة القيادة")'),
    loginAlertCount: await safeCount(page, '[role="alert"], [aria-live="assertive"]'),
    pageClosed: page.isClosed(),
  };
}

async function loginUi(page: Page, email: string) {
  let authHttpErrorCount = 0;
  let authRequestFailureCount = 0;
  let pageErrorCount = 0;
  let consoleErrorCount = 0;
  const relevant = (rawUrl: string) => /auth|profile|user|session/i.test(rawUrl);
  page.on('console', (message) => {
    if (message.type() === 'error') consoleErrorCount += 1;
  });
  page.on('pageerror', () => { pageErrorCount += 1; });
  page.on('requestfailed', (request) => {
    if (relevant(request.url())) authRequestFailureCount += 1;
  });
  page.on('response', (response) => {
    if (response.status() >= 400 && relevant(response.url())) authHttpErrorCount += 1;
  });

  try {
    await page.goto('/');
    const emailInput = page.locator('input[type="email"]');
    await emailInput.waitFor({ state: 'visible', timeout: 45_000 });
    await emailInput.fill(email);
    await page.locator('input[type="password"]').fill(password as string);
    await page.getByRole('button', { name: 'تسجيل الدخول' }).click();
    await page.getByRole('button', { name: 'لوحة القيادة' }).waitFor({ state: 'visible', timeout: 45_000 });
  } catch (error) {
    const snapshot = await loginFailureSnapshot(page);
    const diagnostics = {
      email_input_visible: snapshot.emailInputVisible,
      password_input_visible: snapshot.passwordInputVisible,
      login_button_visible: snapshot.loginButtonVisible,
      dashboard_button_visible: snapshot.dashboardButtonVisible,
      login_alert_count: snapshot.loginAlertCount,
      auth_http_error_count: authHttpErrorCount,
      auth_request_failure_count: authRequestFailureCount,
      page_error_count: pageErrorCount,
      console_error_count: consoleErrorCount,
    };
    try { await writeFailureContext('A3_LOGIN_UI_FAILURE', classifyFailure(error), page, diagnostics); } catch { console.log('A3_FAILURE_CONTEXT_WRITE_FAILED'); }
    console.log('A3_LOGIN_UI_FAILURE_DIAGNOSTIC ' + JSON.stringify({
      checkpoint: 'A3_LOGIN_UI_FAILURE',
      failureType: classifyFailure(error),
      ...diagnostics,
    }));
    throw error;
  }
}

test.afterEach(async ({ page }, testInfo) => {
  if (testInfo.status === testInfo.expectedStatus) return;
  const outputPath = process.env.MIZAN_A3_FAILURE_CONTEXT_PATH;
  if (!outputPath) return;
  try {
    await access(outputPath);
    return;
  } catch {
    // No prior checkpoint context exists; emit only a generic failure marker.
  }
  try {
    await writeFailureContext(
      'A3_TEST_FAILURE_UNCLASSIFIED',
      classifyFailure(testInfo.errors[0]),
      page,
      { test_failed: true },
    );
  } catch {
    console.log('A3_FAILURE_CONTEXT_WRITE_FAILED');
  }
});

type DiagnosticState = boolean | number | 'unavailable' | 'not_applicable';


async function recordProductionReadiness(page: Page, checkpoint: 'AFTER_WATER_PRODUCTION_PAGE' | 'BEFORE_FILE_INPUT_WAIT') {
  const readiness = page.getByTestId('water-production-readiness');
  const attributes = {
    readiness: await readiness.getAttribute('data-readiness'),
    meters: await readiness.getAttribute('data-meters-status'),
    pumps: await readiness.getAttribute('data-pumps-status'),
    wells: await readiness.getAttribute('data-wells-status'),
    cycles: await readiness.getAttribute('data-cycles-status'),
    meterCameraMountedCount: await page.getByTestId('meter-camera-mounted').count(),
    fileInputCount: await page.locator('input[type="file"]').count(),
    pageClosed: page.isClosed(),
    metersHttpStatus: await readiness.getAttribute('data-meters-http-status'),
    metersErrorCode: await readiness.getAttribute('data-meters-error-code'),
    metersSqlState: await readiness.getAttribute('data-meters-sqlstate'),
    metersRowCount: await readiness.getAttribute('data-meters-row-count'),
    pumpsHttpStatus: await readiness.getAttribute('data-pumps-http-status'),
    pumpsErrorCode: await readiness.getAttribute('data-pumps-error-code'),
    pumpsSqlState: await readiness.getAttribute('data-pumps-sqlstate'),
    pumpsRowCount: await readiness.getAttribute('data-pumps-row-count'),
    wellsHttpStatus: await readiness.getAttribute('data-wells-http-status'),
    wellsErrorCode: await readiness.getAttribute('data-wells-error-code'),
    wellsSqlState: await readiness.getAttribute('data-wells-sqlstate'),
    wellsRowCount: await readiness.getAttribute('data-wells-row-count'),
    cyclesHttpStatus: await readiness.getAttribute('data-cycles-http-status'),
    cyclesErrorCode: await readiness.getAttribute('data-cycles-error-code'),
    cyclesSqlState: await readiness.getAttribute('data-cycles-sqlstate'),
    cyclesRowCount: await readiness.getAttribute('data-cycles-row-count'),
  };
  console.log('A3_PRODUCTION_PAGE_READINESS ' + JSON.stringify({ checkpoint, ...attributes }));
  const artifactDiagnostics: Record<string, string | number> = {
    readiness: attributes.readiness ?? 'unavailable',
    meters_status: attributes.meters ?? 'unavailable',
    meters_http_status: attributes.metersHttpStatus ?? 'unavailable',
    meters_error_code: attributes.metersErrorCode ?? 'not_applicable',
    meters_sqlstate: attributes.metersSqlState ?? 'not_applicable',
    meters_row_count: attributes.metersRowCount ?? 'not_applicable',
    pumps_status: attributes.pumps ?? 'unavailable',
    pumps_http_status: attributes.pumpsHttpStatus ?? 'unavailable',
    pumps_error_code: attributes.pumpsErrorCode ?? 'not_applicable',
    pumps_sqlstate: attributes.pumpsSqlState ?? 'not_applicable',
    pumps_row_count: attributes.pumpsRowCount ?? 'not_applicable',
    wells_status: attributes.wells ?? 'unavailable',
    wells_http_status: attributes.wellsHttpStatus ?? 'unavailable',
    wells_error_code: attributes.wellsErrorCode ?? 'not_applicable',
    wells_sqlstate: attributes.wellsSqlState ?? 'not_applicable',
    wells_row_count: attributes.wellsRowCount ?? 'not_applicable',
    cycles_status: attributes.cycles ?? 'unavailable',
    cycles_http_status: attributes.cyclesHttpStatus ?? 'unavailable',
    cycles_error_code: attributes.cyclesErrorCode ?? 'not_applicable',
    cycles_sqlstate: attributes.cyclesSqlState ?? 'not_applicable',
    cycles_row_count: attributes.cyclesRowCount ?? 'not_applicable',
  };
  await writeFailureContext('A3_PRODUCTION_QUERY_DIAGNOSTIC', 'NOT_APPLICABLE', page, artifactDiagnostics);
  return attributes;
}

async function recordPreTimeoutCheckpoint(
  checkpoint: 'AFTER_LOGIN' | 'AFTER_WATER_PRODUCTION_PAGE' | 'BEFORE_PRODUCTION_METER_CHECK' | 'BEFORE_FILE_INPUT_WAIT' | 'FILE_INPUT_WAIT_FAILED',
  page: Page,
  startedAt: bigint,
  lifecycle: {
    pageCloseEventCount: number;
    pageCrashEventCount: number;
    contextCloseEventCount: number;
    browserDisconnectedEventCount: number;
    events: Array<{ order: number; event: string; elapsedMs: number }>;
  },
  state: { firstFileInputObservedAtMs: number | null; fileInputWaitStartedAtMs: number | null },
): Promise<void> {
  const elapsedMs = Number((process.hrtime.bigint() - startedAt) / 1_000_000n);
  let fileInputCount: DiagnosticState = 'unavailable';
  let fileInputVisible: DiagnosticState = 'unavailable';
  let fileInputEnabled: DiagnosticState = 'unavailable';

  if (!page.isClosed()) {
    try {
      fileInputCount = await page.locator('input[type="file"]').count();
      if (typeof fileInputCount === 'number' && fileInputCount > 0) {
        if (state.firstFileInputObservedAtMs === null) state.firstFileInputObservedAtMs = elapsedMs;
        try {
          fileInputVisible = await page.locator('input[type="file"]').first().isVisible();
          fileInputEnabled = await page.locator('input[type="file"]').first().isEnabled();
        } catch {
          fileInputVisible = 'unavailable';
          fileInputEnabled = 'unavailable';
        }
      } else {
        fileInputVisible = 'not_applicable';
        fileInputEnabled = 'not_applicable';
      }
    } catch {
      fileInputCount = 'unavailable';
    }
  }

  if (checkpoint === 'BEFORE_FILE_INPUT_WAIT') state.fileInputWaitStartedAtMs = elapsedMs;
  const waitElapsedMs = state.fileInputWaitStartedAtMs === null ? 'not_applicable' : elapsedMs - state.fileInputWaitStartedAtMs;
  console.log('A3_PRE_TIMEOUT_CHECKPOINT ' + JSON.stringify({
    checkpoint,
    elapsedMs,
    pageClosed: page.isClosed(),
    fileInputCount,
    fileInputVisible,
    fileInputEnabled,
    firstFileInputObservedAtMs: state.firstFileInputObservedAtMs ?? 'not_observed',
    fileInputWaitElapsedMs: waitElapsedMs,
    lifecycle: {
      pageCloseEventCount: lifecycle.pageCloseEventCount,
      pageCrashEventCount: lifecycle.pageCrashEventCount,
      contextCloseEventCount: lifecycle.contextCloseEventCount,
      browserDisconnectedEventCount: lifecycle.browserDisconnectedEventCount,
      events: lifecycle.events.slice(0, 8),
    },
  }));
}

test('A.3 operational cycle, governed reporting, dashboard, tenant RLS and central tenant access', async ({ page, browser, request }) => {
  requireRuntimeConfig();

  // Record lifecycle signals only; never capture URLs, page content, headers, or request data.
  const lifecycleStartedAt = process.hrtime.bigint();
  const lifecycleEvents: Array<{ order: number; event: string; elapsedMs: number }> = [];
  let pageCloseEventCount = 0;
  let pageCrashEventCount = 0;
  let contextCloseEventCount = 0;
  let browserDisconnectedEventCount = 0;
  const recordLifecycleEvent = (event: 'PAGE_CLOSE' | 'PAGE_CRASH' | 'CONTEXT_CLOSE' | 'BROWSER_DISCONNECTED') => {
    if (event === 'PAGE_CLOSE') pageCloseEventCount += 1;
    if (event === 'PAGE_CRASH') pageCrashEventCount += 1;
    if (event === 'CONTEXT_CLOSE') contextCloseEventCount += 1;
    if (event === 'BROWSER_DISCONNECTED') browserDisconnectedEventCount += 1;
    if (lifecycleEvents.length < 8) {
      lifecycleEvents.push({
        order: lifecycleEvents.length + 1,
        event,
        elapsedMs: Number((process.hrtime.bigint() - lifecycleStartedAt) / 1_000_000n),
      });
    }
  };
  page.on('close', () => recordLifecycleEvent('PAGE_CLOSE'));
  page.on('crash', () => recordLifecycleEvent('PAGE_CRASH'));
  page.context().on('close', () => recordLifecycleEvent('CONTEXT_CLOSE'));
  browser.on('disconnected', () => recordLifecycleEvent('BROWSER_DISCONNECTED'));

  const preTimeoutState = { firstFileInputObservedAtMs: null as number | null, fileInputWaitStartedAtMs: null as number | null };
  const lifecycleSnapshot = () => ({
    pageCloseEventCount,
    pageCrashEventCount,
    contextCloseEventCount,
    browserDisconnectedEventCount,
    events: lifecycleEvents,
  });

  const alphaToken = await signIn(request, users.alpha);
  const betaToken = await signIn(request, users.beta);
  const alphaManager = await signIn(request, users.alphaManager);
  const betaManager = await signIn(request, users.betaManager);
  const centralToken = await signIn(request, users.central);

  // Operational users see their own profile, while authorized governance can also see its child-project users.
  // These are real Auth user sessions; service_role is never used for authorization proof.
  const alphaOwnProfile = await restGet(request, alphaToken, 'profiles?select=id');
  const alphaOtherProfile = await restGet(request, alphaToken, 'profiles?id=eq.00000000-0000-4000-8000-000000000927&select=id');
  const betaOwnProfile = await restGet(request, betaToken, 'profiles?select=id');
  const betaOtherProfile = await restGet(request, betaToken, 'profiles?id=eq.00000000-0000-4000-8000-000000000926&select=id');
  const centralProfiles = await restGet(request, centralToken, 'profiles?select=id');
  const centralSubtenantProfiles = await restGet(request, centralToken, 'profiles?id=in.(00000000-0000-4000-8000-000000000926,00000000-0000-4000-8000-000000000927)&select=id');
  expect(alphaOwnProfile.map((row) => row.id)).toEqual(['00000000-0000-4000-8000-000000000926']);
  expect(alphaOtherProfile).toHaveLength(0);
  expect(betaOwnProfile.map((row) => row.id)).toEqual(['00000000-0000-4000-8000-000000000927']);
  expect(betaOtherProfile).toHaveLength(0);
  expect(centralProfiles.map((row) => row.id).sort()).toEqual([
    '00000000-0000-4000-8000-000000000926',
    '00000000-0000-4000-8000-000000000927',
    '00000000-0000-4000-8000-000000000928',
    '00000000-0000-4000-8000-000000000929',
    '00000000-0000-4000-8000-000000000930',
    '00000000-0000-4000-8000-000000000931',
  ]);
  expect(centralSubtenantProfiles.map((row) => row.id).sort()).toEqual([
    '00000000-0000-4000-8000-000000000926',
    '00000000-0000-4000-8000-000000000927',
  ]);

  // E — actual independent Auth sessions; never use service_role for an authorization assertion.
  const alphaOwnProject = await restGet(request, alphaToken, `projects?id=eq.${ids.alphaProject}&select=id,name_ar`);
  const alphaOtherProject = await restGet(request, alphaToken, `projects?id=eq.${ids.betaProject}&select=id,name_ar`);
  const betaOwnProject = await restGet(request, betaToken, `projects?id=eq.${ids.betaProject}&select=id,name_ar`);
  const betaOtherProject = await restGet(request, betaToken, `projects?id=eq.${ids.alphaProject}&select=id,name_ar`);
  expect(alphaOwnProject).toHaveLength(1);
  expect(alphaOtherProject).toHaveLength(0);
  expect(betaOwnProject).toHaveLength(1);
  expect(betaOtherProject).toHaveLength(0);

  const alphaOwnMeter = await restGet(request, alphaToken, `water_production_meters?id=eq.${ids.alphaMeter}&select=id,project_id`);
  const alphaOtherMeter = await restGet(request, alphaToken, `water_production_meters?id=eq.${ids.betaMeter}&select=id,project_id`);
  expect(alphaOwnMeter).toHaveLength(1);
  expect(alphaOtherMeter).toHaveLength(0);

  const betaCrossProjectReadings = await restGet(request, betaToken, `pump_operation_cycles?project_id=eq.${ids.alphaProject}&select=id,project_id`);
  expect(betaCrossProjectReadings).toHaveLength(0);

  const centralProjects = await restGet(request, centralToken, 'projects?select=id,name_ar&order=name_ar.asc');
  const centralProjectIds = centralProjects.map((row) => row.id);
  expect(centralProjectIds).toContain(ids.alphaProject);
  expect(centralProjectIds).toContain(ids.betaProject);
  expect(centralProjectIds).not.toContain(ids.outsideProject);

  const centralMeters = await restGet(request, centralToken, `water_production_meters?select=id,project_id&id=in.(${ids.alphaMeter},${ids.betaMeter})`);
  expect(centralMeters).toHaveLength(0);

  const crossTenantReport = await report(request, alphaToken, ids.betaProject, '2026-01-01', '2027-01-01');
  if (crossTenantReport.ok()) {
    const body = await crossTenantReport.json() as { production_m3?: number; reading_count?: number; fault_count?: number };
    if (Number(body.production_m3 ?? 0) !== 0 || Number(body.reading_count ?? 0) !== 0 || Number(body.fault_count ?? 0) !== 0) {
      throw new Error('SECURITY STOP: cross-tenant operational report exposed another tenant data');
    }
  } else if (crossTenantReport.status() === 400) {
    const responseBody = await crossTenantReport.text();
    const safeResponseBody = responseBody
      .replace(/Bearer\\s+\\S+/gi, 'Bearer [REDACTED]')
      .replace(/eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}/g, '[REDACTED_JWT]')
      .replace(/sb_(?:secret|publishable)_[A-Za-z0-9_-]+/g, '[REDACTED_SUPABASE_KEY]')
      .slice(0, 2000);
    let expectedProjectForbidden = false;
    try {
      const errorBody: unknown = JSON.parse(responseBody);
      expectedProjectForbidden =
        typeof errorBody === 'object' &&
        errorBody !== null &&
        'code' in errorBody &&
        errorBody.code === 'P0001' &&
        'message' in errorBody &&
        errorBody.message === 'REPORT_PROJECT_FORBIDDEN';
    } catch {
      expectedProjectForbidden = false;
    }
    if (!expectedProjectForbidden) {
      throw new Error(`A3 cross-tenant report returned unexpected HTTP 400; response body (redacted, max 2000 chars): ${safeResponseBody || '[empty]'}`);
    }
  } else if (![401, 403, 404].includes(crossTenantReport.status())) {
    const responseBody = await crossTenantReport.text();
    const safeResponseBody = responseBody
      .replace(/Bearer\\s+\\S+/gi, 'Bearer [REDACTED]')
      .replace(/eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}/g, '[REDACTED_JWT]')
      .replace(/sb_(?:secret|publishable)_[A-Za-z0-9_-]+/g, '[REDACTED_SUPABASE_KEY]')
      .slice(0, 2000);
    throw new Error(`A3 cross-tenant report returned unexpected HTTP ${crossTenantReport.status()}; response body (redacted, max 2000 chars): ${safeResponseBody || '[empty]'}`);
  }

  const crossTenantStorage = await request.post(
    `${apiUrl}/storage/v1/object/meter-readings/${ids.betaProject}/production/${ids.betaMeter}/a3-cross-tenant-denial.png`,
    {
      headers: { ...authHeaders(alphaToken), 'Content-Type': 'image/png', 'x-upsert': 'false' },
      data: await readFile('tests/fixtures/production-meter-start.png'),
    },
  );
  if (crossTenantStorage.ok()) {
    throw new Error('SECURITY STOP: subtenant Alpha uploaded evidence into subtenant Beta storage path');
  }

  // Verify the actual isolated Edge runtime TLS path before any governed capture.
  const tlsProbe = await request.post(`${apiUrl}/functions/v1/mizan-ocr-transport-probe`, {
    headers: { ...authHeaders(alphaToken), 'Content-Type': 'application/octet-stream' },
    data: await readFile('tests/fixtures/governed-tls-probe.png'),
  });
  expect(tlsProbe.status(), 'Edge TLS positive/negative trust probe').toBe(200);
  expect(await tlsProbe.json()).toMatchObject({ passed: true });

  // Retain the denial of the obsolete direct entry point, and test the two
  // business-validation cases through the actual governed image path.
  const obsolete = await request.post(`${apiUrl}/rest/v1/rpc/mizan_capture_water_production_reading`, {
    headers: authHeaders(alphaToken), data: {
      p_production_meter_id: ids.alphaMeter, p_reading_value: 1000, p_capture_phase: 'start',
      p_detected_serial_number: 'MIZANPRODXX', p_ai_confidence: 95, p_ai_model: 'isolated-fixture',
      p_image_url: `${ids.alphaProject}/production/${ids.alphaMeter}/invalid.png`,
    },
  });
  expect(obsolete.status()).toBe(403);
  for (const probe of [
    { value: 1000, image: 'governed-prod-wrong.png' },
    { value: -1, image: 'governed-prod-start.png', reason: 'NUMERIC_READING_UNVERIFIED' },
  ]) {
    const id = randomUUID();
    const image = await readFile('tests/fixtures/' + probe.image);
    const path = `${ids.alphaProject}/production/${ids.alphaMeter}/${id}.png`;
    const upload = await request.post(`${apiUrl}/storage/v1/object/meter-readings/${path}`, {
      headers: { ...authHeaders(alphaToken), 'Content-Type': 'image/png', 'x-upsert': 'false' }, data: image,
    });
    expect(upload.ok(), 'isolated evidence upload').toBe(true);
    const observed = await request.post(`${apiUrl}/functions/v1/mizan-subscriber-capture`, {
      headers: authHeaders(alphaToken),
      data: { kind: 'production', evidence_sha256: createHash('sha256').update(image).digest('hex'), capture: {
        capture_id: id, project_id: ids.alphaProject, meter_id: ids.alphaMeter,
        pump_id: '00000000-0000-4000-8000-000000000934', cycle_id: null, phase: 'start',
        reading_value: probe.value, captured_at: new Date().toISOString(), extension: 'png',
        detected_serial: 'MIZANPRODXX', ai_confidence: 95, ai_model: 'isolated-fixture',
      }},
    });
    expect(observed.status(), 'governed capture response').toBe(200);
    expect(await observed.json()).toMatchObject({
      status: 'conflict_requires_review', capture_id: id, ...(probe.reason ? {reason: probe.reason} : {}),
    });
  }
  expect(await restGet(request, alphaToken, `pump_operation_cycles?project_id=eq.${ids.alphaProject}&select=id`)).toEqual([]);
  expect(await restGet(request, alphaToken, `water_production_readings?project_id=eq.${ids.alphaProject}&select=id`)).toEqual([]);

  // B — full application cycle through the real UI, OCR, Storage and authenticated RPCs.
  await loginUi(page, users.alpha);
  await recordPreTimeoutCheckpoint('AFTER_LOGIN', page, lifecycleStartedAt, lifecycleSnapshot(), preTimeoutState);
  await page.getByRole('navigation').getByRole('button', { name: 'البنية التحتية', exact: true }).click();
  await page.getByRole('button', { name: 'عدادات الإنتاج والضخ', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'إنتاج المياه وتشغيل المضخات' })).toBeVisible({ timeout: 45_000 });
  await recordPreTimeoutCheckpoint('AFTER_WATER_PRODUCTION_PAGE', page, lifecycleStartedAt, lifecycleSnapshot(), preTimeoutState);
  await expect(page.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness', /^(ready|empty|error)$/);
  const pageReadiness = await recordProductionReadiness(page, 'AFTER_WATER_PRODUCTION_PAGE');
  expect(pageReadiness.readiness).toBe('ready');
  expect(pageReadiness.meters).toBe('success');
  expect(pageReadiness.pumps).toBe('success');
  expect(pageReadiness.wells).toBe('success');
  expect(pageReadiness.cycles).toBe('success');
  expect(pageReadiness.meterCameraMountedCount).toBe(1);
  expect(pageReadiness.fileInputCount).toBe(1);
  // Sample page readiness before any meter/file-input interaction; no page text or HTML is collected.
  await recordPreTimeoutCheckpoint('BEFORE_PRODUCTION_METER_CHECK', page, lifecycleStartedAt, lifecycleSnapshot(), preTimeoutState);

  // The second dashboard must receive a private invalidation before the new production is visible.
  const realtimePage = await page.context().newPage();
  let productionSignal = false;
  realtimePage.on('websocket', socket => socket.on('framereceived', ({payload}) => {
    const frame = payload.toString();
    if (frame.includes('mizan-metrics:' + ids.alphaProject) && frame.includes('production-changed')) productionSignal = true;
  }));
  await realtimePage.goto('/');
  await realtimePage.getByRole('button', { name: 'لوحة القيادة' }).waitFor({ state: 'visible', timeout: 45_000 });
  await realtimePage.getByRole('navigation').getByRole('button', { name: 'البنية التحتية', exact: true }).click();
  await realtimePage.getByRole('button', { name: 'عدادات الإنتاج والضخ', exact: true }).click();
  await expect(realtimePage.getByRole('heading', { name: 'إنتاج المياه وتشغيل المضخات' })).toBeVisible({ timeout: 45_000 });
  await realtimePage.getByRole('button', { name: 'لوحة القيادة' }).click();
  await expect(realtimePage.getByRole('heading', { name: /لوحة قيادة/ })).toBeVisible({ timeout: 30_000 });

  const fileInput = page.locator('input[type="file"]').first();
  const readingInput = page.locator('input[inputmode="decimal"]').first();
  let cycleManualActionCount = 0;

  await recordPreTimeoutCheckpoint('BEFORE_FILE_INPUT_WAIT', page, lifecycleStartedAt, lifecycleSnapshot(), preTimeoutState);
  await recordProductionReadiness(page, 'BEFORE_FILE_INPUT_WAIT');
  const pageClosedBeforeFileInput = page.isClosed();
  try {
    await fileInput.setInputFiles('tests/fixtures/governed-prod-start.png');
  } catch (error) {
    await recordPreTimeoutCheckpoint('FILE_INPUT_WAIT_FAILED', page, lifecycleStartedAt, lifecycleSnapshot(), preTimeoutState);
    const diagnostics = {
      project_selection_message_visible: await safeVisibility(page, 'text="اختر مشروعاً للبدء"'),
      no_production_meter_message_visible: await safeVisibility(page, 'text="لا يوجد عداد إنتاج مسجل"'),
      production_heading_visible: await safeVisibility(page, 'h1:has-text("إنتاج المياه وتشغيل المضخات"), h2:has-text("إنتاج المياه وتشغيل المضخات")'),
      file_input_count: await safeCount(page, 'input[type="file"]'),
      camera_open_button_count: await safeCount(page, 'button:has-text("فتح الكاميرا للالتقاط")'),
      system_camera_button_count: await safeCount(page, 'button:has-text("كاميرا النظام")'),
      camera_video_count: await safeCount(page, 'video[aria-label="معاينة كاميرا عداد المياه"]'),
      reading_input_count: await safeCount(page, 'input[inputmode="decimal"]'),
    };
    try { await writeFailureContext('A3_FILE_INPUT_SET_INPUT_FILES_FAILURE', classifyFailure(error), page, diagnostics); } catch { console.log('A3_FAILURE_CONTEXT_WRITE_FAILED'); }
    console.log('A3_FILE_INPUT_DOM_DIAGNOSTIC ' + JSON.stringify({
      checkpoint: 'A3_FILE_INPUT_SET_INPUT_FILES_FAILURE',
      failureType: classifyFailure(error),
      failureScope: classifyFailureScope(error),
      pageClosedBeforeFileInput,
      pageClosedAtCatch: page.isClosed(),
      lifecycle: {
        pageCloseEventCount,
        pageCrashEventCount,
        contextCloseEventCount,
        browserDisconnectedEventCount,
        events: lifecycleEvents,
      },
      ...diagnostics,
    }));
    throw error;
  }
  cycleManualActionCount += 1;
  await expect(readingInput).toHaveValue('1000', { timeout: 90_000 }); // A-AUTO-01: clear start-image OCR and serial match.

  // A-AUTO-05 — record the actual UI behavior of the editable OCR reading field.
  await readingInput.fill('1001');
  await expect(readingInput).toHaveValue('1001');
  await expect(page.getByRole('alert').filter({hasText:'القراءة لا تطابق الصورة'})).toBeVisible();
  await expect(page.getByRole('button', { name: /بدء دورة التشغيل/ })).toBeDisabled();
  await readingInput.fill('1000');
  await expect(page.getByRole('button', { name: /بدء دورة التشغيل/ })).toBeEnabled();

  await page.getByRole('button', { name: /بدء دورة التشغيل/ }).click();
  cycleManualActionCount += 1;
  await expect(page.getByText('المضخة في دورة تشغيل')).toBeVisible({ timeout: 30_000 });

  await fileInput.setInputFiles('tests/fixtures/governed-prod-stop.png');
  cycleManualActionCount += 1;
  await expect(readingInput).toHaveValue('1125', { timeout: 90_000 }); // A-AUTO-02: clear stop-image OCR and serial match.

  await page.getByRole('button', { name: /تسجيل إيقاف المضخة وحساب الإنتاج/ }).click();
  cycleManualActionCount += 1;
  await expect(page.getByText('آخر دورات التشغيل')).toBeVisible();
  const productionLabel = new Intl.NumberFormat('en-US', { maximumFractionDigits: 2 }).format(125) + ' م³';
  await expect(page.locator('body')).toContainText(productionLabel, { timeout: 45_000 }); // A-AUTO-03.

  const cycles = await restGet(request, alphaToken, `pump_operation_cycles?project_id=eq.${ids.alphaProject}&select=id,status,production_m3,started_at,stopped_at,started_by,stopped_by&order=started_at.desc`);
  expect(cycles).toHaveLength(1);
  expect(cycles[0].status).toBe('completed');
  expect(Number(cycles[0].production_m3)).toBe(125);
  expect(cycles[0].started_by).toBe('00000000-0000-4000-8000-000000000926');
  expect(cycles[0].stopped_by).toBe('00000000-0000-4000-8000-000000000926');

  const capturedReadings = await restGet(request, alphaToken, `water_production_readings?project_id=eq.${ids.alphaProject}&select=reading_value,capture_phase,status,captured_by,image_url&order=captured_at.asc`);
  expect(capturedReadings.map((row) => Number(row.reading_value))).toEqual([1000, 1125]);
  expect(capturedReadings.map((row) => row.capture_phase)).toEqual(['start', 'stop']);
  expect(capturedReadings.every((row) => row.captured_by === '00000000-0000-4000-8000-000000000926')).toBe(true);
  expect(capturedReadings.every((row) => typeof row.image_url === 'string' && row.image_url.length > 0)).toBe(true);

  // C — governed operational report must aggregate the completed cycle for the cycle's Aden date.
  const cycleDate = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Aden',
    year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date(String(cycles[0].stopped_at)));
  const nextDate = new Date(Date.parse(`${cycleDate}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);
  // M3 separates operator metrics from the manager's full report.
  const deniedReport = await report(request, alphaToken, ids.alphaProject, cycleDate, nextDate);
  expect(deniedReport.status()).toBe(403);
  expect(await deniedReport.json()).toMatchObject({ code: '42501', message: 'REPORT_ACCESS_FORBIDDEN' });
  const reportResponse = await report(request, alphaManager, ids.alphaProject, cycleDate, nextDate);
  if (!reportResponse.ok()) throw new Error(`A3 operational report RPC failed (HTTP ${reportResponse.status()})`);
  const operationalReport = await reportResponse.json() as { production_m3?: number; project_id?: string };
  expect(operationalReport.project_id).toBe(ids.alphaProject);
  expect(Number(operationalReport.production_m3)).toBe(125);

  // D — Dashboard load and private Realtime delivery are mandatory.
  await page.getByRole('button', { name: 'لوحة القيادة' }).click();
  await expect(page.getByRole('heading', { name: /لوحة قيادة/ })).toBeVisible({ timeout: 30_000 });
  const dashboardProduction = page.getByRole('heading', { name: 'الإنتاج المقاس (P)', level: 2, exact: true }).locator('..');
  await expect(dashboardProduction.getByText(productionLabel, { exact: true })).toBeVisible();

  await expect.poll(() => productionSignal, {timeout:15_000}).toBe(true);
  const observedCard = realtimePage.getByRole('heading', { name: 'الإنتاج المقاس (P)', level: 2, exact: true }).locator('..');
  await expect(observedCard.getByText(productionLabel,{exact:true})).toBeVisible({timeout:15_000});

  // Trusted historical fixtures on either side of 21:00 UTC (midnight in Aden).
  for (const [start, end, expected] of [['2025-01-01', '2025-01-02', 7], ['2025-01-02', '2025-01-03', 11]] as const) {
    const deniedDaily = await report(request, betaToken, ids.betaProject, start, end);
    expect(deniedDaily.status()).toBe(403);
    expect(await deniedDaily.json()).toMatchObject({ code: '42501', message: 'REPORT_ACCESS_FORBIDDEN' });
    const daily = await report(request, betaManager, ids.betaProject, start, end);
    expect(daily.ok()).toBe(true);
    expect(Number((await daily.json()).production_m3)).toBe(expected);
  }

  // F — central governance session can navigate between both child projects, but not the unrelated tenant.
  const centralContext = await browser.newContext();
  const centralPage = await centralContext.newPage();
  await loginUi(centralPage, users.central);
  await expect(centralPage.getByRole('heading', { name: 'إدارة المشاريع' })).toBeVisible({ timeout: 45_000 });
  const portfolio = centralPage.getByRole('table');
  await expect(portfolio).toContainText('A3 Project Alpha');
  await expect(portfolio).toContainText('A3 Project Beta');
  await expect(portfolio).not.toContainText('A3 Out Of Scope');
  await expect(centralPage.getByText('المشاريع النشطة')).toBeVisible();
  await centralPage.getByRole('button',{name:'فتح A3 Project Beta'}).click();
  await expect(centralPage.getByRole('heading', { name: 'لوحة قيادة A3 Project Beta' })).toBeVisible({ timeout: 30_000 });
  await centralPage.getByRole('button',{name:'المشاريع',exact:true}).click();
  await centralPage.getByRole('button',{name:'فتح A3 Project Alpha'}).click();
  await expect(centralPage.getByRole('heading', { name: 'لوحة قيادة A3 Project Alpha' })).toBeVisible({ timeout: 30_000 });
  await centralPage.getByRole('button',{name:'المشاريع',exact:true}).click();
  await centralPage.getByRole('button',{name:'التقارير والتحليلات',exact:true}).click();
  const summary = centralPage.getByRole('region',{name:'ملخص المحفظة'});
  await expect(summary).toContainText('من 2');
  await expect(summary).toContainText('الفاقد المائي NRW');
  await expect(summary).toContainText('نسبة التحصيل');
  await expect(centralPage.getByRole('table')).not.toContainText('A3 Out Of Scope');
  await centralContext.close();

  // A-AUTO-04 counts only the four primary capture/start/capture/stop workflow actions.
  const actionCountStatus = cycleManualActionCount === 4 ? 'PASS' : 'OBSERVATION';
  console.log('A3_ACCEPTANCE_RESULT ' + JSON.stringify({
    'A-AUTO-01': 'PASS',
    'A-AUTO-02': 'PASS',
    'A-AUTO-03': 'PASS',
    'A-AUTO-04': actionCountStatus + ': primary manual action count=' + cycleManualActionCount + ', target=4',
    'A-AUTO-05': 'PASS: mismatched OCR blocks submission until corrected',
    B: 'PASS: start capture -> Storage -> capture RPC -> start RPC -> stop capture -> Storage -> capture RPC -> stop RPC',
    C: 'PASS: mizan_operational_report production_m3=125',
    D: 'PASS: Dashboard on load and private Realtime production update',
    E: 'PASS: independent subtenant sessions; cross-project reads empty; cross-tenant Storage upload denied',
    F: 'PASS: central governance navigated Alpha and Beta; unrelated tenant excluded',
    G: 'PASS: authorized portfolio of two projects with IWA and collection indicators',
  }));
  await realtimePage.close();
});
