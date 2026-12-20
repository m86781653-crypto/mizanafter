-- P0-07. Only invalidate a dashboard. Keep business rows out of the publication
-- and re-read each panel through its ordinary project and role checks.
BEGIN;

CREATE POLICY mizan_read_dashboard_signals ON realtime.messages
FOR SELECT TO authenticated USING (
  extension = 'broadcast'
  AND topic = (SELECT realtime.topic())
  AND (SELECT auth.uid()) IS NOT NULL
  AND (SELECT private.mizan_user_role()) IN (
    'project_manager', 'central_governance', 'tenant_manager', 'operations_officer',
    'operations_maintenance', 'maintenance_officer', 'technician', 'data_exception_officer', 'viewer'
  )
  AND EXISTS (
    SELECT 1 FROM public.projects AS p
    WHERE 'mizan-dashboard:' || p.id::text = realtime.messages.topic
      AND private.mizan_can_access_project(p.id)
  )
);

CREATE FUNCTION private.mizan_signal_dashboard_change()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  -- A reassignment invalidates both views without revealing the destination.
  IF TG_OP = 'DELETE' OR (TG_OP = 'UPDATE' AND OLD.project_id IS DISTINCT FROM NEW.project_id) THEN
    IF OLD.project_id IS NOT NULL THEN
      PERFORM realtime.send('{}'::jsonb, 'dashboard-changed', 'mizan-dashboard:' || OLD.project_id::text, true);
    END IF;
  END IF;
  IF TG_OP <> 'DELETE' AND NEW.project_id IS NOT NULL THEN
    PERFORM realtime.send('{}'::jsonb, 'dashboard-changed', 'mizan-dashboard:' || NEW.project_id::text, true);
  END IF;
  RETURN NULL; -- AFTER trigger
END;
$function$;

REVOKE ALL ON FUNCTION private.mizan_signal_dashboard_change()
  FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER mizan_dashboard_customers
AFTER INSERT OR UPDATE OR DELETE ON public.customers
FOR EACH ROW EXECUTE FUNCTION private.mizan_signal_dashboard_change();

CREATE TRIGGER mizan_dashboard_faults
AFTER INSERT OR UPDATE OR DELETE ON public.faults
FOR EACH ROW EXECUTE FUNCTION private.mizan_signal_dashboard_change();

CREATE TRIGGER mizan_dashboard_maintenance_work_orders
AFTER INSERT OR UPDATE OR DELETE ON public.maintenance_work_orders
FOR EACH ROW EXECUTE FUNCTION private.mizan_signal_dashboard_change();

COMMIT;
