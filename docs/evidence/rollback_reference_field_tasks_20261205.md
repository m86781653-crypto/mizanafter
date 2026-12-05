# Production Rollback Reference — field_tasks / tariffs

- Capture date: 2026-12-05 (UTC date; exact server-side capture timestamp was not returned by the MCP tool)
- Environment: Supabase Production
- Project ref: `dofteozulbjwnzofcfmo`
- Project status from management metadata: `ACTIVE_HEALTHY`
- PostgreSQL reported by read-only connection: `17.11`
- Repository: `m86781653-crypto/mizanafter`
- Reference branch / requested baseline: `docs/delivery-closure-pack`
- Requested repository HEAD: `0e8b085c2ff35ba950b65d8246b43e13c6a84a36`
- Scope: catalog metadata only. No application data rows, tenant/user records, secrets, DDL, DML, or production writes were accessed/performed.
- Query path: Supabase MCP `execute_sql`; connection preflight and one catalog-only snapshot query.
- Result: connection succeeded after credential refresh. No service_role was used.

## 1. Connection preflight

Read-only query:

```sql
SELECT
  current_database() AS database_name,
  current_setting('server_version') AS server_version;
```

Returned:
- `database_name = postgres`
- `server_version = 17.11`

## 2. Migration history

The following are the 20 newest rows returned by `supabase_migrations.schema_migrations`, ordered by `version DESC`. Values are reproduced as returned (`version`, `name`):

| version | name |
|---|---|
| 20261027200222 | 20261027130000_align_reference_admin_rls_helper |
| 20261027200209 | 20261027120000_revoke_api_role_maintain_privileges |
| 20261026220523 | revoke_service_role_customer_household_history_20261027 |
| 20261026194339 | revoke_client_execute_on_private_trigger_routines |
| 20261026183644 | align_four_operational_role_invariant_20261026120000 |
| 20261025185628 | allow_operations_maintenance_profile_role |
| 20261025185532 | protect_invoice_customer_history |
| 20261025185526 | reconcile_subtenant_onboarding_claim_rpc |
| 20261025185514 | persist_production_reading_ocr_metadata |
| 20261025185429 | use_tenant_timezone_for_mrx_billing |
| 20261025185317 | restore_audit_event_id_contract |
| 20261025185310 | restore_meter_business_date_contract |
| 20261025185250 | recover_idempotent_meter_capture_after_deactivation |
| 20261021130304 | enable_rls_on_private_operational_tables |
| 20261001152927 | 20261001150000_fix_profile_update_policy_recursion |
| 20261001144224 | 20261001018000_fix_payment_recording_locking |
| 20261001131826 | 20261001019000_fix_permission_resolution_parameter_collision |
| 20260930234622 | 20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports |
| 20260930232515 | 20261001016000_govern_existing_customer_meter_creation |
| 20260930232511 | 20261001015000_align_yemen_business_day_reporting |

Target migration lookup returned no rows:
- `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql`: **not present in queried production migration history**.
- `20261205120000_wp06_payment_role_permission_alignment.sql`: **not present in queried production migration history**.

This is a positive catalog observation for the queried migration table at capture time, not proof about any schema changes made outside migration tracking.

## 3. Exact current field_tasks policies

Source: `pg_policies`, filtered to `schemaname = 'public'` and `tablename = 'field_tasks'`.

Four rows returned; exact catalog fields:

### mizan_tenant_delete
- `schemaname`: `public`
- `tablename`: `field_tasks`
- `policyname`: `mizan_tenant_delete`
- `permissive`: `PERMISSIVE`
- `roles`: `{authenticated}`
- `cmd`: `DELETE`
- `qual`: `private.mizan_can_write_project(project_id, 'field_tasks'::text, 'delete'::text)`
- `with_check`: `NULL`

### mizan_tenant_insert
- `schemaname`: `public`
- `tablename`: `field_tasks`
- `policyname`: `mizan_tenant_insert`
- `permissive`: `PERMISSIVE`
- `roles`: `{authenticated}`
- `cmd`: `INSERT`
- `qual`: `NULL`
- `with_check`: `private.mizan_can_write_project(project_id, 'field_tasks'::text, 'insert'::text)`

