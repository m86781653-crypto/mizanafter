# Deployment Log — 2026-12-12

## Timeline (UTC)

Approximate times were supplied by the Owner. The ledger identifiers are recorded separately from the timeline.

- ~14:00 — M1 attempt failed with a malformed array literal in the manual ledger INSERT.
- ~14:30 — M1 applied via `apply_migration` (`20261211223148`).
- ~14:45 — M2 applied (`20261211223456`).
- ~15:00 — M3 applied (`20261211223720`).
- ~15:15 — M3a applied (`20261211224128`).
- ~15:30 — Post-deployment verification Q0–Q7 passed (8/8).

## Rollbacks

No deployment rollback was triggered.

## Anomalies

The first M1 attempt used an incorrect value type in a manual INSERT into `schema_migrations`. That transaction rolled back cleanly. The successful attempt used `apply_migration` to handle the ledger entry and generate its version.

## Migration Version Drift

The production ledger versions differ from the repository versions because `apply_migration` generates timestamps. The Owner confirmed that the SQL content was identical. See the [production migration register](14_MIGRATION_VERSION_LOG.md).

## Frontend Deployment (2026-12-12)

- Branch merged: `ops/g6-implementation` → `main`.
- Merge commit on `origin/main`: `afdc8bc561b4ea3b321e5bacac4b4419eb77e05a`.
- Vercel deploy: BLOCKED. GitHub reports “Deployment was blocked” for all three Vercel projects, including `mizanafterv1`.
- Production URL: `https://mizanafterv1.vercel.app`. The environment's network proxy denied the connection. The new release was not verified on this URL.
- Cloudflare Workers: the separate production build succeeded for the same merge commit (version `3056302a-ca91-4abe-a99e-a54ec1cc38cb`). It does not confirm the Vercel production alias.
- Smoke test: BLOCKED before PM sign-in and modal verification. No production test work order was created.
- Reason: align the frontend with the production database changes M1–M3a.
