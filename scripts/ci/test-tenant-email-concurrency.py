"""Exercise real concurrent writes in the isolated MIZAN Docker database."""
import subprocess
import time
from uuid import uuid4

CONTAINER = "supabase_db_mizanafter-supabase"
PSQL = [
    "docker", "exec", "-i", CONTAINER, "psql", "-XqAt", "-v", "ON_ERROR_STOP=1",
    "-U", "postgres", "-d", "postgres",
]


def sql(statement):
    return subprocess.run(
        PSQL, input=statement, capture_output=True, text=True, check=True, timeout=15
    ).stdout.strip()


def compete(first, second, expected_error, suffix):
    name = f"email-racer-{suffix}"
    with subprocess.Popen(
        PSQL, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        text=True,
    ) as leader, subprocess.Popen(
        PSQL, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
    ) as follower:
        try:
            leader.stdin.write(f"BEGIN; SET LOCAL statement_timeout = '10s'; {first};\n\\echo locked\n")
            leader.stdin.flush()
            assert leader.stdout.readline().strip() == "locked", "leader failed to acquire the reservation"
            follower.stdin.write(f"SET application_name = '{name}'; SET statement_timeout = '10s'; {second};\n")
            follower.stdin.close()
            follower.stdin = None
            for _ in range(40):
                if sql(f"SELECT count(*) FROM pg_stat_activity WHERE application_name='{name}' AND wait_event_type='Lock';") == "1":
                    break
                time.sleep(0.1)
            else:
                raise AssertionError("follower never waited for the leader")
            leader.stdin.write("COMMIT;\n")
            leader.stdin.close()
            leader.stdin = None
            _, leader_error = leader.communicate(timeout=10)
            assert leader.returncode == 0, leader_error
            _, follower_error = follower.communicate(timeout=10)
            assert follower.returncode != 0 and expected_error in follower_error, follower_error
        finally:
            for process in (follower, leader):
                if process.poll() is None:
                    process.kill()


def main():
    tenant_a, tenant_b, project_a, project_b, slot_a, slot_b, user, parent, actor, claimant = (
        str(uuid4()) for _ in range(10)
    )
    rotated_slot, alternate_claimant = str(uuid4()), str(uuid4())
    suffix = uuid4().hex[:10]
    slot_email = f"slot-race-{suffix}@test.invalid"
    auth_email = f"auth-race-{suffix}@test.invalid"

    def slot(tenant, project, slot_id, email):
        return f"""INSERT INTO private.subtenant_user_slots(id,tenant_id,project_id,role,full_name,email,token_hash)
            VALUES ('{slot_id}','{tenant}','{project}','meter_reader','Concurrency Test','{email}','{slot_id}')"""

    try:
        sql(f"""BEGIN;
            INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
               ('{parent}','Email Race Authority {suffix}','main_tenant','active',NULL),
               ('{tenant_a}','Email Race A {suffix}','sub_tenant','active','{parent}'),
               ('{tenant_b}','Email Race B {suffix}','sub_tenant','active','{parent}');
            INSERT INTO auth.users(id,aud,role,email)
            VALUES ('{actor}','authenticated','authenticated','authority-{suffix}@test.invalid');
            INSERT INTO public.profiles(id,full_name,email,role,tenant_id)
            VALUES ('{actor}','Race Authority','authority-{suffix}@test.invalid','central_governance','{parent}');
            INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
               ('{project_a}','Email Race A','{tenant_a}','active'),
               ('{project_b}','Email Race B','{tenant_b}','active');
            COMMIT;""")
        compete(slot(tenant_a, project_a, slot_a, slot_email),
                slot(tenant_b, project_b, slot_b, slot_email.upper()), "EMAIL_NOT_AVAILABLE", suffix)
        assert sql(f"SELECT count(*) FROM private.subtenant_user_slots WHERE lower(email)='{slot_email}';") == "1"
        print("EMAIL-T04: competing normalized Slot writes produced one owner.")

        compete(f"INSERT INTO auth.users(id,aud,role,email) VALUES ('{user}','authenticated','authenticated','{auth_email}')",
                slot(tenant_b, project_b, slot_b, auth_email), "EMAIL_NOT_AVAILABLE", suffix)
        assert sql(f"SELECT slot_id IS NULL AND auth_user_id='{user}' FROM private.mizan_email_reservations WHERE email_normalized='{auth_email}';") == "t"
        print("EMAIL-T05: the Auth/Slot race preserved the single Auth owner.")
        def authenticated(actor_id, statement):
            return f"""SET ROLE authenticated; SET request.jwt.claims =
                '{{"sub":"{actor_id}","role":"authenticated"}}'; {statement}"""

        for action, slot_role, claim_slot, claim_user, expected in (
            ("revoke", "meter_reader", slot_b, claimant, "SLOT_NOT_REVOCABLE"),
            ("reissue", "collection_officer", rotated_slot, alternate_claimant, "SLOT_NOT_REISSUABLE"),
        ):
            claim_email = f"claim-{action}-{suffix}@test.invalid"
            token = f"claim-{action}-{suffix}"
            sql(f"""BEGIN;
                INSERT INTO private.subtenant_user_slots(id,tenant_id,project_id,role,full_name,email,token_hash)
                VALUES ('{claim_slot}','{tenant_b}','{project_b}','{slot_role}','Race Claimant','{claim_email}',
                    encode(extensions.digest('{token}', 'sha256'), 'hex'));
                INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
                VALUES ('{claim_user}','authenticated','authenticated','{claim_email}',
                    jsonb_build_object('onboarding_token','{token}'));
                COMMIT;""")
            claim = f"DO $$ BEGIN PERFORM public.mizan_claim_subtenant_user_slot('{token}'); END $$"
            manage = f"SELECT public.mizan_{action}_subtenant_user_slot('{project_b}','{claim_slot}')"
            compete(authenticated(claim_user, claim), authenticated(actor, manage), expected, suffix)
            assert sql(f"SELECT status FROM private.subtenant_user_slots WHERE id='{claim_slot}';") == "claimed"
            print(f"EMAIL-T11: concurrent {action} waited for Claim and preserved the claimed slot.")
    finally:
        sql(f"""BEGIN;
            DELETE FROM private.subtenant_user_slots WHERE id IN ('{slot_a}','{slot_b}','{rotated_slot}');
            DELETE FROM public.audit_logs WHERE record_id IN ('{claimant}','{alternate_claimant}','{slot_a}','{slot_b}','{rotated_slot}');
            DELETE FROM public.profiles WHERE id IN ('{actor}','{claimant}','{alternate_claimant}');
            DELETE FROM auth.users WHERE id IN ('{user}','{actor}','{claimant}','{alternate_claimant}');
            DELETE FROM public.projects WHERE id IN ('{project_a}','{project_b}');
            DELETE FROM public.tenants WHERE id IN ('{tenant_a}','{tenant_b}');
            DELETE FROM public.tenants WHERE id='{parent}';
            COMMIT;""")


if __name__ == "__main__":
    main()
