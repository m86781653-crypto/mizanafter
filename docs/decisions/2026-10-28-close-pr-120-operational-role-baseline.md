# Decision: Close PR #120 — operational-role baseline

- **Date:** 2026-10-28
- **Status:** Accepted; PR closed without merge
- **Scope:** `work/gate1-p0-gate2-p1-baseline` / PR #120
- **Production changes:** None authorized or performed.

## Decision

Production has already been observed to contain the required canonical operational-role baseline: the four canonical roles are non-legacy, and the tenant-scoped unique index was observed valid, ready, and unique with no duplicate rows in the read-only evidence collected for this work. The origin of that production state was not established by migration history.

The proposed reconciliation migration is rejected and will not be merged or applied. Its database-contract CI run did not execute the SQL contract tests: local Supabase startup failed during GHCR image handling with a `toomanyrequests` error. Therefore the migration was **not proven by CI**, and the failure is not evidence that the SQL itself passed or failed. Production does not require rebuilding the already-observed index, so taking that risk is not justified.

## Verification record

- Application quality CI: passed for the tested checks — https://github.com/m86781653-crypto/mizanafter/actions/runs/40709711300
- Database contract CI: failed during local Supabase startup; SQL contract steps were skipped — https://github.com/m86781653-crypto/mizanafter/actions/runs/40709711355
- PR: https://github.com/m86781653-crypto/mizanafter/pull/120

## Controls

- Close PR #120 without merging.
- Invalidate its remote branch to prevent reuse.
- Do not deploy, merge, or modify production as part of this decision.
