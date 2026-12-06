-- Local rollback reference. Run only after freezing identity writes and reviewing historical duplicates.
BEGIN;
LOCK TABLE auth.users, public.profiles, private.subtenant_user_slots IN SHARE ROW EXCLUSIVE MODE;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM private.subtenant_user_slots GROUP BY tenant_id, role HAVING count(*) > 1)
     OR EXISTS (SELECT 1 FROM private.subtenant_user_slots GROUP BY tenant_id, email HAVING count(*) > 1) THEN
    RAISE EXCEPTION 'ROLLBACK_REQUIRES_SLOT_HISTORY_RECONCILIATION';
  END IF;
END;
$$;

-- Disable the before-user-created hook in Auth configuration before full rollback.
DROP FUNCTION IF EXISTS public.mizan_before_auth_user_created(jsonb);
DROP TRIGGER mizan_auth_email_changed ON auth.users;
DROP TRIGGER mizan_profile_email_changed ON public.profiles;
DROP TRIGGER mizan_slot_email_changed ON private.subtenant_user_slots;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_token text;
  v_token_hash text;
  v_slot record;
begin
  v_token := nullif(NEW.raw_app_meta_data->>'onboarding_token','');

  if v_token is not null then
    v_token_hash := encode(digest(v_token,'sha256'),'hex');

    select s.*
      into v_slot
    from private.subtenant_user_slots s
    where s.token_hash = v_token_hash
      and s.status = 'pending'
      and s.expires_at > now()
    for update;

    if not found then raise exception 'ONBOARDING_TOKEN_INVALID' using errcode='42501'; end if;
    if lower(coalesce(NEW.email,'')) <> lower(v_slot.email) then raise exception 'ONBOARDING_EMAIL_MISMATCH' using errcode='42501'; end if;
    if coalesce(NEW.raw_app_meta_data->>'role','') <> v_slot.role
       or coalesce(NEW.raw_app_meta_data->>'tenant_id','') <> v_slot.tenant_id::text
       or coalesce(NEW.raw_app_meta_data->>'project_id','') <> v_slot.project_id::text
    then raise exception 'ONBOARDING_SCOPE_MISMATCH' using errcode='42501'; end if;

    insert into public.profiles(id,email,full_name,role,project_id,tenant_id,must_change_password)
    values(NEW.id,NEW.email,v_slot.full_name,v_slot.role,v_slot.project_id,v_slot.tenant_id,true)
    on conflict (id) do update set
      email=excluded.email,full_name=excluded.full_name,role=excluded.role,
      project_id=excluded.project_id,tenant_id=excluded.tenant_id,
      must_change_password=true,updated_at=now();

    update private.subtenant_user_slots
    set status='claimed',claimed_user_id=NEW.id,claimed_at=now()
    where id=v_slot.id;
    return NEW;
  end if;

  if coalesce(NEW.raw_app_meta_data->>'role','') in (
    'central_governance','project_manager','meter_reader','collection_officer',
    'tenant_manager','operations_officer','maintenance_officer','technician',
    'data_exception_officer','platform_admin','super_admin','collector','maintenance_tech'
  ) then
    raise exception 'CONTROLLED_ROLE_PROVISIONING_REQUIRED' using errcode='42501';
  end if;

  return NEW;
end
$function$;

