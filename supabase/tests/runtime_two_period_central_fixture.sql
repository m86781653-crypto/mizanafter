-- Independent synthetic central actor for the existing disposable period fixture.
BEGIN;
INSERT INTO auth.users(id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
 confirmation_token,recovery_token,email_change,email_change_token_new,email_change_token_current,
 phone_change,phone_change_token,reauthentication_token,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
VALUES ('00000000-0000-4000-8000-000000007819','00000000-0000-0000-0000-000000000000','authenticated','authenticated','section6-central@test.invalid',
 extensions.crypt('Section6IsolatedOnly#2026',extensions.gen_salt('bf',10)),now(),'','','','','','','','','{"provider":"email","providers":["email"]}','{}',now(),now());
INSERT INTO auth.identities(provider_id,user_id,identity_data,provider,created_at,updated_at)
VALUES ('00000000-0000-4000-8000-000000007819','00000000-0000-4000-8000-000000007819',
 '{"sub":"00000000-0000-4000-8000-000000007819","email":"section6-central@test.invalid","email_verified":true}','email',now(),now());
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password)
VALUES ('00000000-0000-4000-8000-000000007819','section6-central@test.invalid','Synthetic central','central_governance','00000000-0000-4000-8000-000000007801',NULL,false);
COMMIT;
