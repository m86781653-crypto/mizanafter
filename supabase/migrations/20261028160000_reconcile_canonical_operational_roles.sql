-- Safely reconcile the canonical operational-role contract.
-- Never drop or rebuild an existing index. If a same-named index is present
-- but does not satisfy the contract, abort safely and require a separate plan.
SET LOCAL lock_timeout = '3s';

INSERT INTO public.mizan_role_catalog (role_code, name_ar, description_ar, is_legacy)
VALUES
  ('project_manager', 'مدير المشروع', 'الإدارة التشغيلية للمستأجر الفرعي', false),
  ('meter_reader', 'قارئ العدادات', 'التقاط قراءات العدادات', false),
  ('collection_officer', 'المحصل', 'تسجيل التحصيلات', false),
  ('operations_maintenance', 'مسؤول التشغيل والصيانة', 'تنفيذ أعمال التشغيل والصيانة', false)
ON CONFLICT (role_code) DO UPDATE
SET name_ar = EXCLUDED.name_ar,
    description_ar = EXCLUDED.description_ar,
    is_legacy = false;

DO $$
DECLARE
  v_index_oid oid;
  v_index_def text;
  v_predicate text;
  v_tenant_att smallint;
  v_role_att smallint;
  v_valid boolean;
  v_ready boolean;
  v_unique boolean;
  v_key_count smallint;
  v_key_columns_match boolean;
  v_has_tenant_not_null boolean;
  v_has_all_roles boolean;
  v_has_only_four_roles boolean;
BEGIN
  SELECT c.oid,
         pg_get_indexdef(c.oid),
         pg_get_expr(i.indpred, i.indrelid),
         i.indisvalid,
         i.indisready,
         i.indisunique,
         i.indnkeyatts,
         a_tenant.attnum,
         a_role.attnum
    INTO v_index_oid, v_index_def, v_predicate, v_valid, v_ready,
         v_unique, v_key_count, v_tenant_att, v_role_att
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  JOIN pg_index i ON i.indexrelid = c.oid
  JOIN pg_class tbl ON tbl.oid = i.indrelid
  JOIN pg_namespace tn ON tn.oid = tbl.relnamespace
  JOIN pg_attribute a_tenant
    ON a_tenant.attrelid = tbl.oid AND a_tenant.attname = 'tenant_id'
  JOIN pg_attribute a_role
    ON a_role.attrelid = tbl.oid AND a_role.attname = 'role'
  WHERE n.nspname = 'public'
    AND c.relname = 'profiles_required_role_per_tenant_uidx'
    AND tn.nspname = 'public'
    AND tbl.relname = 'profiles';

  IF v_index_oid IS NOT NULL THEN
    -- Verify both the rendered definition and the catalog's structural metadata.
    SELECT i.indkey[0] = v_tenant_att AND i.indkey[1] = v_role_att
      INTO v_key_columns_match
    FROM pg_index i
    WHERE i.indexrelid = v_index_oid;

    v_has_tenant_not_null :=
      v_predicate IS NOT NULL
      AND regexp_replace(lower(v_predicate), '[[:space:]()]', '', 'g')
          LIKE '%tenant_idisnotnull%';

    v_has_all_roles :=
      v_predicate IS NOT NULL
      AND position('project_manager' IN v_predicate) > 0
      AND position('meter_reader' IN v_predicate) > 0
      AND position('collection_officer' IN v_predicate) > 0
      AND position('operations_maintenance' IN v_predicate) > 0;

    -- The role predicate must contain exactly the four canonical role literals.
    v_has_only_four_roles :=
      v_predicate IS NOT NULL
      AND (length(v_predicate) - length(replace(v_predicate, '''', ''))) = 8
      AND v_has_all_roles;

    IF v_valid
       AND v_ready
       AND v_unique
       AND v_key_count = 2
       AND v_key_columns_match
       AND v_has_tenant_not_null
       AND v_has_only_four_roles
       AND position('profiles' IN lower(v_index_def)) > 0
       AND position('tenant_id' IN lower(v_index_def)) > 0
       AND position('role' IN lower(v_index_def)) > 0
    THEN
      RAISE NOTICE 'Canonical operational-role index already verified; leaving existing index untouched. Definition: %', v_index_def;
      RETURN;
    END IF;

    RAISE EXCEPTION
      'MIZAN_ROLE_INDEX_MISMATCH: existing index "%" does not match the required contract; refusing to drop or rebuild it. Definition: %; predicate: %',
      'profiles_required_role_per_tenant_uidx', v_index_def, v_predicate;
  END IF;

  -- Only create when the named index is absent. A short lock timeout prevents
  -- waiting indefinitely; any timeout aborts the migration transaction safely.
  EXECUTE $create_index$
    CREATE UNIQUE INDEX profiles_required_role_per_tenant_uidx
      ON public.profiles (tenant_id, role)
      WHERE tenant_id IS NOT NULL
        AND role IN (
          'project_manager',
          'meter_reader',
          'collection_officer',
          'operations_maintenance'
        )
  $create_index$;

  RAISE NOTICE 'Created canonical operational-role index because it was absent.';
END
$$;

COMMENT ON INDEX public.profiles_required_role_per_tenant_uidx IS
  'MIZAN production contract: at most one profile per child tenant for each canonical operational role (project_manager, meter_reader, collection_officer, operations_maintenance). Platform administration is not a project operational role.';
