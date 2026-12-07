BEGIN;
SET LOCAL search_path = pg_catalog, public;

CREATE TEMP TABLE a3_targets (name text PRIMARY KEY, legacy_suffix text, access_group text) ON COMMIT DROP;
INSERT INTO a3_targets VALUES
 ('assets','assets','portfolio'), ('kpi_snapshots','kpi','portfolio'), ('pumps','pumps','portfolio'),
 ('tanks','tanks','portfolio'), ('wells','wells','portfolio'), ('faults','faults','control'),
 ('maintenance_work_orders','mwo','control'), ('customers','customers','operational'),
 ('invoices','invoices','operational'), ('meter_readings','readings','operational'),
 ('meters','meters','operational'), ('notifications','notifs','operational'),
 ('payments','payments','operational'), ('tariffs','tariffs','operational'),
 ('tariff_tiers','tiers',NULL), ('ai_logs','ailogs',NULL), ('audit_logs','audit',NULL), ('projects','projects',NULL),
 ('water_production_meters','water_production_meters',NULL);

-- Snapshot the actual baseline so rollback can restore either admitted catalog.
CREATE TABLE private.a3_compatibility_policy_backup (
  table_name name NOT NULL, policy_name name NOT NULL, command text NOT NULL,
  permissive text NOT NULL, roles name[] NOT NULL, using_expr text, check_expr text,
  applied boolean NOT NULL DEFAULT false,
  PRIMARY KEY (table_name, policy_name, applied)
);
ALTER TABLE private.a3_compatibility_policy_backup ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.a3_compatibility_policy_backup FROM PUBLIC, anon, authenticated;

CREATE TEMP TABLE a3_protected ON COMMIT DROP AS
SELECT * FROM pg_policies WHERE schemaname = 'public' AND tablename IN ('field_tasks','tenants');

DO $preflight$
DECLARE
  v_count integer;
  v_function text;
BEGIN
  SELECT count(*) INTO v_count FROM pg_policies WHERE schemaname = 'public';
  IF v_count NOT IN (91, 108) THEN
    RAISE EXCEPTION 'A3 preflight: unrecognized public policy count (%)', v_count;
  END IF;
  IF EXISTS (
    SELECT 1 FROM a3_targets t
    WHERE NOT EXISTS (
      SELECT 1 FROM pg_class c WHERE c.oid = format('public.%I',t.name)::regclass AND c.relrowsecurity
    )
  ) OR EXISTS (
    SELECT 1 FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename
    WHERE p.schemaname = 'public' AND p.permissive = 'PERMISSIVE' AND (
      p.roles <> ARRAY['authenticated']::name[] OR p.cmd = 'ALL'
      OR p.policyname NOT IN ('mizan_tenant_' || lower(p.cmd), t.name || '_' || lower(p.cmd),
        CASE p.cmd WHEN 'SELECT' THEN 'sel_' WHEN 'INSERT' THEN 'ins_'
          WHEN 'UPDATE' THEN 'upd_' WHEN 'DELETE' THEN 'del_' END || t.legacy_suffix)
    )
  ) THEN RAISE EXCEPTION 'A3 preflight: invalid RLS configuration or unexpected permissive policy'; END IF;

  IF (SELECT count(*) FROM pg_policies WHERE schemaname = 'public' AND policyname = 'mizan_tenant_update') <> 14
    OR EXISTS (
      SELECT 1 FROM a3_targets t WHERE access_group IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = t.name
          AND p.policyname = 'mizan_tenant_update' AND p.cmd = 'UPDATE'
          AND p.permissive = 'PERMISSIVE' AND p.roles = ARRAY['authenticated']::name[]
          AND p.qual ~ 'mizan_can_write_project' AND p.with_check ~ 'mizan_can_write_project'
      )
    ) THEN RAISE EXCEPTION 'A3 preflight: missing governed project updates'; END IF;

  IF v_count = 91 AND (
    (SELECT count(*) FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename
      WHERE p.schemaname = 'public' AND t.access_group IS NOT NULL
        AND p.policyname = 'mizan_tenant_' || lower(p.cmd)) <> 56
    OR NOT EXISTS (SELECT 1 FROM a3_protected WHERE tablename = 'tenants' AND policyname = 'tenant_self_read')
  ) THEN RAISE EXCEPTION 'A3 preflight: production-shaped policy identities differ'; END IF;

  FOREACH v_function IN ARRAY ARRAY['mizan_can_access_project(uuid)', 'mizan_can_write_project(uuid,text,text)',
    'mizan_user_role()', 'mizan_has_permission(text)', 'mizan_is_platform_admin()']
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_proc WHERE oid = ('private.' || v_function)::regprocedure
        AND prosecdef AND proconfig @> ARRAY['search_path=""']
        AND has_function_privilege('authenticated', oid, 'EXECUTE')
    ) THEN RAISE EXCEPTION 'A3 preflight: invalid helper %', v_function; END IF;
  END LOOP;

  IF (SELECT array_agg(policyname::text ORDER BY policyname) FROM a3_protected WHERE tablename = 'field_tasks')
    IS DISTINCT FROM ARRAY['del_ftasks','ins_ftasks','sel_ftasks','upd_ftasks']
    OR NOT EXISTS (SELECT 1 FROM a3_protected WHERE tablename = 'tenants' AND policyname = 'sel_tenants_copilot_scope')
    OR NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = 'public.tariffs'::regclass
      AND conname = 'tariffs_fixed_fee_nonnegative' AND convalidated
      AND pg_get_constraintdef(oid) ~ 'fixed_fee')
    OR (SELECT count(*) FROM public.mizan_role_permissions WHERE
      (role_code, permission_code) IN (('collection_officer','collection.record'),('project_manager','collection.approve'))) <> 2
    OR EXISTS (SELECT 1 FROM public.mizan_role_permissions WHERE
      (role_code, permission_code) IN (('collection_officer','collection.approve'),('project_manager','collection.record')))
  THEN RAISE EXCEPTION 'A3 preflight: WP-05/06/07 protections differ'; END IF;

  IF EXISTS (
    SELECT 1 FROM unnest(ARRAY['public.audit_logs','public.ai_logs','public.payments']) AS rel(name)
    CROSS JOIN unnest(ARRAY['anon','authenticated']) AS client(name)
    CROSS JOIN unnest(ARRAY['INSERT','UPDATE','DELETE']) AS action(name)
    WHERE has_table_privilege(client.name, rel.name, action.name)
      OR CASE WHEN action.name IN ('INSERT','UPDATE') THEN
        has_any_column_privilege(client.name, rel.name, action.name) ELSE false END
  ) THEN RAISE EXCEPTION 'A3 preflight: governed writes have client grants'; END IF;

  -- Require usable leading-column indexes, not an index that happens to mention the column.
  IF EXISTS (
    SELECT 1 FROM (
      SELECT name AS table_name, 'project_id' AS column_name FROM a3_targets WHERE access_group IS NOT NULL
      UNION ALL VALUES ('projects','tenant_id'), ('profiles','tenant_id'), ('tariff_tiers','tariff_id'), ('water_production_meters','project_id')
    ) required
    WHERE NOT EXISTS (
      SELECT 1 FROM pg_index i JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = i.indkey[0]
      WHERE i.indrelid = format('public.%I',required.table_name)::regclass
        AND a.attname = required.column_name AND i.indisvalid AND i.indisready AND i.indpred IS NULL
    )
  ) THEN RAISE EXCEPTION 'A3 preflight: missing supporting index'; END IF;
