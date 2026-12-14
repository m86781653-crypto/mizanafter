# MIZAN AI — Delivery Pack
**Branch:** `delivery/waves-1-4-production`
**Reference Commit (Waves 1–4 Baseline):** `b4d101f77083260526b713b18b8c95cdd10b7525`
**Updated:** 2026-12-10 (Asia/Aden)
**Gate G7 Status (Waves 1–4):** `OPEN / NOT APPROVED`

## Waves 1–4 Production Readiness & G7 Gate Status (2026-12-09)

- **Target Environment:** Supabase Production (`dofteozulbjwnzofcfmo`)
- **Delivery Branch:** `delivery/waves-1-4-production`
- **Reference Commit:** `b4d101f77083260526b713b18b8c95cdd10b7525`
- **Gate G7 Status:** `OPEN / NOT APPROVED`

### Verified Implemented Components
- **Database Migrations Applied (3/3):**
  - Wave 2 (`20261209120000` -> applied `20261209193932`): Maintenance work order asset links (`tank_id`, `production_meter_id`) & project-scoped numbering (`mizan_next_project_code`).
  - Wave 3 (`20261209140000` -> applied `20261209200747`): Immutable billing snapshots, period governance triggers (`7/7` enabled), and controlled historical invoice settlement (`mizan_review_payment`).
  - Wave 4 (`20261209160000` -> applied `20261209200802`): Supervisory reporting, operations dashboard, and Taiz sub-tenant provisioning RPCs (`5/5` verified).
- **Edge Function:** `mizan-copilot` active on **v12** (`verify_jwt = true`).
- **Data & Asset Integrity:** Verified unchanged via MD5 (`wells`, `tanks`/pump, `3/3` immutable `audit_logs`, and zero remaining E2E candidates (verified 2026-12-10)).
- **PostGIS:** Structural dependency (`v3.3.7`, `EPSG:4326`, owned by `supabase_admin` on Supabase Free) preserved untouched; security hardening deferred to a dedicated future plan.

### Current Release Evidence and Open G7 Items
1. **E2E test data cleanup — CLOSED / PASS (data-state verification):** Owner-reported deletion of the reviewed 57-row batch, fingerprint `3026160411b9912e9d272f90cd46447c`. On 2026-12-10 independent read-only production checks returned zero preview candidates and zero surviving original UUIDs across all ten affected tables (57/57 absent). The original transaction execution log was not retrieved; counter rebasing is not asserted. Protected hashes match: well `0b7fbb40fc6494a50d04fdff972d84ef`, pump `f5f4c02628b50208b00fcff3bdc375f2`, tank `bc71727574f8732296b3f10328971eca`, three retained audit rows `e1dcbaddc1f38c0abc89b93afb4af2ab`.
2. **CI/CD Verification:** `database-contract` manual run (`48401417889`) concluded failure with no retrievable steps or logs; account/spending limit is owner-reported, not independently verified; `MIZAN CI` not yet verified on this branch SHA.
3. **Frontend Deployment Parity:** Vercel preview `dpl_W87fLG8ve1ykyX8xgvuwaKkiJxZb` verified READY at `e92044ae4f91ae55140adca80ab21cc006e7298a`; previous preview was BLOCKED. Production alias remained READY at `b7817ede12835735c3fa6926ea0ce27f35ce5fc5` at pre-merge inspection. Two other Vercel project statuses returned failure; their relevance to the intended release is unverified. Final main deployment parity remains to be checked.
4. **Acceptance:** Owner reports completion of basic UI, PDF print and governance/project authorization acceptance and requests G7 closure. Independent execution evidence for these checks on the current release has not been retrieved. Transactional period/billing UAT, CI, backup/restore readiness and Security Advisors (`SA-01`–`SA-07`) remain open or unverified unless separately evidenced or formally dispositioned. G7 remains OPEN / NOT APPROVED on the engineering evidence record.

### Owner-reported operational follow-ups
- Verify runtime access to `mizan-copilot`.
- Investigate and reconcile the stuck local synchronization record `MTR-000001` without deleting unsynchronized operational data. These two reported follow-ups do not supersede the outstanding evidence gaps above.

---

## Historical Release Record (`main` @ `88ffb78267fb9c76c1ae87736d2e5a607b3f2821` — 2026-12-07)

### Production Migrations Audit

