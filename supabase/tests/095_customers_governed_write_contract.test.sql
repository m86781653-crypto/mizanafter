-- G8-P1-TICKET-06: local transactional fixtures; no production dependency.
BEGIN;
SELECT plan(24);

SELECT ok(has_table_privilege('authenticated','public.customers','SELECT'),
  'authenticated retains customers SELECT');
SELECT ok(NOT has_table_privilege('authenticated','public.customers','INSERT')
  AND NOT has_any_column_privilege('authenticated','public.customers','INSERT'),
  'authenticated cannot directly INSERT customers at table or column level');
SELECT ok(NOT has_table_privilege('authenticated','public.customers','UPDATE')
  AND NOT has_any_column_privilege('authenticated','public.customers','UPDATE'),
  'authenticated cannot directly UPDATE customers at table or column level');
SELECT ok(NOT has_table_privilege('authenticated','public.customers','DELETE'),
  'authenticated cannot directly DELETE customers');
SELECT ok(p.prosecdef AND coalesce(array_to_string(p.proconfig,','),'') LIKE '%search_path=""%',
  'status RPC is SECURITY DEFINER with empty search_path')
FROM pg_catalog.pg_proc p
WHERE p.oid='public.mizan_toggle_customer_status(uuid,uuid,text)'::regprocedure;
SELECT ok(has_function_privilege('authenticated','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE'),
  'authenticated can execute status RPC');
SELECT ok(NOT has_function_privilege('anon','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE'),
  'anon cannot execute status RPC');
SELECT ok(NOT EXISTS (
  SELECT FROM pg_catalog.pg_proc p
  CROSS JOIN LATERAL pg_catalog.aclexplode(coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))) a
  WHERE p.oid='public.mizan_toggle_customer_status(uuid,uuid,text)'::regprocedure
    AND a.grantee=0 AND a.privilege_type='EXECUTE'
), 'PUBLIC cannot execute status RPC');

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('00000000-0000-4000-8000-000000009501','Ticket06 Main','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000009502','Ticket06 Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000009501'),
 ('00000000-0000-4000-8000-000000009503','Ticket06 Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000009501');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
 ('00000000-0000-4000-8000-000000009504','Ticket06 Project A','00000000-0000-4000-8000-000000009502','active'),
 ('00000000-0000-4000-8000-000000009505','Ticket06 Project B','00000000-0000-4000-8000-000000009503','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id,'authenticated','authenticated',id::text||'@example.invalid','{}'
FROM unnest(ARRAY['00000000-0000-4000-8000-000000009506','00000000-0000-4000-8000-000000009507','00000000-0000-4000-8000-000000009508','00000000-0000-4000-8000-000000009509']::uuid[]) u(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,t::uuid,p::uuid,id||'@example.invalid',false
FROM (VALUES
 ('00000000-0000-4000-8000-000000009506','project_manager','00000000-0000-4000-8000-000000009502','00000000-0000-4000-8000-000000009504'),
 ('00000000-0000-4000-8000-000000009507','project_manager','00000000-0000-4000-8000-000000009503','00000000-0000-4000-8000-000000009505'),
 ('00000000-0000-4000-8000-000000009508','platform_admin','00000000-0000-4000-8000-000000009501',NULL),
 ('00000000-0000-4000-8000-000000009509','central_governance','00000000-0000-4000-8000-000000009501',NULL)
) u(id,r,t,p);
INSERT INTO public.customers(id,project_id,name_ar,connection_date,status) VALUES
 ('00000000-0000-4000-8000-000000009510','00000000-0000-4000-8000-000000009504','Ticket06 Customer A','2025-01-01','active'),
 ('00000000-0000-4000-8000-000000009511','00000000-0000-4000-8000-000000009505','Ticket06 Customer B','2025-01-01','active');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009506';
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000009504'::uuid,'customers','update'),
  'PM A is authorized by the existing customer.manage write guard');
SELECT is(public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510',' suspended ')->'customer'->>'status',
  'suspended','authorized project user changes status; RPC trims input');
SELECT is((SELECT status FROM public.customers WHERE id='00000000-0000-4000-8000-000000009510'),
  'suspended','customer status persisted inside transaction');
RESET ROLE;
SELECT ok(EXISTS (
  SELECT FROM public.audit_logs
  WHERE table_name='customers' AND record_id='00000000-0000-4000-8000-000000009510'::uuid
    AND action='row_update' AND actor_user_id='00000000-0000-4000-8000-000000009506'::uuid
    AND project_id='00000000-0000-4000-8000-000000009504'::uuid AND old_values->>'status'='active'
    AND new_values->>'status'='suspended'
), 'status update emits attributable customer audit entry');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009507';
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','active')$$,
  'P0001','CUSTOMER_WRITE_FORBIDDEN','cross-tenant PM B cannot update customer A');
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009506';
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009511','suspended')$$,
  'P0001','CUSTOMER_NOT_FOUND','foreign customer ID with own project cannot be updated');
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','hacked')$$,
  'P0001','INVALID_CUSTOMER_STATUS','invalid status rejected');
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status(NULL,'00000000-0000-4000-8000-000000009510','active')$$,
  'P0001','INVALID_CUSTOMER_TARGET','null project target rejected');
SELECT throws_ok($$UPDATE public.customers SET status='active' WHERE id='00000000-0000-4000-8000-000000009510'::uuid$$,
  '42501','permission denied for table customers','authenticated direct UPDATE denied');

SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009508';
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','active')$$,
  'P0001','CUSTOMER_WRITE_FORBIDDEN','platform_admin cannot update customer status');
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009509';
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','active')$$,
  'P0001','CUSTOMER_WRITE_FORBIDDEN','central_governance cannot update customer status');
SET LOCAL request.jwt.claim.sub = '';
SET LOCAL request.jwt.claims = '{}';
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','active')$$,
  'P0001','AUTH_REQUIRED','authenticated role without user JWT cannot update status');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT throws_ok($$SELECT public.mizan_toggle_customer_status('00000000-0000-4000-8000-000000009504','00000000-0000-4000-8000-000000009510','active')$$,
  '42501','permission denied for function mizan_toggle_customer_status','anon cannot invoke status RPC');
RESET ROLE;
SELECT ok((SELECT status FROM public.customers WHERE id='00000000-0000-4000-8000-000000009510')='suspended'
  AND (SELECT status FROM public.customers WHERE id='00000000-0000-4000-8000-000000009511')='active',
  'denied calls leave both customer statuses unchanged');

-- 23: Inspect the explicit ACL, including PostgreSQL 17 MAINTAIN.
SELECT is(
  (SELECT coalesce(array_agg(a.privilege_type ORDER BY a.privilege_type), ARRAY[]::text[])
   FROM pg_catalog.pg_class c
   CROSS JOIN LATERAL pg_catalog.aclexplode(c.relacl) a
   WHERE c.oid = 'public.customers'::regclass
     AND a.grantee = 'authenticated'::regrole),
  ARRAY['SELECT']::text[],
  'authenticated customers table ACL is exactly SELECT');

-- 24: Exercise the named CHECK directly as the fixture owner, not via RPC or RLS.
SELECT throws_ok(
  $$UPDATE public.customers SET status='hacked' WHERE id='00000000-0000-4000-8000-000000009510'::uuid$$,
  '23514', 'new row for relation "customers" violates check constraint "customers_status_valid"',
  'customers_status_valid rejects invalid status at table level');

SELECT * FROM finish();
ROLLBACK;
