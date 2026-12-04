-- WP-06: align payment recording/review permissions with the approved role matrix.
-- Collectors record payments; project managers review/approve them. The historical
-- project_manager identity migration means tenant_manager grants do not apply.
BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.mizan_role_permissions') IS NULL
     OR to_regclass('public.mizan_permissions') IS NULL THEN
    RAISE EXCEPTION 'WP06_ROLE_PERMISSION_CATALOG_MISSING';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.mizan_permissions
    WHERE permission_code = 'collection.approve'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.mizan_permissions
    WHERE permission_code = 'collection.record'
  ) THEN
    RAISE EXCEPTION 'WP06_PAYMENT_PERMISSION_CODES_MISSING';
  END IF;
END
$preflight$;

-- Do not let a project manager record a payment: the collector owns that action.
DELETE FROM public.mizan_role_permissions
WHERE role_code = 'project_manager'
  AND permission_code = 'collection.record';

-- Preserve separation of duties: project managers review, collectors record.
INSERT INTO public.mizan_role_permissions(role_code, permission_code)
VALUES ('project_manager', 'collection.approve')
ON CONFLICT (role_code, permission_code) DO NOTHING;

COMMIT;
