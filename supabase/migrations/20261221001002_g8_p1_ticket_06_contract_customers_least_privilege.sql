-- G8-P1-TICKET-06 / §4.6: Contract only (PostgreSQL 17).
-- DO NOT apply to production until Expand is verified, the compatible Vercel
-- UI is deployed and accepted, and old clients/direct-write paths are retired.
-- Separate owner approval is required; do not run an unbounded production db push.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE public.customers FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.customers TO authenticated;

-- Inspect explicit ACLs and fail closed on inherited or independent column grants.
DO $acl$
BEGIN
  IF (
    SELECT coalesce(array_agg(a.privilege_type ORDER BY a.privilege_type), ARRAY[]::text[])
    FROM pg_catalog.pg_class c
    CROSS JOIN LATERAL pg_catalog.aclexplode(c.relacl) a
    WHERE c.oid = 'public.customers'::regclass
      AND a.grantee = 'authenticated'::regrole
  ) IS DISTINCT FROM ARRAY['SELECT']::text[]
  OR EXISTS (
    SELECT 1 FROM pg_catalog.pg_class c
    CROSS JOIN LATERAL pg_catalog.aclexplode(c.relacl) a
    WHERE c.oid = 'public.customers'::regclass
      AND (a.grantee IN (0, 'anon'::regrole)
        OR (a.grantee = 'authenticated'::regrole AND a.is_grantable))
  )
  OR NOT has_table_privilege('authenticated','public.customers','SELECT')
  OR EXISTS (
    SELECT 1 FROM unnest(ARRAY['INSERT','UPDATE','DELETE','MAINTAIN','TRUNCATE','REFERENCES','TRIGGER']) p(privilege)
    WHERE has_table_privilege('authenticated','public.customers',p.privilege)
  )
  OR EXISTS (
    SELECT 1 FROM unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE','MAINTAIN','TRUNCATE','REFERENCES','TRIGGER']) p(privilege)
    WHERE has_table_privilege('anon','public.customers',p.privilege)
  )
  OR EXISTS (
    SELECT 1 FROM unnest(ARRAY['INSERT','UPDATE','REFERENCES']) p(privilege)
    WHERE has_any_column_privilege('authenticated','public.customers',p.privilege)
  )
  OR EXISTS (
    SELECT 1 FROM unnest(ARRAY['SELECT','INSERT','UPDATE','REFERENCES']) p(privilege)
    WHERE has_any_column_privilege('anon','public.customers',p.privilege)
  )
  OR EXISTS (
    SELECT 1 FROM pg_catalog.pg_attribute c
    CROSS JOIN LATERAL pg_catalog.aclexplode(c.attacl) a
    WHERE c.attrelid = 'public.customers'::regclass
      AND c.attnum > 0 AND NOT c.attisdropped
      AND (a.grantee IN (0, 'anon'::regrole)
        OR (a.grantee = 'authenticated'::regrole
          AND (a.privilege_type <> 'SELECT' OR a.is_grantable)))
  )
  THEN
    RAISE EXCEPTION 'CUSTOMERS_ZERO_TRUST_ACL_MISMATCH';
  END IF;
END;
$acl$;

COMMIT;

-- ROLLBACK SQL (static inverse of production ACL captured 2026-12-16;
-- authenticated=arwdm/postgres; no explicit column ACLs or anon/PUBLIC grants).
-- Reconfirm exact pre-cutover ACL and rehearse in isolation before application.
-- This rollback preserves Expand RPC, constraint and audit so both clients work.
-- BEGIN;
-- GRANT SELECT, INSERT, UPDATE, DELETE, MAINTAIN ON TABLE public.customers TO authenticated;
-- COMMIT;
-- Verify the restored explicit and effective ACLs against the fresh snapshot.
