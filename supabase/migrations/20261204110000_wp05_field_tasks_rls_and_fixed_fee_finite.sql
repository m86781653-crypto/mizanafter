-- WP-04/WP-05 closure: canonicalize field_tasks RLS and reject non-finite tariff fees.
-- All schema changes are transactional and are exercised only in isolated CI in this work package.
BEGIN;

DO $preflight$
BEGIN
  IF to_regprocedure('private.mizan_can_access_project(uuid)') IS NULL
     OR to_regprocedure('private.mizan_can_write_project(uuid,text,text)') IS NULL
     OR to_regprocedure('private.mizan_user_role()') IS NULL
     OR to_regprocedure('private.mizan_has_permission(text)') IS NULL THEN
    RAISE EXCEPTION 'field_tasks authorization helpers are missing; refusing to install policies';
  END IF;

  IF to_regclass('public.field_tasks') IS NULL
     OR to_regclass('public.tariffs') IS NULL THEN
    RAISE EXCEPTION 'required WP-04/WP-05 tables are missing';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tariffs
    WHERE fixed_fee IS NOT NULL
      AND (
        fixed_fee < 0
        OR fixed_fee::text IN ('NaN', 'Infinity', '-Infinity')
      )
  ) THEN
    RAISE EXCEPTION 'tariffs.fixed_fee contains values rejected by the finite non-negative contract; manual data review is required';
  END IF;
END
$preflight$;

-- Reconcile the table to one canonical policy set. Dropping every existing
-- field_tasks policy is intentionally table-scoped: it removes legacy
-- mizan_tenant_* policies, anon/PUBLIC policies, and any other permissive
-- policy that could remain OR-combined with the canonical predicates.
DO $drop_existing_field_task_policies$
DECLARE
  v_policy record;
BEGIN
  FOR v_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'field_tasks'
  LOOP
    EXECUTE format('DROP POLICY %I ON public.field_tasks', v_policy.policyname);
  END LOOP;
END
$drop_existing_field_task_policies$;

-- Install exactly four authenticated policies. No legacy or public-facing
-- field_tasks policy is retained alongside these definitions.
CREATE POLICY "sel_ftasks" ON public.field_tasks AS PERMISSIVE FOR SELECT TO authenticated
USING (
  private.mizan_can_access_project(project_id)
  AND private.mizan_user_role() <> 'central_governance'
  AND private.mizan_has_permission('project.read')
);

CREATE POLICY "ins_ftasks" ON public.field_tasks AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'field_tasks', 'insert'));

CREATE POLICY "upd_ftasks" ON public.field_tasks AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'field_tasks', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'field_tasks', 'update'));

CREATE POLICY "del_ftasks" ON public.field_tasks AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'field_tasks', 'delete'));

-- Preserve NULL semantics and the existing constraint identity while extending
-- the domain to exclude negative and all PostgreSQL numeric special values.
ALTER TABLE public.tariffs
  DROP CONSTRAINT IF EXISTS tariffs_fixed_fee_nonnegative;

ALTER TABLE public.tariffs
  ADD CONSTRAINT tariffs_fixed_fee_nonnegative
  CHECK (
    fixed_fee IS NULL
    OR (
      fixed_fee >= 0
      AND fixed_fee::text NOT IN ('NaN', 'Infinity', '-Infinity')
    )
  );

COMMIT;
