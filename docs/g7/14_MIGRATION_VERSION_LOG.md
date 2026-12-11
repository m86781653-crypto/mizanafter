# Production Migration Register

| Package | Repo Version | Production Version | Applied At | Status |
|---|---|---|---|---|
| M1 — Manual WO Auth | 20261211010000 | 20261211223148 | 2026-12-12 | APPLIED |
| M2 — Assignee Identity | 20261211011000 | 20261211223456 | 2026-12-12 | APPLIED |
| M3 — Report Auth | 20261211012000 | 20261211223720 | 2026-12-12 | APPLIED |
| M3a — Error Priority | 20261211012500 | 20261211224128 | 2026-12-12 | APPLIED |

## Note

Supabase MCP `apply_migration` generates version timestamps automatically. The Owner confirmed that the SQL content matches the repository migrations. For R1, R2, R3 or R3a investigations, use the production version numbers when querying `supabase_migrations.schema_migrations`. Q0 looks up the four migration names and returns their recorded versions.

## Post-Deployment Verification

- Q0–Q7: 8/8 PASS, as reported by the Owner.
- Zero Backfill: maintained (0 work orders).
- RLS: enabled.
- ACL: correct.
- Guards: all present.
