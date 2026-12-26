import type { SupabaseClient } from '@supabase/supabase-js';
import type { Project } from '@/types';

type DirectoryScope = { parentTenantId: string } | { platform: true };

export async function loadProjectDirectory(
  client: SupabaseClient,
  scope: DirectoryScope,
  signal: AbortSignal,
): Promise<Project[]> {
  const projects: Project[] = [];
  let after: string | undefined;

  for (;;) {
    signal.throwIfAborted();
    let query = 'parentTenantId' in scope
      ? client.from('projects').select('*,directory_tenant:tenants!projects_tenant_id_fkey!inner()')
        .eq('directory_tenant.tenant_type', 'sub_tenant')
        .eq('directory_tenant.parent_tenant_id', scope.parentTenantId)
      : client.from('projects').select('*');
    if (after) query = query.gt('id', after);

    const { data, error } = await query.order('id').limit(200).abortSignal(signal);
    signal.throwIfAborted();
    if (error) throw error;
    if (!data?.length) break;
    // Continue after short pages too because the API may enforce a lower row limit.
    for (const project of data as Project[]) {
      if (!project.id || (after && project.id <= after)) {
        throw new Error('Project directory did not advance its cursor');
      }
      projects.push(project);
      after = project.id;
    }
  }

  return projects.sort((a, b) => a.name_ar.localeCompare(b.name_ar, 'ar') || a.id.localeCompare(b.id));
}
