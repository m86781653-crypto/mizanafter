# Batch 1 — Authorization audit closure · 2026-12-22

The audit covered §2.4, §2.5, §3.6, §4.5, §10.2 and §10.5 at `main` commit `0cea54d08edb33c002b658c730e145dc23e068e1` and Supabase project `dofteozulbjwnzofcfmo`.

## Live catalog audit

The owner supplied the following results from three `SELECT`-only queries.

| Query | Recorded result |
| --- | --- |
| 1 · Tables and policies | Of `35` public tables, `34/35` had RLS enabled. The protected PostGIS table `spatial_ref_sys` accounted for `1/35`. There were `98` policies across `31` tables. Three RLS-enabled tables had `0` policies — `interruption_evidence_upload_intents`, `project_seq_counters`, `seq_counters`. |
| 2 · Policy expressions | `0` permissive policies had `with_check = true`. Six `PERMISSIVE` `SELECT` policies for `authenticated` had `qual = true` on `districts`, `regions`, `organizations`, `mizan_permissions`, `mizan_role_catalog` and `mizan_role_permissions`. |
| 3 · Function signatures | The query returned `58` `SECURITY DEFINER` signatures. All `55/55` non-`st_estimatedextent` signatures in that result had `search_path=""`, `anon_exec = false` and `auth_exec = true`. The other `3` were protected PostGIS `st_estimatedextent` signatures. |

## Static authorization guard matrix

The SQL review recorded **8/8 GUARD_PRESENT** and **0/8 GAP_NEEDS_REVIEW**.

| Public RPC | Definition | Result | Guard detail |
| --- | --- | --- | --- |
| `mizan_central_admin_activity` | `A:551–584` | `GUARD_PRESENT` | |
| `mizan_central_supervisory_report` | `B:546–638` | `GUARD_PRESENT` | |
| `mizan_list_project_users` | `C:1403–1449` | `GUARD_PRESENT` | |
| `mizan_manage_project_user_profile` | `D:54–121` | `GUARD_PRESENT` | |
| `mizan_review_payment` | `A:1387–1536` | `GUARD_PRESENT` | `PAYMENT_SELF_APPROVAL_FORBIDDEN` |
| `mizan_record_payment` | `E:396–592` | `GUARD_PRESENT` | |
| `mizan_close_project_period` | `B:303–417` | `GUARD_PRESENT` | Delegated via `B:319 → G:36–39 → A:96–107` |
| `mizan_toggle_customer_status` | `F:78–112` | `GUARD_PRESENT` | |

### Migration sources

| Key | File under `supabase/migrations/` |
| --- | --- |
| A | [20261217020000_wp_sec_01_security_definer_and_duty_separation.sql](../../supabase/migrations/20261217020000_wp_sec_01_security_definer_and_duty_separation.sql) |
| B | [20261221001000_wp_deep_governed_reporting_snapshots.sql](../../supabase/migrations/20261221001000_wp_deep_governed_reporting_snapshots.sql) |
| C | [20261208100000_g8_production_baseline_sync_and_remediation.sql](../../supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql) |
| D | [20260929205750_remove_service_role_user_provisioning.sql](../../supabase/migrations/20260929205750_remove_service_role_user_provisioning.sql) |
| E | [20261215_radical_financial_continuity.sql](../../supabase/migrations/20261215_radical_financial_continuity.sql) |
| F | [20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql](../../supabase/migrations/20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql) |
| G | [20261217030000_wp_closure_and_baseline_governance.sql](../../supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql) |

## Evidence limits and conformance

**Protected items — UNTOUCHED.** PostGIS (`st_estimatedextent`, `spatial_ref_sys`), `DEC-RM-09` and Realtime Contract `089`.

- Behavioral Runtime: **NOT VERIFIED**.
- Full Contract Closure (§2.4, §2.5, §3.6, §4.5, §10.2, §10.5): **NOT DECLARED**.
- Fresh-DB Replay: **NOT VERIFIED**.

**Conformance unchanged.** Current `59/95 (62.11%)` with `36` clauses remaining. Historical `50/76 (65.79%)` — PRESERVED.
