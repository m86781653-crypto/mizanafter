"""DEEP-T24/T25. Run only against a fresh, disposable local Supabase project.

No database URL is accepted. Replay to the pre-DEEP boundary, exercise both
migration files and destroy this stack, including the committed test snapshots.
"""
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile
import time
from contextlib import ExitStack

MIGRATIONS = Path(__file__).resolve().parents[2] / 'supabase/migrations'
DEEP = [MIGRATIONS / name for name in (
    '20261221000000_wp_deep_01_02_reporting_integrity.sql',
    '20261221001000_wp_deep_governed_reporting_snapshots.sql')]
PROJECT = '00000000-0000-4000-8000-000000009403'
LEGACY = '00000000-0000-4000-8000-000000009404'
MANAGER = '00000000-0000-4000-8000-000000009405'
OLD_MANAGER = '00000000-0000-4000-8000-000000009406'
STACK = 'deep-' + secrets.token_hex(6)
PSQL = ['docker', 'exec', '-i', 'supabase_db_' + STACK, 'psql', '-U', 'postgres',
        '-XqAt', '-v', 'ON_ERROR_STOP=1', '-d', 'postgres']
TABLE = 'private.mizan_project_period_closures'


def check(condition, label):
    if not condition:
        raise AssertionError(label)
    print('PASS', label, flush=True)


def sql(statement):
    return subprocess.run(PSQL, input=statement, text=True, stdout=subprocess.PIPE,
                          check=True, timeout=60).stdout.strip()


def actor(uid):
    return f"SET ROLE authenticated; SET request.jwt.claim.sub = '{uid}';"


def close(project, start, end):
    return f"SELECT public.mizan_close_project_period('{project}','{start}','{end}');"


def session(pool, name):
    proc = pool.enter_context(subprocess.Popen(
        PSQL, text=True, stdin=subprocess.PIPE, stdout=subprocess.PIPE))
    pool.callback(proc.kill)
    proc.stdin.write(f"SET application_name='deep_{name}'; SET statement_timeout='45s'; BEGIN;\n")
    proc.stdin.flush()
    return proc


def send(proc, statement):
    proc.stdin.write(statement + '\n')
    proc.stdin.flush()


def blocked(name, blocker):
    # An actual PostgreSQL wait graph, never a sleep-based assumption of overlap.
    deadline = time.monotonic() + 15
    while time.monotonic() < deadline:
        if sql(f"""SELECT EXISTS (
            SELECT FROM pg_catalog.pg_stat_activity w, pg_catalog.pg_stat_activity b
            WHERE w.application_name='deep_{name}' AND b.application_name='deep_{blocker}'
            AND w.wait_event='advisory' AND b.pid=ANY(pg_catalog.pg_blocking_pids(w.pid)));""") == 't':
            check(True, f'DEEP-T24 {name} blocked by {blocker}')
            return
        time.sleep(0.05)
    raise TimeoutError(f'{name} did not block on {blocker}')


def commit(proc):
    send(proc, 'COMMIT;')
    proc.communicate(timeout=45)
    check(proc.returncode == 0, 'transaction committed')


def fixture():
    sql(f"""
    BEGIN;
    INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
      ('00000000-0000-4000-8000-000000009401','Parent','main_tenant','active',null),
      ('00000000-0000-4000-8000-000000009402','Child','sub_tenant','active','00000000-0000-4000-8000-000000009401'),
      ('00000000-0000-4000-8000-000000009410','Legacy child','sub_tenant','active','00000000-0000-4000-8000-000000009401');
    INSERT INTO public.projects(id,name_ar,status,tenant_id) VALUES
      ('{PROJECT}','Race','active','00000000-0000-4000-8000-000000009402'),
      ('{LEGACY}','Legacy','active','00000000-0000-4000-8000-000000009410');
    INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
      ('{MANAGER}','authenticated','authenticated','race@test.invalid','{{}}'),
      ('{OLD_MANAGER}','authenticated','authenticated','legacy@test.invalid','{{}}');
    INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
      ('{MANAGER}','race@test.invalid','Race','project_manager','00000000-0000-4000-8000-000000009402','{PROJECT}'),
      ('{OLD_MANAGER}','legacy@test.invalid','Legacy','project_manager','00000000-0000-4000-8000-000000009410','{LEGACY}');
    INSERT INTO public.customers(id,project_id,name_ar,connection_date) VALUES
      ('00000000-0000-4000-8000-000000009407','{PROJECT}','Customer','2024-01-01');
    INSERT INTO public.meters(id,project_id,customer_id,serial_number,installation_date) VALUES
      ('00000000-0000-4000-8000-000000009408','{PROJECT}','00000000-0000-4000-8000-000000009407','RACE','2024-01-01');
    INSERT INTO public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) VALUES
      ('00000000-0000-4000-8000-000000009409','{PROJECT}','00000000-0000-4000-8000-000000009407',
       '00000000-0000-4000-8000-000000009408','2025-01-02 08:00Z',0,0,'recorded');
    INSERT INTO public.maintenance_work_orders(project_id,work_order_number,type,status,created_at,completed_date,cost)
      VALUES ('{PROJECT}','DEEP-RACE','corrective','completed','2025-01-02 01:00Z','2025-01-02 02:00Z',12);
    COMMIT;
    """)


