import assert from 'node:assert/strict';

const apiUrl = process.env.API_URL;
const publicKey = process.env.LOCAL_PUBLIC_API_KEY;
const password = 'A3IsolatedOnly#Run463165#2026';
if (!apiUrl || !publicKey) throw new Error('A3 Auth test requires the local API URL and public API key');

const users = {
  alpha: 'a3-alpha@test.invalid',
  beta: 'a3-beta@test.invalid',
  central: 'a3-central@test.invalid',
  projectManager: 'a3-project-manager@test.invalid',
  collector: 'a3-collector@test.invalid',
};

async function signIn(email) {
  const response = await fetch(`${apiUrl.replace(/\/$/, '')}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: publicKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  if (response.status !== 200) throw new Error(`A3 Auth sign-in failed for fixture role (HTTP ${response.status})`);
  const payload = await response.json();
  if (typeof payload.access_token !== 'string' || payload.access_token.split('.').length !== 3 ||
      typeof payload.user?.id !== 'string') {
    throw new Error('A3 Auth returned an invalid session shape; credentials suppressed');
  }
  return { token: payload.access_token, userId: payload.user.id };
}

async function api(session, path, method = 'GET', body = undefined) {
  const headers = {
    apikey: publicKey,
    Authorization: `Bearer ${session.token}`,
    Accept: 'application/json',
  };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (method === 'POST' || method === 'PATCH' || method === 'DELETE') {
    headers.Prefer = 'return=representation';
  }
  const response = await fetch(`${apiUrl.replace(/\/$/, '')}/rest/v1/${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const raw = await response.text();
  let data = null;
  try { data = raw ? JSON.parse(raw) : null; } catch { /* handled below without echoing raw payload */ }
  let error = null;
  if (!response.ok) {
    try {
      const parsed = data ?? {};
      error = { code: parsed.code ?? null, message: parsed.message ?? parsed.msg ?? null };
    } catch { error = null; }
  }
  return { status: response.status, data, error };
}

function rows(result, label) {
  assert.ok([200, 201].includes(result.status), `${label}: expected HTTP 200/201, received ${result.status}`);
  assert.ok(Array.isArray(result.data), `${label}: expected a JSON row array`);
  return result.data;
}

function oneRow(result, label) {
  const data = rows(result, label);
  assert.equal(data.length, 1, `${label}: expected exactly one affected row, received ${data.length}`);
  return data[0];
}

function assertEmpty(result, label) {
  const data = rows(result, label);
  assert.equal(data.length, 0, `${label}: RLS exposed ${data.length} rows outside the approved scope`);
}

async function rpc(session, name, args) {
  return api(session, `rpc/${name}`, 'POST', args);
}

const [alpha, beta, central, projectManager, collector] = await Promise.all([
  signIn(users.alpha), signIn(users.beta), signIn(users.central),
  signIn(users.projectManager), signIn(users.collector),
]);

const alphaProject = '00000000-0000-4000-8000-000000000924';
const betaProject = '00000000-0000-4000-8000-000000000925';

// Cross-tenant isolation: real Auth-issued sessions, independent Alpha and Beta users.
const alphaWells = rows(await api(alpha, 'wells?select=id,project_id'), 'Alpha wells');
const betaWells = rows(await api(beta, 'wells?select=id,project_id'), 'Beta wells');
assert.equal(alphaWells.length, 1, 'Alpha must see exactly its own seeded well');
assert.ok(alphaWells.every(row => row.project_id === alphaProject), 'Alpha observed a cross-tenant well');
assert.equal(betaWells.length, 1, 'Beta must see exactly its own seeded well');
assert.ok(betaWells.every(row => row.project_id === betaProject), 'Beta observed a cross-tenant well');

// Central portfolio boundary: summary/asset visibility is permitted; raw operational and financial rows are not.
const centralProfiles = rows(
  await api(central, `profiles?select=id,role,project_id&project_id=eq.${alphaProject}`),
  'Central child-project user profiles'
);
assert.equal(centralProfiles.length, 3,
  'Central with governance.users.manage must see the three eligible Alpha child-project users');
assert.ok(centralProfiles.every(profile => profile.project_id === alphaProject),
  'Central profile visibility escaped the selected child project');

const alphaProfiles = rows(
  await api(alpha, `profiles?select=id,role,project_id&project_id=eq.${alphaProject}`),
  'Alpha own profile boundary'
);
assert.equal(alphaProfiles.length, 1,
  'Alpha user must not read other users profiles through the Central user-management policy');
assert.ok(alphaProfiles[0].id === alpha.userId,
  'Alpha profile SELECT returned a profile other than the authenticated user');

const centralWells = rows(await api(central, 'wells?select=id,project_id'), 'Central portfolio wells');
assert.equal(centralWells.length, 2, 'Central must see both active child-project wells');
assert.ok(centralWells.every(row => [alphaProject, betaProject].includes(row.project_id)),
  'Central observed a well outside its child-project portfolio');
for (const table of ['customers', 'meters', 'meter_readings', 'invoices', 'payments']) {
  assertEmpty(await api(central, `${table}?select=id,project_id`), `Central direct ${table} boundary`);
}
assertEmpty(await api(central, 'water_production_meters?select=id,project_id'),
  'Central raw water-production meter boundary');

// Explicitly approved B-policy preservation. This positive result is tracked separately as A3-RLS-REV-02.
const centralInterruptions = rows(
  await api(central, 'service_interruptions?select=id,project_id&interruption_number=eq.A3-REV02-001'),
  'Central preserved service-interruption B policy'
);
assert.equal(centralInterruptions.length, 1,
  'the explicitly preserved B service-interruption SELECT policy must remain effective');

// Project-manager authorization: both delete policies and insert/update policies must work through Auth.
const updatedCustomer = oneRow(
  await api(projectManager, 'customers?id=eq.00000000-0000-4000-8000-000000000942&select=id,notes', 'PATCH', {
    notes: 'Project-manager update through preserved update-policy composition',
  }),
  'project_manager customer update'
);
assert.ok(updatedCustomer.id, 'project_manager customer update did not return the affected row');

assertEmpty(
  await api(alpha, 'customers?id=eq.00000000-0000-4000-8000-000000000948&select=id,notes', 'PATCH', {
    notes: 'cross-tenant write must not pass',
  }),
  'Alpha cross-tenant customer update through preserved B policy'
);

const deletedMeter = oneRow(
  await api(projectManager, 'meters?id=eq.00000000-0000-4000-8000-000000000941&select=id', 'DELETE'),
  'project_manager meter delete'
);
assert.ok(deletedMeter.id, 'project_manager meter delete did not return the affected row');

const deniedCustomerDelete = await api(
  projectManager,
  'customers?id=eq.00000000-0000-4000-8000-000000000940&select=id',
  'DELETE'
);
assert.ok([200, 204, 401, 403].includes(deniedCustomerDelete.status),
  'customer DELETE did not return a controlled denial/empty result');
if (Array.isArray(deniedCustomerDelete.data)) {
  assert.equal(deniedCustomerDelete.data.length, 0,
    'customer DELETE unexpectedly returned an affected row; del_customers is out of scope');
}
const customerAfterDeniedDelete = rows(
  await api(projectManager, 'customers?id=eq.00000000-0000-4000-8000-000000000940&select=id', 'GET'),
  'project_manager customer remains after denied DELETE'
);
assert.equal(customerAfterDeniedDelete.length, 1,
  'customer DELETE changed a row despite del_customers being intentionally absent');

const notification = oneRow(
  await api(projectManager, 'notifications?select=id,is_read', 'POST', {
    project_id: alphaProject,
    type: 'a3_rls_test',
    title_ar: 'A3 authorization test',
    body_ar: 'Synthetic local CI record',
    severity: 'info',
    is_read: false,
  }),
  'project_manager notification insert'
);
const updatedNotification = oneRow(
  await api(projectManager, `notifications?id=eq.${notification.id}&select=id,is_read`, 'PATCH', { is_read: true }),
  'project_manager notification update'
);
assert.equal(updatedNotification.is_read, true, 'project_manager notification update did not persist');

const kpi = oneRow(
  await api(projectManager, 'kpi_snapshots?select=id,data_completeness', 'POST', {
    project_id: alphaProject,
    period: 'A3-RLS-LOCAL-CI',
    period_start: '2026-11-01',
    period_end: '2026-11-30',
    data_completeness: 50,
  }),
  'project_manager KPI insert'
);
const updatedKpi = oneRow(
  await api(projectManager, `kpi_snapshots?id=eq.${kpi.id}&select=id,data_completeness`, 'PATCH', {
    data_completeness: 100,
  }),
  'project_manager KPI update'
);
assert.equal(Number(updatedKpi.data_completeness), 100, 'project_manager KPI update did not persist');

// Maker-checker: the collector records through the RPC; the separate project-manager Auth session approves.
const recorded = await rpc(collector, 'mizan_record_payment', {
  p_invoice_id: '00000000-0000-4000-8000-000000000944',
  p_amount: 10,
  p_payment_method: 'cash',
  p_reference_number: 'A3-AUTH-COLLECTOR-01',
  p_notes: 'Synthetic isolated CI maker-checker test',
});
assert.equal(recorded.status, 200, `collector payment recording RPC failed (HTTP ${recorded.status})`);
const recordedPayment = Array.isArray(recorded.data) ? recorded.data[0] : recorded.data;
assert.ok(recordedPayment?.id, 'collector payment recording RPC returned no payment identifier');

const approved = await rpc(projectManager, 'mizan_review_payment', {
  p_payment_id: recordedPayment.id,
  p_decision: 'approved',
  p_reason: 'Authorized separate reviewer session',
});
assert.equal(approved.status, 200, `independent project-manager approval failed (HTTP ${approved.status})`);
const approvedPayment = Array.isArray(approved.data) ? approved.data[0] : approved.data;
assert.equal(approvedPayment?.approval_status, 'approved', 'independent reviewer did not approve the payment');
const approvalActorMatches = Boolean(approvedPayment) && approvedPayment.approved_by === projectManager.userId;
assert.ok(approvalActorMatches, 'payment approval was not attributed to the authenticated reviewer');

// Self-approval must fail with the explicit invariant, not a generic permission failure.
const selfApproval = await rpc(projectManager, 'mizan_review_payment', {
  p_payment_id: '00000000-0000-4000-8000-000000000946',
  p_decision: 'approved',
  p_reason: 'Self-approval negative test',
});
assert.equal(selfApproval.status, 400, `self-approval should be rejected (HTTP ${selfApproval.status})`);
assert.equal(selfApproval.error?.message, 'PAYMENT_SELF_APPROVAL_FORBIDDEN',
  'self-approval did not return PAYMENT_SELF_APPROVAL_FORBIDDEN');

console.log('A3 Auth behavior: PASS — cross-tenant isolation, Central boundaries, preserved B interaction, project_manager operations, Maker-Checker with separate Auth sessions.');
