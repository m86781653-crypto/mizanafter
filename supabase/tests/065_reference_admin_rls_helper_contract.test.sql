BEGIN;
SELECT plan(5);

SELECT is(
  (SELECT count(*)::bigint
   FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename IN ('districts', 'organizations', 'regions')
     AND policyname IN (
       'del_districts', 'ins_districts', 'upd_districts',
       'del_orgs', 'ins_orgs', 'upd_orgs',
       'del_regions', 'ins_regions', 'upd_regions'
     )),
  9::bigint,
  'all nine expected authenticated admin policies exist'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename IN ('districts', 'organizations', 'regions')
     AND policyname IN (
       'del_districts', 'ins_districts', 'upd_districts',
       'del_orgs', 'ins_orgs', 'upd_orgs',
       'del_regions', 'ins_regions', 'upd_regions'
     )
     AND concat_ws(' ', qual, with_check) LIKE '%private.mizan_is_platform_admin%'),
  9::bigint,
  'all nine admin policies use the canonical platform-admin authorization helper'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename IN ('districts', 'organizations', 'regions')
     AND policyname IN (
       'del_districts', 'ins_districts', 'upd_districts',
       'del_orgs', 'ins_orgs', 'upd_orgs',
       'del_regions', 'ins_regions', 'upd_regions'
     )
     AND concat_ws(' ', qual, with_check) LIKE '%is_super_admin%'),
  0::bigint,
  'no targeted admin policy depends on the legacy public is_super_admin helper'
);

SELECT ok(
  has_function_privilege('authenticated', 'private.mizan_is_platform_admin()', 'EXECUTE'),
  'authenticated can execute the canonical helper referenced by RLS policies'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename IN ('districts', 'organizations', 'regions')
     AND roles::text[] && ARRAY['anon', 'public']),
  0::bigint,
  'the targeted reference tables have no anon or PUBLIC RLS policies'
);

SELECT * FROM finish();
ROLLBACK;

-- trigger CI: validate GHCR authentication ordering
