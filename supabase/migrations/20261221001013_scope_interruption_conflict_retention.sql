-- DEC-RM-10: no extra private grants to application roles.
-- Keep conflict lookup internal; use the existing actor/project/lease-scoped
-- cleanup predicate for Storage. Finalization retains its internal lookup.
CREATE OR REPLACE FUNCTION private.mizan_interruption_evidence_cleanup_allowed(p_object_name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    where i.object_path = p_object_name
      and i.status = 'cleanup_claimed'
      and i.actor_user_id = auth.uid()
      and i.cleanup_claimed_by = auth.uid()
      and i.cleanup_lease_expires_at > now()
      and i.reading_id is null
      and not private.mizan_interruption_identity_conflict_exists(i.object_path)
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_interruption_evidence_object_version_count(i.object_path) = 1
      and not exists (select 1 from public.water_production_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.meter_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.service_interruptions s where s.evidence_url = i.object_path)
  );
$function$;

-- The existing staged-delete guard already requires this predicate. Keep the
-- additional restrictive policy, but delegate to the same scoped boundary.
ALTER POLICY mizan_interruption_identity_conflict_retention ON storage.objects
  USING (bucket_id <> 'meter-readings' OR
    private.mizan_interruption_evidence_cleanup_allowed(name));

REVOKE ALL ON FUNCTION private.mizan_interruption_identity_conflict_exists(text)
  FROM PUBLIC, anon, authenticated, service_role;
