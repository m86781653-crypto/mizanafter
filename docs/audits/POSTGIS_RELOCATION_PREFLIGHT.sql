-- READ-ONLY PREFLIGHT: PostGIS relocation dependency inventory.
-- Safe to execute against production for inspection; performs no DDL or writes.
-- Project-specific remediation remains blocked until this inventory and a restore
-- rehearsal have been reviewed in an isolated non-production database.
-- Run each SELECT independently if the SQL client does not support multi-result output.

-- 1. Installed extension identity, owner, schema, and extension-owned object count.
SELECT e.extname,
       e.extversion,
       n.nspname AS extension_schema,
       pg_get_userbyid(e.extowner) AS extension_owner,
       count(d.objid) FILTER (WHERE d.deptype = 'e') AS extension_owned_objects
FROM pg_extension e
JOIN pg_namespace n ON n.oid = e.extnamespace
LEFT JOIN pg_depend d
  ON d.refclassid = 'pg_extension'::regclass
 AND d.refobjid = e.oid
 AND d.deptype = 'e'
WHERE e.extname IN ('postgis', 'postgis_raster', 'postgis_topology', 'postgis_sfcgal', 'address_standardizer', 'address_standardizer_data_us')
GROUP BY e.extname, e.extversion, n.nspname, e.extowner
ORDER BY e.extname;

-- 2. All ordinary columns whose declared type is geometry/geography/raster or
--    a PostGIS-owned type, including domains over those types.
WITH RECURSIVE type_tree(type_oid, root_oid) AS (
  SELECT t.oid, t.oid
  FROM pg_type t
  JOIN pg_namespace n ON n.oid = t.typnamespace
  WHERE (n.nspname = 'public' AND t.typname IN ('geometry','geography','raster','topogeometry','geomval'))
     OR EXISTS (
       SELECT 1 FROM pg_depend d
       WHERE d.classid = 'pg_type'::regclass
         AND d.objid = t.oid
         AND d.refclassid = 'pg_extension'::regclass
         AND d.deptype = 'e'
         AND d.refobjid = (SELECT oid FROM pg_extension WHERE extname = 'postgis')
     )
  UNION
  SELECT child.oid, type_tree.root_oid
  FROM pg_type child
  JOIN type_tree ON child.typbasetype = type_tree.type_oid
  WHERE child.typbasetype <> 0
)
SELECT n.nspname AS table_schema,
       c.relname AS table_name,
       a.attname AS column_name,
       format_type(a.atttypid, a.atttypmod) AS declared_type,
       pg_get_userbyid(c.relowner) AS relation_owner,
       c.relkind
FROM pg_attribute a
JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE a.attnum > 0
  AND NOT a.attisdropped
  AND c.relkind IN ('r','p','v','m','f')
  AND (a.atttypid IN (SELECT type_oid FROM type_tree)
       OR EXISTS (SELECT 1 FROM type_tree t WHERE t.type_oid = a.atttypid))
ORDER BY n.nspname, c.relname, a.attnum;

-- 3. Composite type attributes that directly use PostGIS-owned types.
SELECT tn.nspname AS composite_schema,
       t.typname AS composite_type,
       a.attname AS attribute_name,
       format_type(a.atttypid, a.atttypmod) AS attribute_type
FROM pg_type t
JOIN pg_namespace tn ON tn.oid = t.typnamespace
JOIN pg_class c ON c.oid = t.typrelid AND c.relkind = 'c'
JOIN pg_attribute a ON a.attrelid = c.oid
WHERE a.attnum > 0
  AND NOT a.attisdropped
  AND EXISTS (
    SELECT 1 FROM pg_depend d
    WHERE d.classid = 'pg_type'::regclass
      AND d.objid = a.atttypid
      AND d.refclassid = 'pg_extension'::regclass
      AND d.deptype = 'e'
      AND d.refobjid = (SELECT oid FROM pg_extension WHERE extname = 'postgis')
  )
ORDER BY tn.nspname, t.typname, a.attnum;

-- 4. Index definitions for relations that have a PostGIS-typed column.
WITH postgis_types AS (
  SELECT d.objid AS type_oid
  FROM pg_depend d
  WHERE d.classid = 'pg_type'::regclass
    AND d.refclassid = 'pg_extension'::regclass
    AND d.refobjid = (SELECT oid FROM pg_extension WHERE extname = 'postgis')
    AND d.deptype = 'e'
), spatial_relations AS (
  SELECT DISTINCT a.attrelid
  FROM pg_attribute a
  WHERE a.attnum > 0
    AND NOT a.attisdropped
    AND a.atttypid IN (SELECT type_oid FROM postgis_types)
)
SELECT ns.nspname AS table_schema,
       tbl.relname AS table_name,
       idx.relname AS index_name,
       pg_get_indexdef(i.indexrelid) AS index_definition