| Migration | Applied? | Verification | Impact |
| --- | --- | --- | --- |
| 20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql | ✅ Applied | Recorded as 20261205143507; catalog verified (2026-12-05); owner-accepted version mismatch RESOLVED-KI-01 | — |
| 20261205120000_wp06_payment_role_permission_alignment.sql | ✅ Applied | `apply_migration` succeeded; recorded as 20261205210154 (migration name matches; version differs from filename) | Permission mapping effect confirmed; no manual schema_migrations edits |
| 20261205183000_wp07_tenant_metadata_select_rls.sql | ✅ Applied | `apply_migration` succeeded; recorded as 20261205212104; `sel_tenants_copilot_scope` present; anon SELECT denied (42501) | Authenticated tenant-scope policy installed; runtime per-user tenant isolation remains subject to user-context behavioral testing |
| [A3 compatibility migration](supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql) | **CLOSED / PASS** | Owner-supplied Production record `20261207165728`, **28/28** criteria, source commit `0ffd9f854b199111e5a08cfa50c27e831701072d` | RLS verified on 19 target tables; WP-05/06/07 preserved; user links 8/8 in the reported Production checks |
| [§6 period closure migration](supabase/migrations/20261207210000_section6_project_period_closure.sql) | **CLOSED / PASS** | Owner-supplied Production record `20261207174402`, **29/29** criteria, source commit `54c3ecec4e574869bd0c523b71b58d7ce0fc2316` | Operational cycle, immutable period closure and traceable carry-forward |
| [G7 security hardening](supabase/migrations/20261207223000_g7_security_hardening.sql) | **Applied** | Owner-reported Production record `20261207185627`; source commit `7ae62a5ca9c69ee5b338ea1d813dc79d19e4fe1c` | Auth Hook and nine-argument Provisioning RPC exposures **CLOSED**; 8/8 user links and 98 public policies preserved |
| `20261201120000_a3_rls_migration_apply_and_verify.sql` | Historical, superseded for A3 application | A3 was closed via the compatibility migration above | Contract `067` remains a historical artifact |

### Audit interpretation

- WP-05 remains applied with owner-accepted recorded-version mismatch RESOLVED-KI-01.
- WP-06 was applied through `mcp__Supabase__apply_migration`. The migration ledger records it as version `20261205210154` with name `20261205120000_wp06_payment_role_permission_alignment`; no manual ledger edits or repair were performed. Its permission mapping effect was independently observed in the catalog.
- WP-07 was applied through `mcp__Supabase__apply_migration`. The ledger records it as version `20261205212104` with name `20261205183000_wp07_tenant_metadata_select_rls`. The `sel_tenants_copilot_scope` policy is present on `public.tenants`. An `anon` SELECT attempt was rejected with PostgreSQL `42501 permission denied for table tenants`, confirming the role has no SELECT access through the tested path.
- The WP-07 policy definition scopes authenticated reads using the caller's tenant ID, with a central-governance branch for directly related sub-tenants. Presence of the policy does not replace authenticated-user behavioral tests using representative non-privileged identities; those remain a bounded evidence gap.
- WP-06 test 072 remains a CI contract/test artifact, separate from the Production migration.
- A3, §6 and G7 ACL closure evidence is recorded above as reported by the owner for Supabase project `dofteozulbjwnzofcfmo`. No fresh Production inspection was performed for this documentation update. The approved Production frontend and its source SHA are recorded below.

### Migration ledger note

In the historical WP-05/06/07 audit, the `schema_migrations` table had no `inserted_at` column in this environment (the requested diagnostic query failed with SQLSTATE 42703). The supported `list_migrations` result and read-only SQL query agree on the WP-06 and WP-07 migration names and their recorded versions above. The recorded versions differ from the filename prefixes; no manual edits or migration repair were used.

### G8 Post-Deploy Behavioral Verification Closure (historical evidence from main)
 (`G8-TANKS-INVOICE-POST-DEPLOY-CLOSURE-01`)

**Historical reported status:** **CLOSED / PASS (21/21 PASS)** — preserved from main; the three explicitly documented behavioral results below do not independently establish all 21 criteria or current Waves 1–4 release acceptance.
**Target Production Database:** `dofteozulbjwnzofcfmo`
**Verification Date:** 2026-12-09 (Asia/Aden)
**Execution Mode:** Non-destructive atomic transaction (`BEGIN; ... ROLLBACK;`) under `authenticated` role context, followed by independent read-only post-rollback verification.

### 1. Behavioral Verification Matrix (Upgraded to Verified Behavioral)

