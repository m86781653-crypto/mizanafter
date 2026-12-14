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

## UX Cleanup — Production Deployment Verification (2026-12-15)

- Verdict: **BLOCKED — target commit is on main but not live at the production alias.** Verification date is Asia/Aden (UTC+03:00).
- GitHub main HEAD before documentation update: `dea6914ba2396b7acb887f6c80d8472efc568eed`; HEAD commit payload lists 20 changed files. Direct SHA fetch separately failed (Action failed); HEAD lookup supplied the evidence.
- GitHub push workflows: MIZAN CI run 49400710731 and database-contract run 49400710962 both completed with failure. Combined commit statuses: Vercel – mizanafterv1, mizanafter, mizanafter-gojh all failure. Workflow root causes not investigated in this scope.
- Vercel production project: `mizanafterv1`, project ID `prj_oRh97F5NLRUoAaQ52DCEnzmdIV5S`, team `mofeed1` (`team_MW9lpQBWAkfnI3UCD2wWxlFM`).
- Target deployment: `dpl_2upqBfG3bpUyUNQv953ZA4uopLt3`; target=production; state=BLOCKED; readyState=BLOCKED; createdAt=1797284744230 (2026-12-14T21:45:44.230Z); meta.githubCommitSha=`dea6914ba2396b7acb887f6c80d8472efc568eed`; meta.githubCommitRef=main. gitSource object not returned despite requesting Git repo info. Inspector: https://vercel.com/mofeed1/mizanafterv1/2upqBfG3bpUyUNQv953ZA4uopLt3
- Build events (builds=1, limit=-1): zero events returned. Successful build and absence of build errors are **Unverified**. API errorLink: https://vercel.com/docs/deployments/troubleshoot-project-collaboration#team-configuration (indicates troubleshooting category, not proof of exact root cause).
- Live production alias: `mizanafterv1.vercel.app` independently resolved via get_alias and get_deployment to `dpl_AE7XSxP3bfeMXD76wFKFgjNu9dPF`; target=production; state=READY; readyState=READY; meta.githubCommitSha=`fab7efb8daf03eafe1f1b348e635351d8a97a00b`; createdAt=1797282143621 (2026-12-14T21:02:23.621Z). Inspector: https://vercel.com/mofeed1/mizanafterv1/AE7XSxP3bfeMXD76wFKFgjNu9dPF
- Evidence: GitHub fetch_commit(main), get_commit_combined_status, fetch_commit_workflow_runs(push); Vercel list_deployments(production), get_deployment(target and alias), get_alias, list_deployment_events. No direct HTTP or runtime smoke test performed; alias mapping is API evidence only.
- Scope: no source code or database modifications, no database queries, no deployment/promotion/retry or settings changes. Documentation-only append authorized. This records the observed pre-documentation deployment state; subsequent automatic deployment behavior is not asserted.
- Open blocker DEP-UX-01: target deployment BLOCKED and production alias still points to prior SHA. Separate investigation and owner authorization required before remediation. No G7/G8 acceptance implied.