create or replace function public.mizan_provision_subtenant(
p_tenant_name_ar text,p_tenant_name_en text default null,p_project_name_ar text default null,p_project_name_en text default null,p_timezone text default 'Asia/Aden',
p_funding_source text default null,p_funding_amount numeric default null,p_funding_currency text default null,p_donor text default null,p_beneficiary_count integer default 0,p_design_capacity numeric default 0,p_operational_capacity numeric default 0,p_address text default null,p_established_date date default null,p_district_id uuid default null,p_users jsonb default '[]'::jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $fn$
declare v_caller_tenant uuid;v_tenant_id uuid;v_project_id uuid;v_user jsonb;v_role text;v_name text;v_email text;v_token text;v_slots jsonb:='[]'::jsonb;
begin
if auth.uid() is null then raise exception 'AUTH_REQUIRED' using errcode='42501';end if;v_caller_tenant:=private.mizan_user_tenant_id();
if private.mizan_user_role()<>'central_governance' or not private.mizan_has_permission('governance.tenant.manage') then raise exception 'SUBTENANT_PROVISION_FORBIDDEN' using errcode='42501';end if;
if not exists(select 1 from public.tenants where id=v_caller_tenant and tenant_type='main_tenant' and status='active') then raise exception 'MAIN_TENANT_REQUIRED' using errcode='42501';end if;
if nullif(trim(p_tenant_name_ar),'') is null or nullif(trim(p_project_name_ar),'') is null then raise exception 'TENANT_AND_PROJECT_NAMES_REQUIRED' using errcode='22023';end if;
if p_funding_amount is not null and p_funding_amount<0 then raise exception 'FUNDING_AMOUNT_INVALID' using errcode='22023';end if;
if coalesce(p_beneficiary_count,0)<0 or coalesce(p_design_capacity,0)<0 or coalesce(p_operational_capacity,0)<0 then raise exception 'PROJECT_NUMERIC_BASELINE_INVALID' using errcode='22023';end if;
if jsonb_typeof(p_users)<>'array' or jsonb_array_length(p_users)<>4 then raise exception 'EXACTLY_FOUR_USERS_REQUIRED' using errcode='22023';end if;
if exists(select 1 from jsonb_array_elements(p_users) u where coalesce(u->>'role','') not in('project_manager','meter_reader','collection_officer','operations_maintenance')) then raise exception 'INVALID_SUBTENANT_ROLE' using errcode='22023';end if;
if (select count(distinct u->>'role') from jsonb_array_elements(p_users) u)<>4 then raise exception 'FOUR_DISTINCT_ROLES_REQUIRED' using errcode='22023';end if;
if (select count(distinct lower(trim(u->>'email'))) from jsonb_array_elements(p_users) u)<>4 then raise exception 'USER_EMAILS_MUST_BE_DISTINCT' using errcode='22023';end if;
if exists(select 1 from public.tenants t where t.parent_tenant_id=v_caller_tenant and lower(trim(t.name_ar))=lower(trim(p_tenant_name_ar)) and t.status<>'archived') then raise exception 'TENANT_NAME_EXISTS' using errcode='23505';end if;
insert into public.tenants(parent_tenant_id,name_ar,name_en,tenant_type,timezone,status) values(v_caller_tenant,trim(p_tenant_name_ar),nullif(trim(p_tenant_name_en),''),'sub_tenant',coalesce(nullif(trim(p_timezone),''),'Asia/Aden'),'active') returning id into v_tenant_id;
insert into public.projects(name_ar,name_en,status,funding_source,funding_amount,funding_currency,donor,beneficiary_count,design_capacity,operational_capacity,address,established_date,district_id,tenant_id)
values(trim(p_project_name_ar),nullif(trim(p_project_name_en),''),'active',nullif(trim(p_funding_source),''),p_funding_amount,nullif(trim(p_funding_currency),''),nullif(trim(p_donor),''),coalesce(p_beneficiary_count,0),coalesce(p_design_capacity,0),coalesce(p_operational_capacity,0),nullif(trim(p_address),''),p_established_date,p_district_id,v_tenant_id) returning id into v_project_id;
for v_user in select value from jsonb_array_elements(p_users) loop
v_role:=trim(v_user->>'role');v_name:=nullif(trim(v_user->>'full_name'),'');v_email:=lower(nullif(trim(v_user->>'email'),''));
if v_name is null or v_email is null then raise exception 'USER_NAME_AND_EMAIL_REQUIRED' using errcode='22023';end if;
v_token:=encode(extensions.gen_random_bytes(32),'hex');
insert into private.subtenant_user_slots(tenant_id,project_id,role,full_name,email,token_hash) values(v_tenant_id,v_project_id,v_role,v_name,v_email,encode(extensions.digest(v_token,'sha256'),'hex'));
v_slots:=v_slots||jsonb_build_array(jsonb_build_object('role',v_role,'full_name',v_name,'email',v_email,'onboarding_token',v_token,'expires_at',now()+interval '72 hours'));
end loop;
insert into public.audit_logs(table_name,record_id,action,user_id,actor_user_id,entity_type,entity_id,new_values,result,reason)
values('tenants',v_tenant_id,'CREATE',auth.uid(),auth.uid(),'tenant',v_tenant_id,jsonb_build_object('parent_tenant_id',v_caller_tenant,'project_id',v_project_id,'tenant_type','sub_tenant','provisioned_roles',jsonb_build_array('project_manager','meter_reader','collection_officer','operations_maintenance')),'accepted','central_governance_provisioned_subtenant');
return jsonb_build_object('tenant_id',v_tenant_id,'project_id',v_project_id,'user_slots',v_slots);
end;$fn$;

create or replace function public.mizan_provision_subtenant(
  p_tenant_name_ar text,
  p_tenant_name_en text default null,
  p_project_name_ar text default null,
  p_project_name_en text default null,
  p_timezone text default 'Asia/Aden',
  p_funding_source text default null,
  p_funding_amount numeric default null,
  p_funding_currency text default null,
  p_users jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_caller_tenant uuid;
  v_tenant_id uuid;
  v_project_id uuid;
  v_user jsonb;
  v_role text;
  v_name text;
  v_email text;
  v_token text;
  v_slots jsonb := '[]'::jsonb;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode='42501';
  end if;

  v_caller_tenant := private.mizan_user_tenant_id();

  if private.mizan_user_role() <> 'central_governance'
     or not private.mizan_has_permission('governance.tenant.manage') then
    raise exception 'SUBTENANT_PROVISION_FORBIDDEN' using errcode='42501';
  end if;

  if not exists (
    select 1 from public.tenants
    where id = v_caller_tenant and tenant_type='main_tenant' and status='active'
  ) then
    raise exception 'MAIN_TENANT_REQUIRED' using errcode='42501';
  end if;

  if nullif(trim(p_tenant_name_ar),'') is null
     or nullif(trim(p_project_name_ar),'') is null then
    raise exception 'TENANT_AND_PROJECT_NAMES_REQUIRED' using errcode='22023';
  end if;

  if p_funding_amount is not null and p_funding_amount < 0 then
    raise exception 'FUNDING_AMOUNT_INVALID' using errcode='22023';
  end if;

  if jsonb_typeof(p_users) <> 'array' or jsonb_array_length(p_users) <> 3 then
    raise exception 'EXACTLY_THREE_USERS_REQUIRED' using errcode='22023';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_users) u
    where coalesce(u->>'role','') not in ('project_manager','meter_reader','collection_officer')
  ) then
    raise exception 'INVALID_SUBTENANT_ROLE' using errcode='22023';
  end if;

  if (
    select count(distinct u->>'role')
    from jsonb_array_elements(p_users) u
  ) <> 3 then
    raise exception 'THREE_DISTINCT_ROLES_REQUIRED' using errcode='22023';
  end if;

  if (
    select count(distinct lower(trim(u->>'email')))
    from jsonb_array_elements(p_users) u
  ) <> 3 then
    raise exception 'USER_EMAILS_MUST_BE_DISTINCT' using errcode='22023';
  end if;

  if exists (
    select 1
    from public.tenants t
    where t.parent_tenant_id=v_caller_tenant
      and lower(trim(t.name_ar))=lower(trim(p_tenant_name_ar))
      and t.status <> 'archived'
  ) then
    raise exception 'TENANT_NAME_EXISTS' using errcode='23505';
  end if;

  insert into public.tenants(parent_tenant_id,name_ar,name_en,tenant_type,timezone,status)
  values (
    v_caller_tenant, trim(p_tenant_name_ar), nullif(trim(p_tenant_name_en),''),
    'sub_tenant', coalesce(nullif(trim(p_timezone),''),'Asia/Aden'), 'active'
  )
  returning id into v_tenant_id;

  insert into public.projects(
    name_ar,name_en,status,funding_source,funding_amount,funding_currency,funding_notes,tenant_id
  )
  values (
    trim(p_project_name_ar), nullif(trim(p_project_name_en),''), 'active',
    nullif(trim(p_funding_source),''), p_funding_amount,
    nullif(trim(p_funding_currency),''), null, v_tenant_id
  )
  returning id into v_project_id;

  for v_user in select value from jsonb_array_elements(p_users)
  loop
    v_role := trim(v_user->>'role');
    v_name := nullif(trim(v_user->>'full_name'),'');
    v_email := lower(nullif(trim(v_user->>'email'),''));

    if v_name is null or v_email is null then
      raise exception 'USER_NAME_AND_EMAIL_REQUIRED' using errcode='22023';
    end if;

    v_token := encode(gen_random_bytes(32), 'hex');

    insert into private.subtenant_user_slots(
      tenant_id,project_id,role,full_name,email,token_hash
    )
    values (
      v_tenant_id,v_project_id,v_role,v_name,v_email,
      encode(digest(v_token,'sha256'),'hex')
    );

    v_slots := v_slots || jsonb_build_array(jsonb_build_object(
      'role', v_role,
      'full_name', v_name,
      'email', v_email,
      'onboarding_token', v_token,
      'expires_at', now() + interval '72 hours'
    ));
  end loop;

  insert into public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,entity_type,entity_id,
    new_values,result,reason
  )
  values(
    'tenants',v_tenant_id,'CREATE',auth.uid(),auth.uid(),'tenant',v_tenant_id,
    jsonb_build_object(
      'parent_tenant_id',v_caller_tenant,
      'project_id',v_project_id,
      'tenant_type','sub_tenant',
      'provisioned_roles',jsonb_build_array('project_manager','meter_reader','collection_officer')
    ),
    'accepted','central_governance_provisioned_subtenant'
  );

  return jsonb_build_object(
    'tenant_id',v_tenant_id,
    'project_id',v_project_id,
    'user_slots',v_slots
  );
