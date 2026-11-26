# PACK-01 — Local Verification Runbook

> **DRAFT — LOCAL ONLY. NOT APPLIED.** This runbook is an operator procedure, not evidence that commands have run. Execute only against an isolated local Supabase stack. Never point `psql`, CLI, Docker environment variables, or project link at production or a remote project.

## 0. Scope and safety gates

- Required toolchain: Docker Engine/Desktop available and healthy; Supabase CLI **2.54.1**; Node/npm only if using `npx`.
- Use a disposable local clone/worktree on `fix/pack-01-mrx-drafts` at or after the reviewed commit. Verify the branch and commit before running.
- `supabase db reset --local` is destructive to the **local** database: it drops/recreates local schemas/data and reapplies migrations. Do not run if the local stack contains anything valuable.
- No production secrets, linked project, remote DB URL, or production credentials may be present in the shell.
- Catalog SQL below is read-only. pgTAP tests may create/drop synthetic fixtures inside the disposable local DB.
- `FTR-01..05` remain Safe Hold. Do not run FTR-sensitive stateful tests (including the existing MRX capture/review/invoice behavior suites) until the owner separately releases the exact test gate. This includes at minimum tests 028, 048, 049 and 053 where their stateful behavior overlaps the held workflow. Do not treat local-only execution as an automatic Safe Hold release.
- This runbook does not authorize changes to `main`, migrations, CI wiring, Frontend, Edge Functions, production, PRs, merge or deployment.

## 1. Verify checkout and toolchain

Run from repository root:

```bash
set -euo pipefail
git status --short
git branch --show-current
git rev-parse HEAD
git rev-parse main
docker context show
docker info >/dev/null
supabase --version
```

Expected:
- branch is `fix/pack-01-mrx-drafts`;
- HEAD is the approved draft commit or a later explicitly reviewed commit;
- `main` is not modified;
- Docker responds successfully;
- Supabase CLI reports `2.54.1`.

If the installed CLI differs, stop and install/use the pinned CLI in a controlled local toolchain. Optional pinned invocation through npm:

```bash
npx --yes supabase@2.54.1 --version
```

Do not mix CLI versions during one verification run.

## 2. Start and reset only the isolated local stack

First inspect `supabase/config.toml` and confirm no remote/production URL is configured as a local database target. Then:

```bash
mkdir -p .local-audit-logs
supabase start 2>&1 | tee .local-audit-logs/pack01-supabase-start.log
supabase status 2>&1 | tee .local-audit-logs/pack01-supabase-status-before-reset.log
```

Only after confirming this is the disposable local stack:

```bash
supabase db reset --local 2>&1 | tee .local-audit-logs/pack01-db-reset.log
supabase status 2>&1 | tee .local-audit-logs/pack01-supabase-status-after-reset.log
```

If any migration fails, stop. Preserve the complete log and failure point; do not repair migrations as part of this runbook. Do not run `supabase db push`, `supabase link`, `supabase migration repair`, or any remote command.

## 3. Read-only local catalog audit

Obtain the local DB URL only from the local CLI status output. Do not paste it into reports or share it; it contains local credentials.

```bash
set -a
eval "$(supabase status -o env)"
set +a
: "${DB_URL:?Local DB_URL was not returned by supabase status}"
case "$DB_URL" in
  *localhost*|*127.0.0.1*) ;;
  *) echo "STOP: DB_URL is not loopback"; exit 2 ;;
esac
psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -f docs/engineering/pack-01-drafts/tests/pack01-local-catalog-audit.sql \
  2>&1 | tee .local-audit-logs/pack01-catalog-audit.log
```

The ready-to-run SQL file is already present at `docs/engineering/pack-01-drafts/tests/pack01-local-catalog-audit.sql`. It is deliberately outside `supabase/tests/` and is not run by CI. Section 4 documents each query's purpose; run the file directly as shown above.

### 4. Catalog SQL — copy into `tests/pack01-local-catalog-audit.sql`

All statements in this section are SELECTs over PostgreSQL catalogs/information_schema.

#### 4.1 Exact invoice helper identity, owner, definer, settings, ACL and effective privileges

```sql
SELECT
  p.oid::regprocedure AS function_identity,
  n.nspname AS schema_name,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  p.proacl AS explicit_acl,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') AS service_role_can_execute,
  has_function_privilege('postgres', p.oid, 'EXECUTE') AS postgres_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading'
ORDER BY p.oid::regprocedure::text;
```

Expected signature from inspected source: `private.mizan_issue_invoice_for_reading(uuid,date,date)`. If zero or multiple unexpected overloads appear, record and stop before designing grants. Do not grant EXECUTE to client roles.

#### 4.2 Expand explicit/default EXECUTE ACL, including PUBLIC

```sql
SELECT
  p.oid::regprocedure AS function_identity,
  CASE WHEN x.grantee = 0 THEN 'PUBLIC'
       ELSE pg_get_userbyid(x.grantee) END AS grantee,
  x.privilege_type,
  x.is_grantable
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
CROSS JOIN LATERAL aclexplode(
  COALESCE(p.proacl, acldefault('f', p.proowner))
) AS x
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading'
ORDER BY function_identity::text, grantee, x.privilege_type;
```

