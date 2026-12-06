BEGIN;

-- Serialize changes to email ownership across all three sources.
LOCK TABLE auth.users, public.profiles, private.subtenant_user_slots IN SHARE ROW EXCLUSIVE MODE;

CREATE TABLE private.mizan_email_reservations (
  email_normalized text PRIMARY KEY CHECK (email_normalized <> '' AND email_normalized = lower(trim(email_normalized))),
  slot_id uuid,
  auth_user_id uuid,
  profile_id uuid,
  needs_reconciliation boolean NOT NULL DEFAULT false
);
ALTER TABLE private.mizan_email_reservations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.mizan_email_reservations FROM PUBLIC, anon, authenticated;

CREATE INDEX mizan_profile_email_lookup ON public.profiles (lower(trim(email)));
CREATE INDEX mizan_slot_email_lookup ON private.subtenant_user_slots (lower(trim(email)));

-- The row is also the write lock, including when ownership is being released.
-- A new write version forces concurrent snapshot-isolation writers to retry.
CREATE FUNCTION private.mizan_refresh_email(p_email text, p_backfill boolean DEFAULT false)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_email text := nullif(lower(trim(p_email)), '');
  v_slots uuid[];
  v_users uuid[];
  v_profiles uuid[];
  v_conflict boolean;
BEGIN
  IF v_email IS NULL THEN RETURN; END IF;
  INSERT INTO private.mizan_email_reservations(email_normalized) VALUES (v_email)
  ON CONFLICT (email_normalized) DO UPDATE SET email_normalized = EXCLUDED.email_normalized;

  SELECT array_agg(id ORDER BY id) INTO v_slots FROM private.subtenant_user_slots
    WHERE lower(trim(email)) = v_email AND status IN ('pending', 'claimed');
  SELECT array_agg(id ORDER BY id) INTO v_users FROM auth.users WHERE lower(trim(email)) = v_email;
  SELECT array_agg(id ORDER BY id) INTO v_profiles FROM public.profiles WHERE lower(trim(email)) = v_email;

  v_conflict := EXISTS (
    SELECT 1 FROM private.subtenant_user_slots
    WHERE lower(trim(email)) = v_email AND status = 'quarantined'
  ) OR coalesce(cardinality(v_slots), 0) > 1
    OR coalesce(cardinality(v_users), 0) > 1
    OR coalesce(cardinality(v_profiles), 0) > 1
    OR (v_profiles[1] IS NOT NULL AND v_profiles[1] IS DISTINCT FROM v_users[1])
    OR EXISTS (
      SELECT 1 FROM private.subtenant_user_slots s
      LEFT JOIN public.profiles p ON p.id = v_profiles[1]
      WHERE s.id = v_slots[1] AND (
        (s.status = 'claimed' AND s.claimed_user_id IS DISTINCT FROM v_users[1])
        OR (p.id IS NOT NULL AND (p.tenant_id, p.project_id, p.role) IS DISTINCT FROM (s.tenant_id, s.project_id, s.role))
      )
    );

  IF v_conflict AND NOT p_backfill THEN
    RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;

  IF NOT v_conflict AND v_slots IS NULL AND v_users IS NULL AND v_profiles IS NULL THEN
    DELETE FROM private.mizan_email_reservations WHERE email_normalized = v_email;
  ELSE
    UPDATE private.mizan_email_reservations
    SET slot_id = v_slots[1], auth_user_id = v_users[1], profile_id = v_profiles[1],
        needs_reconciliation = v_conflict
    WHERE email_normalized = v_email;
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION private.mizan_refresh_email(text, boolean) FROM PUBLIC, anon, authenticated;

UPDATE private.subtenant_user_slots SET status = 'expired'
WHERE status = 'pending' AND expires_at <= now();

-- Legacy rows that collide even inside a tenant cannot fit the new normalized
-- index. Preserve their original state separately and block their email and role
-- until an administrator reconciles them.
CREATE TABLE private.mizan_email_slot_conflicts (
  slot_id uuid PRIMARY KEY,
  previous_status text NOT NULL CHECK (previous_status IN ('pending','claimed'))
);
ALTER TABLE private.mizan_email_slot_conflicts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.mizan_email_slot_conflicts FROM PUBLIC, anon, authenticated;
ALTER TABLE private.subtenant_user_slots DROP CONSTRAINT subtenant_user_slots_status_check;
ALTER TABLE private.subtenant_user_slots ADD CONSTRAINT subtenant_user_slots_status_check
  CHECK (status IN ('pending','claimed','revoked','expired','quarantined'));
