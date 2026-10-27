# Security Governance Decision — 2026-10-27

## Decision: PR #116 rejected as INVALID

**Status:** Rejected and closed without merge. Do not deploy its migration.

PR #116 proposed revoking direct `service_role` privileges from application-owned tables in the `public` schema and changing PostgreSQL default privileges. This is broader than the proven safe change in PR #115. Server-side Edge Functions and administrative workflows may rely on `service_role` access to these application tables; CI contract tests alone do not establish runtime compatibility. Applying this migration without a complete call-site and authorization-boundary review risks breaking production operations.

### Binding guardrails

1. Do not merge or apply PR #116.
2. Do not continue blanket revocation of `service_role` privileges from `public` application tables.
3. Any future service-role least-privilege work must first map every caller, prove the replacement authorization path, and test relevant server-side workflows before proposing production changes.
4. PR #115 is a separate, table-specific decision: the `private.customer_household_history` table is maintained through a PostgreSQL-owned `SECURITY DEFINER` trigger, and its direct service-role grant was not required for that trigger path.

## Subsequent safe finding: PostgreSQL 17 MAINTAIN grants

A read-only production catalog query on 2026-10-27 showed explicit `MAINTAIN` grants to `anon`, `authenticated`, and `service_role` on `public.pump_operation_cycles`, `public.water_production_meters`, and `public.water_production_readings`. The project reports PostgreSQL 17.6. These grants are independent of normal application CRUD permissions.

The follow-up change is intentionally narrow: revoke only `MAINTAIN` from `anon` and `authenticated` on those three tables. Preserve all `service_role` grants, all CRUD privileges, table definitions, RLS policies, and application data. The migration includes preconditions and post-change assertions; CI must verify that RLS remains enabled and the API roles no longer have effective `MAINTAIN` access.

This is a branch-only proposed change until reviewed and explicitly deployed. No production ACL modification is authorized by this decision record.
