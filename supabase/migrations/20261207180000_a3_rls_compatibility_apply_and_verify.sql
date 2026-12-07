BEGIN;
SET LOCAL lock_timeout = '5s';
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

-- Lock the governed relations in the same order as rollback before reading their policies.
DO $lock$
DECLARE
  v_table text;
BEGIN
  FOR v_table IN
    SELECT name FROM a3_targets
    UNION ALL SELECT name FROM (VALUES ('field_tasks'), ('tenants'), ('organizations'), ('districts'), ('regions')) protected(name)
      WHERE to_regclass(format('public.%I', name)) IS NOT NULL
    ORDER BY 1
  LOOP
    EXECUTE format('LOCK TABLE public.%I IN ACCESS EXCLUSIVE MODE', v_table);
  END LOOP;
END;
$lock$;

CREATE TEMP TABLE a3_required ON COMMIT DROP AS
SELECT t.name AS table_name, op AS command
FROM a3_targets t CROSS JOIN unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) op
WHERE (t.access_group IS NOT NULL AND NOT (t.name = 'customers' AND op = 'DELETE'))
   OR t.name IN ('projects', 'tariff_tiers')
   OR (t.name = 'ai_logs' AND op IN ('SELECT','INSERT'))
   OR (t.name IN ('audit_logs','water_production_meters') AND op = 'SELECT');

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
SELECT p.* FROM pg_policies p WHERE schemaname = 'public'
  AND NOT EXISTS (SELECT 1 FROM a3_targets t WHERE t.name = p.tablename);

-- PostgreSQL deparses both allowed predicates against the live column types.
-- The subtenant variant is the supplied production baseline; WP-07 defines
-- sel_tenants_copilot_scope separately.
CREATE TEMP TABLE a3_tenant_read_reference (LIKE public.tenants) ON COMMIT DROP;
CREATE POLICY a3_tenant_read_basic ON a3_tenant_read_reference FOR SELECT TO authenticated
  USING (id = (SELECT private.mizan_user_tenant_id()));
CREATE POLICY a3_tenant_read_subtenant ON a3_tenant_read_reference FOR SELECT TO authenticated
  USING (
    id = (SELECT private.mizan_user_tenant_id())
    OR (parent_tenant_id = (SELECT private.mizan_user_tenant_id()) AND tenant_type = 'sub_tenant'::text)
    OR (SELECT private.mizan_is_platform_admin())
  );

DO $preflight$
DECLARE
  v_function text;