INSERT INTO private.mizan_email_slot_conflicts(slot_id, previous_status)
SELECT id, status FROM private.subtenant_user_slots s
WHERE status IN ('pending','claimed') AND EXISTS (
  SELECT 1 FROM private.subtenant_user_slots other
  WHERE other.id <> s.id AND other.tenant_id = s.tenant_id
    AND other.status IN ('pending','claimed') AND lower(trim(other.email)) = lower(trim(s.email))
);
UPDATE private.subtenant_user_slots SET status = 'quarantined'
WHERE id IN (SELECT slot_id FROM private.mizan_email_slot_conflicts);

DO $$
DECLARE v_email text;
BEGIN
  FOR v_email IN
    SELECT lower(trim(email)) FROM auth.users
    UNION SELECT lower(trim(email)) FROM public.profiles
    UNION SELECT lower(trim(email)) FROM private.subtenant_user_slots WHERE status IN ('pending', 'claimed', 'quarantined')
  LOOP
    PERFORM private.mizan_refresh_email(v_email, true);
  END LOOP;
END;
$$;

CREATE UNIQUE INDEX mizan_slots_active_role ON private.subtenant_user_slots(tenant_id, role)
WHERE status IN ('pending', 'claimed');
CREATE UNIQUE INDEX mizan_slots_active_email ON private.subtenant_user_slots(tenant_id, lower(trim(email)))
WHERE status IN ('pending', 'claimed');
ALTER TABLE private.subtenant_user_slots
  DROP CONSTRAINT subtenant_user_slots_tenant_id_role_key,
  DROP CONSTRAINT subtenant_user_slots_tenant_id_email_key;

ALTER TABLE private.subtenant_user_slots ADD COLUMN reissued_from uuid
  REFERENCES private.subtenant_user_slots(id) ON DELETE SET NULL;

CREATE FUNCTION private.mizan_slot_email_changed()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.mizan_refresh_email(OLD.email, true);
    RETURN OLD;
  END IF;
  IF TG_OP = 'UPDATE' AND NEW.email IS DISTINCT FROM OLD.email THEN
    RAISE EXCEPTION 'SLOT_EMAIL_IMMUTABLE' USING ERRCODE = '42501';
  END IF;
  PERFORM private.mizan_refresh_email(NEW.email, NEW.status IN ('expired', 'revoked'));
  IF TG_OP = 'INSERT' AND NEW.status = 'pending' AND EXISTS (
    SELECT 1 FROM private.mizan_email_reservations r
    WHERE r.email_normalized = lower(trim(NEW.email)) AND r.auth_user_id IS NOT NULL
      AND (r.profile_id IS NOT NULL OR NOT EXISTS (
        SELECT 1 FROM private.subtenant_user_slots prev
        WHERE prev.id = NEW.reissued_from AND prev.status IN ('revoked', 'expired')
          AND (prev.tenant_id, prev.project_id, prev.role, lower(trim(prev.email))) =
              (NEW.tenant_id, NEW.project_id, NEW.role, lower(trim(NEW.email)))
      ))
  ) THEN
    RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER mizan_slot_email_changed AFTER INSERT OR UPDATE OF status, email, claimed_user_id OR DELETE
ON private.subtenant_user_slots FOR EACH ROW EXECUTE FUNCTION private.mizan_slot_email_changed();

CREATE FUNCTION private.mizan_profile_email_changed()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.mizan_refresh_email(OLD.email, true);
    RETURN OLD;
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF NEW.email IS DISTINCT FROM OLD.email THEN
      RAISE EXCEPTION 'PROFILE_EMAIL_IMMUTABLE' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;
  PERFORM private.mizan_refresh_email(NEW.email);
  RETURN NEW;
