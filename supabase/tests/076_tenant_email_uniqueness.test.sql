BEGIN;
SELECT plan(42);

INSERT INTO public.tenants (id, name_ar, tenant_type, status, parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000007601', 'Email Parent', 'main_tenant', 'active', NULL),
  ('00000000-0000-4000-8000-000000007602', 'Email Child A', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000007601'),
  ('00000000-0000-4000-8000-000000007603', 'Email Child B', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000007601'),
  ('00000000-0000-4000-8000-000000007604', 'Email Other Parent', 'main_tenant', 'active', NULL),
  ('00000000-0000-4000-8000-000000007605', 'Email Child C', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000007604');

-- The database constraint covers concurrent inserts as well as the RPC's
-- preliminary duplicate check. Keep reuse and parent scope explicit.
SELECT throws_ok($$
  INSERT INTO public.tenants (name_ar, tenant_type, status, parent_tenant_id)
  VALUES (' email CHILD a ', 'sub_tenant', 'suspended', '00000000-0000-4000-8000-000000007601')
$$, '23505', 'duplicate key value violates unique constraint "tenants_unarchived_child_name_uidx"',
  'Normalized names cannot be duplicated for non-archived siblings');
SELECT lives_ok($$
  INSERT INTO public.tenants (name_ar, tenant_type, status, parent_tenant_id)
  VALUES ('Email Child A', 'sub_tenant', 'archived', '00000000-0000-4000-8000-000000007601')
$$, 'Archived rows do not reserve a sibling name');
SELECT lives_ok($$
  INSERT INTO public.tenants (name_ar, tenant_type, status, parent_tenant_id)
  VALUES ('Email Child A', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000007604')
$$, 'The same name is allowed under a different parent');

INSERT INTO public.projects (id, name_ar, tenant_id, status) VALUES
  ('00000000-0000-4000-8000-000000007611', 'Email A', '00000000-0000-4000-8000-000000007602', 'active'),
  ('00000000-0000-4000-8000-000000007612', 'Email B', '00000000-0000-4000-8000-000000007603', 'active'),
  ('00000000-0000-4000-8000-000000007613', 'Email C', '00000000-0000-4000-8000-000000007605', 'active');

INSERT INTO auth.users (id, aud, role, email) VALUES
  ('00000000-0000-4000-8000-000000007621','authenticated','authenticated','email-governance@test.invalid'),
  ('00000000-0000-4000-8000-000000007622','authenticated','authenticated','email-login-only@test.invalid');
INSERT INTO public.profiles (id, email, full_name, role, tenant_id) VALUES
  ('00000000-0000-4000-8000-000000007621','email-governance@test.invalid','Email Authority',
   'central_governance','00000000-0000-4000-8000-000000007601');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000007621","role":"authenticated"}';
SELECT set_config('email_test.issued', public.mizan_issue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007611','meter_reader','Email Reader','  EMAIL-READER@test.invalid  '
)::text, true) IS NOT NULL AS issue_seed \gset
SELECT is(current_setting('email_test.issued')::jsonb->>'email','email-reader@test.invalid','EMAIL-T01 normalizes at the database boundary');
SELECT throws_ok($$SELECT public.mizan_issue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007612','meter_reader','Other Reader','EMAIL-reader@test.invalid'
)$$,'23505','EMAIL_NOT_AVAILABLE','EMAIL-T03 rejects cross-tenant reuse');
SELECT throws_ok($$SELECT public.mizan_issue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007612','meter_reader','Login Only','email-login-only@test.invalid'
)$$,'23505','EMAIL_NOT_AVAILABLE','EMAIL-T08 an unlinked Auth account owns its email');
SELECT throws_ok($$SELECT public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007613')$$,
  '42501','FORBIDDEN_PROJECT_SCOPE','EMAIL-T17 hides another authority project');
SELECT throws_ok($$UPDATE public.profiles SET email='email-change@test.invalid'
  WHERE id='00000000-0000-4000-8000-000000007621'$$,
  '42501','PROFILE_EMAIL_IMMUTABLE','EMAIL-T15 direct Profile email change is blocked');
SELECT lives_ok($$UPDATE public.profiles SET full_name='Email Authority Renamed'
  WHERE id='00000000-0000-4000-8000-000000007621'$$,'EMAIL-T15 ordinary profile updates work');
SELECT is(public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007611')->0->>'status',
  'pending','EMAIL-T17 the authorized project sees its pending invitation');
SELECT ok(NOT (public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007611')->0 ?| ARRAY['onboarding_token','token_hash']),
  'EMAIL-T18 list never returns a token or token hash');

SELECT throws_ok($$SELECT public.mizan_provision_subtenant(
  'Email Duplicate Batch', p_project_name_ar => 'Duplicate Batch', p_design_capacity => 0,
  p_users => '[{"role":"project_manager","full_name":"User A","email":"same-batch@test.invalid"},
               {"role":"meter_reader","full_name":"User B","email":" SAME-BATCH@test.invalid "},
               {"role":"collection_officer","full_name":"User C","email":"batch-c@test.invalid"},
               {"role":"operations_maintenance","full_name":"User D","email":"batch-d@test.invalid"}]'
)$$,'22023','USER_EMAILS_MUST_BE_DISTINCT','EMAIL-T02 rejects normalized duplicates in one batch');
SELECT throws_ok($$SELECT public.mizan_provision_subtenant(
  'Email Contested Batch', p_project_name_ar => 'Contested Batch', p_design_capacity => 0,
  p_users => '[{"role":"project_manager","full_name":"User A","email":"batch-a@test.invalid"},
               {"role":"meter_reader","full_name":"User B","email":"email-reader@test.invalid"},
               {"role":"collection_officer","full_name":"User C","email":"batch-c@test.invalid"},
               {"role":"operations_maintenance","full_name":"User D","email":"batch-d@test.invalid"}]'
)$$,'23505','EMAIL_NOT_AVAILABLE','EMAIL-T03 the four-user batch observes global ownership');
RESET ROLE;
SELECT ok(NOT EXISTS(SELECT 1 FROM public.tenants WHERE name_ar='Email Contested Batch') AND NOT EXISTS (
  SELECT 1 FROM private.mizan_email_reservations WHERE email_normalized IN ('batch-a@test.invalid','batch-c@test.invalid','batch-d@test.invalid')
),'EMAIL-T03 conflicting bulk provisioning rolls back the tenant and previous reservations');
SET LOCAL ROLE authenticated;

SELECT set_config('email_test.reissued', public.mizan_reissue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007611', (current_setting('email_test.issued')::jsonb->>'id')::uuid
)::text, true) IS NOT NULL AS reissue_seed \gset
SELECT isnt(current_setting('email_test.issued')::jsonb->>'onboarding_token',
  current_setting('email_test.reissued')::jsonb->>'onboarding_token','EMAIL-T10 reissue rotates the token');

