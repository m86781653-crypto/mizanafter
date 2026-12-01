begin;
select plan(8);

select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'select_own_profile'
      and cmd = 'SELECT'
  ),
  'the canonical profiles SELECT policy exists'
);

select ok(
  (
    select roles = array['authenticated']::name[]
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'select_own_profile'
  ),
  'profile SELECT policy is restricted to authenticated'
);

select ok(
  (
    select coalesce(qual, '') ~ 'auth\.uid'
       and coalesce(qual, '') ~ 'mizan_is_platform_admin'
       and coalesce(qual, '') !~* 'is_super_admin'
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'select_own_profile'
  ),
  'profile SELECT policy uses own-user scope and the canonical platform-admin helper, not the legacy helper'
);

select ok(
  has_schema_privilege('authenticated', 'private', 'USAGE'),
  'authenticated retains required private schema usage'
);

select ok(
  not has_schema_privilege('anon', 'private', 'USAGE'),
  'anon has no private schema usage'
);

select ok(
  has_function_privilege('authenticated', 'private.mizan_is_platform_admin()', 'EXECUTE')
  and not has_function_privilege('anon', 'private.mizan_is_platform_admin()', 'EXECUTE'),
  'the platform-admin helper is executable by authenticated only, not anon'
);

select ok(
  not exists (
    select 1
    from pg_proc p
    cross join lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
    where p.oid = 'private.mizan_is_platform_admin()'::regprocedure
      and a.grantee = 0
      and a.privilege_type = 'EXECUTE'
  ),
  'PUBLIC has no EXECUTE privilege on the platform-admin helper'
);

select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'select_own_profile'
      and lower(coalesce(qual, '')) like '%public.is_super_admin%'
  ),
  'the profiles SELECT policy cannot regress to public.is_super_admin'
);

select * from finish();
rollback;