END;
$$;
CREATE TRIGGER mizan_profile_email_changed AFTER INSERT OR UPDATE OR DELETE
ON public.profiles FOR EACH ROW EXECUTE FUNCTION private.mizan_profile_email_changed();

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_slot uuid;
BEGIN
  IF NEW.raw_app_meta_data ? 'onboarding_token' OR coalesce(NEW.raw_app_meta_data->>'role','') IN (
    'central_governance','project_manager','meter_reader','collection_officer','operations_maintenance',
    'tenant_manager','operations_officer','maintenance_officer','technician','data_exception_officer',
    'platform_admin','super_admin','collector','maintenance_tech'
  ) THEN
    RAISE EXCEPTION 'CONTROLLED_ROLE_PROVISIONING_REQUIRED' USING ERRCODE = '42501';
  END IF;
  PERFORM private.mizan_refresh_email(NEW.email);
  SELECT slot_id INTO v_slot FROM private.mizan_email_reservations
    WHERE email_normalized = lower(trim(NEW.email));
  IF (NEW.raw_user_meta_data ? 'onboarding_token' OR v_slot IS NOT NULL) AND NOT EXISTS (
    SELECT 1 FROM private.subtenant_user_slots
    WHERE id = v_slot AND status = 'pending' AND expires_at > now()
      AND token_hash = encode(extensions.digest(trim(NEW.raw_user_meta_data->>'onboarding_token'), 'sha256'), 'hex')
  ) THEN
    RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION private.mizan_auth_email_changed()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_old text := nullif(lower(trim(OLD.email)), '');
  v_new text;
  v_key text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.mizan_refresh_email(OLD.email, true);
    RETURN OLD;
  END IF;
  IF (NEW.email, NEW.email_change) IS NOT DISTINCT FROM (OLD.email, OLD.email_change) THEN RETURN NEW; END IF;
  v_new := nullif(lower(trim(NEW.email)), '');

  -- Lock both keys in a stable order before testing whether the identity is managed.
  FOR v_key IN SELECT DISTINCT email FROM unnest(ARRAY[v_old, v_new]) AS keys(email)
      WHERE email IS NOT NULL ORDER BY email
  LOOP
    INSERT INTO private.mizan_email_reservations(email_normalized) VALUES (v_key)
    ON CONFLICT (email_normalized) DO UPDATE SET email_normalized = EXCLUDED.email_normalized;
  END LOOP;

  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = OLD.id) OR EXISTS (
    SELECT 1 FROM private.subtenant_user_slots
    WHERE claimed_user_id = OLD.id OR (lower(trim(email)) = v_old AND status IN ('pending','claimed','quarantined'))
  ) THEN
    RAISE EXCEPTION 'AUTH_EMAIL_IMMUTABLE' USING ERRCODE = '42501';
  END IF;

  IF v_old IS DISTINCT FROM v_new THEN
    PERFORM private.mizan_refresh_email(v_old, true);
    PERFORM private.mizan_refresh_email(v_new);
    IF EXISTS (SELECT 1 FROM private.mizan_email_reservations r
      JOIN private.subtenant_user_slots s ON s.id = r.slot_id
      WHERE r.email_normalized = v_new AND NOT (
        s.status = 'pending' AND s.expires_at > now()
        AND s.token_hash IS NOT DISTINCT FROM encode(extensions.digest(trim(NEW.raw_user_meta_data->>'onboarding_token'), 'sha256'), 'hex')
      )) THEN
      RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER mizan_auth_email_changed AFTER UPDATE OF email, email_change OR DELETE
ON auth.users FOR EACH ROW EXECUTE FUNCTION private.mizan_auth_email_changed();

