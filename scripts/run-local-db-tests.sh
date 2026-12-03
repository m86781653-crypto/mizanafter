#!/usr/bin/env bash
# MIZAN local-only database contract runner.
# No remote linking, production endpoint, service_role, CI invocation, or migration A3 apply.
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "ERROR: run this script from inside the MIZAN repository." >&2
  exit 2
}
cd "$ROOT"

A3_PATH="supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql"
PENDING_DIR="supabase/migrations_pending"
A3_PENDING="$PENDING_DIR/$(basename "$A3_PATH")"
A3_MOVED=0
PENDING_DIR_CREATED=0
SUPABASE_START_ATTEMPTED=0
LOG_FILE=""

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

cleanup() {
  local result=$?
  trap - EXIT INT TERM

  if [[ "$A3_MOVED" -eq 1 ]]; then
    if [[ -e "$A3_PATH" ]]; then
      echo "ERROR: cannot restore A3: destination already exists; preserved $A3_PENDING." >&2
      result=1
    elif mv -- "$A3_PENDING" "$A3_PATH"; then
      echo "A3 migration restored to $A3_PATH"
      A3_MOVED=0
    else
      echo "ERROR: failed to restore A3 from $A3_PENDING." >&2
      result=1
    fi
  fi

  if [[ "$SUPABASE_START_ATTEMPTED" -eq 1 ]]; then
    if supabase stop --no-backup; then
      echo "Local Supabase stopped."
    else
      echo "ERROR: supabase stop failed; inspect local Docker containers." >&2
      [[ "$result" -ne 0 ]] || result=1
    fi
  fi

  if [[ "$PENDING_DIR_CREATED" -eq 1 ]]; then
    rmdir "$PENDING_DIR" 2>/dev/null || true
  fi

  if [[ -n "$LOG_FILE" ]]; then
    echo "DB contract log: $LOG_FILE"
  fi
  exit "$result"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "== 1. Prerequisite checks =="
command -v docker >/dev/null 2>&1 || fail "Docker CLI is required."
command -v supabase >/dev/null 2>&1 || fail "Supabase CLI is required."
command -v psql >/dev/null 2>&1 || fail "psql client is required for the local-only GRANT and read-only checks."
command -v git >/dev/null 2>&1 || fail "Git is required to verify the repository and protect the A3 file."

docker info >/dev/null 2>&1 || fail "Docker daemon is unavailable or not accessible."
CLI_VERSION="$(supabase --version)"
case "$CLI_VERSION" in
  *3.4.0*) ;;
  *) fail "Supabase CLI version must be 3.4.0 (workflow pin); detected: $CLI_VERSION" ;;
esac
echo "Docker daemon: available"
echo "Supabase CLI: $CLI_VERSION"

[[ -f "$A3_PATH" ]] || fail "Expected A3 migration not found: $A3_PATH"
git ls-files --error-unmatch "$A3_PATH" >/dev/null 2>&1 || fail "A3 migration is not tracked at the expected path."
git diff --quiet HEAD -- "$A3_PATH" || fail "A3 migration has unstaged local changes; refusing to move it."
git diff --cached --quiet HEAD -- "$A3_PATH" || fail "A3 migration has staged local changes; refusing to move it."
[[ ! -e "$A3_PENDING" ]] || fail "Pending destination already exists: $A3_PENDING"

echo "== 2. Temporarily isolate A3 migration =="
if [[ ! -d "$PENDING_DIR" ]]; then
  mkdir -p "$PENDING_DIR"
  PENDING_DIR_CREATED=1
fi
mv -- "$A3_PATH" "$A3_PENDING"
A3_MOVED=1
echo "A3 moved temporarily to $A3_PENDING"

echo "== 3. Start local Supabase =="
SUPABASE_START_ATTEMPTED=1
supabase start

echo "== 4. Verify local endpoint and apply local-only grants =="
STATUS_ENV="$(supabase status -o env)"
eval "$STATUS_ENV"
: "${DB_URL:?supabase status did not export DB_URL}"

# Fail closed unless the database URL is explicitly loopback. Never connect to a linked/remote project.
if [[ ! "$DB_URL" =~ @(127\.0\.0\.1|localhost|\[::1\]):[0-9]+/ ]]; then
  fail "Supabase DB_URL is not a loopback address; refusing to run SQL."
fi
echo "Database endpoint validated as loopback; credentials are not printed."

# Detect a previously applied A3 migration. Moving the file does not undo an older local database state.
A3_ALREADY_APPLIED="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 -P pager=off \
  -c "SELECT EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version = '20261201120000');")"
if [[ "$A3_ALREADY_APPLIED" != "f" ]]; then
  fail "A3 is already recorded in this local database (or migration history could not be read); use a clean disposable local database. No reset was run."
fi

psql "$DB_URL" -X -v ON_ERROR_STOP=1 -P pager=off <<'SQL'
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_project_id() TO authenticated;
SQL
echo "The two requested GRANT statements were applied to the verified local database only."

echo "== 5. Run all local DB contracts (no skips, no weakened assertions, no timeout) =="
LOG_FILE="$(mktemp "${TMPDIR:-/tmp}/mizan-local-db-contracts.XXXXXX.log")"
set +e
supabase test db 2>&1 | tee "$LOG_FILE"
TEST_STATUS=${PIPESTATUS[0]}
set -e

echo
echo "== Per-contract results emitted by Supabase/pg_prove =="
if ! grep -E 'supabase/tests/[^[:space:]]+\.sql[[:space:]]+\.\.[[:space:]]+(ok|dubious)' "$LOG_FILE"; then
  echo "The CLI output did not match the known pg_prove line format; inspect the complete log above."
fi

if [[ "$TEST_STATUS" -eq 0 ]]; then
  echo "DB_CONTRACT_RESULT=PASS"
else
  echo "DB_CONTRACT_RESULT=FAIL (exit $TEST_STATUS)"
fi

# EXIT cleanup restores A3 and stops the local stack on both success and failure.
exit "$TEST_STATUS"
