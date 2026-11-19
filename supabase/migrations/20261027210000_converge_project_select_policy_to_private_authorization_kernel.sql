-- Converge the clean migration chain with the private project-authorization kernel.
-- The legacy SELECT policy still called public.get_user_project_id(), whose
-- EXECUTE privilege is intentionally revoked from client roles.
-- Keep the lifecycle decision centralized in the existing authorization kernel.
drop policy if exists sel_projects on public.projects;

create policy sel_projects
on public.projects
for select
to authenticated
using (private.mizan_can_access_project(id));
