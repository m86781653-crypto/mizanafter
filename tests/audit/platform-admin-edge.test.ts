// Run in its own Bun process. Only the Supabase request wrapper and data
// clients are doubles. The eight Edge handlers below are the real entry points.
import { expect, mock, test } from 'bun:test';

mock.module('npm:@supabase/server', () => ({
  withSupabase<TContext, TResult>(config: { auth: string }, handler: (request: Request, context: TContext) => TResult) {
    if (config.auth !== 'user') throw new Error('Expected authenticated Edge entry point');
    return handler;
  },
}));

const userClaims = { id: '00000000-0000-4000-8000-00000000cc05' };
function post(body: object) {
  return new Request('http://localhost/', { method: 'POST', body: JSON.stringify(body) });
}

for (const route of [
  'admin-bootstrap-project-user', 'admin-manage-project-user', 'bootstrap-authority-manager',
  'create-project', 'provision-subtenant', 'provision-user',
]) {
  test(`${route} remains disabled for a signed-in administrator`, async () => {
    const { default: edge } = await import(`../../supabase/functions/${route}/index.ts`);
    const response = await edge.fetch(post({}), { userClaims });
    expect(response.status).toBe(410);
    expect((await response.json()).error).toMatch(/DISABLED$/);
  });
}

test('Copilot rejects platform_admin before any operational data or model request', async () => {
  const { default: edge } = await import('../../supabase/functions/mizan-copilot/index.ts');
  const lookups: string[][] = [];
  const supabase = {
    from(table: string) {
      return { select: () => ({ eq: (key: string, value: string) => ({
        maybeSingle: async () => {
          lookups.push([table, key, value]);
          return { data: { role: 'platform_admin', project_id: null } };
        },
      }) }) };
    },
  };
  const response = await edge.fetch(post({ project_id: 'project', question: 'test' }), { userClaims, supabase });
  expect(lookups).toEqual([['profiles', 'id', userClaims.id]]);
  expect(response.status).toBe(403);
  expect(await response.json()).toEqual({ error: 'غير مصرح باستخدام مساعد ميزان' });
});

test('a denied cleanup claim stops the Edge handler before privileged Storage access', async () => {
  const { default: edge } = await import('../../supabase/functions/mizan-interruption-evidence-cleanup/index.ts');
  const rpc = mock(async () => ({ error: { code: '42501', message: 'private diagnostic' } }));
  const response = await edge.fetch(post({ intent_id: 'fixture' }), {
    userClaims, supabase: { rpc },
    get supabaseAdmin() { throw new Error('No administrator client after denial'); },
  });
  expect(rpc.mock.calls).toEqual([['mizan_claim_interruption_evidence_upload_cleanup', { p_intent_id: 'fixture' }]]);
  expect(response.status).toBe(409);
  expect(await response.json()).toEqual({ error: 'تعذر التحقق من أهلية تنظيف دليل التوقف' });
});
