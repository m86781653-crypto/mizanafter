# MIZAN AI — Delivery Pack
**Branch:** docs/delivery-closure-pack  
**Audit baseline:** feee4f33e25a749617559de93c92971487680070  
**Updated:** 2026-12-05

## Production Migrations Audit

| Migration | Applied? | Verification | Impact |
| --- | --- | --- | --- |
| 20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql | ✅ Applied | Recorded as 20261205143507; catalog verified (2026-12-05); owner-accepted version mismatch RESOLVED-KI-01 | — |
| 20261205120000_wp06_payment_role_permission_alignment.sql | ✅ Applied | `apply_migration` succeeded; recorded as 20261205210154 (migration name matches; version differs from filename) | Permission mapping effect confirmed; no manual schema_migrations edits |
| 20261205183000_wp07_tenant_metadata_select_rls.sql | ✅ Applied | `apply_migration` succeeded; recorded as 20261205212104; `sel_tenants_copilot_scope` present; anon SELECT denied (42501) | Authenticated tenant-scope policy installed; runtime per-user tenant isolation remains subject to user-context behavioral testing |
| 20261201120000_a3_rls_migration_apply_and_verify.sql | ⏸️ Deferred | Owner decision | Legacy RLS (mitigated); A3 and contract 067 remain out of scope |

### Audit interpretation

- WP-05 remains applied with owner-accepted recorded-version mismatch RESOLVED-KI-01.
- WP-06 was applied through `mcp__Supabase__apply_migration`. The migration ledger records it as version `20261205210154` with name `20261205120000_wp06_payment_role_permission_alignment`; no manual ledger edits or repair were performed. Its permission mapping effect was independently observed in the catalog.
- WP-07 was applied through `mcp__Supabase__apply_migration`. The ledger records it as version `20261205212104` with name `20261205183000_wp07_tenant_metadata_select_rls`. The `sel_tenants_copilot_scope` policy is present on `public.tenants`. An `anon` SELECT attempt was rejected with PostgreSQL `42501 permission denied for table tenants`, confirming the role has no SELECT access through the tested path.
- The WP-07 policy definition scopes authenticated reads using the caller's tenant ID, with a central-governance branch for directly related sub-tenants. Presence of the policy does not replace authenticated-user behavioral tests using representative non-privileged identities; those remain a bounded evidence gap.
- WP-06 test 072 remains a CI contract/test artifact, separate from the Production migration.
- A3 remains deferred by owner decision; contract 067 remains untouched. CI evidence is not a substitute for Production runtime verification.

## Migration ledger note

The `schema_migrations` table has no `inserted_at` column in this environment (the requested diagnostic query failed with SQLSTATE 42703). The supported `list_migrations` result and read-only SQL query agree on the WP-06 and WP-07 migration names and their recorded versions above. The recorded versions differ from the filename prefixes; no manual edits or migration repair were used.

## Delivery Readiness and Gate Status

- WP-06 and WP-07 Production migrations: Applied and recorded; policy presence and anon denial verified as described above.
- RAG: DEFERRED-KI-02, post-delivery stabilization sprint; no implementation included.
- §6: CLOSED for the WP-07 Copilot tenant-metadata policy closure only; this does not close unrelated security or delivery evidence items.
- Gate G: Blocked / Out of Scope.
- G7: Not Passed — Production, operational, backup/restore, release and rollback evidence remain incomplete.
- G8: Not Passed — executed UAT, customer acceptance and knowledge transfer remain unverified.
- No production-readiness, release, deployment, merge, or customer-acceptance claim is made.

## Safety and Scope Record

WP-06 and WP-07 were applied only through the approved migration tool. No manual changes to supabase_migrations.schema_migrations or migration repair occurred. No user/tenant data, secrets, or credentials were accessed or displayed. main, PR #128, contract 067, deferred A3, and docs/evidence/rollback_reference_field_tasks_20261205.md remain untouched. No service_role authorization proof was used.
