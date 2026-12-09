begin;
select plan(16);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008401','Wave 4 central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008402','Wave 4 child','sub_tenant','active','00000000-0000-4000-8000-000000008401'),
 ('00000000-0000-4000-8000-000000008406','Wave 4 outside','main_tenant','active',null);
insert into public.projects(id,name_ar,status,tenant_id) values
 ('00000000-0000-4000-8000-000000008403','Wave 4 child project','active','00000000-0000-4000-8000-000000008402'),
 ('00000000-0000-4000-8000-000000008407','Wave 4 outside project','active','00000000-0000-4000-8000-000000008406');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008404','authenticated','authenticated','wave4-central@test.invalid','{}'),
 ('00000000-0000-4000-8000-000000008405','authenticated','authenticated','wave4-operator@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000008404','wave4-central@test.invalid','Central','central_governance','00000000-0000-4000-8000-000000008401',null),
 ('00000000-0000-4000-8000-000000008405','wave4-operator@test.invalid','Operations','operations_maintenance','00000000-0000-4000-8000-000000008402','00000000-0000-4000-8000-000000008403');
select ok(not has_function_privilege('anon','public.mizan_central_supervisory_report(date,date,uuid,uuid)','EXECUTE'),'anon cannot execute supervision');
select ok((select count(distinct d.name_ar)>=23 from public.districts d join public.regions r on r.id=d.region_id where r.code='TAIZ' or r.name_ar in ('تعز','محافظة تعز')),'all 23 Taiz references exist');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008404',true);
select is((select count(*) from public.mizan_central_supervisory_report('2025-01-01','2025-02-01')),1::bigint,'central reports only the active direct child');
select is(public.mizan_central_admin_activity('00000000-0000-4000-8000-000000008407')->'audit','[]'::jsonb,'outside project activity is hidden');
select is((select count(*) from public.mizan_central_supervisory_report('2025-01-01','2025-02-01','00000000-0000-4000-8000-000000008407')),0::bigint,'explicit outside scope returns no row');
select is((select r->>'billed_consumption_m3' from public.mizan_central_supervisory_report('2025-01-01','2025-02-01') r),null,'absent billed consumption is unknown');
select is((select r#>>'{operation,maintenance_cost}' from public.mizan_central_supervisory_report('2025-01-01','2025-02-01') r),null,'absent maintenance cost evidence does not become zero');
select throws_ok($q$select public.mizan_provision_taiz_subtenant('X',null,'X',null,'Asia/Aden',null,null,null,null,0,5,null,null,null,'[]')$q$,'22023','TAIZ_DISTRICT_REQUIRED','district is required');
select throws_ok($q$select public.mizan_provision_taiz_subtenant('X',null,'X',null,'Asia/Aden',null,null,null,null,0,0,null,null,null,'[]')$q$,'22023','DESIGN_CAPACITY_REQUIRED','design capacity must be positive');
select lives_ok($q$select set_config('wave4.new_project',public.mizan_provision_taiz_subtenant(
  'Wave 4 new tenant',null,'Wave 4 new project','Wave 4 New Water Project','Asia/Aden',null,null,null,null,0,120,null,null,
  (select d.id from public.districts d join public.regions r on r.id=d.region_id where d.name_ar='المسراخ'
    and (r.code='TAIZ' or r.name_ar in ('تعز','محافظة تعز')) order by d.id limit 1),
  (select jsonb_agg(jsonb_build_object('role',role,'full_name',role,'email','wave4-'||role||'@test.invalid'))
   from unnest(array['project_manager','meter_reader','collection_officer','operations_maintenance']) role)
)->>'project_id',true)$q$,'valid Taiz provisioning succeeds');
select is((select p.design_capacity from public.projects p where p.id=current_setting('wave4.new_project')::uuid),
  120::numeric,'provisioning keeps the engineering design capacity');
select is((select d.name_ar from public.projects p join public.districts d on d.id=p.district_id
  where p.id=current_setting('wave4.new_project')::uuid),'المسراخ','provisioning persists the district FK');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008405',true);
select throws_ok($q$select public.mizan_central_supervisory_report('2025-01-01','2025-02-01')$q$,'42501','SUPERVISORY_REPORT_FORBIDDEN','operations cannot call central reports');
select throws_ok($q$select public.mizan_central_admin_activity()$q$,'42501','CENTRAL_ACTIVITY_FORBIDDEN','operations cannot call administrative activity');
select ok(not (public.mizan_operations_dashboard('00000000-0000-4000-8000-000000008403','2025-01-01','2025-02-01') ? 'period_new_invoiced_amount'),'technical RPC excludes billing');
select throws_ok($q$select public.mizan_operations_dashboard('00000000-0000-4000-8000-000000008407','2025-01-01','2025-02-01')$q$,'P0001','REPORT_PROJECT_FORBIDDEN','technical RPC rejects another tenant');
select * from finish();
rollback;