| Gate / Criterion | Previous Status | Final Status | Literal Production Evidence (`dofteozulbjwnzofcfmo`) |
| --- | --- | --- | --- |
| **ΔS** (`private.mizan_tank_storage_delta`) | Unverified | **PASS (Verified Behavioral)** | `tank_storage_delta_m3=25, adjusted=true, tanks_tested=1` (opening `40 m³` → closing `65 m³` within `Asia/Aden` 24h windows under `authenticated` role) |
| **A15** (`void` invoice exclusion in `mizan_operational_report`) | Unverified | **PASS (Verified Behavioral)** | `before=333.03333333333333300000, after=232.19999999999999970000, excluded_exact=100.83333333333333330000` (exact `total_amount` reduction) |
| **A16** (`invoice_print_identity_immutable` trigger) | Unverified | **PASS (Verified Behavioral)** | `SQLSTATE=55000, MSG=INVOICE_PRINT_IDENTITY_IMMUTABLE, snapshot_unchanged=true` (`tgenabled = 'O'`) |

### 2. Independent Post-Rollback Baseline Verification (`SELECT`)

Executed after transaction `ROLLBACK;` to confirm zero residual test artifacts in Production:

- `tank_readings_count`: `0`
- `invoices_count`: `10`
- `snapshot_invoices_count`: `0` (existing pre-migration baseline invoices remain `NULL`; trigger enforcement verified active)
- `meter_readings_count`: `10`


### Delivery Readiness and Gate Status (Historical Baseline)

- A3 Migration and §6 — **CLOSED / PASS** within the Production acceptance scope above.
- Gate G — Portfolio / IWA: **Blocked / Out of Scope**.
- The approved release includes the five-column PostgREST projection, Realtime subscription fixes and isolated Storage cleanup handling.
- PostGIS ownership by `supabase_admin` on Supabase Free is an **Owner-Accepted Platform-Managed Constraint** for `public.spatial_ref_sys` and `st_estimatedextent`. This disposition records the platform limit; it does not assert that extension ACLs were revoked.
- Backup policy — **RPO 24h / RTO 2h**. The [backup and isolated restore workflow](.github/workflows/backup-dr.yml) runs daily. Configure GitHub secrets `SUPABASE_DB_URL` (TLS database connection) and `BACKUP_GPG_PASSPHRASE` (at least 32 characters, stored separately from archive access). Configure both `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to include the private `meter-readings` object bytes. A database-only archive is explicitly marked when both Storage secrets are absent. Credentials belong in the backup runner only. Missing DB credentials fail backup mode.
- Restore procedure — download the encrypted artifact, decrypt it in an isolated workspace, then verify every archive file with `sha256sum --strict --check SHA256SUMS`. Restore the database using `roles.sql` and `pg_restore`. Use `meter-readings/inventory.json` to map verified files to object keys and content types. For a full Storage recovery, rehydrate the keys through the Storage API and reconcile restored catalog metadata and evidence access in a separate recovery environment before cutover. See the [G7 runbook](docs/G7_RELEASE_READINESS_AND_RUNBOOK.md#backup-restore-and-rporto). Record the last successful recovery point and elapsed recovery time in a real-source drill; RPO and RTO are targets.
- G7 — Historical Baseline (`88ffb78267fb9c76c1ae87736d2e5a607b3f2821`): **CLOSED / PASS (Owner Approved)**. Superseded for Waves 1–4 by the open gate status at the top of this document.
- G8 — UAT & Handover: **OPEN / Ready for Field Execution**. **هيئة مياه الريف — تعز** is the central governance tenant. **مشروع مياه المسراخ** and **مشروع مياه النشمة** are separate sub-tenants with independent operational and financial scopes. Field execution and formal acceptance signatures are pending.
- RAG — **DEFERRED-KI-02**, post-delivery stabilization sprint.

The [G7 readiness and runbook](docs/G7_RELEASE_READINESS_AND_RUNBOOK.md) records the release matrix, approved A3 rollback artifact and G8 field checklist.

### Safety and Scope Record

This update documents reported Production results and inspected repository/GitHub evidence. The documentation work did not access or modify the Production database, deploy a frontend, change application code or policies, or execute a restore or rollback.

- G8 Self-Contained Production Upgrade Applied (Version 20261208140013) & Verified — Owner Approved.
- G8 Contract Gap Closure Applied (Version 20261208145916) & Verified — Owner Approved.

- - OPS-FU-02 frontend role-based authorization & sync fix deployed (2026-12-10).
  - 

## D-012 Compliance Status (2026-12-14, CC-05)

Platform Administrator:
- Technical role only (per D-012, 2026-10-15)
- No operational WO access (WP-SEC-01 enforcement verified in CC-05)
- Can manage tenants, projects, settings (technical). Tenant provisioning remains governed by G8-P1-TICKET-02.

Central Governance:
- Oversight role (main_tenant)
- Creates sub_tenants
- Cross-tenant visibility within its authorized hierarchy

Operational roles (per sub_tenant — exactly 4):
- project_manager: WO create/assign
- operations_maintenance: WO execute
- meter_reader: readings
- collection_officer: payments
