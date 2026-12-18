import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';

const apiUrl = process.env.API_URL;
const publicKey = process.env.LOCAL_PUBLIC_API_KEY;
const password = 'A3IsolatedOnly#Run463165#2026';
if (!apiUrl || !publicKey) throw new Error('A3 Auth test requires the local API URL and public API key');

const loopback = new Set(['127.0.0.1', 'localhost', '[::1]']);
assert(loopback.has(new URL(apiUrl).hostname), 'A3 Auth tests require loopback');
const dbUrl = process.env.DB_URL;
if (dbUrl) assert(loopback.has(new URL(dbUrl).hostname), 'A3 seed requires loopback Postgres');

const ids = new Map();
const run = randomUUID().slice(0, 8);
function fixtureId(template) {
  if (!ids.has(template)) ids.set(template, randomUUID());
  return ids.get(template);
}
function fixtureEmail(template) {
  return template.replace('@test.invalid', `-${run}@test.invalid`);
}
function sql(input) {
  const args = ['-XqAt', '-v', 'ON_ERROR_STOP=1'];
  const command = dbUrl ? 'psql' : 'docker';
  const params = dbUrl ? [...args, dbUrl] : [
    'exec', '-i', 'supabase_db_mizanafter-supabase', 'psql', ...args, '-U', 'postgres', '-d', 'postgres',
  ];
  execFileSync(command, params, { input, stdio: ['pipe', 'ignore', 'inherit'] });
}

const seed = ['runtime_operational_cycle_e2e_fixture.sql', 'a3_rls_authorization_fixture.sql']
  .map(name => readFileSync(new URL(name, import.meta.url), 'utf8')
    .replace(/00000000-0000-4000-8000-0000000009\d{2}/g, fixtureId)
    .replace(/[a-z0-9-]+@test\.invalid/g, fixtureEmail)).join('\n');
const readerId = randomUUID();
const adminId = randomUUID();
const readerEmail = fixtureEmail('a3-reader@test.invalid');
const adminEmail = fixtureEmail('a3-platform@test.invalid');
const disposableTenant = randomUUID();
const disposableProject = randomUUID();
const tariffId = randomUUID();
const tierId = randomUUID();
const logId = randomUUID();
const faultId = randomUUID();
const outsideWell = randomUUID();
sql(`BEGIN;
${seed}
INSERT INTO auth.users(id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
  confirmation_token,recovery_token,email_change,email_change_token_new,email_change_token_current,
  phone_change,phone_change_token,reauthentication_token,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
SELECT id,'00000000-0000-0000-0000-000000000000','authenticated','authenticated',email,
  extensions.crypt('${password}',extensions.gen_salt('bf',10)),now(),
  '','','','','','','','','{"provider":"email","providers":["email"]}','{}',now(),now()
FROM (VALUES ('${readerId}'::uuid,'${readerEmail}'),('${adminId}'::uuid,'${adminEmail}')) AS actor(id,email);
INSERT INTO auth.identities(user_id,provider_id,identity_data,provider,created_at,updated_at)
SELECT id,id::text,jsonb_build_object('sub',id,'email',email,'email_verified',true),'email',now(),now()
FROM auth.users WHERE id IN ('${readerId}','${adminId}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
 ('${readerId}','${readerEmail}','A3 Meter Reader','meter_reader',
    '${fixtureId('00000000-0000-4000-8000-000000000922')}','${fixtureId('00000000-0000-4000-8000-000000000924')}',false),
 ('${adminId}','${adminEmail}','A3 Platform Admin','platform_admin',NULL,NULL,false);
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('${disposableTenant}','A3 Disposable Subtenant','sub_tenant','active','${fixtureId('00000000-0000-4000-8000-000000000921')}');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
 ('${disposableProject}','A3 Disposable Project','${disposableTenant}','active');
INSERT INTO public.tariffs(id,project_id,name_ar,customer_type)
VALUES ('${tariffId}','${fixtureId('00000000-0000-4000-8000-000000000924')}','A3 Test Tariff','residential');
INSERT INTO public.tariff_tiers(id,tariff_id,from_m3,to_m3,price_per_m3)
VALUES ('${tierId}','${tariffId}',0,10,1);
INSERT INTO public.ai_logs(id,project_id,operation)
VALUES ('${logId}','${fixtureId('00000000-0000-4000-8000-000000000924')}','a3-compatibility-test');
INSERT INTO public.wells(id,project_id,code,name_ar,status)
VALUES ('${outsideWell}','${fixtureId('00000000-0000-4000-8000-000000000938')}',
  'A3-OUTSIDE-WELL','A3 Outside Well','operational');
INSERT INTO public.faults(id,project_id,fault_number)
VALUES ('${faultId}','${fixtureId('00000000-0000-4000-8000-000000000924')}','A3-COMPAT-FAULT');
COMMIT;`);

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
  return { status: response.status, data, error, raw };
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

