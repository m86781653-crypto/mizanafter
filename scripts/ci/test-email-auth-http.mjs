import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';

// This probe intentionally uses only the isolated Docker Auth stack and its public API key.
const container = 'supabase_db_mizanafter-supabase';
const base = new URL(process.env.MIZAN_LOCAL_API_URL ?? 'http://127.0.0.1:54321');
assert.equal(base.origin, 'http://127.0.0.1:54321');
const publicKey = process.env.MIZAN_LOCAL_PUBLISHABLE_KEY;
assert(publicKey, 'MIZAN_LOCAL_PUBLISHABLE_KEY must contain the local public key');

const tenantId = randomUUID();
const projectId = randomUUID();
const slotId = randomUUID();
const accountId = randomUUID();
const suffix = randomUUID().slice(0, 12);
const existing = `existing-${suffix}@test.invalid`;
const invited = `invited-${suffix}@test.invalid`;
const unknown = `unknown-${suffix}@test.invalid`;
const ordinary = `ordinary-${suffix}@test.invalid`;
const invitation = randomUUID();
const password = 'Synthetic-Email-QA-1234!';

function sql(input) {
  return execFileSync('docker', ['exec', '-i', container, 'psql', '-XqAt',
    '-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres'], { input, encoding: 'utf8' }).trim();
}

async function auth(path, body, allowed) {
  const response = await fetch(new URL(`/auth/v1/${path}`, base), {
    method: 'POST',
    headers: { apikey: publicKey, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(20_000),
  });
  await response.arrayBuffer();
  assert(allowed.includes(response.status), `${path} returned unexpected HTTP ${response.status}`);
  return response.status;
}

try {
  sql(`BEGIN;
    INSERT INTO public.tenants(id,name_ar,tenant_type,status)
    VALUES ('${tenantId}','HTTP Email QA ${suffix}','main_tenant','active');
    INSERT INTO public.projects(id,name_ar,tenant_id,status)
    VALUES ('${projectId}','HTTP Email QA','${tenantId}','active');
    INSERT INTO private.subtenant_user_slots(id,tenant_id,project_id,role,full_name,email,token_hash)
    VALUES ('${slotId}','${tenantId}','${projectId}','meter_reader','HTTP Invite Test','${invited}',
      encode(extensions.digest('${invitation}','sha256'),'hex'));
    INSERT INTO auth.users(id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
      confirmation_token,recovery_token,email_change,email_change_token_new,
      email_change_token_current,phone_change,phone_change_token,reauthentication_token,
      raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
    VALUES ('${accountId}','00000000-0000-0000-0000-000000000000','authenticated','authenticated','${existing}',
      extensions.crypt('${password}',extensions.gen_salt('bf',10)),now(),
      '','','','','','','','','{"provider":"email","providers":["email"]}', '{}',now(),now());
    INSERT INTO auth.identities(user_id,provider_id,identity_data,provider,last_sign_in_at,created_at,updated_at)
    VALUES ('${accountId}','${accountId}',jsonb_build_object('sub','${accountId}','email','${existing}'),
      'email',now(),now(),now());
    INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id)
    VALUES ('${accountId}','${existing}','HTTP Managed Test','central_governance','${tenantId}','${projectId}');
    COMMIT;`);

  const duplicate = await auth('signup', { email: existing, password, data: { onboarding_token: 'invalid' } }, [200, 422]);
  const invalidUnknown = await auth('signup', { email: unknown, password, data: { onboarding_token: 'invalid' } }, [422]);
  const invalidInvite = await auth('signup', { email: invited, password, data: { onboarding_token: 'invalid' } }, [422]);
  const absentInvite = await auth('signup', { email: invited, password }, [422]);
  assert.equal(sql(`SELECT count(*) FROM auth.users WHERE email IN ('${invited}','${unknown}');`), '0');
  const roleRejected = await auth('signup', {
    email: invited, password, data: { onboarding_token: invitation, role: ' Operations_Maintenance ' },
  }, [422]);
  assert.equal(sql(`SELECT count(*) FROM auth.users WHERE email='${invited}';`), '0');
  const accepted = await auth('signup', { email: invited, password, data: { onboarding_token: invitation } }, [200]);
  assert.equal(sql(`SELECT count(*) FROM auth.users WHERE email='${invited}';`), '1');

  const ordinarySignup = await auth('signup', { email: ordinary, password }, [200]);

  const recoverExisting = await auth('recover', { email: existing }, [200]);
  const recoverUnknown = await auth('recover', { email: unknown }, [200]);
  const existingLogin = await auth('token?grant_type=password', { email: existing, password: 'Wrong-password-1234!' }, [400]);
  const unknownLogin = await auth('token?grant_type=password', { email: unknown, password: 'Wrong-password-1234!' }, [400]);
  const validLogin = await auth('token?grant_type=password', { email: existing, password }, [200]);

  console.log('EMAIL-T19 signup (duplicate, unknown invalid, invited invalid, invited missing, invited valid, unreserved):',
    duplicate, invalidUnknown, invalidInvite, absentInvite, accepted, ordinarySignup);
  console.log('EMAIL-WP05-F01 signup with a valid token and restricted role:', roleRejected);
  console.log('EMAIL-T19 recover (existing, unknown):', recoverExisting, recoverUnknown);
  console.log('EMAIL-T19 login (existing wrong, unknown wrong, existing valid):', existingLogin, unknownLogin, validLogin);
} finally {
  sql(`BEGIN;
    DELETE FROM public.profiles WHERE id='${accountId}';
    DELETE FROM private.subtenant_user_slots WHERE id='${slotId}';
    DELETE FROM auth.users WHERE email IN ('${existing}','${invited}','${unknown}','${ordinary}');
    DELETE FROM public.projects WHERE id='${projectId}';
    DELETE FROM public.tenants WHERE id='${tenantId}';
    COMMIT;`);
}
