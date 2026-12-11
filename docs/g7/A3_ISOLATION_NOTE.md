# A3 Isolation Note

## Why staging isolates A3

The historical migration `20261201120000` compares text from `pg_policies` after stripping whitespace. PostgreSQL 17 renders the `ins_assets` arguments with explicit `::text` casts. The historical post-check expects literals without casts and matched only 3 of 67 policies on a fresh local database. See the [historical post-check](../../supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql#L660).

The Owner confirmed that production recorded the replacement under version `20261207165728` (EVID-OPS-432). The corresponding repository migration is `20261207180000_a3_rls_compatibility_apply_and_verify.sql`. The Database Contract workflow has isolated the historical file since 2026-12-04 (`90722db)). See the [CI isolation step](../../.github/workflows/database-contract.yml#L96).

G7.I moved the historical file to `/tmp/migrations_pending/` for the isolated staging run and restored it with its original SHA-256 afterward. The local reset applied 188 migrations, including the compatibility migration and M1 through M3a. The isolation does not block G7 staging. Production was untouched.

## G7.I verification

| Gate | Result |
|---|---|
| Canary in Chromium against local RPCs | 7/7 PASS |
| T17 in Chromium | 6/6 PASS, with the accepted project-switch harness for T17.1 and T17.2 |
| pgTAP 081 | 11/11 PASS. OM full-report access is rejected with `42501 / REPORT_ACCESS_FORBIDDEN`. PM coverage assertions remain. |
| pgTAP 084 | 16/16 PASS. Cross-project dashboard access retains `P0001 / REPORT_PROJECT_FORBIDDEN`. |
| Work order ACL | 7/7 PASS |
| Full pgTAP comparison | Zero new regressions. The candidate ran 814 assertions in 79 files. The pre-G6 baseline ran 806 in 78 files. |

Unfiltered `supabase test db` exited 1 on both databases. Both runs had the same six nonpassing files, two failed assertions and five TAP plan diagnostics. The normalized failure summaries were identical. The failures were in historical contract 067, numbering contract 066 and four runtime fixture files. The staging gate measures regressions against that baseline.
