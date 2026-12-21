# PR #177 — Production closure record · 2026-12-22

This record uses owner-provided production evidence. No production queries or deployments were performed for this documentation update.

## Release and local verification

[PR #177](https://github.com/m86781653-crypto/mizanafter/pull/177) merged into `main` by squash at `ffca643e68f94b035b9604174b11431dd6d29d41` with the title `fix(security): sanitize auth/storage/copilot diagnostics (§3.7, §3.9)`.

- Local verification recorded **32/32 unit tests PASS** (`8/8` in `tests/audit/credential-hygiene.test.ts` and `24/24` regression). `tsc --noEmit` returned `EXIT_CODE=0`.
- Vercel Production project `mizanafterv1` reported `READY` for deployment `dpl_2WmbF2sE7s1tgvQJM8MPz2ToiJKo` with `githubCommitSha: ffca643e68f94b035b9604174b11431dd6d29d41`.

## Production database

Project `dofteozulbjwnzofcfmo` applied `supabase/migrations/20261221001005_g8_credential_safe_diagnostics.sql` (Blob SHA `e50c4fca70e190a4f90b437e5c6ee33bfac594db`) atomically via `execute_sql`. The same transaction registered `('20261221001005', 'g8_credential_safe_diagnostics')` in `supabase_migrations.schema_migrations`. The row count changed from `211 → 212`.

Post-apply live catalog checks recorded **18/18 PASS**. Both functions preserved `prosecdef = true`, `search_path = ""`, `proacl = {postgres=X/postgres,authenticated=X/postgres}` and `auth_exec = true`.

| Function | Diagnostic constants confirmed |
| --- | --- |
| `mizan_fail_interruption_evidence_upload_cleanup` | 4/4 allowlist constants — `STORAGE_OBJECT_INFO_UNAVAILABLE`, `CURRENT_STORAGE_VERSION_IS_DELETE_MARKER`, `STORAGE_VERSION_STATE_UNVERIFIED`, `STORAGE_DELETE_FAILED` |
| `mizan_log_ai_interaction` | 3/3 Copilot constants — `COPILOT_QUERY`, `COPILOT_ANSWERED`, `COPILOT_FAILED` |

## Production Edge Functions

- `mizan-copilot` deployed `version 13 → 14` with `ACTIVE`, `verify_jwt: true`, `import_map: false`, `4/4` exact source match and `3/3` diagnostic constants (`COPILOT_QUERY`, `COPILOT_ANSWERED`, `COPILOT_FAILED`).
- `mizan-interruption-evidence-cleanup` was `NOT_FOUND` in production and was intentionally not created. The `list_edge_functions` count remained `7`.

## Finding C and evidence limits

Discovery on 2026-12-21 classified `get_user_tenant_id`, `is_main_tenant_user`, `is_tenant_manager` and `validate_meter_reading_invariants` as `NOT_IN_MIGRATIONS_HISTORY`. No `ALTER FUNCTION` migration for these four functions was drafted or applied.

- Copilot runtime behavioral E2E testing remains **NOT VERIFIED**.
- Historical log scrubbing remains **NOT VERIFIED**.

**Conformance unchanged.** Current `59/95 (62.11%)` with `36` clauses remaining. Historical `50/76 (65.79%)` — PRESERVED.
