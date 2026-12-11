# Backup Strategy — Pre-Deployment

## Required before Step 1 (M1)

### Snapshot A — Full logical backup

```sh
pg_dump --format=custom --file="mizan_prod_pre_M1_$(date +%Y%m%d_%H%M%S).dump" --no-owner --no-acl "$DATABASE_URL"
```

### Snapshot B — Supabase PITR checkpoint

- Note the current PITR timestamp in the Supabase dashboard.
- Document the checkpoint in the deployment log. If PITR is unavailable, record the unmet prerequisite for the go/no-go decision.

### Snapshot C — Schema-only export

```sh
pg_dump --schema-only --file=mizan_schema_pre_M1.sql "$DATABASE_URL"
```

## Verification (before proceeding to Step 1)

- [ ] Snapshot A is nonempty and its size is consistent with prior backups.
- [ ] `pg_restore --list SnapshotA.dump | head -20` shows valid entries. Use the actual Snapshot A filename.
- [ ] PITR checkpoint timestamp is recorded in the deployment log.
- [ ] Snapshot C contains the pre-deployment definitions of existing target functions.

## Retention

- Snapshot A: 30 days post-deployment.
- Snapshot B: PITR remains enabled for the 30-day recovery period.
- Snapshot C: keep with the deployment record.

## Restore test (staging only)

- [ ] Restore Snapshot A to isolated staging and verify that the app starts and work order count is 0.
- [ ] Confirm the recovery plan captures grants and ownership, which Snapshot A omits.
- [ ] Production restore requires a separately authorized recovery decision under 02_R2_EMERGENCY_RUNBOOK.

## Post-deployment monitoring backups

- Days 1–7: daily snapshot.
- Days 8–30: weekly snapshot.
- Day 30 onward: resume the normal schedule.
