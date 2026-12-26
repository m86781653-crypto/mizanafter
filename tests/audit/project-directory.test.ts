import { expect, test } from 'bun:test';
import { createClient } from '@supabase/supabase-js';
import { loadProjectDirectory } from '../../src/lib/project-directory';

const uuid = (index: number) => '00000000-0000-4000-8000-' + String(index).padStart(12, '0');

function clientWithFetch(fetch: typeof globalThis.fetch) {
  return createClient('https://directory.test.invalid', 'fixture-key', {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { fetch },
  });
}

test('central directory traverses 1,205 scoped projects despite an API cap below the requested page size', async () => {
  const scope = { parentTenantId: uuid(3000) };
  const own = Array.from({ length: 1205 }, (_, i) => ({
    id: uuid(i + 1), name_ar: 'مشروع ' + String(i + 1).padStart(4, '0'),
    parent: scope.parentTenantId, tenantType: 'sub_tenant',
  }));
  const all = [
    ...own,
    { id: uuid(2000), name_ar: 'مشروع آخر', parent: uuid(3001), tenantType: 'sub_tenant' },
    { id: uuid(2001), name_ar: 'إدارة مركزية', parent: scope.parentTenantId, tenantType: 'main_tenant' },
  ];
  const requests: URL[] = [];
  const client = clientWithFetch(async input => {
    const url = new URL(String(input));
    requests.push(url);
    expect(url.pathname).toBe('/rest/v1/projects');
    expect(url.searchParams.get('select')).toContain('directory_tenant:tenants!projects_tenant_id_fkey!inner()');
    expect(url.searchParams.get('order')).toBe('id.asc');
    expect(url.searchParams.get('limit')).toBe('200');
    const parent = url.searchParams.get('directory_tenant.parent_tenant_id')?.slice(3);
    const tenantType = url.searchParams.get('directory_tenant.tenant_type')?.slice(3);
    const cursor = url.searchParams.get('id')?.slice(3) ?? '';
    return Response.json(all.filter(row => row.id > cursor &&
      row.parent === parent && row.tenantType === tenantType).slice(0, 97));
  });

  const projects = await loadProjectDirectory(client, scope, new AbortController().signal);
  expect(projects.map(project => project.id)).toEqual(own.map(project => project.id));
  expect(requests).toHaveLength(14);
  expect(requests.at(-1)?.searchParams.get('id')).toBe('gt.' + uuid(1205));
});

test('an interrupted directory read rejects instead of returning a partial list', async () => {
  let requests = 0;
  const client = clientWithFetch(async () => {
    requests++;
    if (requests === 1) return Response.json([{ id: uuid(1), name_ar: 'مشروع' }]);
    return Response.json({ message: 'unavailable' }, { status: 503 });
  });
  await expect(loadProjectDirectory(client, { platform: true }, new AbortController().signal))
    .rejects.toMatchObject({ message: 'unavailable' });
});

test('a repeated cursor is rejected and a cancelled scope issues no request', async () => {
  let requests = 0;
  const client = clientWithFetch(async () => {
    requests++;
    return Response.json([{ id: uuid(1), name_ar: 'مشروع' }]);
  });
  await expect(loadProjectDirectory(client, { platform: true }, new AbortController().signal))
    .rejects.toThrow('did not advance its cursor');
  expect(requests).toBe(2);

  const controller = new AbortController();
  controller.abort();
  await expect(loadProjectDirectory(client, { platform: true }, controller.signal)).rejects.toThrow();
  expect(requests).toBe(2);
});