def race():
    check(sql(f"SELECT count(*) FROM {TABLE} WHERE project_id='{PROJECT}';") == '0',
          'DEEP-T24 first closure, no previous record')
    request = actor(MANAGER) + close(PROJECT, '2025-01-01', '2025-02-01')
    mutation = f"UPDATE public.invoices SET balance=1 WHERE project_id='{PROJECT}';"
    with ExitStack() as pool:
        writer = session(pool, 'writer')
        send(writer, f"""
          UPDATE public.maintenance_work_orders SET cost=29 WHERE project_id='{PROJECT}';
          INSERT INTO public.invoices(project_id,customer_id,invoice_number,billing_period_start,billing_period_end,
            issue_date,grand_total,total_amount,balance,status,meter_id,source_reading_id,current_reading)
          VALUES ('{PROJECT}','00000000-0000-4000-8000-000000009407','DEEP-INV','2025-01-01','2025-01-02',
            '2025-01-02 09:00Z',74,74,74,'unpaid','00000000-0000-4000-8000-000000009408',
            '00000000-0000-4000-8000-000000009409',0);
          SELECT 'written';
        """)
        check(writer.stdout.readline().strip() == 'written', 'paired operational and billing writes pending')
        first = session(pool, 'first')
        send(first, request)
        blocked('first', 'writer')
        other = session(pool, 'other')
        send(other, request)
        blocked('other', 'first')
        commit(writer)
        frozen = json.loads(first.stdout.readline())
        blocked('other', 'first')
        sql(f"""DO $$ BEGIN {mutation} RAISE EXCEPTION 'late write allowed';
          EXCEPTION WHEN SQLSTATE '55P03' THEN
            IF SQLERRM <> 'PERIOD_CLOSE_IN_PROGRESS' THEN RAISE; END IF;
          END $$;
          UPDATE public.maintenance_work_orders SET cost=51 WHERE project_id='{PROJECT}';""")
        commit(first)
        retry = json.loads(other.stdout.readline())
        commit(other)
    sql(f"""DO $$ BEGIN {mutation} RAISE EXCEPTION 'closed write allowed';
      EXCEPTION WHEN SQLSTATE '55000' THEN
        IF SQLERRM <> 'OPERATING_PERIOD_CLOSED' THEN RAISE; END IF;
      END $$;""")
    check(frozen == retry == json.loads(sql(request)), 'DEEP-T24 both blocked callers and replay agree')
    check(sql(f"SELECT count(*) FROM {TABLE} WHERE project_id='{PROJECT}';") == '1' and
          sql(f"""SELECT count(*) FROM public.audit_logs WHERE project_id='{PROJECT}'
            AND record_id='{frozen["id"]}' AND action='PROJECT_PERIOD_CLOSED';""") == '1',
          'DEEP-T24 single closure and single audit event')
    result = frozen['closing_result']
    snap = result['report_snapshot']
    check(snap['operation']['maintenance_cost'] == snap['maintenance']['total_maintenance_cost'] == 29
          and result['invoiced_amount'] == snap['operation']['invoiced_amount'] == 74
          and result['invoice_count'] == len(snap['details']['invoices']) == 1
          and snap['details']['invoices'][0]['balance'] == frozen['carry_forward']['receivables'][0]['balance'] == 74,
          'DEEP-T24 coherent committed cost, invoice, details and carry-forward')
    check(sql(actor(MANAGER) + f"""SELECT public.mizan_operational_report(
        '{PROJECT}','2025-01-01','2025-02-01')->>'maintenance_cost';""") == '51',
          'DEEP-T24 subsequent operational write visible only live')


def replay():
    for migration in DEEP:
        sql(migration.read_text())


def mixed():
    return json.loads(sql(actor(OLD_MANAGER) + f"""
      SELECT jsonb_agg(public.mizan_governed_report('{LEGACY}',d,d+1) ORDER BY d)
      FROM (VALUES (DATE '2025-01-01'),(DATE '2025-01-02')) dates(d);"""))