#### 4.3 Private schema USAGE and role membership

```sql
SELECT
  has_schema_privilege('anon', 'private', 'USAGE') AS anon_private_usage,
  has_schema_privilege('authenticated', 'private', 'USAGE') AS authenticated_private_usage,
  has_schema_privilege('service_role', 'private', 'USAGE') AS service_role_private_usage,
  has_schema_privilege('postgres', 'private', 'USAGE') AS postgres_private_usage;

SELECT
  member.rolname AS member_role,
  parent.rolname AS granted_role,
  m.admin_option
FROM pg_auth_members m
JOIN pg_roles member ON member.oid = m.member
JOIN pg_roles parent ON parent.oid = m.roleid
WHERE member.rolname IN ('anon','authenticated','service_role','postgres')
   OR parent.rolname IN ('anon','authenticated','service_role','postgres')
ORDER BY member_role, granted_role;
```

#### 4.4 All helper definitions and nested references in stored function bodies

```sql
SELECT
  n.nspname AS schema_name,
  p.oid::regprocedure AS function_identity,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  l.lanname AS language,
  pg_get_functiondef(p.oid) AS definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
JOIN pg_language l ON l.oid = p.prolang
WHERE pg_get_functiondef(p.oid) ILIKE '%mizan_issue_invoice_for_reading%'
   OR (n.nspname = 'private' AND p.proname = 'mizan_issue_invoice_for_reading')
ORDER BY schema_name, function_identity::text;
```

This text scan does not find dynamic SQL assembled indirectly, application callers, or all dependency edges. Combine it with repository-wide search and manual call-chain review.

#### 4.5 Trigger inventory and exact definitions on MRX/billing tables

```sql
SELECT
  n.nspname AS table_schema,
  c.relname AS table_name,
  t.tgname AS trigger_name,
  t.tgenabled AS enabled_state,
  pg_get_triggerdef(t.oid, true) AS trigger_definition,
  pn.nspname AS function_schema,
  p.oid::regprocedure AS trigger_function,
  pg_get_userbyid(p.proowner) AS function_owner,
  p.prosecdef AS function_security_definer,
  p.proconfig AS function_settings
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
JOIN pg_namespace pn ON pn.oid = p.pronamespace
WHERE NOT t.tgisinternal
  AND n.nspname = 'public'
  AND c.relname IN ('meter_readings','invoices','meters')
ORDER BY table_name, t.tgname;
```

#### 4.6 Trigger-function references and catalog dependencies

```sql
SELECT DISTINCT
  tn.nspname AS table_schema,
  tc.relname AS table_name,
  t.tgname AS trigger_name,
  p.oid::regprocedure AS trigger_function,
  pg_get_functiondef(p.oid) AS trigger_function_definition
FROM pg_trigger t
JOIN pg_class tc ON tc.oid = t.tgrelid
JOIN pg_namespace tn ON tn.oid = tc.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
WHERE NOT t.tgisinternal
  AND (
    pg_get_functiondef(p.oid) ILIKE '%last_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%mizan_issue_invoice_for_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%source_reading_id%'
  )
ORDER BY table_schema, table_name, trigger_name;

SELECT
  d.classid::regclass AS dependent_catalog,
  d.objid,
  d.refclassid::regclass AS referenced_catalog,
  d.refobjid,
  d.deptype
FROM pg_depend d
WHERE d.refobjid IN (
  SELECT p.oid
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'private'
    AND p.proname = 'mizan_issue_invoice_for_reading'
);
```

PostgreSQL dependency metadata is not a complete call graph for PL/pgSQL text bodies. Treat empty dependency results as inconclusive.

#### 4.7 Meter baseline writers — stored function text search

```sql
SELECT
  n.nspname AS schema_name,
  p.oid::regprocedure AS function_identity,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  pg_get_functiondef(p.oid) AS definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.prokind = 'f'
  AND (
    pg_get_functiondef(p.oid) ILIKE '%last_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%last_reading_date%'
  )
ORDER BY schema_name, function_identity::text;
```

Review every returned writer and every application/Edge caller. This is a candidate inventory, not proof of completeness.

#### 4.8 Invoice source uniqueness and relevant columns/indexes

```sql
SELECT
  table_schema, table_name, column_name, data_type, is_nullable
FROM information_schema.columns
WHERE (table_schema, table_name) IN
      (('public','meter_readings'),('public','meters'),('public','invoices'))
ORDER BY table_name, ordinal_position;

SELECT
  schemaname, tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('meter_readings','meters','invoices')
ORDER BY tablename, indexname;
```

## 5. Repository consumer/source scan

Run from repository root; preserve output. Search is read-only:

```bash
rg -n --hidden --glob '!node_modules/**' --glob '!.git/**' \
  'mizan_issue_invoice_for_reading|mrx_capture_meter_reading|mrx_review_meter_reading|resolveConflictMRXCapture|last_reading(_date)?|source_reading_id' \
  src supabase docs > .local-audit-logs/pack01-consumer-rg.txt
```