END;
$preflight$;

INSERT INTO private.a3_compatibility_policy_backup
SELECT tablename, policyname, cmd, permissive, roles, qual, with_check, false
FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename WHERE p.schemaname = 'public';

CREATE TEMP TABLE a3_expected (
  table_name text, command text, policy_name text, using_expr text, check_expr text,
  PRIMARY KEY (table_name, command)
) ON COMMIT DROP;

DO $apply$
DECLARE
  t record;
  p record;
  op text;
  v_name text;
  v_using text;
  v_check text;
  v_permission text;
  v_reference constant text := 'a3_expected_reference';
BEGIN
  FOR t IN SELECT * FROM a3_targets ORDER BY name LOOP
    FOREACH op IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE'] LOOP
      v_using := NULL;
      v_check := NULL;
      SELECT policy_name INTO v_name FROM private.a3_compatibility_policy_backup
      WHERE table_name = t.name AND command = op AND permissive = 'PERMISSIVE'
      ORDER BY (policy_name = 'mizan_tenant_' || lower(op)) DESC, policy_name LIMIT 1;

      IF t.access_group IS NOT NULL THEN
        IF op = 'SELECT' THEN
          IF t.access_group = 'operational' THEN
            v_using := 'private.mizan_can_access_project(project_id) AND
              (SELECT private.mizan_user_role()) <> ''central_governance'' AND
              (SELECT private.mizan_has_permission(''project.read''))';
          ELSE
            v_permission := 'governance.' || t.access_group || '.read';
            v_using := format('private.mizan_can_access_project(project_id) AND (
              ((SELECT private.mizan_user_role()) = ''central_governance'' AND (SELECT private.mizan_has_permission(%L))) OR
              ((SELECT private.mizan_user_role()) <> ''central_governance'' AND (SELECT private.mizan_has_permission(''project.read'')))
            )', v_permission);
          END IF;
        ELSIF op = 'DELETE' AND t.name = 'customers' THEN
          IF v_name IS NULL THEN CONTINUE; END IF;
          v_using := 'false';
        ELSIF op = 'UPDATE' THEN
          v_using := format('private.mizan_can_write_project(project_id, %L, %L)', t.name, lower(op));
          v_check := v_using;
        ELSIF v_name = 'mizan_tenant_' || lower(op) THEN
          -- Preserve the production insert/delete boundary, including any narrower condition.
          SELECT using_expr, check_expr INTO v_using, v_check FROM private.a3_compatibility_policy_backup
            WHERE table_name = t.name AND policy_name = v_name;
        ELSIF op = 'INSERT' THEN
          v_check := format('private.mizan_can_write_project(project_id, %L, ''insert'')', t.name);
        ELSE
          v_using := format('private.mizan_can_write_project(project_id, %L, ''delete'')', t.name);
        END IF;
      ELSIF t.name = 'water_production_meters' AND op = 'SELECT' THEN
        v_using := 'private.mizan_can_access_project(project_id)
          AND (SELECT private.mizan_user_role()) <> ''central_governance''
          AND ((SELECT private.mizan_has_permission(''project.read''))
            OR (SELECT private.mizan_has_permission(''water.production.read'')))';
      ELSIF t.name = 'tariff_tiers' AND op = 'SELECT' THEN
        v_using := 'EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id
          AND private.mizan_can_access_project(t.project_id)
          AND (SELECT private.mizan_user_role()) <> ''central_governance''
          AND (SELECT private.mizan_has_permission(''project.read'')))';
      ELSIF t.name = 'tariff_tiers' AND op = 'UPDATE' THEN
        v_using := format('EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id
          AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', %L))', lower(op));
        v_check := v_using;
      ELSIF (t.name = 'ai_logs' AND op = 'SELECT') OR (t.name = 'projects' AND op = 'DELETE') THEN
        v_using := '(SELECT private.mizan_is_platform_admin())';
      ELSIF t.name IN ('ai_logs','audit_logs') AND op = 'INSERT' THEN
        v_check := 'false';
      ELSE
        CONTINUE;
      END IF;

      IF v_name IS NULL THEN RAISE EXCEPTION 'A3: missing approved policy for %.%', t.name, op; END IF;
      FOR p IN SELECT policy_name FROM private.a3_compatibility_policy_backup WHERE table_name = t.name
        AND command = op AND permissive = 'PERMISSIVE'
      LOOP
        EXECUTE format('DROP POLICY %I ON public.%I', p.policy_name, t.name);
      END LOOP;

      -- PostgreSQL deparses the reference with its own casts, aliases and parentheses.
      EXECUTE format('CREATE POLICY %I ON public.%I FOR %s TO authenticated%s%s',
        v_reference, t.name, op,
        CASE WHEN v_using IS NULL THEN '' ELSE format(' USING (%s)',v_using) END,
        CASE WHEN v_check IS NULL THEN '' ELSE format(' WITH CHECK (%s)',v_check) END);
      INSERT INTO a3_expected
      SELECT t.name, op, v_name, qual, with_check FROM pg_policies
      WHERE schemaname = 'public' AND tablename = t.name AND policyname = v_reference;
      EXECUTE format('ALTER POLICY %I ON public.%I RENAME TO %I', v_reference, t.name, v_name);
    END LOOP;
  END LOOP;
