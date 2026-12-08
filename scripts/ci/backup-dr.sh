#!/usr/bin/env bash
set -euo pipefail
umask 077

mode=${DR_MODE:-fixture}
storage_helper="$(dirname "${BASH_SOURCE[0]}")/backup-storage.py"
storage_scope=not_configured
case "$mode" in
  backup)
    if [[ -z ${SUPABASE_DB_URL:-} ]]; then
      echo '::error::SUPABASE_DB_URL is required in backup mode.'
      exit 1
    fi
    if [[ -z ${BACKUP_GPG_PASSPHRASE:-${SUPABASE_BACKUP_PASSPHRASE:-}} ]]; then
      echo '::error::Backup encryption passphrase is missing; source was not accessed.'
      exit 1
    fi
    if [[ -n ${SUPABASE_URL:-} && -n ${SUPABASE_SERVICE_ROLE_KEY:-} ]]; then
      storage_scope=meter-readings
    elif [[ -n ${SUPABASE_URL:-} || -n ${SUPABASE_SERVICE_ROLE_KEY:-} ]]; then
      echo '::error::Configure SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY together for Storage backup.'
      exit 1
    fi
    ;;
  fixture) ;;
  *) echo '::error::Invalid backup mode.'; exit 1 ;;
esac

image='ghcr.io/supabase/postgres:17.12.0.006@sha256:1fe65f6411963e7aee04b9bbf4dbec784879cf179e447ca54b040454bb01e6a7'
work="$(mktemp -d)"
target="mizan-dr-restore-$$"
source="mizan-dr-fixture-$$"
restore_user=mizan_dr_restore_admin
artifact_dir="${DR_ARTIFACT_DIR:-$work/artifact}"
cleanup() {
  docker rm -f "$target" >/dev/null 2>&1 || true
  if [[ "$mode" == fixture ]]; then docker rm -f "$source" >/dev/null 2>&1 || true; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p "$artifact_dir" "$work/plain" "$work/restore" "$work/gnupg"
export GNUPGHOME="$work/gnupg"

start_cluster() {
  local container=$1
  docker run --detach --name "$container" --network none --user postgres --entrypoint bash "$image" -c '
    set -e
    unset PGDATA PGHOST PGPORT PGUSER PGDATABASE
    initdb --no-sync -D /tmp/dr-data --username=mizan_dr_restore_admin --auth-local=trust >/tmp/dr-init.log 2>&1
    exec postgres -D /tmp/dr-data -c "listen_addresses=" -c unix_socket_directories=/tmp
  ' >/dev/null
  for ((attempt=1; attempt<=60; attempt++)); do
    if docker exec "$container" pg_isready -q -h /tmp -U "$restore_user" -d postgres; then return; fi
    sleep 1
  done
  echo '::error::Isolated restore or fixture database did not start.'
  return 1
}

source_client() {
  local program=$1
  shift
  if [[ "$mode" == fixture ]]; then
    docker exec "$source" "$program" -h /tmp -U "$restore_user" -d postgres "$@"
  else
    docker run --rm --network host --user 0 \
      -v "$work/connection:/run/mizan-dr:ro" \
      -e PGSERVICE=mizan_backup -e PGSERVICEFILE=/run/mizan-dr/pg_service.conf \
      -e PGPASSFILE=/run/mizan-dr/pgpass -e PGCONNECT_TIMEOUT=20 \
      --entrypoint "$program" "$image" "$@"
  fi
}

target_sql() {
  docker exec -i "$target" psql -X -q -v ON_ERROR_STOP=1 -h /tmp -U "$restore_user" -d mizan_dr "$@"
}

if [[ "$mode" == fixture ]]; then
  unset SUPABASE_DB_URL BACKUP_GPG_PASSPHRASE SUPABASE_BACKUP_PASSPHRASE
  passphrase="$(openssl rand -hex 32)"
  start_cluster "$source"
  docker exec -i "$source" psql -Xq -v ON_ERROR_STOP=1 -h /tmp -U "$restore_user" -d postgres <<'SQL'
CREATE SCHEMA supabase_migrations;
CREATE TABLE supabase_migrations.schema_migrations(version text PRIMARY KEY);
INSERT INTO supabase_migrations.schema_migrations VALUES ('20261207185627');
CREATE TABLE public.projects(id integer PRIMARY KEY);
CREATE TABLE public.profiles(project_id integer REFERENCES public.projects(id));
CREATE TABLE public.invoices(id integer PRIMARY KEY, balance numeric NOT NULL);
CREATE TABLE public.payments(invoice_id integer REFERENCES public.invoices(id), amount numeric NOT NULL);
CREATE SCHEMA private;
CREATE TABLE private.mizan_project_period_closures(id integer PRIMARY KEY, previous_closure_id integer
  REFERENCES private.mizan_project_period_closures(id));
INSERT INTO public.projects VALUES (1);
INSERT INTO public.profiles VALUES (1);
INSERT INTO public.invoices VALUES (1,7);
INSERT INTO public.payments VALUES (1,3);
INSERT INTO private.mizan_project_period_closures VALUES (1,NULL),(2,1);
CREATE ROLE mizan_dr_fixture_reader NOLOGIN;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
CREATE POLICY dr_fixture_read ON public.projects FOR SELECT TO mizan_dr_fixture_reader USING (true);
SQL
else
  passphrase=${BACKUP_GPG_PASSPHRASE:-$SUPABASE_BACKUP_PASSPHRASE}
  # Use libpq service and password files. The URI is never a process argument.
  mkdir "$work/connection"
  if ! python3 - "$work/connection" <<'PYCONFIG'
import os
import sys
from pathlib import Path
from urllib.parse import parse_qsl, unquote, urlsplit

try:
    raw = os.environ["SUPABASE_DB_URL"]
    if any(ord(c) < 32 or ord(c) == 127 for c in raw):
        sys.exit(1)
    uri = urlsplit(raw)
    options = parse_qsl(uri.query, keep_blank_values=True, strict_parsing=True)
    if uri.scheme not in {"postgres", "postgresql"} or not uri.hostname or uri.fragment:
        sys.exit(1)
    if len(options) > 1 or (options and options[0][0] != "sslmode"):
        sys.exit(1)
    sslmode = options[0][1] if options else "require"
    if sslmode not in {"require", "verify-ca", "verify-full"}:
        sys.exit(1)
    fields = {
        "host": uri.hostname,
        "port": str(uri.port or 5432),
        "dbname": unquote(uri.path.removeprefix("/")),
        "user": unquote(uri.username or ""),
        "sslmode": sslmode,
    }
    password = unquote(uri.password or "")
    if not password or any(ord(c) < 32 or ord(c) == 127 for c in password):
        sys.exit(1)
    if any(not v or v != v.strip() or any(ord(c) < 32 or ord(c) == 127 for c in v) for v in fields.values()):
        sys.exit(1)
    directory = Path(sys.argv[1])
    (directory / "pg_service.conf").write_text("[mizan_backup]\n" + "".join(f"{k}={v}\n" for k, v in fields.items()))
    values = [fields[k] for k in ("host", "port", "dbname", "user")] + [password]
    (directory / "pgpass").write_text(":".join(x.replace(chr(92), chr(92)*2).replace(":", chr(92)+":") for x in values) + "\n")
except (OSError, ValueError):
    sys.exit(1)
PYCONFIG
  then
    echo '::error::SUPABASE_DB_URL must be a PostgreSQL URI with TLS enabled.'
    exit 1
  fi
  unset SUPABASE_DB_URL BACKUP_GPG_PASSPHRASE SUPABASE_BACKUP_PASSPHRASE
fi

if [[ ${#passphrase} -lt 32 || "$passphrase" == *$'\n'* || "$passphrase" == *$'\r'* ]]; then
  echo '::error::Use a dedicated high-entropy backup passphrase of at least 32 characters.'
  exit 1
fi
storage_inventory() {
  source_client psql -XqAt -v ON_ERROR_STOP=1 -c "
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'name', o.name, 'id', o.id, 'version', o.version, 'updated_at', o.updated_at,
      'size', (o.metadata ->> 'size')::bigint, 'mimetype', o.metadata ->> 'mimetype'
    ) ORDER BY o.name, o.id), '[]'::jsonb)
    FROM storage.objects o
    WHERE o.bucket_id = 'meter-readings'
      AND to_jsonb(o)->>'archived_at' IS NULL
      AND coalesce((to_jsonb(o)->>'is_delete_marker')::boolean, false) = false
  " >"$1" 2>"$work/storage-inventory.log"
}

snapshot_epoch="$(date -u +%s)"
# Recreate only role names and superuser ownership requirements in the isolated
# target (event triggers require superuser owners). Never dump credentials.
if ! source_client psql -XqAt -v ON_ERROR_STOP=1 -c "
  SELECT format('CREATE ROLE %I NOLOGIN%s;', rolname, CASE WHEN rolsuper THEN ' SUPERUSER' ELSE '' END)
  FROM pg_catalog.pg_roles
  WHERE rolname !~ '^pg_' AND rolname <> 'mizan_dr_restore_admin' ORDER BY rolname
" >"$work/plain/roles.sql" 2>"$work/source-roles.log"; then
  echo '::error::Could not read role names from the backup source.'
  exit 1
fi
if [[ "$storage_scope" == meter-readings ]] && ! storage_inventory "$work/storage-before.json"; then
  echo '::error::Could not inventory meter-readings before the database dump.'
  exit 1
fi
if ! source_client pg_dump --format=custom --compress=6 --lock-wait-timeout=30s \
  >"$work/plain/database.dump" 2>"$work/dump.log"; then
  echo '::error::pg_dump failed; check source connectivity, client version and dump-role permissions.'
  exit 1
fi
if [[ "$storage_scope" == meter-readings ]]; then
  python3 "$storage_helper" download "$work/storage-before.json" "$work/plain/meter-readings"
  if ! storage_inventory "$work/storage-after.json" ||
     ! cmp -s "$work/storage-before.json" "$work/storage-after.json"; then
    echo '::error::Storage changed during the snapshot or could not be rechecked. Retry the backup.'
    exit 1
  fi
elif [[ "$mode" == fixture ]]; then
  storage_scope=fixture
  python3 "$storage_helper" fixture "$work/plain/meter-readings"
else
  echo '::warning::Storage credentials are unset. This archive covers the database only.'
fi
unset SUPABASE_URL SUPABASE_SERVICE_ROLE_KEY
rm -rf -- "$work/connection"
printf 'snapshot_started_utc=%s\nstorage_scope=%s\n' "$(date -u -d "@$snapshot_epoch" +%FT%TZ)" "$storage_scope" >"$work/plain/manifest.txt"
archive_files=(database.dump roles.sql manifest.txt)
if [[ -d "$work/plain/meter-readings" ]]; then archive_files+=(meter-readings); fi
(cd "$work/plain" && find "${archive_files[@]}" -type f -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
# Embed the integrity manifest inside the authenticated encrypted archive.
tar -C "$work/plain" -cf - "${archive_files[@]}" SHA256SUMS |
  gpg --batch --yes --no-symkey-cache --pinentry-mode loopback --passphrase-fd 3 \
    --cipher-algo AES256 --compress-algo none --symmetric \
    --output "$work/database.tar.gpg" 3<<<"$passphrase"
mv -- "$work/database.tar.gpg" "$artifact_dir/database.tar.gpg"
if [[ "$mode" == backup && -n ${GITHUB_OUTPUT:-} ]]; then
  echo 'archive_ready=true' >>"$GITHUB_OUTPUT"
fi
rm -rf -- "$work/plain"

restore_started="$(date -u +%s)"
# Rehearse from the encrypted artifact; the restore server has no network.
gpg --batch --no-symkey-cache --pinentry-mode loopback --passphrase-fd 3 \
  --decrypt "$artifact_dir/database.tar.gpg" 3<<<"$passphrase" |
  tar --extract --file - --directory "$work/restore" --no-same-owner --no-same-permissions
unset passphrase
(cd "$work/restore" && sha256sum --quiet --strict --check SHA256SUMS)
start_cluster "$target"
docker exec "$target" createdb -h /tmp -U "$restore_user" -T template0 mizan_dr
if ! target_sql <"$work/restore/roles.sql" >"$work/restore-roles.log" 2>&1 ||
   ! timeout 7200 docker exec -i "$target" pg_restore -h /tmp -U "$restore_user" -d mizan_dr \
     --exit-on-error --single-transaction <"$work/restore/database.dump" >"$work/restore.log" 2>&1; then
  echo '::error::Isolated restore failed after encryption; check Postgres/extension compatibility in an authorized drill.'
  exit 1
fi

if ! target_sql >"$work/verify.log" 2>&1 <<'SQL'
BEGIN READ ONLY;
SELECT count(*) FROM supabase_migrations.schema_migrations;
SELECT count(*) FROM public.projects;
SELECT count(*) FROM public.profiles;
SELECT count(*) FROM public.invoices;
SELECT count(*) FROM public.payments;
SELECT count(*) FROM private.mizan_project_period_closures;
ROLLBACK;
SQL
then
  echo '::error::Restore verification could not read the required application relations.'
  exit 1
fi
if [[ "$mode" == fixture ]]; then
  python3 "$storage_helper" verify-fixture "$work/restore/meter-readings"
  fixture_result="$(target_sql -Atc "SELECT i.balance, p.amount, c.previous_closure_id,
    (SELECT count(*) FROM pg_policies WHERE tablename='projects' AND policyname='dr_fixture_read')
    FROM public.invoices i JOIN public.payments p ON p.invoice_id=i.id
    CROSS JOIN private.mizan_project_period_closures c WHERE c.id=2")"
  [[ "$fixture_result" == '7|3|1|1' ]]
fi

finished="$(date -u +%s)"
restore_seconds=$((finished - restore_started))
recovery_point_age=$((finished - snapshot_epoch))
printf 'Isolated restore verified. Drill duration: %ss; recovery point age at completion: %ss.\n' \
  "$restore_seconds" "$recovery_point_age"
if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
  printf '### %s backup drill\n\n- Recovery point: %s\n- Storage scope: %s\n- Restore and verification: %s seconds\n- Recovery point age at completion: %s seconds\n' \
    "$mode" "$(date -u -d "@$snapshot_epoch" +%FT%TZ)" "$storage_scope" "$restore_seconds" "$recovery_point_age" >>"$GITHUB_STEP_SUMMARY"
fi
(( restore_seconds <= 7200 && recovery_point_age <= 86400 ))