FROM pg_index i
JOIN spatial_relations sr ON sr.attrelid = i.indrelid
JOIN pg_class tbl ON tbl.oid = i.indrelid
JOIN pg_namespace ns ON ns.oid = tbl.relnamespace
JOIN pg_class idx ON idx.oid = i.indexrelid
ORDER BY ns.nspname, tbl.relname, idx.relname;

-- 5. Objects that depend on PostGIS extension members. This uses catalog
--    dependencies; it cannot detect every dynamic-SQL or application-source reference.
WITH extension_objects AS (
  SELECT d.classid, d.objid
  FROM pg_depend d
  WHERE d.refclassid = 'pg_extension'::regclass
    AND d.refobjid = (SELECT oid FROM pg_extension WHERE extname = 'postgis')
    AND d.deptype = 'e'
)
SELECT DISTINCT
       d.classid::regclass::text AS dependent_catalog,
       CASE
         WHEN d.classid = 'pg_class'::regclass THEN d.objid::regclass::text
         WHEN d.classid = 'pg_proc'::regclass THEN d.objid::regprocedure::text
         WHEN d.classid = 'pg_type'::regclass THEN d.objid::regtype::text
         WHEN d.classid = 'pg_constraint'::regclass THEN
           (SELECT format('%I on %s', con.conname, con.conrelid::regclass::text)
            FROM pg_constraint con WHERE con.oid = d.objid)
         WHEN d.classid = 'pg_rewrite'::regclass THEN
           (SELECT format('%I.%I (%s)', n.nspname, c.relname, rw.rulename)
            FROM pg_rewrite rw JOIN pg_class c ON c.oid = rw.ev_class
            JOIN pg_namespace n ON n.oid = c.relnamespace WHERE rw.oid = d.objid)
         ELSE d.objid::text
       END AS dependent_object,
       e.classid::regclass::text AS referenced_catalog,
       e.objid AS referenced_object_oid
FROM pg_depend d
JOIN extension_objects e
  ON e.classid = d.refclassid
 AND e.objid = d.refobjid
WHERE d.deptype <> 'e'
ORDER BY dependent_catalog, dependent_object;

-- 6. User-defined routines with explicit per-function SET configuration.
--    Review search_path values and source for unqualified PostGIS names.
SELECT n.nspname AS routine_schema,
       p.oid::regprocedure::text AS routine,
       pg_get_userbyid(p.proowner) AS owner,
       p.prosecdef AS security_definer,
       p.proconfig,
       p.prosrc
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proconfig IS NOT NULL
  AND EXISTS (SELECT 1 FROM unnest(p.proconfig) setting WHERE setting ILIKE 'search_path=%')
ORDER BY n.nspname, p.oid::regprocedure::text;

-- 7. Schema usage/create grants for API roles. This does not reveal PostgREST
--    exposed-schema settings; verify those separately in Supabase API settings.
SELECT n.nspname AS schema_name,
       has_schema_privilege('anon', n.oid, 'USAGE') AS anon_usage,
       has_schema_privilege('authenticated', n.oid, 'USAGE') AS authenticated_usage,
       has_schema_privilege('service_role', n.oid, 'USAGE') AS service_role_usage,
       has_schema_privilege('anon', n.oid, 'CREATE') AS anon_create,
       has_schema_privilege('authenticated', n.oid, 'CREATE') AS authenticated_create
FROM pg_namespace n
WHERE n.nspname IN ('public','extensions')
ORDER BY n.nspname;

-- 8. Role-level search_path settings. Function-level settings are reported in query 6.
SELECT r.rolname, s.setconfig
FROM pg_db_role_setting s
JOIN pg_roles r ON r.oid = s.setrole
WHERE EXISTS (SELECT 1 FROM unnest(s.setconfig) cfg WHERE cfg ILIKE 'search_path=%')
ORDER BY r.rolname;

-- This inventory is intentionally read-only and cannot prove that a backup is restorable.
-- Do not run DROP EXTENSION, CREATE EXTENSION, ALTER OWNER, GRANT, or REVOKE here.
