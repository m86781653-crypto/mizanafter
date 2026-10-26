-- Reconstruct the two live-only private tables in the reproducible migration chain.
-- Catalog evidence collected read-only on 2026-10-26:
-- - both tables exist in private, have RLS enabled and FORCE RLS disabled;
-- - neither table has a policy or a table-local trigger;
-- - customer_household_history is populated and referenced by public.customer trigger
--   private.mizan_household_history_sync() and billing functions;
-- - admin_password_reset_tokens has no table trigger in the live catalog.
-- This migration is deliberately idempotent. It does not alter rows or function bodies.

BEGIN;

DO $baseline$
BEGIN
  IF to_regnamespace('private') IS NULL THEN
    RAISE EXCEPTION 'Required schema private is missing; refusing to create baseline objects';
  END IF;

  IF to_regclass('private.admin_password_reset_tokens') IS NULL THEN
    CREATE TABLE private.admin_password_reset_tokens (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
      token_hash text NOT NULL UNIQUE,
      expires_at timestamptz NOT NULL,
      used_at timestamptz,
      created_at timestamptz NOT NULL DEFAULT now()
    );
  END IF;

  IF to_regclass('private.customer_household_history') IS NULL THEN
    CREATE TABLE private.customer_household_history (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      customer_id uuid NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
      project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
      effective_from date NOT NULL,
      effective_to date,
      household_members integer NOT NULL DEFAULT 0,
      reason text,
      changed_by uuid REFERENCES auth.users(id),
      created_at timestamptz NOT NULL DEFAULT now(),
      CONSTRAINT customer_household_history_members_nonnegative
        CHECK (household_members >= 0),
      CONSTRAINT customer_household_history_range_valid
        CHECK (effective_to IS NULL OR effective_to >= effective_from),
      CONSTRAINT ux_customer_household_history_start
        UNIQUE (customer_id, effective_from)
    );
  END IF;
END
$baseline$;

CREATE INDEX IF NOT EXISTS idx_admin_password_reset_tokens_user_id
  ON private.admin_password_reset_tokens USING btree (user_id);

CREATE INDEX IF NOT EXISTS idx_customer_household_history_changed_by
  ON private.customer_household_history USING btree (changed_by);

CREATE INDEX IF NOT EXISTS idx_customer_household_history_lookup
  ON private.customer_household_history USING btree (customer_id, effective_from DESC);

CREATE INDEX IF NOT EXISTS idx_customer_household_history_project_id
  ON private.customer_household_history USING btree (project_id);

ALTER TABLE private.admin_password_reset_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.customer_household_history ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES ON TABLE private.admin_password_reset_tokens
  FROM anon, authenticated, service_role;
REVOKE ALL PRIVILEGES ON TABLE private.customer_household_history
  FROM anon, authenticated;
GRANT ALL PRIVILEGES ON TABLE private.customer_household_history TO service_role;

DO $verify$
DECLARE
  v_table regclass;
  v_expected text[];
  v_actual text[];
BEGIN
  SELECT array_agg(a.attname ORDER BY a.attnum)
    INTO v_actual
  FROM pg_attribute a
  WHERE a.attrelid = 'private.admin_password_reset_tokens'::regclass
    AND a.attnum > 0 AND NOT a.attisdropped;
  v_expected := ARRAY['id','user_id','token_hash','expires_at','used_at','created_at'];
  IF v_actual IS DISTINCT FROM v_expected THEN
    RAISE EXCEPTION 'admin_password_reset_tokens column signature mismatch: %', v_actual;
  END IF;

  SELECT array_agg(a.attname ORDER BY a.attnum)
    INTO v_actual
  FROM pg_attribute a
  WHERE a.attrelid = 'private.customer_household_history'::regclass
    AND a.attnum > 0 AND NOT a.attisdropped;
  v_expected := ARRAY['id','customer_id','project_id','effective_from','effective_to','household_members','reason','changed_by','created_at'];
  IF v_actual IS DISTINCT FROM v_expected THEN
    RAISE EXCEPTION 'customer_household_history column signature mismatch: %', v_actual;
  END IF;

  IF NOT (SELECT relrowsecurity AND NOT relforcerowsecurity
          FROM pg_class WHERE oid = 'private.admin_password_reset_tokens'::regclass) THEN
    RAISE EXCEPTION 'Unexpected RLS state on private.admin_password_reset_tokens';
  END IF;
  IF NOT (SELECT relrowsecurity AND NOT relforcerowsecurity
          FROM pg_class WHERE oid = 'private.customer_household_history'::regclass) THEN
    RAISE EXCEPTION 'Unexpected RLS state on private.customer_household_history';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'private'
      AND tablename IN ('admin_password_reset_tokens','customer_household_history')
  ) THEN
    RAISE EXCEPTION 'Unexpected RLS policies on private baseline tables';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'private.admin_password_reset_tokens'::regclass
      AND conname = 'admin_password_reset_tokens_user_id_fkey'
      AND contype = 'f'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'private.customer_household_history'::regclass
      AND conname = 'customer_household_history_customer_id_fkey'
      AND contype = 'f'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'private.customer_household_history'::regclass
      AND conname = 'customer_household_history_project_id_fkey'
      AND contype = 'f'
  ) THEN
    RAISE EXCEPTION 'Expected foreign-key constraints are missing from private baseline tables';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    WHERE NOT t.tgisinternal
      AND t.tgrelid = 'public.customers'::regclass
      AND t.tgname = 'trg_customer_household_history'
      AND t.tgfoid = 'private.mizan_household_history_sync()'::regprocedure
  ) THEN
    RAISE EXCEPTION 'Expected customer household history trigger wiring is missing';
  END IF;
END
$verify$;

COMMIT;
