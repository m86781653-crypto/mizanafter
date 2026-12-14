# G8 Deployment Log

## Phase 2B — Production Migrations APPLIED (2026-12-14)

- Production: `dofteozulbjwnzofcfmo`; source commit `178df1407a4df7fe27cdefd054236980a62d23d7`.
- Four migrations applied sequentially via apply_migration:
  * 20261217010000 → 20261214143918
  * 20261217020000 → 20261214143939
  * 20261217030000 → 20261214144000
  * 20261217040000 → 20261214144022
- Reference counts: 10/10 preserved (39 rows across sampled tables; no DML outside migrations).
- New objects: 7 function signatures, 2 policies, 2 triggers (catalog verified).
- Publication: supabase_realtime → publish='insert, update'.
- audit_logs: 6 privileges revoked from service_role; SELECT and MAINTAIN remain.
- Baseline UTC: 2026-12-14 14:38:51.249867; final verification UTC: 2026-12-14 14:40:51.302350.
- DEC-RM-10: CLOSED via Option A (explicit Owner decision, 2026-12-14).
  * BLK-P2B-DEC-RM-10-01: CLOSED — Preserve Accepted Exception. Reference: DELIVERY_PACK.md:93.
  * anon findings: 3, all PostGIS st_estimatedextent overloads; zero MIZAN application-specific anon findings. The function returns an estimated bounding box from statistics rather than reading individual table rows; platform-managed ACL exception preserved.
  * service_role findings: 10 (3 PostGIS + 7 internal MIZAN trigger/RLS helpers). Owner accepts their current operational use; service_role is an administrative role, not an end-user credential. No permission changes authorized.
  * OBS-P2B-DEC-RM-10-02: ACCEPTED FOR BACKLOG — G8-P1-TICKET-01, due 30 days post-launch, non-blocking.
- Production DB state: CLEAN within the Phase 2B verification scope and documented exception.
- Rollback: backup/reverse-ddl-20261217 @ d45e1f46206546cdf9b6a17f2381f39f7030427b; 2992 lines; MD5 e73ef718e84df3a985f2b89456f9162a. Integrity verified; execution not verified.
- Local tests reported by Owner: 952/952 pgTAP, 106/106 Bun, 43/43 Playwright. GitHub CI unavailable due to Billing (Owner-approved non-blocking deferral, ~19 days).
- Phase 2C: PR #140 merge pending; frontend deployment pending; SQL smoke verification pending. G8 institutional UAT/sign-off remains separate.
