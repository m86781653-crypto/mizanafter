# G8-P1 Backlog — Post-Launch Items

## G8-P1-TICKET-01: Review service_role EXECUTE on internal MIZAN helpers

- Source: OBS-P2B-DEC-RM-10-02.
- Seven signatures:
  * public.enforce_profile_tenant_alignment()
  * public.enforce_project_tenant_alignment()
  * public.get_user_tenant_id()
  * public.is_main_tenant_user()
  * public.is_tenant_manager()
  * public.rls_auto_enable()
  * public.validate_meter_reading_invariants()
- Status: ACCEPTED FOR BACKLOG; non-blocking (Owner decision; admin role, internal use).
- Due: 30 days post-launch.
- Action: Evaluate whether any EXECUTE grants can be safely restricted after dependency and authorization regression verification; separate approval required.

## Other deferred items

- GitHub CI re-run after Billing resolves (Owner estimate: ~19 days).
- PostGIS anon exception review annually (Owner decision; accepted platform constraint in DELIVERY_PACK.md:93).
- Vercel team access audit.

## G8-P1-TICKET-02: Platform Admin Tenant Provisioning Vision
- Status: ACCEPTED — DEFERRED
- Date: 2026-12-14
- Owner: Owner (Mofeed Al-Salami)
- Vision:
  - Platform Admin can create main_tenants
  - Platform Admin can create standalone sub_tenants
  - Platform Admin creates sub_tenants (in addition to central_governance)
- Current State (owner-provided deployment context):
  - Only central_governance can create sub_tenants
  - No RPC for main_tenant creation
  - Constraint ux_one_active_main_tenant prevents multiple main_tenants
- Blockers:
  1. Main Tenant Model: Single (current) vs Multiple
  2. ux_one_active_main_tenant constraint
  3. mizan_provision_subtenant guard (requires central_governance)
  4. tenants_sub_has_parent constraint
- Decision Needed: Main Tenant Model (A or B)
- Timing: After field trial
- Priority: P1

## G8-P1-TICKET-03: Main Tenant Model Decision
- Status: ACCEPTED — DEFERRED
- Date: 2026-12-14
- Decision: Single Main Tenant (Option A) for now
- Reconsider: After field trial with 2-3 sub-tenants
- Options:
  - A: Single Main Tenant (current) — no change
  - B: Multiple Main Tenants — remove ux_one_active_main_tenant
- Priority: P1

## G8-P1-TICKET-04: WP-DEEP Rollback Rehearsal
- Status: DEFERRED
- Date: 2026-12-15
- Requirement: Rehearse Reverse-DDL on isolated env
- Reason: RB-01 not execution-tested
- Due: Before any production emergency
- Priority: P2 (safety)

## G8-P1-TICKET-05: Security Advisor 57 authenticated DEFINER
- Status: DEFERRED
- Date: 2026-12-15
- Requirement: Audit all 57 authenticated DEFINER functions
- Subset: 2 new (mizan_get_certified_report, mizan_list_reporting_cycles)
- Verify: Internal guards enforce proper authorization
- Due: In CC-01
- Priority: P1
