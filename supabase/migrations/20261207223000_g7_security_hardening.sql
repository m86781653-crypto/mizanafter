BEGIN;

CREATE TEMP TABLE g7_public_policies_before ON COMMIT DROP AS
SELECT * FROM pg_catalog.pg_policies WHERE schemaname = 'public';

-- Production Auth may depend on the inherited grant before this migration.
GRANT EXECUTE ON FUNCTION public.mizan_before_auth_user_created(jsonb) TO supabase_auth_admin;
REVOKE EXECUTE ON FUNCTION public.mizan_before_auth_user_created(jsonb) FROM PUBLIC, anon, authenticated;

REVOKE EXECUTE ON FUNCTION
  public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)
  FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION
  public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)
  TO authenticated;

DO $g7$
DECLARE
  catalog_table regclass := to_regclass('public.spatial_ref_sys');
  extent_function regprocedure;
  had_authenticated_execute boolean;
BEGIN
  IF NOT has_function_privilege('supabase_auth_admin','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
    OR has_function_privilege('anon','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
    OR has_function_privilege('authenticated','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
  THEN
    RAISE EXCEPTION 'G7: unexpected effective Auth Hook grants';
  END IF;

  IF NOT has_function_privilege('authenticated',
      'public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)','EXECUTE')
    OR EXISTS (
      SELECT 1 FROM unnest(ARRAY['anon','service_role']) AS client(role_name)
      WHERE has_function_privilege(client.role_name,
        'public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)','EXECUTE')
    )
  THEN
    RAISE EXCEPTION 'G7: unexpected effective nine-argument provisioning grants';
  END IF;

  IF catalog_table IS NOT NULL THEN
    BEGIN
      REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON TABLE public.spatial_ref_sys
        FROM PUBLIC, anon, authenticated;
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'G7: spatial_ref_sys revoke requires the PostGIS object owner; follow-up verification required';
    END;

    -- PostgreSQL can warn rather than raise when the current grantor has no grant option.
    IF EXISTS (
      SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS client(role_name)
      WHERE has_table_privilege(client.role_name, catalog_table, 'INSERT, UPDATE, DELETE, TRUNCATE')
        OR has_any_column_privilege(client.role_name, catalog_table, 'INSERT, UPDATE')
    ) THEN
      RAISE NOTICE 'G7: spatial_ref_sys still has effective client write privileges; object-owner review required';
    END IF;
  END IF;

  FOR extent_function IN
    SELECT to_regprocedure(signature)
    FROM unnest(ARRAY[
      'public.st_estimatedextent(text,text)',
      'public.st_estimatedextent(text,text,text)',
      'public.st_estimatedextent(text,text,text,boolean)'
    ]) AS signatures(signature)
    WHERE to_regprocedure(signature) IS NOT NULL
  LOOP
    BEGIN
      had_authenticated_execute := has_function_privilege('authenticated', extent_function, 'EXECUTE');
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon', extent_function);
      IF had_authenticated_execute AND NOT has_function_privilege('authenticated', extent_function, 'EXECUTE') THEN
        EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', extent_function);
      END IF;
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'G7: revoke on % requires the PostGIS object owner; follow-up verification required', extent_function;
    END;

    IF has_function_privilege('anon', extent_function, 'EXECUTE') THEN
      RAISE NOTICE 'G7: anon still has effective EXECUTE on %; object-owner review required', extent_function;
    END IF;
  END LOOP;

  IF EXISTS (
    (SELECT * FROM pg_catalog.pg_policies WHERE schemaname = 'public'
     EXCEPT SELECT * FROM g7_public_policies_before)
    UNION ALL
    (SELECT * FROM g7_public_policies_before
     EXCEPT SELECT * FROM pg_catalog.pg_policies WHERE schemaname = 'public')
  ) THEN
    RAISE EXCEPTION 'G7: public policy catalog changed';
  END IF;
END
$g7$;

COMMIT;
