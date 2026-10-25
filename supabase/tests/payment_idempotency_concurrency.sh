#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "Usage: $0 <local-supabase-db-url>" >&2
  exit 2
fi

DB_URL="$1"

# This script creates and deletes fixture rows and a trigger. Fail closed unless
# the caller explicitly opts in and the URL targets a loopback local database.
if [[ "${MIZAN_ALLOW_LOCAL_TEST_DB:-}" != "1" ]]; then
  echo "Refusing to run: set MIZAN_ALLOW_LOCAL_TEST_DB=1 only for local Supabase CI." >&2
  exit 2
fi
DB_HOST="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.urlparse(sys.argv[1]).hostname or "")' "$DB_URL")"
DB_NAME="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.urlparse(sys.argv[1]).path.lstrip("/"))' "$DB_URL")"
case "$DB_HOST" in
  localhost|127.0.0.1|::1) ;;
  *)
    echo "Refusing to run against non-loopback database host: $DB_HOST" >&2
    exit 2
    ;;
esac
if [[ "$DB_NAME" != "postgres" ]]; then
  echo "Refusing to run against unexpected database name: $DB_NAME" >&2
  exit 2
fi

KEY="00000000-0000-4000-8000-000000000621"
MATCH_KEY="00000000-0000-4000-8000-000000000622"
REF_KEY_A="00000000-0000-4000-8000-000000000623"
REF_KEY_B="00000000-0000-4000-8000-000000000624"
USER_ID="00000000-0000-4000-8000-000000000620"
PROJECT_ID="00000000-0000-4000-8000-000000000613"
INVOICE_A="00000000-0000-4000-8000-000000000618"
INVOICE_B="00000000-0000-4000-8000-000000000619"
LOG_A="$(mktemp)"
LOG_B="$(mktemp)"

psql_db() {
  psql "$DB_URL" -X -v ON_ERROR_STOP=1 "$@"
}

cleanup() {
  set +e
  psql_db >/dev/null 2>&1 <<'SQL'
delete from public.audit_logs where project_id='00000000-0000-4000-8000-000000000613';
delete from public.payments where client_payment_id in (
  '00000000-0000-4000-8000-000000000621',
  '00000000-0000-4000-8000-000000000622',
  '00000000-0000-4000-8000-000000000623',
  '00000000-0000-4000-8000-000000000624'
);
delete from public.invoices where id in (
  '00000000-0000-4000-8000-000000000618',
  '00000000-0000-4000-8000-000000000619'
);
delete from public.meter_readings where id in (
  '00000000-0000-4000-8000-000000000616',
  '00000000-0000-4000-8000-000000000617'
);
delete from public.meters where id='00000000-0000-4000-8000-000000000615';
delete from public.customers where id='00000000-0000-4000-8000-000000000614';
delete from public.projects where id='00000000-0000-4000-8000-000000000613';
delete from public.profiles where id='00000000-0000-4000-8000-000000000620';
delete from auth.users where id='00000000-0000-4000-8000-000000000620';
delete from public.tenants where id in (
  '00000000-0000-4000-8000-000000000611',
  '00000000-0000-4000-8000-000000000612'
);
SQL
  rm -f "$LOG_A" "$LOG_B"
}
trap cleanup EXIT
cleanup