const [alpha, beta, central, projectManager, collector, reader, admin] = await Promise.all([
  ...Object.values(users).map(email => signIn(fixtureEmail(email))), signIn(readerEmail), signIn(adminEmail),
]);

const alphaProject = fixtureId('00000000-0000-4000-8000-000000000924');
const betaProject = fixtureId('00000000-0000-4000-8000-000000000925');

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
assert.equal(centralProfiles.length, 4,
  'Central with governance.users.manage must see the four eligible Alpha child-project users');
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
for (const [role, session] of Object.entries({ operations: alpha, reader })) {
  const meters = rows(await api(session, 'water_production_meters?select=project_id'), `${role} production meters`);
  assert.deepEqual(meters.map(row => row.project_id), [alphaProject], `${role} sees only its own production meters`);
}

// Explicitly approved B-policy preservation. This positive result is tracked separately as A3-RLS-REV-02.
const centralInterruptions = rows(
  await api(central, 'service_interruptions?select=id,project_id&interruption_number=eq.A3-REV02-001'),
  'Central preserved service-interruption B policy'
);
assert.equal(centralInterruptions.length, 1,
  'the explicitly preserved B service-interruption SELECT policy must remain effective');

// Project-manager authorization through Auth, including preserved table-grant denials.
// direct UPDATE denied per TICKET-06 (migration 20261221001002 / OBS-T06-05)
const customerId = fixtureId('00000000-0000-4000-8000-000000000942');
const deniedCustomerUpdate = await api(projectManager, `customers?id=eq.${customerId}&select=id,notes`, 'PATCH', {
  notes: 'Project-manager direct customer update must not pass',
});
assert.equal(deniedCustomerUpdate.status, 403, 'project-manager direct customer UPDATE must be denied');

// Restore the active payment customer before the downstream checks.
for (const status of ['suspended', 'active']) {
  const updated = await rpc(projectManager, 'mizan_toggle_customer_status', {
    p_project_id: alphaProject,
    p_customer_id: customerId,
    p_status: status,
  });
  assert.equal(updated.status, 200, `project-manager customer status RPC failed (HTTP ${updated.status})`);
  assert.equal(updated.data?.customer?.id, customerId, 'customer status RPC returned the wrong customer');
  assert.equal(updated.data.customer.project_id, alphaProject, 'customer status RPC returned the wrong project');
  assert.equal(updated.data.customer.status, status, 'customer status RPC returned the wrong status');
  const persisted = oneRow(await api(projectManager, `customers?id=eq.${customerId}&select=status`),
    'project_manager customer after status RPC');
  assert.equal(persisted.status, status, 'customer status change was not persisted');
}

// cross-tenant direct UPDATE denied per TICKET-06 (migration 20261221001002 / OBS-T06-05)
const deniedCrossTenantUpdate = await api(alpha, `customers?id=eq.${fixtureId('00000000-0000-4000-8000-000000000948')}&select=id,notes`, 'PATCH', {
  notes: 'cross-tenant write must not pass',
});
assert.equal(deniedCrossTenantUpdate.status, 403, 'Alpha cross-tenant customer direct UPDATE must be denied per TICKET-06');

// TICKET-15: establish that the target exists and is readable in its own project.
const betaCustomerId = fixtureId('00000000-0000-4000-8000-000000000948');
const betaCustomerPath = `customers?id=eq.${betaCustomerId}&select=id,project_id,status`;
const betaBefore = oneRow(await api(beta, betaCustomerPath), 'Beta own customer');
assert.deepEqual(betaBefore, { id: betaCustomerId, project_id: betaProject, status: 'active' });

const isolationFailures = [];
const foreignRead = await api(alpha, `customers?id=eq.${betaCustomerId}&select=id`, 'GET');
try {
  assertEmpty(foreignRead, 'Alpha cross-tenant customer SELECT must return empty (RLS)');
  console.log(`TICKET-15 Alpha customer SELECT: HTTP ${foreignRead.status} ${foreignRead.raw}`);
} catch (error) {
  isolationFailures.push(error);
}

// TICKET-14: distinguish project authorization from the customer/project binding.
for (const [label, actor, projectId, expectedMessage] of [
  ['Alpha / Beta project', alpha, betaProject, 'CUSTOMER_WRITE_FORBIDDEN'],
  ['PM / Beta project', projectManager, betaProject, 'CUSTOMER_WRITE_FORBIDDEN'],
  ['PM / Alpha project', projectManager, alphaProject, 'CUSTOMER_NOT_FOUND'],
]) {
  const denied = await rpc(actor, 'mizan_toggle_customer_status', {
    p_project_id: projectId,
    p_customer_id: betaCustomerId,
    p_status: 'suspended',
  });
  console.log(`TICKET-14 ${label}: HTTP ${denied.status} ${denied.raw}`);
  try {
    assert.ok(denied.status >= 400 && denied.status < 500, `${label}: HTTP ${denied.status}`);
    assert.equal(denied.error?.code, 'P0001', label);
    assert.equal(denied.error.message, expectedMessage, label);
    const betaAfter = oneRow(await api(beta, betaCustomerPath), `${label}: Beta customer after RPC`);
    assert.deepEqual(betaAfter, betaBefore, `${label}: Beta customer changed`);
  } catch (error) {
    isolationFailures.push(error);
  }
}

