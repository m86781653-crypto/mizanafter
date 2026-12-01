-- Recheck persistent references at the Storage DELETE policy boundary.
-- A claim alone is insufficient: a reference appearing after claim must still block deletion.

create or replace function private.mizan_interruption_evidence_cleanup_allowed(p_object_name text)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    where i.object_path = p_object_name
      and i.status = 'cleanup_claimed'
      and i.cleanup_claimed_by = auth.uid()
      and i.cleanup_lease_expires_at > now()
      and i.reading_id is null
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and not exists (
        select 1 from public.water_production_readings r where r.image_url = i.object_path
      )
      and not exists (
        select 1 from public.meter_readings r where r.image_url = i.object_path
      )
      and not exists (
        select 1 from public.service_interruptions s where s.evidence_url = i.object_path
      )
  );
$function$;

revoke all on function private.mizan_interruption_evidence_cleanup_allowed(text) from public,anon;
grant execute on function private.mizan_interruption_evidence_cleanup_allowed(text) to authenticated;
