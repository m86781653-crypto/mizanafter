// OBS-T06-05: use the disposable obs-t06-05 stack (core migrations, A3 deferred).
// MIZAN_T06_WORKDIR must point to the local CLI workdir, API port 61521.
// Run with Playwright and dispose of the stack with supabase stop --no-backup
// after the run, including on failure. Do not delete immutable audit events.
import { test, expect } from '@playwright/test';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parseEnv } from 'node:util';
import { createServer, type ViteDevServer } from 'vite';

const api = 'http://127.0.0.1:61521';
const manager = randomUUID();
const project = randomUUID();
const customer = randomUUID();
const auditCustomer = randomUUID();
const email = `pm-${manager}@test.invalid`;
const password = `Obs6!${randomUUID()}`;
const customerName = `OBS-T06-05 ${customer}`;

function localSql(input: string) {
  return execFileSync('docker', [
    '--host=unix:///var/run/docker.sock', 'exec', '-i', 'supabase_db_obs-t06-05',
    'psql', '-XqAt', '-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres',
  ], { input, encoding: 'utf8' }).trim();
}

function seed() {
  const parent = randomUUID();
  const tenant = randomUUID();
  // Mirror the GoTrue identity fixture in runtime_operational_cycle_e2e_fixture.sql.
  localSql(`
    BEGIN;
    INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
      ('${parent}','OBS Central','main_tenant','active',NULL),
      ('${tenant}','OBS Tenant','sub_tenant','active','${parent}');
    INSERT INTO public.projects(id,name_ar,tenant_id,status)
      VALUES ('${project}','OBS Project','${tenant}','active');
    INSERT INTO auth.users(id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
      confirmation_token,recovery_token,email_change,email_change_token_new,email_change_token_current,
      phone_change,phone_change_token,reauthentication_token,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
    VALUES ('${manager}','00000000-0000-0000-0000-000000000000','authenticated','authenticated',
      '${email}',extensions.crypt('${password}',extensions.gen_salt('bf',10)),now(),
      '','','','','','','','','{"provider":"email","providers":["email"]}','{}',now(),now());
    INSERT INTO auth.identities(provider_id,user_id,identity_data,provider,created_at,updated_at)
      VALUES ('${manager}','${manager}',jsonb_build_object('sub','${manager}','email','${email}',
        'email_verified',true),'email',now(),now());
    INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password)
      VALUES ('${manager}','${email}','OBS PM','project_manager','${tenant}','${project}',false);
    INSERT INTO public.customers(id,project_id,name_ar,connection_date,status)
      VALUES ('${customer}','${project}','${customerName}',current_date,'active'),
             ('${auditCustomer}','${project}','OBS Audit',current_date,'active');
    COMMIT;
  `);
}

test.use({ launchOptions: { executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH } });

