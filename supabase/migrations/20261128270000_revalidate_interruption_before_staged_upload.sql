-- Revalidate live interruption and meter state at the Storage INSERT policy boundary.
-- Intent rows intentionally have no operational foreign keys; this closes the upload-after-delete gap.

create or replace function private.mizan_interruption_evidence_upload_allowed(p_object_name text)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    join public.service_interruptions s
      on s.id = i.interruption_id
     and s.project_id = i.project_id
    join public.water_production_meters m
      on m.id = i.production_meter_id
     and m.project_id = i.project_id
     and m.status = 'active'
    where i.object_path = p_object_name
      and i.actor_user_id = auth.uid()
      and i.status = 'uploading'
      and (i.expires_at is null or i.expires_at > now())
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_has_permission('water.production.capture')
      and s.status not in ('restored','closed')
      and (
        (i.evidence_phase = 'stop' and s.stop_reading_id is null)
        or
        (i.evidence_phase = 'restart' and s.stop_reading_id is not null and s.restart_reading_id is null)
      )
      and (s.production_meter_id is null or s.production_meter_id = i.production_meter_id)
  );
$function$;

revoke all on function private.mizan_interruption_evidence_upload_allowed(text) from public,anon;
grant execute on function private.mizan_interruption_evidence_upload_allowed(text) to authenticated;
