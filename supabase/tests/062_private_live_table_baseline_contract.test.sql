BEGIN;
SELECT plan(10);

SELECT ok(
  (SELECT array_agg(a.attname::text ORDER BY a.attnum)
   FROM pg_attribute a
   WHERE a.attrelid = 'private.admin_password_reset_tokens'::regclass
     AND a.attnum > 0 AND NOT a.attisdropped)
  = ARRAY['id','user_id','token_hash','expires_at','used_at','created_at'],
  'admin password reset token table has the catalog-verified column signature'
);

SELECT ok(
  (SELECT array_agg(a.attname::text ORDER BY a.attnum)
   FROM pg_attribute a
   WHERE a.attrelid = 'private.customer_household_history'::regclass
     AND a.attnum > 0 AND NOT a.attisdropped)
  = ARRAY['id','customer_id','project_id','effective_from','effective_to','household_members','reason','changed_by','created_at'],
  'customer household history table has the catalog-verified column signature'
);

SELECT ok(
  (SELECT relrowsecurity AND NOT relforcerowsecurity
   FROM pg_class WHERE oid = 'private.admin_password_reset_tokens'::regclass),
  'admin password reset tokens has RLS enabled without FORCE RLS'
);

SELECT ok(
  (SELECT relrowsecurity AND NOT relforcerowsecurity
   FROM pg_class WHERE oid = 'private.customer_household_history'::regclass),
  'customer household history has RLS enabled without FORCE RLS'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname = 'private'
     AND tablename IN ('admin_password_reset_tokens','customer_household_history')),
  0,
  'neither private baseline table has an RLS policy'
);

SELECT ok(
  (SELECT count(*) = 3 FROM pg_indexes
   WHERE schemaname='private' AND tablename='admin_password_reset_tokens'
     AND indexname IN ('admin_password_reset_tokens_pkey',
                       'admin_password_reset_tokens_token_hash_key',
                       'idx_admin_password_reset_tokens_user_id')),
  'admin password reset token primary, unique token hash, and user lookup indexes exist'
);

SELECT ok(
  (SELECT count(*) = 5 FROM pg_indexes
   WHERE schemaname='private' AND tablename='customer_household_history'
     AND indexname IN ('customer_household_history_pkey',
                       'idx_customer_household_history_changed_by',
                       'idx_customer_household_history_lookup',
                       'idx_customer_household_history_project_id',
                       'ux_customer_household_history_start')),
  'customer household history primary and lookup indexes exist'
);

SELECT ok(
  (SELECT count(*) = 3 FROM pg_constraint
   WHERE conrelid='private.admin_password_reset_tokens'::regclass
     AND conname IN ('admin_password_reset_tokens_pkey',
                     'admin_password_reset_tokens_token_hash_key',
                     'admin_password_reset_tokens_user_id_fkey')),
  'admin password reset token primary, uniqueness, and user foreign-key constraints exist'
);

SELECT ok(
  (SELECT count(*) = 6 FROM pg_constraint
   WHERE conrelid='private.customer_household_history'::regclass
     AND conname IN ('customer_household_history_pkey',
                     'customer_household_history_customer_id_fkey',
                     'customer_household_history_project_id_fkey',
                     'customer_household_history_changed_by_fkey',
                     'customer_household_history_members_nonnegative',
                     'customer_household_history_range_valid',
                     'ux_customer_household_history_start')),
  'customer household history constraints exist'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger t
    WHERE NOT t.tgisinternal
      AND t.tgrelid='public.customers'::regclass
      AND t.tgname='trg_customer_household_history'
      AND t.tgfoid='private.mizan_household_history_sync()'::regprocedure
  ),
  'customer row changes are wired to the verified household history trigger function'
);

SELECT * FROM finish();
ROLLBACK;
