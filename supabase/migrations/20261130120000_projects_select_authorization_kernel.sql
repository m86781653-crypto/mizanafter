-- Replace the legacy projects SELECT policy, which invoked public helpers
-- whose EXECUTE privilege was intentionally revoked from API roles.
-- Keep project visibility aligned with the current tenant/project authorization
-- kernel and the canonical project.read permission.

grant usage on schema private to authenticated;
grant execute on function private.mizan_can_access_project(uuid) to authenticated;
grant execute on function private.mizan_has_permission(text) to authenticated;

drop policy if exists sel_projects on public.projects;

create policy sel_projects
on public.projects
for select
to authenticated
using (
  private.mizan_can_access_project(id)
  and private.mizan_has_permission('project.read')
);
