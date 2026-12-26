// Run in a separate Bun process. Use real handlers with synthetic errors and no network.
import { expect, mock, test } from 'bun:test';
import { readdirSync, readFileSync } from 'node:fs';
import { createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { toArabicError } from '../../src/lib/arabic-error';

const marker = 'SYNTHETIC_ONLY_733';
const sensitive = {
  message: 'password=' + marker, initial_password: marker,
  details: { onboarding_token: marker, secret: marker },
};
const read = (path: string) => readFileSync(path, 'utf8');
const sql = readdirSync('supabase/migrations').filter(file => file.endsWith('.sql'))
  .sort().map(file => read('supabase/migrations/' + file)).join('\n');

// Static contracts on the latest dollar-quoted definitions, including the full
// provisioning overload. These checks do not assert a live PostgreSQL result.
function body(name: string, parameter = '') {
  const pattern = new RegExp('create\\s+(?:or\\s+replace\\s+)?function\\s+' +
    name.replace('.', '\\.') + '\\s*\\(([^)]*)\\)[^;]*?\\bas\\s+(\\$\\w*\\$)([\\s\\S]*?)\\2\\s*;', 'gi');
  const match = [...sql.matchAll(pattern)].filter(m => m[1].includes(parameter)).at(-1);
  if (!match) throw new Error('Missing SQL definition of ' + name);
  return match[3].replace(/\s+/g, ' ').trim();
}
const provision = () => body('public.mizan_provision_subtenant', 'p_district_id');
const slot = () => body('private.mizan_create_slot');
const claim = () => body('public.mizan_claim_subtenant_user_slot');
const post = (data: object) => new Request('http://localhost/', {
  method: 'POST', body: JSON.stringify(data),
});

mock.module('npm:@supabase/server', () => ({
  withSupabase<TContext, TResult>(config: { auth: string }, handler: (request: Request, context: TContext) => TResult) {
    if (config.auth !== 'user') throw new Error('Expected user authentication');
    return handler;
  },
}));
mock.module('@/lib/arabic-error', () => ({ toArabicError }));
mock.module('@/lib/supabase', () => ({
  supabase: { auth: {
    signInWithPassword: async () => { throw sensitive; },
    resetPasswordForEmail: async () => ({ error: sensitive }),
    updateUser: async () => ({ error: sensitive }),
  } },
}));

async function authContext() {
  const { AuthProvider, useAuth } = await import('../../src/context/AuthContext');
  let auth!: ReturnType<typeof useAuth>;
  function Consumer() {
    auth = useAuth();
    return null;
  }
  renderToStaticMarkup(createElement(AuthProvider, { children: createElement(Consumer) }));
  return auth;
}

test('CRED-01 provisioning projects identity fields and returns no initial password or secret', () => {
  expect(read('src/pages/ProjectsPage.tsx')).toContain(
    'p_users: users.map(({ role, full_name, email }) => ({ role, full_name, email }))');
  expect(body('public.mizan_provision_taiz_subtenant')).toContain('return public.mizan_provision_subtenant(');
  expect(provision()).toContain("jsonb_build_object('role',v_role,'full_name',v_name,'email',v_email,'onboarding_token',v_token,'expires_at',now()+interval '72 hours')");
  expect(provision()).toContain("return jsonb_build_object('tenant_id',v_tenant_id,'project_id',v_project_id,'user_slots',v_slots);");
  expect(provision()).not.toMatch(/password|secret|to_jsonb|row_to_json|return\s+p_users/i);
});

test('CRED-02 reissue returns the scoped invitation only, listing cannot recover it', () => {
  const reissue = body('public.mizan_reissue_subtenant_user_slot');
  expect(reissue).toContain('RETURN private.mizan_create_slot(v_tenant, p_project_id, v_slot.role, v_slot.full_name, v_slot.email, v_slot.id);');
  expect(slot()).toContain("RETURN jsonb_build_object('id', v_slot.id, 'role', v_slot.role, 'email', v_slot.email, 'full_name', v_slot.full_name, 'expires_at', v_slot.expires_at, 'onboarding_token', v_token);");
  expect(reissue + slot()).not.toMatch(/password|secret|to_jsonb|row_to_json/i);
  const list = body('public.mizan_list_subtenant_user_slots');
  expect(list).toContain('s.id, s.role, s.full_name, s.email, s.expires_at, s.status FROM');
  expect(list).not.toMatch(/token|password|secret/i);
});

test('CRED-03 Auth errors give fixed Arabic feedback without server details', async () => {
  const auth = await authContext();
  for (const result of [await auth.updatePassword(marker), await auth.requestPasswordReset('user@example.invalid')]) {
    expect(result.error).toMatch(/[ء-ي]/);
    expect(JSON.stringify(result)).not.toContain(marker);
  }
  expect(toArabicError({ ...sensitive, code: 'weak_password' })).toContain('أقوى');
  expect(read('src/pages/ResetPasswordPage.tsx')).toContain('role="alert"');
});

test('CRED-04 reject unauthenticated provisioning and enforce tenant, slot and email scope', async () => {
  for (const route of ['admin-bootstrap-project-user', 'admin-manage-project-user',
    'bootstrap-authority-manager', 'create-project', 'provision-subtenant', 'provision-user']) {
    const { default: edge } = await import('../../supabase/functions/' + route + '/index.ts');
    const response = await edge.fetch(post(sensitive), {});
    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({ error: 'AUTH_REQUIRED' });
  }
  const scope = body('private.mizan_slot_project_scope');
  expect(scope).toContain("auth.uid() IS NULL OR private.mizan_user_role() IS DISTINCT FROM 'central_governance'");
  expect(scope).toContain("NOT coalesce(private.mizan_has_permission('governance.users.manage'), false)");
  expect(scope).toContain('parent.id = private.mizan_user_tenant_id()');
  expect(scope).toContain("IF NOT FOUND THEN RAISE EXCEPTION 'FORBIDDEN_PROJECT_SCOPE'");
  const reissue = body('public.mizan_reissue_subtenant_user_slot');
  expect(reissue).toContain('private.mizan_slot_project_scope(p_project_id)');
  expect(reissue).toContain('id = p_slot_id AND project_id = p_project_id AND tenant_id = v_tenant FOR UPDATE');
  expect(provision()).toContain("private.mizan_has_permission('governance.tenant.manage')");
  expect(claim()).toContain('u.id = v_uid AND lower(u.email) = lower(v_slot.email)');
  expect(claim()).toContain("RAISE EXCEPTION 'ONBOARDING_EMAIL_MISMATCH'");
});

test('SECRET-01 profile and audit writes store a password-change flag only', () => {
  const profile = body('public.mizan_manage_project_user_profile');
  expect(profile).toContain('must_change_password = coalesce(p_force_password_change, must_change_password)');
  const writes = claim().slice(claim().indexOf('INSERT INTO public.profiles'));
  expect(writes).toContain('INSERT INTO public.profiles');
  expect(writes).toContain('INSERT INTO public.audit_logs');
  expect((writes + profile).replace(/must_change_password|p_force_password_change/g, ''))
    .not.toMatch(/token|secret|password|to_jsonb|row_to_json/i);
  for (const page of ['Login', 'Onboarding', 'ChangePassword', 'ResetPassword', 'Settings']) {
    expect(read('src/pages/' + page + 'Page.tsx')).not.toMatch(/\.(insert|upsert|update)\s*\(|JSON\.stringify/);
  }
});

test('SECRET-02 serialized diagnostics exclude prompt, answer and Storage error text at both boundaries', async () => {
  const rows: Record<string, object> = {
    profiles: { role: 'project_manager', project_id: 'p', tenant_id: 't' },
    projects: { tenant_id: 't', status: 'active' },
    tenants: { tenant_type: 'sub_tenant', status: 'active', parent_tenant_id: 'root' },
  };
  const writes: Record<string, unknown>[] = [];
  const ctx = { userClaims: { id: 'actor' }, supabase: {
    from: (table: string) => ({ select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: rows[table] }) }) }) }),
    storage: { from: () => ({ info: async () => ({ error: sensitive }) }) },
    rpc: async (name: string, params: Record<string, unknown>) => {
      if (name === 'mizan_claim_interruption_evidence_upload_cleanup') {
        return { data: { status: 'claimed', object_path: 'fixture', claim_token: 'internal' } };
      }
      writes.push(params);
      return { error: null };
    },
  } };
  const deno = Object.getOwnPropertyDescriptor(globalThis, 'Deno');
  Object.defineProperty(globalThis, 'Deno', { configurable: true, value: { env: { get: () => undefined } } });
  try {
    for (const [route, payload, status] of [
      ['mizan-copilot', { project_id: 'p', question: JSON.stringify(sensitive) }, 503],
      ['mizan-interruption-evidence-cleanup', { intent_id: 'i' }, 502],
    ] as const) {
      const { default: edge } = await import('../../supabase/functions/' + route + '/index.ts');
      const response = await edge.fetch(post(payload), ctx);
      expect(response.status).toBe(status);
      expect(await response.text()).not.toContain(marker);
    }
  } finally {
    if (deno) Object.defineProperty(globalThis, 'Deno', deno);
    else Reflect.deleteProperty(globalThis, 'Deno');
  }
  expect(writes).toHaveLength(2);
  expect(writes[0]).toMatchObject({ p_question: 'COPILOT_QUERY', p_answer: 'COPILOT_FAILED',
    p_success: false, p_error_message: 'GEMINI_KEY_MISSING' });
  expect(writes[1].p_error).toBe('STORAGE_OBJECT_INFO_UNAVAILABLE');
  expect(JSON.stringify(writes)).not.toContain(marker);
  const insert = body('public.mizan_log_ai_interaction').split('insert into public.ai_logs(')[1];
  expect(insert).toContain("then 'COPILOT_ANSWERED' else 'COPILOT_FAILED'");
  expect(insert).toContain("else 'COPILOT_ERROR'");
  expect(insert).not.toMatch(/p_question|p_answer|left\(|substring\(/i);
  const cleanup = body('public.mizan_fail_interruption_evidence_upload_cleanup');
  expect(cleanup).toContain('last_cleanup_error = case p_error');
  expect(cleanup).toContain("else 'STORAGE_DELETE_FAILED'");
  expect(cleanup.match(/\bp_error\b/g)).toHaveLength(1);
});