END;
$apply$;

DO $postflight$
BEGIN
  IF EXISTS (
    SELECT 1 FROM a3_expected e LEFT JOIN pg_policies p ON p.schemaname = 'public'
      AND p.tablename = e.table_name AND p.policyname = e.policy_name
    WHERE p.cmd IS DISTINCT FROM e.command OR p.permissive IS DISTINCT FROM 'PERMISSIVE'
      OR p.roles IS DISTINCT FROM ARRAY['authenticated']::name[]
      OR p.qual IS DISTINCT FROM e.using_expr OR p.with_check IS DISTINCT FROM e.check_expr
  ) OR EXISTS (
    SELECT 1 FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename
    WHERE p.schemaname = 'public' AND p.permissive = 'PERMISSIVE'
    GROUP BY p.tablename, p.cmd HAVING count(*) > 1 OR p.cmd = 'ALL'
  ) THEN RAISE EXCEPTION 'A3 postflight: policy mismatch or permissive overlap'; END IF;
  IF EXISTS (
    (SELECT * FROM a3_protected EXCEPT SELECT * FROM pg_policies)
    UNION ALL
    (SELECT * FROM pg_policies WHERE schemaname = 'public' AND tablename IN ('field_tasks','tenants')
      EXCEPT SELECT * FROM a3_protected)
  ) THEN RAISE EXCEPTION 'A3 postflight: protected policies changed'; END IF;
END;
$postflight$;

INSERT INTO private.a3_compatibility_policy_backup
SELECT tablename, policyname, cmd, permissive, roles, qual, with_check, true
FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename WHERE p.schemaname = 'public';
COMMIT;