### mizan_tenant_select
- `schemaname`: `public`
- `tablename`: `field_tasks`
- `policyname`: `mizan_tenant_select`
- `permissive`: `PERMISSIVE`
- `roles`: `{authenticated}`
- `cmd`: `SELECT`
- `qual`: `private.mizan_can_access_project(project_id)`
- `with_check`: `NULL`

### mizan_tenant_update
- `schemaname`: `public`
- `tablename`: `field_tasks`
- `policyname`: `mizan_tenant_update`
- `permissive`: `PERMISSIVE`
- `roles`: `{authenticated}`
- `cmd`: `UPDATE`
- `qual`: `private.mizan_can_write_project(project_id, 'field_tasks'::text, 'update'::text)`
- `with_check`: `private.mizan_can_write_project(project_id, 'field_tasks'::text, 'update'::text)`

No `anon` or `public` role policy was returned by this catalog query. This records catalog state only; it is not a behavioral authorization test.

## 4. Exact fixed_fee constraint

Source: `pg_constraint` joined to `pg_class` and `pg_namespace`, filtered to `public.tariffs` and constraint name `tariffs_fixed_fee_nonnegative`.

Returned:
- schema: `public`
- table: `tariffs`
- constraint_name: `tariffs_fixed_fee_nonnegative`
- constraint_type: `c` (CHECK)
- definition: `CHECK (COALESCE(fixed_fee, 0::numeric) >= 0::numeric)`
- validated: `true`
- no_inherit: `false`

## 5. Comparison with WP-05 migration at requested HEAD

Repository file:
`supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql`

The migration source at requested HEAD:
- scans and drops `field_tasks` policies whose roles include `anon` or `public`;
- drops policy names `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, and `del_ftasks`;
- creates those four names for `authenticated`;
- replaces `tariffs_fixed_fee_nonnegative` with a check that preserves NULL and rejects negative values and text representations `NaN`, `Infinity`, and `-Infinity`;
- wraps its work in `BEGIN` / `COMMIT`.

### Verified discrepancy — field_tasks policy identities

Production currently has four authenticated permissive policies named `mizan_tenant_select/insert/update/delete`. The WP-05 migration does not drop these names. Its cleanup loop only drops policies addressed to `anon` or `public`, and its explicit drops target the different `sel_ftasks/ins_ftasks/upd_ftasks/del_ftasks` identities.

Consequently, applying the migration as currently written would leave the four existing `mizan_tenant_*` policies in place while adding the four `*_ftasks` policies. PostgreSQL permissive policies combine with OR for the same command/role. In particular, the surviving `mizan_tenant_select` predicate is only `private.mizan_can_access_project(project_id)`, so it can continue to permit rows independently of the additional `project.read` and `central_governance` predicates in the new `sel_ftasks` policy. This is a source-plus-catalog static conclusion; no role-based behavior test was run.

**Disposition: WP-05 is NOT READY for application as written.** A migration correction and separate review/authorization are required. Do not apply this migration in its current form.

### fixed_fee comparison

The production constraint currently enforces `COALESCE(fixed_fee, 0) >= 0` and is validated. It does not express the WP-05 finite-number exclusions for PostgreSQL numeric special values. The proposed migration is materially stricter and performs a preflight scan that aborts if existing values violate its finite, non-negative contract. Production data values were not queried, so whether that preflight will pass is **Unverified**.

## 6. WP-06 migration status

`20261205120000_wp06_payment_role_permission_alignment.sql` is absent from the queried production migration history. Its source includes transactional DML against `public.mizan_role_permissions`; it was not executed and is outside the proposed WP-05-only remediation scope.

## 7. Rollback and release decision

This document is a **pre-change catalog snapshot**, not a complete rollback procedure. It preserves the observed policy and constraint definitions for comparison. No migration was applied, no schema object was changed, and no production data was modified.

**Owner decision required before any change.** At minimum:
1. Correct WP-05 policy cleanup so it explicitly reconciles the currently observed `mizan_tenant_*` policies, without broadening access or silently retaining permissive predicates.
2. Review the corrected migration and its clean-chain behavior in an isolated database.
3. Confirm the `fixed_fee` preflight against approved, non-production fixtures; do not extract production tenant rows for this purpose.
4. Obtain a separate explicit authorization for any Production DDL. This catalog-read authorization is not application authorization.

Protected boundaries remain: no `main`, PR #128, deferred A3 migration, or contract 067 changes; §6 remains OPEN; Gate G remains Blocked / Out of Scope. No `service_role` was used for authorization testing.
