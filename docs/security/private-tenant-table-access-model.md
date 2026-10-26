# Private tenant-table access model

## Classification
`private.customer_household_history` is backend-only operational history for tenant-scoped customer records. It is not a browser-facing data API. Access follows deny-by-default and least privilege.

## Required boundary
- `anon`, `authenticated`, and `service_role` receive no direct table privileges.
- RLS remains enabled. No client policy is introduced by this change.
- Writes are performed through the existing trusted database trigger owned by `postgres` and defined as `SECURITY DEFINER`; invoice calculation reads history through trusted database routines. These routines use an empty `search_path` and schema-qualified object references.
- A `SECURITY DEFINER` routine's owner privileges are distinct from grants to `service_role`. The trigger does not need a direct `service_role` grant on the history table.
- Any future server-side code must use the existing governed database routines rather than direct table access. Any proposed exception requires a separate security review and explicit owner approval.

## Evidence and scope
Read-only catalog inspection on 2026-10-26 confirmed that `service_role` had SELECT, INSERT, UPDATE, and DELETE privileges on this table. The application customer UI reads public customer/meter tables and creates customer/meter records through the governed `mizan_create_customer_with_meter` RPC; database-side household history synchronization and billing logic are implemented by postgres-owned `SECURITY DEFINER` routines. The change removes only the explicit direct table grant to `service_role`, preserves the table, data, trigger, functions, and RLS state, and validates the absence of all direct table privileges in CI.

This PR does not apply any migration to production.
