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
