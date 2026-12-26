-- Enforce the existing provisioning rule under concurrent requests.
-- Archived names remain available for a new tenant, and different parents
-- are independent. An existing duplicate must be reconciled before rollout.
CREATE UNIQUE INDEX IF NOT EXISTS tenants_unarchived_child_name_uidx
  ON public.tenants (parent_tenant_id, lower(trim(name_ar)))
  WHERE tenant_type = 'sub_tenant' AND status <> 'archived';
