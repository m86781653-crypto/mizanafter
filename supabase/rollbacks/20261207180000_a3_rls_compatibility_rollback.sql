BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL search_path = pg_catalog, public;

DO $rollback$
DECLARE
  p record;
  v_table name;
  v_roles text;
BEGIN
  FOR v_table IN SELECT DISTINCT table_name FROM private.a3_compatibility_policy_backup ORDER BY table_name LOOP
    EXECUTE format('LOCK TABLE public.%I IN ACCESS EXCLUSIVE MODE', v_table);
  END LOOP;
  IF EXISTS (
    WITH live AS (
      SELECT tablename, policyname, cmd, permissive, roles, qual, with_check
      FROM pg_policies WHERE schemaname = 'public'
        AND tablename IN (SELECT table_name FROM private.a3_compatibility_policy_backup)
    ), installed AS (
      SELECT table_name, policy_name, command, permissive, roles, using_expr, check_expr
      FROM private.a3_compatibility_policy_backup WHERE applied
    )
    (SELECT * FROM live EXCEPT SELECT * FROM installed)
    UNION ALL (SELECT * FROM installed EXCEPT SELECT * FROM live)
  ) THEN RAISE EXCEPTION 'A3 rollback: target policies changed after installation'; END IF;

  -- An applied-only row records that ins_audit did not exist before migration.
  -- The legacy local policy also relies on the table and column grants.
  IF NOT EXISTS (
    SELECT 1 FROM private.a3_compatibility_policy_backup
    WHERE table_name = 'audit_logs' AND policy_name = 'ins_audit' AND NOT applied
      AND check_expr = 'false'
  ) AND EXISTS (
    SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS client(name)
    WHERE has_table_privilege(client.name, 'public.audit_logs', 'INSERT')
      OR has_any_column_privilege(client.name, 'public.audit_logs', 'INSERT')
  ) THEN RAISE EXCEPTION 'A3 rollback: direct audit INSERT has client grants'; END IF;

  FOR p IN SELECT * FROM private.a3_compatibility_policy_backup WHERE applied LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', p.policy_name, p.table_name);
  END LOOP;
  FOR p IN SELECT * FROM private.a3_compatibility_policy_backup WHERE NOT applied LOOP
    SELECT string_agg(CASE WHEN role_name = 'public' THEN 'PUBLIC' ELSE quote_ident(role_name) END, ', ')
    INTO v_roles FROM unnest(p.roles) AS role_name;
    EXECUTE format('CREATE POLICY %I ON public.%I AS %s FOR %s TO %s%s%s',
      p.policy_name, p.table_name, p.permissive, p.command, v_roles,
      CASE WHEN p.using_expr IS NULL THEN '' ELSE format(' USING (%s)',p.using_expr) END,
      CASE WHEN p.check_expr IS NULL THEN '' ELSE format(' WITH CHECK (%s)',p.check_expr) END);
  END LOOP;
  IF EXISTS (
    WITH live AS (
      SELECT tablename, policyname, cmd, permissive, roles, qual, with_check
      FROM pg_policies WHERE schemaname = 'public'
        AND tablename IN (SELECT table_name FROM private.a3_compatibility_policy_backup)
    ), original AS (
      SELECT table_name, policy_name, command, permissive, roles, using_expr, check_expr
      FROM private.a3_compatibility_policy_backup WHERE NOT applied
    )
    (SELECT * FROM live EXCEPT SELECT * FROM original)
    UNION ALL (SELECT * FROM original EXCEPT SELECT * FROM live)
  ) THEN RAISE EXCEPTION 'A3 rollback: restored catalog differs from captured baseline'; END IF;
END;
$rollback$;

DROP TABLE private.a3_compatibility_policy_backup;
COMMIT;