# Isolated local-CI fixture only. The delay trigger makes independent sessions
# overlap after both have passed the RPC's initial idempotency-key lookup.
psql_db <<'SQL'
insert into public.tenants(id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
  ('00000000-0000-4000-8000-000000000611','Concurrency Test Main','Concurrency Test Main','main_tenant','active',null),
  ('00000000-0000-4000-8000-000000000612','Concurrency Test Child','Concurrency Test Child','sub_tenant','active','00000000-0000-4000-8000-000000000611');

insert into public.projects(id,name_ar,name_en,status,tenant_id)
values ('00000000-0000-4000-8000-000000000613','Payment Concurrency Test','Payment Concurrency Test','active','00000000-0000-4000-8000-000000000612');

insert into public.customers(id,project_id,customer_number,name_ar)
values ('00000000-0000-4000-8000-000000000614','00000000-0000-4000-8000-000000000613','IDEMP-CONC-001','Payment Concurrency Test Customer');

insert into public.meters(id,project_id,customer_id,meter_number,serial_number)
values ('00000000-0000-4000-8000-000000000615','00000000-0000-4000-8000-000000000613','00000000-0000-4000-8000-000000000614','IDEMP-CONC-METER','IDEMP-CONC-SERIAL');

insert into public.meter_readings(id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,status)
values
 ('00000000-0000-4000-8000-000000000616','00000000-0000-4000-8000-000000000615','00000000-0000-4000-8000-000000000613','00000000-0000-4000-8000-000000000614',10,0,10,'2026-01-31 12:00:00+00','pending'),
 ('00000000-0000-4000-8000-000000000617','00000000-0000-4000-8000-000000000615','00000000-0000-4000-8000-000000000613','00000000-0000-4000-8000-000000000614',20,10,10,'2026-02-28 12:00:00+00','pending');

insert into public.invoices(id,project_id,customer_id,meter_id,invoice_number,billing_period_start,billing_period_end,previous_reading,current_reading,grand_total,amount_paid,balance,status)
values
 ('00000000-0000-4000-8000-000000000618','00000000-0000-4000-8000-000000000613','00000000-0000-4000-8000-000000000614','00000000-0000-4000-8000-000000000615','IDEMP-CONC-A','2026-01-01','2026-01-31',0,10,100,0,100,'unpaid'),
 ('00000000-0000-4000-8000-000000000619','00000000-0000-4000-8000-000000000613','00000000-0000-4000-8000-000000000614','00000000-0000-4000-8000-000000000615','IDEMP-CONC-B','2026-02-01','2026-02-28',10,20,100,0,100,'unpaid');

insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values ('00000000-0000-4000-8000-000000000620','authenticated','authenticated','payment-idem-concurrency@test.invalid',now(),now(),now(),'{}'::jsonb);

insert into public.profiles(id,email,full_name,role,must_change_password,tenant_id,project_id)
values ('00000000-0000-4000-8000-000000000620','payment-idem-concurrency@test.invalid','Payment Idempotency Concurrency Test','collection_officer',true,'00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000613');


SQL

run_payment() {
  local invoice_id="$1"
  local key="$2"
  local output="$3"
  PGAPPNAME=mizan-payment-race-contender psql_db -At >"$output" 2>&1 <<SQL
select set_config('request.jwt.claim.sub','${USER_ID}',false);
select (public.mizan_record_payment('${invoice_id}',10,'cash',null,'concurrent idempotency fixture','${key}')).id;
SQL
}

run_payment_hold() {
  local invoice_id="$1"
  local key="$2"
  local output="$3"
  PGAPPNAME=mizan-payment-race-holder psql_db -At >"$output" 2>&1 <<SQL
begin;
select set_config('request.jwt.claim.sub','${USER_ID}',false);
select (public.mizan_record_payment('${invoice_id}',10,'cash',null,'concurrent idempotency fixture','${key}')).id;
select pg_sleep(15);
commit;
SQL
}

run_reference_payment() {
  local invoice_id="$1"
  local key="$2"
  local output="$3"
  PGAPPNAME=mizan-payment-race-contender psql_db -At >"$output" 2>&1 <<SQL
select set_config('request.jwt.claim.sub','${USER_ID}',false);
select (public.mizan_record_payment('${invoice_id}',10,'cash','IDEMP-CONC-REF-001','concurrent reference fixture','${key}')).id;
SQL
}

run_reference_payment_hold() {
  local invoice_id="$1"
  local key="$2"
  local output="$3"
  PGAPPNAME=mizan-payment-race-holder psql_db -At >"$output" 2>&1 <<SQL
begin;
select set_config('request.jwt.claim.sub','${USER_ID}',false);
select (public.mizan_record_payment('${invoice_id}',10,'cash','IDEMP-CONC-REF-001','concurrent reference fixture','${key}')).id;
select pg_sleep(15);
commit;
SQL
}

wait_for_holder_sleep() {
  for attempt in $(seq 1 100); do
    local active
    active="$(psql_db -Atqc "select count(*) from pg_stat_activity where datname=current_database() and application_name='mizan-payment-race-holder' and state='active' and wait_event='PgSleep' and query ilike '%pg_sleep(15)%' and pid <> pg_backend_pid()" 2>/dev/null || echo 0)"
    if [[ "$active" =~ ^[0-9]+$ ]] && (( active >= 1 )); then
      return 0
    fi
    sleep 0.1
  done
  echo "Could not confirm the first payment transaction is holding an uncommitted payment." >&2
  psql_db -P pager=off -c "select pid, application_name, state, wait_event_type, wait_event, left(query, 300) as query from pg_stat_activity where datname=current_database() and pid <> pg_backend_pid() order by pid" >&2 || true
  return 1
}

wait_for_contender_lock() {
  local invoice_id="$1"
  for attempt in $(seq 1 100); do
    local active
    active="$(psql_db -Atqc "select count(*) from pg_stat_activity where datname=current_database() and application_name='mizan-payment-race-contender' and state='active' and wait_event_type='Lock' and query ilike '%mizan_record_payment%' and query ilike '%${invoice_id}%' and pid <> pg_backend_pid()" 2>/dev/null || echo 0)"
    if [[ "$active" =~ ^[0-9]+$ ]] && (( active >= 1 )); then
      return 0
    fi
    sleep 0.1
  done
  echo "Contender did not reach a database lock while the first payment was uncommitted." >&2
  psql_db -P pager=off -c "select pid, application_name, state, wait_event_type, wait_event, left(query, 300) as query from pg_stat_activity where datname=current_database() and pid <> pg_backend_pid() order by pid" >&2 || true
  return 1
}

# Hold the first successful RPC transaction open after insertion. Start the
# second independent session while the row is still uncommitted; it must pass
# the initial lookup, block during insertion, then reject the conflicting payload
# through unique-violation recovery after the first transaction commits.
set +e
run_payment_hold "$INVOICE_A" "$KEY" "$LOG_A" &
PID_A=$!
if ! wait_for_holder_sleep; then
  kill "$PID_A" 2>/dev/null || true
  wait "$PID_A" 2>/dev/null || true
  exit 1
fi
run_payment "$INVOICE_B" "$KEY" "$LOG_B" &
PID_B=$!
if ! wait_for_contender_lock "$INVOICE_B"; then
  kill "$PID_A" "$PID_B" 2>/dev/null || true
  wait "$PID_A" 2>/dev/null || true
  wait "$PID_B" 2>/dev/null || true
  cat "$LOG_A" "$LOG_B" >&2
  exit 1
fi
wait "$PID_A"; RC_A=$?
wait "$PID_B"; RC_B=$?
set -e
if [[ "$RC_A" -ne 0 || "$RC_B" -eq 0 ]]; then
  echo "Expected the first transaction to commit and the conflicting request to reject." >&2
  echo "--- holder (exit $RC_A) ---" >&2; cat "$LOG_A" >&2
  echo "--- contender (exit $RC_B) ---" >&2; cat "$LOG_B" >&2
  exit 1
fi
if ! grep -q 'PAYMENT_IDEMPOTENCY_KEY_REUSED' "$LOG_B"; then
  echo "Conflicting request did not fail with PAYMENT_IDEMPOTENCY_KEY_REUSED." >&2
  cat "$LOG_B" >&2
  exit 1
fi
WINNER_ID="$(grep -Eo '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' "$LOG_A" | tail -n 1)"
if [[ ! "$WINNER_ID" =~ ^[0-9a-fA-F-]{36}$ ]]; then
  echo "Holder did not return a payment UUID: $WINNER_ID" >&2
  cat "$LOG_A" >&2
  exit 1
fi
ROW_COUNT="$(psql_db -Atqc "select count(*) from public.payments where client_payment_id='${KEY}'")"
if [[ "$ROW_COUNT" != "1" ]]; then
  echo "Expected exactly one payment row for conflicting concurrent idempotency key; found $ROW_COUNT." >&2
  exit 1
fi

# Repeat the held-transaction race for a project-scoped reference number with
# distinct idempotency keys, so the unique-violation recovery must validate the
# reference payload rather than the client idempotency key.
: >"$LOG_A"
: >"$LOG_B"
set +e
run_reference_payment_hold "$INVOICE_A" "$REF_KEY_A" "$LOG_A" &
PID_A=$!
if ! wait_for_holder_sleep; then
  kill "$PID_A" 2>/dev/null || true
  wait "$PID_A" 2>/dev/null || true
  exit 1
fi
run_reference_payment "$INVOICE_B" "$REF_KEY_B" "$LOG_B" &
PID_B=$!
if ! wait_for_contender_lock "$INVOICE_B"; then
  kill "$PID_A" "$PID_B" 2>/dev/null || true
  wait "$PID_A" 2>/dev/null || true
  wait "$PID_B" 2>/dev/null || true
  cat "$LOG_A" "$LOG_B" >&2
  exit 1
fi
wait "$PID_A"; RC_A=$?
wait "$PID_B"; RC_B=$?
set -e
if [[ "$RC_A" -ne 0 || "$RC_B" -eq 0 ]]; then
  echo "Expected the first reference transaction to commit and the conflicting request to reject." >&2
  echo "--- reference holder (exit $RC_A) ---" >&2; cat "$LOG_A" >&2
  echo "--- reference contender (exit $RC_B) ---" >&2; cat "$LOG_B" >&2
  exit 1
fi
if ! grep -q 'PAYMENT_REFERENCE_REUSED' "$LOG_B"; then
  echo "Conflicting reference request did not fail with PAYMENT_REFERENCE_REUSED." >&2
  cat "$LOG_B" >&2
  exit 1
fi
REF_COUNT="$(psql_db -Atqc "select count(*) from public.payments where project_id='${PROJECT_ID}' and reference_number='IDEMP-CONC-REF-001'")"
if [[ "$REF_COUNT" != "1" ]]; then
  echo "Expected exactly one payment row for conflicting concurrent reference number; found $REF_COUNT." >&2
  exit 1
fi

# Same key and same payload concurrently: both callers must receive the same
# payment ID, while only one row is persisted. The invoice lock serializes these
# requests; the previous cross-invoice race covers unique-violation recovery.
: >"$LOG_A"
: >"$LOG_B"
set +e
run_payment "$INVOICE_A" "$MATCH_KEY" "$LOG_A" &
PID_A=$!
run_payment "$INVOICE_A" "$MATCH_KEY" "$LOG_B" &
PID_B=$!
wait "$PID_A"; RC_A=$?
wait "$PID_B"; RC_B=$?
set -e
if [[ "$RC_A" -ne 0 || "$RC_B" -ne 0 ]]; then
  echo "Expected both matching concurrent requests to succeed." >&2
  echo "--- matching request A (exit $RC_A) ---" >&2; cat "$LOG_A" >&2
  echo "--- matching request B (exit $RC_B) ---" >&2; cat "$LOG_B" >&2
  exit 1
fi
MATCH_ID_A="$(tail -n 1 "$LOG_A" | tr -d '[:space:]')"
MATCH_ID_B="$(tail -n 1 "$LOG_B" | tr -d '[:space:]')"
if [[ ! "$MATCH_ID_A" =~ ^[0-9a-fA-F-]{36}$ || "$MATCH_ID_A" != "$MATCH_ID_B" ]]; then
  echo "Matching concurrent requests did not return the same payment UUID." >&2
  echo "--- request A ---" >&2; cat "$LOG_A" >&2
  echo "--- request B ---" >&2; cat "$LOG_B" >&2
  exit 1
fi
MATCH_COUNT="$(psql_db -Atqc "select count(*) from public.payments where client_payment_id='${MATCH_KEY}'")"
if [[ "$MATCH_COUNT" != "1" ]]; then
  echo "Expected exactly one payment row for matching concurrent idempotency key; found $MATCH_COUNT." >&2
  exit 1
fi

echo "PASS: conflicting concurrent requests persisted one payment and rejected the other."
echo "PASS: matching concurrent requests both returned the same payment row."
echo "Conflicting-race payment ID: $WINNER_ID"
echo "Matching-race payment ID: $MATCH_ID_A"