test('SECRET-03 caught Auth exceptions log fixed context only, including nested credentials', async () => {
  const auth = await authContext();
  const previous = console.error;
  const calls: unknown[][] = [];
  console.error = (...args) => { calls.push(args); };
  try {
    const result = await auth.signIn('user@example.invalid', marker);
    expect(result.error).toMatch(/[ء-ي]/);
    expect(JSON.stringify(result)).not.toContain(marker);
  } finally {
    console.error = previous;
  }
  expect(calls).toEqual([['Sign-in failed']]);
  for (const path of ['context/AuthContext', 'context/ProjectContext', 'pages/CopilotPage']) {
    const source = read('src/' + path + '.tsx');
    expect(source.replace(/console\.error\('[^']*'\)/g, '')).not.toMatch(/console\.(log|error|warn|debug|info)\(/);
  }
});

test('SECRET-04 both slot writers persist SHA-256 only and claim checks the digest', () => {
  for (const issuer of [slot(), provision()]) {
    const digest = /encode\(extensions\.digest\(v_token,\s*'sha256'\),\s*'hex'\)/gi;
    const inserts = issuer.match(/insert into private\.subtenant_user_slots\([^;]+;/gi) ?? [];
    expect(inserts).toHaveLength(1);
    expect(inserts[0]).toContain('token_hash');
    expect(inserts[0]).toMatch(digest);
    expect(inserts[0].replace(digest, '')).not.toMatch(/v_token|onboarding_token|p_users|v_user/i);
    const audit = issuer.match(/insert into public\.audit_logs\([^;]+;/gi) ?? [];
    expect(audit).toHaveLength(1);
    expect(audit[0]).not.toMatch(/token|password|secret|v_slots|p_users|v_user/i);
  }
  expect(claim()).toContain("s.token_hash = encode(extensions.digest(trim(p_onboarding_token), 'sha256'), 'hex')");
  expect(claim()).toContain("s.status = 'pending' AND s.expires_at > now() FOR UPDATE");
});