def rehearsal():
    fixture()
    originals = sql("""SELECT pg_catalog.pg_get_functiondef(oid) || ';'
      FROM pg_catalog.pg_proc WHERE pronamespace='public'::regnamespace
        AND proname IN ('mizan_close_project_period','mizan_get_project_period_closure',
          'mizan_maintenance_report','mizan_operational_report','mizan_central_supervisory_report')
      ORDER BY oid;""")
    check(originals.count('CREATE OR REPLACE FUNCTION') == 5, 'pre-upgrade catalog definitions')
    v1 = json.loads(sql(actor(OLD_MANAGER) + close(LEGACY, '2025-01-01', '2025-01-02')))
    check(v1['snapshot_version'] == 1, 'DEEP-T25 original RPC wrote real v1')
    replay()
    race()
    v2 = json.loads(sql(actor(OLD_MANAGER) + close(LEGACY, '2025-01-02', '2025-01-03')))
    check(v2['snapshot_version'] == 2 and v2['previous_closure_id'] == v1['id'], 'DEEP-T25 continuous v1 -> v2')
    both = mixed()
    check([row['report_source'] for row in both] == ['closed_legacy', 'closed']
          and [row['closure_id'] for row in both] == [v1['id'], v2['id']]
          and both[0]['report_snapshot']['details'] is None
          and both[1]['report_snapshot'] == v2['closing_result']['report_snapshot'],
          'DEEP-T25 governed mixed read with exact provenance')
    raw = f"SELECT jsonb_agg(to_jsonb(c) ORDER BY c.id) FROM {TABLE} c;"
    before = sql(raw)
    for statement in [f"UPDATE {TABLE} SET snapshot_version=3 WHERE snapshot_version={v}" for v in (1, 2)] + [
            f"DELETE FROM {TABLE} WHERE snapshot_version={v}" for v in (1, 2)] + [f"TRUNCATE {TABLE}"]:
        sql(f"""DO $$ BEGIN {statement}; RAISE EXCEPTION 'mutation accepted';
          EXCEPTION WHEN SQLSTATE '55000' THEN
            IF SQLERRM <> 'PERIOD_CLOSURE_IMMUTABLE' THEN RAISE; END IF;
          END $$;""")
    check(sql(raw) == before, 'DEEP-T25 immutable v1/v2 UPDATE, DELETE, TRUNCATE (55000)')
    # Only inside the throwaway database. Never install a legacy reader on a shared service.
    sql(f"""BEGIN;
      {originals}
      DROP FUNCTION public.mizan_governed_report(uuid,date,date),
        public.mizan_get_certified_report(uuid,date,date), public.mizan_live_report_snapshot(uuid,date,date),
        public.mizan_list_reporting_cycles(uuid), public.mizan_reporting_meter_coverage(uuid,date,date);
      COMMIT;""")
    for record in [v1, v2]:
        old = json.loads(sql(actor(OLD_MANAGER) + f"""
          SELECT public.mizan_get_project_period_closure('{LEGACY}','{record["period_start"]}');"""))
        check(old['closure'] == record, f"DEEP-T25 old reader preserved v{record['snapshot_version']}")
    check(sql(raw) == before, 'DEEP-T25 downgrade preserves every stored closure')
    replay()
    check(sql(raw) == before and mixed() == both, 'DEEP-T25 re-upgrade preserves every row and both projections')


def main():
    if os.environ.get('MIZAN_ALLOW_LOCAL_TEST_DB') != '1':
        raise SystemExit('Local disposable database opt-in required')
    if os.getenv('DOCKER_HOST', 'unix:///var/run/docker.sock') != 'unix:///var/run/docker.sock':
        raise SystemExit('Only the local Docker socket is supported')
    if os.getenv('DOCKER_CONTEXT', 'default') != 'default':
        raise SystemExit('Only the local Docker context is supported')
    with tempfile.TemporaryDirectory(prefix=STACK) as work:
        project = Path(work) / 'supabase'
        migrations = project / 'migrations'
        migrations.mkdir(parents=True)
        for path in MIGRATIONS.glob('*.sql'):
            # Match the core CI boundary. A3 has an independent compatibility gate.
            if path.name < DEEP[0].name and not path.name.startswith('20261201120000_'):
                shutil.copyfile(path, migrations / path.name)
        with socket.socket() as port:
            port.bind(('127.0.0.1', 0))
            (project / 'config.toml').write_text(
                f'project_id = "{STACK}"\n[db]\nport = {port.getsockname()[1]}\n')
        try:
            subprocess.run(['supabase', 'db', 'start'], cwd=work, check=True, timeout=300)
            rehearsal()
        finally:
            subprocess.run(['supabase', 'stop', '--no-backup'], cwd=work, check=True, timeout=120)


if __name__ == '__main__':
    main()
