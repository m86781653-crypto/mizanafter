-- Replace the legacy profile SELECT predicate with the canonical authorization kernel.
-- Keep ordinary users restricted to their own profile; only platform admins retain
-- cross-profile visibility. No tenant-wide profile visibility is introduced.

revoke execute on function private.mizan_is_platform_admin() from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function private.mizan_is_platform_admin() to authenticated;

drop policy if exists select_own_profile on public.profiles;

create policy select_own_profile
on public.profiles
for select
to authenticated
using (
  (select auth.uid()) = id
  or (select private.mizan_is_platform_admin())
);
