BEGIN;
SELECT plan(14);

-- Fixtures and result inspection use the test runner. Every claim runs as a client role.
INSERT INTO public.tenants (id, name_ar, tenant_type, status)
VALUES
  ('00000000-0000-4000-8000-000000007501', 'Claim Test A', 'main_tenant', 'active'),
  ('00000000-0000-4000-8000-000000007502', 'Claim Test B', 'main_tenant', 'active');

INSERT INTO public.projects (id, name_ar, tenant_id, status)
VALUES
  ('00000000-0000-4000-8000-000000007511', 'Claim Test A', '00000000-0000-4000-8000-000000007501', 'active'),
  ('00000000-0000-4000-8000-000000007512', 'Claim Test B', '00000000-0000-4000-8000-000000007502', 'active');

INSERT INTO private.subtenant_user_slots
  (id, tenant_id, project_id, role, full_name, email, token_hash, expires_at)
VALUES
  ('00000000-0000-4000-8000-000000007531', '00000000-0000-4000-8000-000000007501',
   '00000000-0000-4000-8000-000000007511', 'meter_reader', 'Claim User', 'claim-user@test.invalid',
   encode(extensions.digest('claim-test-valid', 'sha256'), 'hex'), now() + interval '1 hour');

INSERT INTO auth.users (id, aud, role, email, email_confirmed_at, raw_user_meta_data)
VALUES
  ('00000000-0000-4000-8000-000000007521', 'authenticated', 'authenticated', 'claim-user@test.invalid', now(),
   '{"onboarding_token":"claim-test-valid"}'),
  ('00000000-0000-4000-8000-000000007522', 'authenticated', 'authenticated', 'claim-other@test.invalid', now(), '{}');

-- Recreate historical drift only in this transaction. The first invitation
-- followed the real reservation path. All claim assertions use client roles.
ALTER TABLE private.subtenant_user_slots DISABLE TRIGGER mizan_slot_email_changed;
INSERT INTO private.subtenant_user_slots
  (id, tenant_id, project_id, role, full_name, email, token_hash, expires_at)
VALUES
  ('00000000-0000-4000-8000-000000007532', '00000000-0000-4000-8000-000000007501',
   '00000000-0000-4000-8000-000000007511', 'collection_officer', 'Other User', 'claim-other@test.invalid',
   encode(extensions.digest('claim-test-expired', 'sha256'), 'hex'), now() - interval '1 hour');
ALTER TABLE private.subtenant_user_slots ENABLE TRIGGER mizan_slot_email_changed;


SET LOCAL ROLE anon;
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-valid')$$,
  '42501', 'permission denied for function mizan_claim_subtenant_user_slot', 'anon cannot execute claim'
);
RESET ROLE;

SET LOCAL ROLE authenticated;
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-valid')$$,
  '42501', 'AUTH_REQUIRED', 'an authenticated role without a user identity cannot claim'
);
SET LOCAL request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000007522","role":"authenticated"}';
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-unknown')$$,
  '42501', 'ONBOARDING_TOKEN_INVALID', 'an unknown token is rejected'
);
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-expired')$$,
  '42501', 'ONBOARDING_TOKEN_INVALID', 'an expired pending slot is rejected'
);
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-valid')$$,
  '42501', 'ONBOARDING_EMAIL_MISMATCH', 'a valid token for another email is rejected'
);
RESET ROLE;

SELECT is(
  (SELECT count(*) FROM public.profiles WHERE id IN
    ('00000000-0000-4000-8000-000000007521', '00000000-0000-4000-8000-000000007522')),
  0::bigint, 'rejected claims create no profiles'
);
SELECT is(
  (SELECT status FROM private.subtenant_user_slots WHERE id = '00000000-0000-4000-8000-000000007531'),
  'pending', 'rejected claims leave the valid slot pending'
);

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000007521","role":"authenticated"}';
SELECT is(
  public.mizan_claim_subtenant_user_slot('  claim-test-valid  '),
  '{"tenant_id":"00000000-0000-4000-8000-000000007501","project_id":"00000000-0000-4000-8000-000000007511","role":"meter_reader","must_change_password":true}'::jsonb,
  'valid token returns the assigned scope and password-change requirement'
);
RESET ROLE;
ALTER TABLE private.subtenant_user_slots DISABLE TRIGGER mizan_slot_email_changed;
INSERT INTO private.subtenant_user_slots
  (id, tenant_id, project_id, role, full_name, email, token_hash, expires_at)
VALUES
  ('00000000-0000-4000-8000-000000007533', '00000000-0000-4000-8000-000000007502',
   '00000000-0000-4000-8000-000000007512', 'project_manager', 'Rebind User', 'claim-user@test.invalid',
   encode(extensions.digest('claim-test-rebind', 'sha256'), 'hex'), now() + interval '1 hour');
ALTER TABLE private.subtenant_user_slots ENABLE TRIGGER mizan_slot_email_changed;
SET LOCAL ROLE authenticated;
SELECT throws_ok(
  $$SELECT public.mizan_claim_subtenant_user_slot('claim-test-rebind')$$,
  'P0001', 'USER_ALREADY_PROVISIONED', 'F-ONB-06 rejects a second claim for a different scope'
);
RESET ROLE;

SELECT ok(EXISTS (
  SELECT 1 FROM public.profiles
  WHERE id = '00000000-0000-4000-8000-000000007521'
    AND email = 'claim-user@test.invalid'
    AND full_name = 'Claim User'
    AND role = 'meter_reader'
    AND tenant_id = '00000000-0000-4000-8000-000000007501'
    AND project_id = '00000000-0000-4000-8000-000000007511'
    AND must_change_password
), 'the original profile retains the scope created by the successful claim');
SELECT ok(EXISTS (
  SELECT 1 FROM private.subtenant_user_slots
  WHERE id = '00000000-0000-4000-8000-000000007531'
    AND status = 'claimed'
    AND claimed_user_id = '00000000-0000-4000-8000-000000007521'
    AND claimed_at IS NOT NULL
), 'the successful claim records the claimant and timestamp');
SELECT ok(EXISTS (
  SELECT 1 FROM private.subtenant_user_slots
  WHERE id = '00000000-0000-4000-8000-000000007533'
    AND status = 'pending' AND claimed_user_id IS NULL AND claimed_at IS NULL
), 'F-ONB-06 leaves the second slot pending and unclaimed');
SELECT ok(EXISTS (
  SELECT 1 FROM public.audit_logs
  WHERE table_name = 'profiles' AND action = 'CREATE' AND result = 'accepted'
    AND reason = 'subtenant_onboarding_claimed'
    AND record_id = '00000000-0000-4000-8000-000000007521'
    AND actor_user_id = record_id
    AND new_values = '{"tenant_id":"00000000-0000-4000-8000-000000007501","project_id":"00000000-0000-4000-8000-000000007511","role":"meter_reader"}'::jsonb
), 'the accepted claim records the actor and assigned scope in Audit');
SELECT is(
  (SELECT count(*) FROM public.audit_logs
   WHERE reason = 'subtenant_onboarding_claimed' AND actor_user_id IN
     ('00000000-0000-4000-8000-000000007521', '00000000-0000-4000-8000-000000007522')),
  1::bigint, 'only the successful claim emits an accepted-claim audit event'
);

SELECT * FROM finish();
ROLLBACK;