BEGIN
  IF EXISTS (
    SELECT 1 FROM a3_targets t
    WHERE NOT EXISTS (
      SELECT 1 FROM pg_class c WHERE c.oid = format('public.%I',t.name)::regclass AND c.relrowsecurity
    )
  ) OR EXISTS (
    SELECT 1 FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename
    WHERE p.schemaname = 'public' AND p.permissive = 'PERMISSIVE' AND (
      p.roles <> ARRAY['authenticated']::name[] OR p.cmd = 'ALL'
      OR NOT (
        EXISTS (SELECT 1 FROM a3_required r WHERE (r.table_name, r.command) = (t.name, p.cmd))
        OR (t.name, p.cmd) IN (('customers','DELETE'), ('audit_logs','INSERT'))
      )
      OR CASE
        -- The pinned local replay contains the historical true predicate;
        -- the grant preflight below makes both accepted predicates fail-closed.
        WHEN (t.name, p.cmd) = ('audit_logs','INSERT')
          THEN p.policyname <> 'ins_audit' OR p.with_check IS NULL OR p.with_check NOT IN ('false','true')
        WHEN t.name = 'water_production_meters' THEN p.policyname <> 'water_production_meters_select'
        ELSE p.policyname NOT IN ('mizan_tenant_' || lower(p.cmd), t.name || '_' || lower(p.cmd),
          CASE p.cmd WHEN 'SELECT' THEN 'sel_' WHEN 'INSERT' THEN 'ins_'
            WHEN 'UPDATE' THEN 'upd_' WHEN 'DELETE' THEN 'del_' END || t.legacy_suffix)
      END
    )
  ) OR EXISTS (
    SELECT 1 FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename
    WHERE p.schemaname = 'public' AND p.permissive = 'PERMISSIVE'
    GROUP BY t.name, t.access_group, p.cmd
    HAVING count(*) > CASE WHEN t.access_group IS NOT NULL AND p.cmd = 'UPDATE' THEN 2 ELSE 1 END
  ) THEN RAISE EXCEPTION 'A3 preflight: invalid RLS configuration or unexpected permissive policy'; END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'audit_logs'
      AND policyname = 'ins_audit' AND (cmd <> 'INSERT' OR permissive <> 'PERMISSIVE')
  ) THEN RAISE EXCEPTION 'A3 preflight: invalid ins_audit identity'; END IF;

  IF EXISTS (
    SELECT 1 FROM a3_required r WHERE NOT EXISTS (
      SELECT 1 FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = r.table_name
        AND p.cmd = r.command AND p.permissive = 'PERMISSIVE'
    )
  ) THEN RAISE EXCEPTION 'A3 preflight: missing required target policy'; END IF;

  IF EXISTS (
    SELECT 1 FROM a3_targets t WHERE access_group IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = t.name
        AND p.policyname = 'mizan_tenant_update' AND p.cmd = 'UPDATE'
        AND p.permissive = 'PERMISSIVE' AND p.roles = ARRAY['authenticated']::name[]
        AND p.qual ~ 'mizan_can_write_project' AND p.with_check ~ 'mizan_can_write_project'
    )
  ) THEN RAISE EXCEPTION 'A3 preflight: missing governed project updates'; END IF;

  FOREACH v_function IN ARRAY ARRAY['mizan_can_access_project(uuid)', 'mizan_can_write_project(uuid,text,text)',
    'mizan_user_role()', 'mizan_has_permission(text)', 'mizan_is_platform_admin()']
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_proc WHERE oid = ('private.' || v_function)::regprocedure
        AND prosecdef AND proconfig @> ARRAY['search_path=""']
        AND has_function_privilege('authenticated', oid, 'EXECUTE')
    ) THEN RAISE EXCEPTION 'A3 preflight: invalid helper %', v_function; END IF;
  END LOOP;

  IF EXISTS (
    SELECT 1 FROM (VALUES
      ('field_tasks','sel_ftasks','SELECT',
        '(private.mizan_can_access_project(project_id) AND (private.mizan_user_role() <> ''central_governance''::text) AND private.mizan_has_permission(''project.read''::text))', NULL),
      ('field_tasks','ins_ftasks','INSERT', NULL,
        'private.mizan_can_write_project(project_id, ''field_tasks''::text, ''insert''::text)'),
      ('field_tasks','upd_ftasks','UPDATE',
        'private.mizan_can_write_project(project_id, ''field_tasks''::text, ''update''::text)',
        'private.mizan_can_write_project(project_id, ''field_tasks''::text, ''update''::text)'),
      ('field_tasks','del_ftasks','DELETE',
        'private.mizan_can_write_project(project_id, ''field_tasks''::text, ''delete''::text)', NULL),
      ('tenants','sel_tenants_copilot_scope','SELECT',
        '((id = ( SELECT private.mizan_user_tenant_id() AS mizan_user_tenant_id)) OR ((( SELECT private.mizan_user_role() AS mizan_user_role) = ''central_governance''::text) AND (parent_tenant_id = ( SELECT private.mizan_user_tenant_id() AS mizan_user_tenant_id))))', NULL),
      ('organizations','sel_orgs','SELECT','true',NULL),
      ('districts','sel_districts','SELECT','true',NULL),
      ('regions','sel_regions','SELECT','true',NULL)
    ) expected(table_name, policy_name, command, using_expr, check_expr)
    WHERE (expected.table_name IN ('field_tasks','tenants')
        OR to_regclass(format('public.%I', expected.table_name)) IS NOT NULL)
      AND NOT EXISTS (
        SELECT 1 FROM a3_protected p WHERE (p.tablename, p.policyname, p.cmd) =
          (expected.table_name, expected.policy_name, expected.command)
          AND p.permissive = 'PERMISSIVE' AND p.roles = ARRAY['authenticated']::name[]
          AND p.qual IS NOT DISTINCT FROM expected.using_expr
          AND p.with_check IS NOT DISTINCT FROM expected.check_expr
      )
  ) OR EXISTS (
    SELECT 1 FROM a3_protected p WHERE p.tablename = 'field_tasks'
      AND p.policyname NOT IN ('sel_ftasks','ins_ftasks','upd_ftasks','del_ftasks')
  ) OR EXISTS (
    SELECT 1 FROM a3_protected p WHERE p.tablename = 'tenants'
      AND (p.policyname = 'tenant_self_read' OR p.permissive = 'PERMISSIVE')
      AND p.policyname <> 'sel_tenants_copilot_scope'
      AND NOT (p.policyname = 'tenant_self_read' AND p.cmd = 'SELECT'
        AND p.permissive = 'PERMISSIVE' AND p.roles = ARRAY['authenticated']::name[]
        AND EXISTS (
          SELECT 1 FROM pg_policy reference_policy
          WHERE reference_policy.polrelid = 'pg_temp.a3_tenant_read_reference'::regclass
            AND p.qual = pg_get_expr(reference_policy.polqual, reference_policy.polrelid)
        )
        AND p.with_check IS NULL)
  )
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
        -- The preflight has verified that neither client role can insert directly.
        IF t.name = 'audit_logs' AND v_name IS NULL THEN v_name := 'ins_audit'; END IF;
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
    (SELECT p.* FROM pg_policies p WHERE schemaname = 'public'
      AND NOT EXISTS (SELECT 1 FROM a3_targets t WHERE t.name = p.tablename)
      EXCEPT SELECT * FROM a3_protected)
  ) THEN RAISE EXCEPTION 'A3 postflight: protected policies changed'; END IF;
END;
$postflight$;

INSERT INTO private.a3_compatibility_policy_backup
SELECT tablename, policyname, cmd, permissive, roles, qual, with_check, true
FROM pg_policies p JOIN a3_targets t ON t.name = p.tablename WHERE p.schemaname = 'public';
COMMIT;