RESET ROLE;
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE id=(current_setting('email_test.issued')::jsonb->>'id')::uuid),
  'revoked','EMAIL-T10 original slot is retained as revoked');
SELECT throws_ok($$UPDATE auth.users SET email='auth-email-change@test.invalid'
  WHERE id='00000000-0000-4000-8000-000000007621'$$,'42501','AUTH_EMAIL_IMMUTABLE','EMAIL-T16 managed Auth email is immutable');
SELECT throws_ok($$INSERT INTO auth.users (id,aud,role,email,raw_user_meta_data)
  VALUES ('00000000-0000-4000-8000-000000007623','authenticated','authenticated','email-reader@test.invalid',
    jsonb_build_object('onboarding_token',current_setting('email_test.issued')::jsonb->>'onboarding_token'))$$,
  '23505','EMAIL_NOT_AVAILABLE','EMAIL-T10 old token cannot bind Auth after reissue');

INSERT INTO auth.users (id,aud,role,email,raw_user_meta_data)
VALUES ('00000000-0000-4000-8000-000000007623','authenticated','authenticated','email-reader@test.invalid',
        jsonb_build_object('onboarding_token',current_setting('email_test.reissued')::jsonb->>'onboarding_token'));
UPDATE private.subtenant_user_slots SET expires_at=now()-interval '1 minute'
WHERE id=(current_setting('email_test.reissued')::jsonb->>'id')::uuid;

