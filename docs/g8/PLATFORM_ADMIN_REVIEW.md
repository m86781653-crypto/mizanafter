# §3.6 platform administrator review

Scope at `9953dc2f19361bccbedab539b881a819bf2c431b`. The [contract](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md#3-canonical-operational-roles) separates technical administration from project operation. The [conformance record](CONTRACT_CONFORMANCE_FINAL_2026-12-14.md) at lines 198 and 246 requires evidence across RPCs and function definitions. No change to contractual status.

## Entry points

- `src/lib/page-access.ts:7` limits the role to projects and settings. `src/App.tsx:68–70,91` checks both retained selection and navigation. `src/pages/ProjectsPage.tsx:30,34,51,166` gates provisioning UI on central governance. `src/pages/SettingsPage.tsx:49–50,66–72,99` separates central activity from own-password completion. The browser case is `tests/onboarding/g8-remediation.spec.ts:294`.
- Run `bun test tests/audit/platform-admin-edge.test.ts` separately from the official suite. It exercises all eight Edge handlers with a local replacement for the authenticated wrapper. The six retired entry points return 410. `supabase/functions/mizan-copilot/index.ts:22–27` checks the caller profile before operational queries. `supabase/functions/mizan-interruption-evidence-cleanup/index.ts:34–39` delegates to the caller's RPC. The denied-claim case checks 409, safe output and no privileged client access. It cannot prove the database denied that claim or test JWT validation.

## RPC inspection

[Every public non-trigger signature, direct guard markers and explicit ACL evidence](SQL_FUNCTION_HISTORY.md#public-non-trigger-candidates-by-input-signature) is listed separately, including overloads. The following paths are relative to `supabase/migrations/`. WP-SEC denotes `20261217020000_wp_sec_01_security_definer_and_duty_separation.sql`.

| Boundary | Evidence and decision |
|---|---|
| Project visibility versus write | WP-SEC:118–150 permits platform visibility. WP-SEC:167–169 returns false on the write path before table-specific permissions. `20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql:78–109` and `20260930174500_production_operational_governance_meter_derivation.sql:46` use that write boundary. |
| Manager-only operations | WP-SEC:90–115 explicitly rejects platform administrators with 42501. `20261217030000_wp_closure_and_baseline_governance.sql:32–41` calls this guard for period closure. `20261220_platform_admin_d012_alignment.sql:188–207` also denies work order execution before checking permissions. |
| Production capture | `20261208100000_g8_production_baseline_sync_and_remediation.sql:1253,1266` requires water.production.capture. `20260929230000_water_production_measurement_kernel.sql:7–11` grants water.production.read to platform_admin. Exercise the specific denial before the row lookup. |
| Evidence lifecycle | WP-SEC:393–430 binds cancellation to the authenticated actor and project. WP-SEC:586–619 checks actor, scope and maintenance.execute for cleanup. `20260925214200_reconstruct_governed_database_objects.sql:12` includes maintenance.execute for platform_admin. Ownership and permissions alone do not establish universal role denial. A previously owned intent after a role change remains NOT VERIFIED. |
| Retired and indirect paths | `20260930182000_retire_legacy_operational_rpc_paths.sql:2–5` revokes legacy execution. WP-SEC:68–81 conditionally revokes the two-argument status overload inside a DO block. This supersedes a top-level grant if present. Check effective privileges before attributing reachability to any marker. |

`supabase/tests/089_wp_sec_01_security_hardening_contract.test.sql:187–207` covers review, work orders and restoration. The expanded `supabase/tests/091_platform_admin_role_alignment.test.sql` uses an active, readable project and requires explicit false for each resource/action plus exact SQLSTATE and message for customer, fault and pump RPCs. A missing record, input error or generic EXECUTE denial cannot satisfy those assertions. Run both against an isolated migrated database. Complete role-by-signature denial remains NOT VERIFIED.

## §10.3 review notes

- The declaration table retains replaced bodies. For example, `20261206143244_fix_claim_prevent_rebinding.sql:23` uses bare digest. `20261206182000_login_claim_schema_resolution_01.sql:22` uses extensions.digest.
- WP-SEC:272–299 selects from storage.objects in both dynamic branches. `20261209120000_wave2_infrastructure.sql:3–36` builds a query using a regclass from a closed case list and an identifier placeholder. Runtime resolution remains NOT VERIFIED.
- `20261207210000_section6_project_period_closure.sql:28–34` declares private.mizan_reject_period_closure_mutation() with pg_catalog, public. The body raises PERIOD_CLOSURE_IMMUTABLE. This is a path exception in the textual history, without evidence of an operational authorization bypass. Historical migrations are unchanged.