test.describe('OBS-T06-05 Customer Write Boundary', () => {
  test.describe.configure({ mode: 'serial', retries: 0, timeout: 90_000 });
  let client: SupabaseClient;
  let vite: ViteDevServer;

  test.beforeAll(async () => {
    const cwd = process.env.MIZAN_T06_WORKDIR;
    if (!cwd || !/^project_id = "obs-t06-05"$/m.test(readFileSync(join(cwd, 'supabase/config.toml'), 'utf8'))) {
      throw new Error('A dedicated local obs-t06-05 stack is required');
    }
    const local = parseEnv(execFileSync('supabase', ['status', '-o', 'env'], { cwd, encoding: 'utf8' }));
    const key = local.PUBLISHABLE_KEY || local.ANON_KEY;
    if (local.API_URL !== api || !key) throw new Error('Expected local Supabase API and public key');
    seed();
    client = createClient(api, key, { auth: { persistSession: false, autoRefreshToken: false } });
    const login = await client.auth.signInWithPassword({ email, password });
    expect(login.error).toBeNull();
    expect(login.data.user?.id).toBe(manager);
    vite = await createServer({
      envFile: false,
      define: {
        'import.meta.env.VITE_SUPABASE_URL': JSON.stringify(api),
        'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify(key),
      },
      server: { host: '127.0.0.1', port: 4186, strictPort: true },
    });
    await vite.listen();
  });

  test.afterAll(async () => {
    await Promise.all([client?.auth.signOut(), vite?.close()]);
  });

  async function expectStatus(status: string) {
    const result = await client.from('customers').select('status').eq('id', customer).single();
    expect(result.error).toBeNull();
    expect(result.data?.status).toBe(status);
  }

  test('Case 1: authenticated direct UPDATE denied (42501)', async () => {
    await expectStatus('active');
    const { error } = await client.from('customers').update({ status: 'suspended' }).eq('id', customer);
    expect(error?.code).toBe('42501');
    await expectStatus('active');
  });

  test('Case 2a: authenticated can call mizan_toggle_customer_status RPC', async ({ page }) => {
    await page.goto('http://127.0.0.1:4186');
    await page.locator('input[type="email"]').fill(email);
    await page.locator('input[type="password"]').fill(password);
    await page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).click();
    await page.getByRole('button', { name: 'المشتركين والعدادات' }).click();
    const row = page.getByRole('row').filter({ hasText: customerName });
    const target = { p_project_id: project, p_customer_id: customer };
    const [response] = await Promise.all([
      page.waitForResponse(r => r.url() === api + '/rest/v1/rpc/mizan_toggle_customer_status'
        && r.request().method() === 'POST'),
      row.getByTitle('إيقاف المشترك').click(),
    ]);
    expect(response.status()).toBe(200);
    try {
      expect(response.request().postDataJSON()).toEqual({ ...target, p_status: 'suspended' });
      await expect(row.getByTitle('تفعيل المشترك')).toBeVisible({ timeout: 15_000 });
      await expectStatus('suspended');
    } finally {
      const restore = await client.rpc('mizan_toggle_customer_status', { ...target, p_status: 'active' });
      expect(restore.error).toBeNull();
      await expectStatus('active');
    }
  });

  test('Case 2b: audit event exists after RPC', async () => {
    // A separate customer lets this test run alone without relying on Case 2a.
    const target = { p_project_id: project, p_customer_id: auditCustomer };
    const { error } = await client.rpc('mizan_toggle_customer_status', { ...target, p_status: 'suspended' });
    expect(error).toBeNull();
    try {
      // Inspect the event in the local database, independently of PM read access.
      const events = localSql(`SELECT count(*) FROM public.audit_logs
        WHERE table_name='customers' AND record_id='${auditCustomer}' AND action='row_update'
          AND actor_user_id='${manager}' AND project_id='${project}'
          AND old_values->>'status'='active' AND new_values->>'status'='suspended'`);
      expect(events).toBe('1');
    } finally {
      const restore = await client.rpc('mizan_toggle_customer_status', { ...target, p_status: 'active' });
      expect(restore.error).toBeNull();
    }
  });

  test.skip('Case 2c: PM reads own audit — TICKET-07 pending', async () => {
    // TICKET-07 pending in CC-02. sel_audit currently requires is_super_admin().
    const { data, error } = await client.from('audit_logs')
      .select('actor_user_id,project_id,old_values,new_values')
      .eq('table_name', 'customers').eq('record_id', auditCustomer).eq('action', 'row_update')
      .eq('new_values->>status', 'suspended');
    expect(error).toBeNull();
    expect(data).toHaveLength(1);
    expect(data?.[0]).toMatchObject({
      actor_user_id: manager, project_id: project,
      old_values: { status: 'active' }, new_values: { status: 'suspended' },
    });
  });

  // mrxOfflineQueue and mirrorSync queue meter readings only.
  test.skip('Case 3: offline customer mutations are not applicable', () => {});
});