SET LOCAL ROLE authenticated;
SELECT is(public.mizan_revoke_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007611', (current_setting('email_test.reissued')::jsonb->>'id')::uuid
)->>'status','expired','EMAIL-T07 closing an elapsed pending slot persists expiry');
SELECT is(public.mizan_revoke_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007611', (current_setting('email_test.reissued')::jsonb->>'id')::uuid
)->>'status','expired','EMAIL-T09 repeated revoke is idempotent');
SELECT throws_ok($$SELECT public.mizan_issue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007612','meter_reader','Different Scope','email-reader@test.invalid'
)$$,'23505','EMAIL_NOT_AVAILABLE','EMAIL-T08 expiry does not free a live Auth identity');

SELECT set_config('email_test.latest', public.mizan_reissue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007611', (current_setting('email_test.reissued')::jsonb->>'id')::uuid
)::text, true) IS NOT NULL AS latest_seed \gset
SELECT ok(current_setting('email_test.latest')::jsonb ? 'onboarding_token',
  'EMAIL-T10 same-scope reissue can recover an unlinked identity');
SET LOCAL request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000007623","role":"authenticated"}';
SELECT lives_ok($$SELECT public.mizan_claim_subtenant_user_slot(
  current_setting('email_test.latest')::jsonb->>'onboarding_token'
)$$,'EMAIL-T12 the existing unlinked identity claims through the original RPC');
SELECT throws_ok($$SELECT public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007611')$$,
  '42501','FORBIDDEN','EMAIL-T17 operational users cannot inspect administrative slots');

RESET ROLE;
SET LOCAL ROLE anon;
SELECT throws_ok($$SELECT public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007611')$$,
  '42501','permission denied for function mizan_list_subtenant_user_slots','EMAIL-T18 anonymous callers cannot list slots');
RESET ROLE;
SELECT ok(EXISTS (SELECT 1 FROM private.mizan_email_reservations
  WHERE email_normalized='email-reader@test.invalid' AND auth_user_id=profile_id AND slot_id IS NOT NULL),
  'EMAIL-T12 claim reservation joins all three records');

INSERT INTO private.subtenant_user_slots(id, tenant_id, project_id, role, full_name, email, token_hash, expires_at)
VALUES ('00000000-0000-4000-8000-000000007631', '00000000-0000-4000-8000-000000007603',
  '00000000-0000-4000-8000-000000007612', 'collection_officer', 'Expired Name',
  'email-expiry-reuse@test.invalid', 'expiry-reuse-test', now() - interval '1 minute');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000007621","role":"authenticated"}';
SELECT lives_ok($$SELECT public.mizan_issue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007612','collection_officer','New Name','email-expiry-reuse@test.invalid'
)$$,'EMAIL-T07 issue expires the old slot and reuses its role and email');
RESET ROLE;
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE token_hash='expiry-reuse-test'),
  'expired','EMAIL-T07 the elapsed slot persists as historical');
SELECT ok(NOT EXISTS (
  SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(p.proacl) a
  WHERE p.oid IN ('public.mizan_list_subtenant_user_slots(uuid)'::regprocedure,
    'public.mizan_issue_subtenant_user_slot(uuid,text,text,text)'::regprocedure,
    'public.mizan_revoke_subtenant_user_slot(uuid,uuid)'::regprocedure,
    'public.mizan_reissue_subtenant_user_slot(uuid,uuid)'::regprocedure)
    AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
),'EMAIL-T18 the new RPCs grant no PUBLIC execute');
SELECT lives_ok($$UPDATE auth.users SET recovery_token = 'email-test-recovery', recovery_sent_at = now(),
  email = email WHERE id='00000000-0000-4000-8000-000000007621'$$,
  'EMAIL-T19 recovery updates on a managed identity bypass the actual email-change guard');
SELECT lives_ok($$UPDATE auth.users SET last_sign_in_at = now()
  WHERE id='00000000-0000-4000-8000-000000007621'$$,
  'EMAIL-T19 signing in does not touch the email reservation guard');