REVOKE ALL ON FUNCTION private.mizan_slot_email_changed(), private.mizan_profile_email_changed(),
  private.mizan_auth_email_changed() FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.mizan_slot_project_scope(p_project_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_tenant uuid;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_user_role() IS DISTINCT FROM 'central_governance'
     OR NOT coalesce(private.mizan_has_permission('governance.users.manage'), false) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT child.id INTO v_tenant
  FROM public.projects p
  JOIN public.tenants child ON child.id = p.tenant_id
  JOIN public.tenants parent ON parent.id = child.parent_tenant_id
  WHERE p.id = p_project_id AND p.status = 'active'
    AND child.tenant_type = 'sub_tenant' AND child.status = 'active'
    AND parent.id = private.mizan_user_tenant_id()
    AND parent.tenant_type = 'main_tenant' AND parent.status = 'active';
  IF NOT FOUND THEN RAISE EXCEPTION 'FORBIDDEN_PROJECT_SCOPE' USING ERRCODE = '42501'; END IF;
  RETURN v_tenant;
END;
$$;

CREATE FUNCTION private.mizan_expire_slots(p_tenant uuid, p_role text, p_email text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_slot uuid;
BEGIN
  FOR v_slot IN
    SELECT id FROM private.subtenant_user_slots
    WHERE status = 'pending' AND expires_at <= now()
      AND ((tenant_id = p_tenant AND role = p_role) OR lower(trim(email)) = p_email)
    ORDER BY id FOR UPDATE
  LOOP
    UPDATE private.subtenant_user_slots SET status = 'expired' WHERE id = v_slot;
  END LOOP;
END;
$$;

CREATE FUNCTION private.mizan_create_slot(
  p_tenant uuid, p_project uuid, p_role text, p_full_name text, p_email text, p_previous uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_slot private.subtenant_user_slots;
  v_token text := encode(extensions.gen_random_bytes(32), 'hex');
  v_email text := nullif(lower(trim(p_email)), '');
  v_name text := nullif(trim(p_full_name), '');
  v_constraint text;
BEGIN
  IF p_role IS NULL OR p_role NOT IN ('project_manager','meter_reader','collection_officer','operations_maintenance')
     OR v_name IS NULL OR v_email IS NULL THEN
    RAISE EXCEPTION 'INVALID_SLOT_INPUT' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles WHERE tenant_id = p_tenant AND role = p_role)
     OR EXISTS (SELECT 1 FROM private.subtenant_user_slots
        WHERE tenant_id = p_tenant AND role = p_role AND status IN ('pending', 'claimed', 'quarantined')) THEN
    RAISE EXCEPTION 'SLOT_ROLE_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;
  INSERT INTO private.subtenant_user_slots(tenant_id, project_id, role, full_name, email, token_hash, reissued_from)
    VALUES(p_tenant, p_project, p_role, v_name, v_email,
      encode(extensions.digest(v_token, 'sha256'), 'hex'), p_previous)
    RETURNING * INTO v_slot;
  INSERT INTO public.audit_logs(table_name, record_id, action, user_id, actor_user_id, entity_type,
    entity_id, project_id, result, reason)
  VALUES ('subtenant_user_slots', v_slot.id, 'CREATE', auth.uid(), auth.uid(), 'onboarding_slot',
    v_slot.id, p_project, 'accepted',
    CASE WHEN p_previous IS NULL THEN 'subtenant_slot_issued' ELSE 'subtenant_slot_reissued' END);
  RETURN jsonb_build_object('id', v_slot.id, 'role', v_slot.role, 'email', v_slot.email,
    'full_name', v_slot.full_name, 'expires_at', v_slot.expires_at, 'onboarding_token', v_token);
EXCEPTION WHEN unique_violation THEN
  GET STACKED DIAGNOSTICS v_constraint = CONSTRAINT_NAME;
  IF v_constraint = 'mizan_slots_active_email' THEN
    RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
  ELSIF v_constraint = 'mizan_slots_active_role' THEN
    RAISE EXCEPTION 'SLOT_ROLE_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;
  RAISE;
END;
$$;

CREATE FUNCTION public.mizan_issue_subtenant_user_slot(
  p_project_id uuid, p_role text, p_full_name text, p_email text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_tenant uuid := private.mizan_slot_project_scope(p_project_id);
BEGIN
  PERFORM private.mizan_expire_slots(v_tenant, p_role, lower(trim(p_email)));
  RETURN private.mizan_create_slot(v_tenant, p_project_id, p_role, p_full_name, p_email, NULL);
END;
$$;

CREATE FUNCTION public.mizan_revoke_subtenant_user_slot(p_project_id uuid, p_slot_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_tenant uuid := private.mizan_slot_project_scope(p_project_id);
DECLARE v_slot private.subtenant_user_slots;
BEGIN
  SELECT * INTO v_slot FROM private.subtenant_user_slots
  WHERE id = p_slot_id AND project_id = p_project_id AND tenant_id = v_tenant FOR UPDATE;
  IF NOT FOUND OR v_slot.status IN ('claimed','quarantined') THEN
    RAISE EXCEPTION 'SLOT_NOT_REVOCABLE' USING ERRCODE = '42501';
  END IF;
  IF v_slot.status = 'pending' THEN
    UPDATE private.subtenant_user_slots
    SET status = CASE WHEN expires_at <= now() THEN 'expired' ELSE 'revoked' END
    WHERE id = v_slot.id RETURNING * INTO v_slot;
    INSERT INTO public.audit_logs(table_name, record_id, action, user_id, actor_user_id, entity_type,
      entity_id, project_id, result, reason)
    VALUES ('subtenant_user_slots', v_slot.id, 'UPDATE', auth.uid(), auth.uid(), 'onboarding_slot',
      v_slot.id, p_project_id, 'accepted', 'subtenant_slot_closed');
  END IF;
  RETURN jsonb_build_object('id', v_slot.id, 'status', v_slot.status);
END;
$$;

CREATE FUNCTION public.mizan_reissue_subtenant_user_slot(p_project_id uuid, p_slot_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_tenant uuid := private.mizan_slot_project_scope(p_project_id);
DECLARE v_slot private.subtenant_user_slots;
BEGIN
  SELECT * INTO v_slot FROM private.subtenant_user_slots
  WHERE id = p_slot_id AND project_id = p_project_id AND tenant_id = v_tenant FOR UPDATE;
  IF NOT FOUND OR v_slot.status IN ('claimed','quarantined') OR EXISTS (
    SELECT 1 FROM private.subtenant_user_slots WHERE reissued_from = v_slot.id
  ) THEN
    RAISE EXCEPTION 'SLOT_NOT_REISSUABLE' USING ERRCODE = '42501';
  END IF;
  IF v_slot.status = 'pending' THEN
    PERFORM public.mizan_revoke_subtenant_user_slot(p_project_id, p_slot_id);
  END IF;
  PERFORM private.mizan_expire_slots(v_tenant, v_slot.role, lower(trim(v_slot.email)));
  RETURN private.mizan_create_slot(v_tenant, p_project_id, v_slot.role, v_slot.full_name, v_slot.email, v_slot.id);
END;
$$;

CREATE FUNCTION public.mizan_list_subtenant_user_slots(p_project_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_tenant uuid := private.mizan_slot_project_scope(p_project_id);
BEGIN
  RETURN coalesce((
    SELECT jsonb_agg(to_jsonb(slot) ORDER BY slot.role)
    FROM (
      SELECT DISTINCT ON (s.role) s.id, s.role, s.full_name, s.email, s.expires_at,
        CASE WHEN s.status = 'pending' AND s.expires_at <= now() THEN 'expired' ELSE s.status END AS status
      FROM private.subtenant_user_slots s
      WHERE s.project_id = p_project_id AND s.tenant_id = v_tenant
      ORDER BY s.role, (s.status IN ('pending','claimed','quarantined')) DESC, s.created_at DESC, s.id
    ) slot
  ), '[]'::jsonb);
END;
$$;

REVOKE ALL ON FUNCTION private.mizan_slot_project_scope(uuid), private.mizan_expire_slots(uuid,text,text),
  private.mizan_create_slot(uuid,uuid,text,text,text,uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mizan_issue_subtenant_user_slot(uuid,text,text,text),
  public.mizan_revoke_subtenant_user_slot(uuid,uuid), public.mizan_reissue_subtenant_user_slot(uuid,uuid),
  public.mizan_list_subtenant_user_slots(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mizan_issue_subtenant_user_slot(uuid,text,text,text),
  public.mizan_revoke_subtenant_user_slot(uuid,uuid), public.mizan_reissue_subtenant_user_slot(uuid,uuid),
  public.mizan_list_subtenant_user_slots(uuid) TO authenticated;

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
-- Expire old rows before acquiring new reservation locks.
for v_email in select lower(trim(value->>'email')) from jsonb_array_elements(p_users) order by 1 loop
  perform private.mizan_expire_slots(v_tenant_id, null, v_email);
end loop;
for v_user in select value from jsonb_array_elements(p_users) order by lower(trim(value->>'email')) loop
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

-- Route the supported legacy signature through the same four-user transaction.
CREATE OR REPLACE FUNCTION public.mizan_provision_subtenant(
  p_tenant_name_ar text, p_tenant_name_en text DEFAULT NULL,
  p_project_name_ar text DEFAULT NULL, p_project_name_en text DEFAULT NULL,
  p_timezone text DEFAULT 'Asia/Aden', p_funding_source text DEFAULT NULL,
  p_funding_amount numeric DEFAULT NULL, p_funding_currency text DEFAULT NULL,
  p_users jsonb DEFAULT '[]'::jsonb
) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
  SELECT public.mizan_provision_subtenant(p_tenant_name_ar, p_tenant_name_en,
    p_project_name_ar, p_project_name_en, p_timezone, p_funding_source, p_funding_amount,
    p_funding_currency, NULL, 0, 0, 0, NULL, NULL, NULL, p_users);
$$;

COMMIT;