const meterPath = `meters?id=eq.${fixtureId('00000000-0000-4000-8000-000000000941')}&select=id`;
const deniedMeterDelete = await api(projectManager, meterPath, 'DELETE');
assert.equal(deniedMeterDelete.status, 403, 'project-manager direct meter DELETE remains blocked by table grants');
oneRow(await api(projectManager, meterPath), 'meter remains after direct delete denial');

const deniedCustomerDelete = await api(
  projectManager,
  `customers?id=eq.${fixtureId('00000000-0000-4000-8000-000000000940')}&select=id`,
  'DELETE'
);
assert.ok([200, 204, 401, 403].includes(deniedCustomerDelete.status),
  'customer DELETE did not return a controlled denial/empty result');
if (Array.isArray(deniedCustomerDelete.data)) {
  assert.equal(deniedCustomerDelete.data.length, 0,
    'customer DELETE unexpectedly returned an affected row; del_customers is out of scope');
}
const customerAfterDeniedDelete = rows(
  await api(projectManager, `customers?id=eq.${fixtureId('00000000-0000-4000-8000-000000000940')}&select=id`, 'GET'),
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
  p_invoice_id: fixtureId('00000000-0000-4000-8000-000000000944'),
  p_amount: 10,
  p_client_payment_id: randomUUID(),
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
  p_payment_id: fixtureId('00000000-0000-4000-8000-000000000946'),
  p_decision: 'approved',
  p_reason: 'Self-approval negative test',
});
assert.equal(selfApproval.status, 400, `self-approval should be rejected (HTTP ${selfApproval.status})`);
assert.equal(selfApproval.error?.message, 'PAYMENT_SELF_APPROVAL_FORBIDDEN',
  'self-approval did not return PAYMENT_SELF_APPROVAL_FORBIDDEN');

assert.equal(oneRow(await api(central, `faults?id=eq.${faultId}&select=id`), 'central control read').id, faultId);
assertEmpty(await api(central, `tariff_tiers?id=eq.${tierId}&select=id`), 'central tariff tier read');
assert.equal(oneRow(await api(reader, `tariff_tiers?id=eq.${tierId}&select=id`), 'reader tariff tier read').id, tierId);
const deniedTierWrite = await api(reader, `tariff_tiers?id=eq.${tierId}&select=id,price_per_m3`, 'PATCH', { price_per_m3: 9 });
assert([200, 403].includes(deniedTierWrite.status), `denied tier write HTTP ${deniedTierWrite.status}`);
if (deniedTierWrite.status === 200) assertEmpty(deniedTierWrite, 'reader tariff tier update');
assert.equal(Number(oneRow(await api(projectManager, `tariff_tiers?id=eq.${tierId}&select=price_per_m3`),
  'tariff tier remains intact').price_per_m3), 1);
assertEmpty(await api(central, `wells?id=eq.${outsideWell}&select=id`), 'central unrelated portfolio read');
assert.equal(oneRow(await api(admin, `wells?id=eq.${outsideWell}&select=id`), 'platform admin unrelated well').id, outsideWell);
assertEmpty(await api(central, `ai_logs?id=eq.${logId}&select=id`), 'central AI log read');
assertEmpty(await api(projectManager, `ai_logs?id=eq.${logId}&select=id`), 'manager AI log read');
assert.equal(oneRow(await api(admin, `ai_logs?id=eq.${logId}&select=id`), 'platform admin AI log read').id, logId);

for (const [role, session] of Object.entries({ projectManager, reader, collector, operations: alpha })) {
  assert.equal(rows(await api(session, `wells?project_id=eq.${alphaProject}&select=id`), `${role} own well`).length, 1);
  assertEmpty(await api(session, `wells?project_id=eq.${betaProject}&select=id`), `${role} foreign well`);
  assertEmpty(await api(session, `projects?id=eq.${disposableProject}&select=id`, 'DELETE'), `${role} direct project delete`);
}
assertEmpty(await api(central, `projects?id=eq.${disposableProject}&select=id`, 'DELETE'), 'central direct project delete');
assert.equal(oneRow(await api(admin, `projects?id=eq.${disposableProject}&select=id`, 'DELETE'),
  'platform admin project delete').id, disposableProject);

if (isolationFailures.length) throw new AggregateError(isolationFailures, 'Customer isolation checks failed');
console.log('A3 Auth behavior: PASS — cross-tenant isolation, Central boundaries, preserved B interaction, project_manager operations, Maker-Checker with separate Auth sessions.');