INSERT INTO private.subtenant_user_slots(id, tenant_id, project_id, role, full_name, email, token_hash, expires_at)
VALUES
  ('00000000-0000-4000-8000-000000007632', '00000000-0000-4000-8000-000000007603',
    '00000000-0000-4000-8000-000000007612', 'operations_maintenance', 'Read Cleanup',
    'email-list-expired@test.invalid', 'expiry-list-test', now() - interval '1 minute'),
  ('00000000-0000-4000-8000-000000007633', '00000000-0000-4000-8000-000000007603',
    '00000000-0000-4000-8000-000000007612', 'project_manager', 'Reissue Cleanup',
    'email-reissue-expired@test.invalid', 'expiry-reissue-test', now() - interval '1 minute');

SET LOCAL ROLE authenticated;
SELECT throws_ok($$SELECT public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007613')$$,
  '42501','FORBIDDEN_PROJECT_SCOPE','EMAIL-T07 list performs no cleanup outside its authorized project');
SELECT lives_ok($$SELECT public.mizan_reissue_subtenant_user_slot(
  '00000000-0000-4000-8000-000000007612', '00000000-0000-4000-8000-000000007633'
)$$, 'EMAIL-T07 reissue persists expiry and rotates the token');
SELECT ok(EXISTS (
  SELECT 1 FROM jsonb_array_elements(public.mizan_list_subtenant_user_slots('00000000-0000-4000-8000-000000007612')) AS slot
  WHERE slot->>'id'='00000000-0000-4000-8000-000000007632' AND slot->>'status'='expired'
), 'EMAIL-T07 authorized list returns the persisted expiry');
RESET ROLE;
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE token_hash='expiry-list-test'),
  'expired','EMAIL-T07 list actually stores expired instead of projecting it');
SELECT is((SELECT count(*) FROM private.mizan_email_reservations WHERE email_normalized='email-list-expired@test.invalid'),
  0::bigint,'EMAIL-T07 list releases the email with no Auth or Profile reference');
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE token_hash='expiry-reissue-test'),
  'expired','EMAIL-T07 reissue retains the old expired row');
SELECT ok(EXISTS (
  SELECT 1 FROM private.mizan_email_reservations r JOIN private.subtenant_user_slots s ON s.id=r.slot_id
  WHERE r.email_normalized='email-reissue-expired@test.invalid' AND s.status='pending'
    AND s.reissued_from='00000000-0000-4000-8000-000000007633'
), 'EMAIL-T07 the newly issued Slot owns the replacement reservation');

-- The trigger is the write-time guard even when Auth preflight is absent.
SELECT throws_ok($$INSERT INTO auth.users (id,aud,role,email,raw_user_meta_data,raw_app_meta_data)
  VALUES ('00000000-0000-4000-8000-000000007641','authenticated','authenticated','role-user@test.invalid',
    '{"role":" Operations_Maintenance "}','{"role":"viewer"}')$$,
  '42501','CONTROLLED_ROLE_PROVISIONING_REQUIRED','EMAIL-WP05-F01 rejects a restricted user metadata role');
SELECT throws_ok($$INSERT INTO auth.users (id,aud,role,email,raw_user_meta_data,raw_app_meta_data)
  VALUES ('00000000-0000-4000-8000-000000007642','authenticated','authenticated','role-app@test.invalid',
    '{"role":"viewer"}','{"role":"central_governance"}')$$,
  '42501','CONTROLLED_ROLE_PROVISIONING_REQUIRED','EMAIL-WP05-F01 rejects a restricted app metadata role');
SELECT throws_ok($$INSERT INTO auth.users (id,aud,role,email,raw_user_meta_data,raw_app_meta_data)
  VALUES ('00000000-0000-4000-8000-000000007643','authenticated','authenticated','role-both@test.invalid',
    '{"role":"project_manager"}','{"role":"platform_admin"}')$$,
  '42501','CONTROLLED_ROLE_PROVISIONING_REQUIRED','EMAIL-WP05-F01 rejects restricted roles in both metadata sources');
SELECT ok(NOT EXISTS (SELECT 1 FROM auth.users WHERE email IN (
  'role-user@test.invalid','role-app@test.invalid','role-both@test.invalid'
)) AND NOT EXISTS (SELECT 1 FROM private.mizan_email_reservations WHERE email_normalized IN (
  'role-user@test.invalid','role-app@test.invalid','role-both@test.invalid'
)), 'EMAIL-WP05-F01 rejected identities leave no Auth row or reservation');

SELECT * FROM finish();
ROLLBACK;