end
$function$;

DROP FUNCTION public.mizan_issue_subtenant_user_slot(uuid,text,text,text),
  public.mizan_revoke_subtenant_user_slot(uuid,uuid),
  public.mizan_reissue_subtenant_user_slot(uuid,uuid),
  public.mizan_list_subtenant_user_slots(uuid);
DROP FUNCTION private.mizan_slot_project_scope(uuid), private.mizan_expire_slots(uuid,text,text),
  private.mizan_create_slot(uuid,uuid,text,text,text,uuid),
  private.mizan_slot_email_changed(), private.mizan_profile_email_changed(),
  private.mizan_auth_email_changed(), private.mizan_refresh_email(text,boolean);
DROP INDEX private.mizan_slots_active_role, private.mizan_slots_active_email,
  private.mizan_slot_email_lookup, public.mizan_profile_email_lookup;
ALTER TABLE private.subtenant_user_slots ADD CONSTRAINT subtenant_user_slots_tenant_id_role_key UNIQUE(tenant_id, role),
  ADD CONSTRAINT subtenant_user_slots_tenant_id_email_key UNIQUE(tenant_id,email);
ALTER TABLE private.subtenant_user_slots DROP COLUMN reissued_from;
UPDATE private.subtenant_user_slots s SET status = conflicts.previous_status
FROM private.mizan_email_slot_conflicts conflicts WHERE conflicts.slot_id = s.id AND s.status = 'quarantined';
ALTER TABLE private.subtenant_user_slots DROP CONSTRAINT subtenant_user_slots_status_check;
ALTER TABLE private.subtenant_user_slots ADD CONSTRAINT subtenant_user_slots_status_check
  CHECK (status IN ('pending','claimed','revoked','expired'));
DROP TABLE private.mizan_email_slot_conflicts, private.mizan_email_reservations;
COMMIT;
