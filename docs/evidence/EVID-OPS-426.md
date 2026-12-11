# EVID-OPS-426 — One operations and maintenance profile per tenant

The initial G6 Phase 1 fixture tried to create two `operations_maintenance` profiles in the same tenant. Local PostgreSQL rejected the second profile with SQLSTATE `23505` under `profiles_required_role_per_tenant_uidx`. The fixture transaction rolled back before any behavioral assertion ran. M1 had already been applied.

The [operational role invariant](../../supabase/migrations/20261026120000_align_four_operational_role_invariant.sql#L34) permits one profile per required operational role per tenant. The owner accepted this constraint for G6. Multi-technician scenarios are outside this phase. M2 retains UUID assignment and its project, tenant, and role checks.

The revised fixture uses PM_A and OM_A in tenant A and PM_B in tenant B. It also includes one OM_B in tenant B to test rejection of a cross-project assignee with the correct role. M2.f verifies that PM_B lacks access to project A and that the execution RPC returns `WORK_ORDER_EXECUTION_FORBIDDEN`. On the local baseline, PM_B also lacks `maintenance.execute`, so the RPC can reject at the permission check before evaluating the work order's project.
