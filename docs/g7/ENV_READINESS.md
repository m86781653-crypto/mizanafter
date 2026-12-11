# G7 Environment Readiness

**Local migration runner: READY. Production execution: NOT READY pending the two GO-DEPLOY signatures and operational preflight.**

| Check | Evidence | Status |
|---|---|---|
| Migration runner | Supabase CLI 3.5.0. `supabase status -o env` returned local API and PostgreSQL endpoints on loopback. PostgreSQL passed `pg_isready`. The G7.I isolated staging stack was cleaned up after verification. | Local runner ready |
| Staging pending migrations | 0 after G7.I reset. The 188 local migration versions matched the staged file list with the historical A3 file isolated. See [A3 isolation](A3_ISOLATION_NOTE.md). | Verified |
| Production pending migrations | Expected 4: `20261211010000`, `20261211011000`, `20261211012000`, `20261211012500`. The live ledger is pending preflight verification after authorization. | Expected count only |
| Production connection | PostgreSQL URI template reviewed: `postgresql://USER:PERCENT_ENCODED_PASSWORD@HOST:5432/DATABASE?sslmode=require`. Use the approved session/direct endpoint, TLS and a protected credential source. The actual DSN and connectivity were outside this sprint. | Format only |
| Rollbacks | R1, R2, R3 and R3a present. Their SQL bodies passed PostgreSQL validation inside one local transaction that ended in `ROLLBACK`. Checked-in R2 remains fully commented with its DATA LOSS warning. | Verified locally |

On deployment day, verify the target project, operator identity and exact next migration with the authorized runner. If the ledger or migration preview differs from the approved four-file plan, pause and reconcile with the Platform Admin. Follow the [deployment-day runbook](13_DEPLOYMENT_DAY_RUNBOOK.md) after both signatures.
