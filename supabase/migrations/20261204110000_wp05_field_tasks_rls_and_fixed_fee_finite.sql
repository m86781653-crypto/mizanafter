-- WP-04/WP-05 closure: remove legacy public field-task policies and reject non-finite tariff fees.
-- This migration is additive/idempotent and runs only through the repository's isolated CI migration chain.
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

-- Remove every policy that grants field_tasks to anon or PUBLIC. The original
-- core-schema identities were anon_sel_ftasks/anon_ins_ftasks/anon_upd_ftasks/
-- anon_del_ftasks; the role scan also catches any additional public-facing policy.
DO $drop_public_field_task_policies$
DECLARE
  v_policy record;
BEGIN
  FOR v_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'field_tasks'
      AND roles && ARRAY['anon', 'public']::name[]
  LOOP
    EXECUTE format('DROP POLICY %I ON public.field_tasks', v_policy.policyname);
  END LOOP;
END
$drop_public_field_task_policies$;

-- Reassert the canonical authenticated policies. These definitions align with
-- the deferred A3 policy kernel without modifying its migration or contract.
DROP POLICY IF EXISTS "sel_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "ins_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "upd_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "del_ftasks" ON public.field_tasks;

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
-- the domain to exclude all PostgreSQL numeric special values explicitly.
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
