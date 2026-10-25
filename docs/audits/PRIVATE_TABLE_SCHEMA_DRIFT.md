# Private-table schema drift: live database vs reproducible migrations

**Status:** open; not a production change.  
**Observed:** 2026-10-21 against Supabase project `dofteozulbjwnzofcfmo` and repair branch `repair/postgis-owner-privilege-gate-2026-10-20`.

## Verified evidence

A read-only catalog query against the live database returned these objects in schema `private`:

| Table | Live RLS enabled | Force RLS | Owner |
|---|---:|---:|---|
| `subtenant_user_slots` | true | false | postgres |
| `admin_password_reset_tokens` | true | false | postgres |
| `customer_household_history` | true | false | postgres |

The clean migration chain contains a `CREATE TABLE private.subtenant_user_slots` statement in `20260926233000_secure_subtenant_provisioning_without_service_role.sql`. Searches and direct inspection of the core-schema and central-governance migrations did not find table-creation definitions for `private.admin_password_reset_tokens` or `private.customer_household_history`.

The prior RLS migration attempted unconditional `ALTER TABLE` statements for all three tables. In a clean local Supabase database, the migration failed because `private.admin_password_reset_tokens` did not exist; the database-contract job stopped before reaching later contracts.

## Safe repair-branch disposition

The RLS migration now:
- requires and verifies RLS on the reproducible `private.subtenant_user_slots` table;
- enables and verifies RLS on either of the other two tables only if the object exists in the database being migrated;
- does not use `FORCE ROW LEVEL SECURITY`;
- explicitly records that conditional handling is not proof that live-only tables can be reconstructed from source.

This adjustment is limited to the repair branch. It does not alter the production database, merge the PR, or deploy the application.

## Required follow-up before release

1. Recover the authoritative definitions of `admin_password_reset_tokens` and `customer_household_history` from a trusted schema source or approved read-only live DDL extraction.
2. Determine why those tables exist in production but are absent from the tracked migration chain.
3. Add reproducible, reviewed migrations with verified dependencies and data-preservation behavior. Do not fabricate columns or constraints.
4. Run the complete clean migration chain and database contracts; confirm test 055 is reached and report its actual result.
5. Verify live RLS, grants, policies, owners, and dependent routines separately.

**Do not treat this schema-drift item as resolved just because the local migration no longer aborts on an absent optional table.**
