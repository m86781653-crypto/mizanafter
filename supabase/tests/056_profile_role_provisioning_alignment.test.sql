BEGIN;
SELECT plan(4);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.profiles'::regclass
      AND conname='profiles_role_allowed_chk'
      AND contype='c'
      AND pg_get_constraintdef(oid) LIKE '%operations_maintenance%'
  ),
  'profiles role allowlist accepts operations_maintenance'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.profiles'::regclass
      AND conname='profiles_role_check'
      AND contype='c'
      AND pg_get_constraintdef(oid) LIKE '%operations_maintenance%'
  ),
  'secondary profiles role constraint agrees with operations_maintenance'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='private.subtenant_user_slots'::regclass
      AND conname='subtenant_user_slots_role_check'
      AND contype='c'
      AND pg_get_constraintdef(oid) LIKE '%operations_maintenance%'
  ),
  'provisioning slot constraint accepts operations_maintenance'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname='mizan_provision_subtenant'
      AND pg_get_functiondef(p.oid) LIKE '%operations_maintenance%'
  )
  AND EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname='mizan_claim_subtenant_user_slot'
      AND pg_get_functiondef(p.oid) LIKE '%v_slot.role%'
  ),
  'provisioning and onboarding claim share the persisted slot role'
);

SELECT * FROM finish();
ROLLBACK;