Review migration history and all matching files, not just latest definitions. Also inspect dynamic SQL and wrappers manually. Record searched paths and exclusions. Do not claim exhaustive coverage until all tracked blobs and relevant generated/deployed artifacts are accounted for.

## 6. pgTAP execution and logs

First confirm the exact test-file path and classify each test against FTR-01..05. The two draft checklist files in this directory are **not executable** and must never be passed to pgTAP.

For an explicitly approved, non-FTR-sensitive existing test file only:

```bash
TEST_FILE='supabase/tests/<approved-non-FTR-test>.test.sql'
test -f "$TEST_FILE"
supabase test db --local "$TEST_FILE" 2>&1 | tee ".local-audit-logs/$(basename "$TEST_FILE").log"
```

For a batch of individually approved test files, invoke the command per file and retain separate logs. Do not run the entire suite blindly because it may include held MRX stateful tests.

**Held — do not run while FTR-01..05 remain Safe Hold:** `028_meter_reading_quality_review_contract.test.sql`, `048_mrx_idempotent_retry_state_order.test.sql`, `049_mrx_retry_after_deactivation_behavior.test.sql`, `053_mrx_manual_exception_behavior.test.sql`, and any other test that captures/reviews/accepts readings, issues invoices, advances meter baseline, or exercises held stateful behavior. A precise separate owner release is required for the applicable test scope.

If/when the owner releases a named FTR test gate, record the release ID/scope and then run only those named files against the disposable local DB:

```bash
TEST_FILE='supabase/tests/<exact-owner-released-test>.test.sql'
test -f "$TEST_FILE"
supabase test db --local "$TEST_FILE" 2>&1 | tee ".local-audit-logs/$(basename "$TEST_FILE").log"
```

Do not convert the draft checklists into executable tests or add them to `supabase/tests/` under this runbook.

## 6A. GitHub-hosted isolated runner (temporary test branch)

A branch-only audit workflow is provided at `.github/workflows/database-contract.yml` on `test/pack-01-catalog-audit`. It is a temporary branch-specific replacement of the existing workflow file at the same path; the default branch file is unchanged. The existing default-branch workflow path already declares `workflow_dispatch`, which is required by GitHub before a manual dispatch can be exposed. GitHub's manual-dispatch rules require the workflow file path to exist on the default branch; select `test/pack-01-catalog-audit` in the Run workflow branch selector so the branch-specific isolated definition is used.

The branch-specific definition:
- has `workflow_dispatch` as its only trigger;
- refuses to run its job unless the selected ref is exactly `test/pack-01-catalog-audit`;
- checks out the branch without persisting checkout credentials;
- uses GitHub-hosted `ubuntu-latest`, Docker and Supabase CLI 2.54.1;
- runs the local reset, read-only catalog SQL, repository consumer scan and the explicit non-FTR pgTAP allowlist;
- never calls `supabase link`, `db push`, remote APIs, production endpoints or secrets;
- redacts JWTs, DB URLs and named key fields before writing logs, then uploads the audit directory as a 14-day artifact.

Open the repository Actions page, choose `database-contract.yml`, click **Run workflow**, select `test/pack-01-catalog-audit`, and dispatch. The workflow file name is reused only on this temporary branch to satisfy GitHub's default-branch workflow-dispatch discovery rule. Do not merge this branch or copy this workflow to the default branch as part of PACK-01.

The workflow's pgTAP allowlist is deliberately limited to:
`013`, `014`, `015`, `022`, `023`, `030`, `035`, `041`, `042`, `043`, `061`, `065_api_role_maintain`, and `065_reference_admin`.
It excludes the held `028`, `048`, `049`, `053` tests and the PostGIS extension-schema contract `033` (FIX-01 boundary). Any further test requires separate classification before inclusion.

## 7. Evidence package to return

Provide:
1. Branch name, HEAD SHA, `main` SHA, clean/dirty status.
2. Docker version/context and exact Supabase CLI version.
3. `pack01-db-reset.log` and whether every migration applied cleanly.
4. Catalog audit log, with local connection URLs/passwords redacted.
5. Consumer scan output and reviewed file list/exclusions.
6. For each test actually run: exact path, FTR classification/release if applicable, exit code, TAP summary, complete log.
7. Every failure with first failing statement, SQLSTATE/message, and preceding context; do not repair/re-run silently.
8. Explicit list of tests not run and why.

Redact local DB passwords, JWTs, service-role keys, access tokens and personal data before sharing. Do not send secrets or raw `supabase status -o env` output.

## 8. Authorization needed after the local run

- No additional authorization is needed to **share read-only local catalog/source outputs** from this runbook.
- A local migration reset and synthetic tests are within the previously granted isolated-local testing scope, but only after the environment is proven disposable and not linked to production.
- FTR-sensitive stateful tests require a separate, exact owner release of the relevant FTR test gate; the standing Safe Hold is not waived here.
- No authorization is granted for edits to application code, `supabase/migrations/`, CI, PR creation, merge, deployment, or any non-local DB action.
- After reviewing the outputs, any repair/promotion proposal must identify root cause, requirements, blast radius, compatibility, test/rollback plan and request separate explicit approval before writing.
