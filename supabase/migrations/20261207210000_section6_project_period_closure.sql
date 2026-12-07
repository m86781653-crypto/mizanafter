BEGIN;

CREATE TABLE private.mizan_project_period_closures (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  period_start date NOT NULL,
  period_end date NOT NULL,
  timezone text NOT NULL DEFAULT 'Asia/Aden' CHECK (timezone = 'Asia/Aden'),
  closed_at timestamptz NOT NULL,
  closed_by uuid NOT NULL,
  previous_closure_id uuid,
  snapshot_version integer NOT NULL DEFAULT 1 CHECK (snapshot_version > 0),
  opening_source jsonb NOT NULL,
  closing_result jsonb NOT NULL,
  carry_forward jsonb NOT NULL,
  CHECK (period_start < period_end AND isfinite(period_start) AND isfinite(period_end)),
  UNIQUE (project_id, period_start),
  UNIQUE (project_id, period_end),
  UNIQUE (project_id, id),
  UNIQUE (project_id, previous_closure_id),
  FOREIGN KEY (project_id, previous_closure_id)
    REFERENCES private.mizan_project_period_closures(project_id, id) ON DELETE RESTRICT
);

ALTER TABLE private.mizan_project_period_closures ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.mizan_project_period_closures FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.mizan_reject_period_closure_mutation()
RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog, public AS $$
BEGIN
  RAISE EXCEPTION 'PERIOD_CLOSURE_IMMUTABLE' USING ERRCODE = '55000';
END;
$$;
REVOKE ALL ON FUNCTION private.mizan_reject_period_closure_mutation() FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER mizan_period_closure_immutable
BEFORE UPDATE OR DELETE OR TRUNCATE ON private.mizan_project_period_closures
FOR EACH STATEMENT EXECUTE FUNCTION private.mizan_reject_period_closure_mutation();

CREATE FUNCTION public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE
  actor uuid := auth.uid();
  previous private.mizan_project_period_closures%ROWTYPE;
  closure private.mizan_project_period_closures%ROWTYPE;
  starts_at timestamptz;
  ends_at timestamptz;
  observed_at timestamptz;
  result jsonb;
  continuing jsonb;
BEGIN
  IF actor IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501';
  END IF;
  IF p_project_id IS NULL OR private.mizan_user_role() IS DISTINCT FROM 'project_manager'
    OR private.mizan_can_write_project(p_project_id, 'mizan_project_period_closures', 'insert') IS NOT TRUE
    OR NOT EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.tenants t ON t.id = p.tenant_id AND t.status = 'active'
      JOIN public.profiles u ON u.id = actor AND u.project_id = p.id AND u.tenant_id = p.tenant_id
      WHERE p.id = p_project_id AND p.status = 'active'
    )
  THEN RAISE EXCEPTION 'PERIOD_CLOSURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  IF p_period_start IS NULL OR p_period_end IS NULL OR NOT isfinite(p_period_start)
    OR NOT isfinite(p_period_end) OR p_period_end <= p_period_start
  THEN RAISE EXCEPTION 'PERIOD_RANGE_INVALID' USING ERRCODE = '22023'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('mizan.period-closure:' || p_project_id::text, 0));
  SELECT * INTO closure FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id AND period_start = p_period_start AND period_end = p_period_end;
  IF FOUND THEN RETURN to_jsonb(closure); END IF;

  SELECT * INTO previous FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id ORDER BY period_end DESC LIMIT 1;
  IF previous.id IS NOT NULL AND p_period_start < previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_OVERLAP' USING ERRCODE = '22023';
  END IF;
  IF previous.id IS NOT NULL AND p_period_start > previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_GAP' USING ERRCODE = '22023';
  END IF;

  starts_at := p_period_start::timestamp AT TIME ZONE 'Asia/Aden';
  ends_at := p_period_end::timestamp AT TIME ZONE 'Asia/Aden';
  IF ends_at > clock_timestamp() THEN
    RAISE EXCEPTION 'PERIOD_NOT_ENDED' USING ERRCODE = '22023';
  END IF;

  -- One statement observes all sources under the same MVCC snapshot. Flows
  -- use the business-date window; continuing state is observed at closure.
  WITH latest_open_invoice AS (
    SELECT DISTINCT ON (i.customer_id) i.customer_id, i.id AS source_invoice_id, i.balance
    FROM public.invoices i
    WHERE i.project_id = p_project_id AND i.status <> 'paid' AND i.balance > 0
    ORDER BY i.customer_id, i.issue_date DESC NULLS LAST, i.created_at DESC NULLS LAST, i.id DESC
  )
  SELECT clock_timestamp(), jsonb_build_object(
    'starts_at', starts_at, 'ends_at', ends_at,
    'production_m3', (SELECT sum(c.production_m3) FROM public.pump_operation_cycles c
      WHERE c.project_id = p_project_id AND c.status = 'completed' AND c.stopped_at >= starts_at AND c.stopped_at < ends_at),
    'recorded_consumption_m3', (SELECT sum(r.consumption) FROM public.meter_readings r
      WHERE r.project_id = p_project_id AND r.reading_date >= starts_at AND r.reading_date < ends_at
        AND r.quality_review_status IN ('not_required','confirmed','accepted','approved')),
    'invoice_count', (SELECT count(*) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'invoiced_amount', (SELECT coalesce(sum(i.grand_total), 0) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'approved_collected_amount', (SELECT coalesce(sum(p.amount), 0) FROM public.payments p WHERE p.project_id = p_project_id
      AND p.approval_status = 'approved' AND p.payment_date >= starts_at AND p.payment_date < ends_at),
    'outstanding_amount', (SELECT coalesce(sum(i.balance), 0) FROM latest_open_invoice i),
    'fault_count', (SELECT count(*) FROM public.faults f WHERE f.project_id = p_project_id
      AND f.reported_at >= starts_at AND f.reported_at < ends_at),
    'service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.started_at >= starts_at AND s.started_at < ends_at),
    'open_service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.status NOT IN ('restored','closed')),
    'maintenance_created_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.created_at >= starts_at AND w.created_at < ends_at),
    'maintenance_closed_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.closed_at >= starts_at AND w.closed_at < ends_at)
  ), jsonb_build_object(
    'work_orders', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_work_order_id',w.id,'status',w.status,'fault_id',w.fault_id) ORDER BY w.id)
      FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id AND w.status NOT IN ('closed','cancelled')), '[]'::jsonb),
    'interruptions', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_interruption_id',s.id,'status',s.status,'started_at',s.started_at) ORDER BY s.id)
      FROM public.service_interruptions s WHERE s.project_id = p_project_id AND s.status NOT IN ('restored','closed')), '[]'::jsonb),
    'pump_cycles', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_cycle_id',c.id,'pump_id',c.pump_id,
        'start_reading_id',r.id,'start_reading',r.reading_value,'started_at',c.started_at) ORDER BY c.id)
      FROM public.pump_operation_cycles c JOIN public.water_production_readings r ON r.id = c.start_reading_id AND r.project_id = c.project_id
      WHERE c.project_id = p_project_id AND c.status = 'running'), '[]'::jsonb),
    'receivables', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.customer_id) FROM latest_open_invoice i), '[]'::jsonb)
  ) INTO observed_at, result, continuing;

  INSERT INTO private.mizan_project_period_closures (
    project_id, period_start, period_end, closed_at, closed_by, previous_closure_id, opening_source, closing_result, carry_forward
  ) VALUES (
    p_project_id, p_period_start, p_period_end, observed_at, actor, previous.id,
    CASE WHEN previous.id IS NULL THEN jsonb_build_object('kind','initial_project_period','project_id',p_project_id,'period_start',p_period_start)
      ELSE jsonb_build_object('kind','previous_closure','previous_closure_id',previous.id) END,
    result, continuing
  ) RETURNING * INTO closure;

  PERFORM private.mizan_write_audit(p_project_id, 'PROJECT_PERIOD_CLOSED', 'mizan_project_period_closures', closure.id,
    NULL, jsonb_build_object('period_start',p_period_start,'period_end',p_period_end,'previous_closure_id',previous.id), NULL, 'success');
  RETURN to_jsonb(closure);
END;
$$;

CREATE FUNCTION public.mizan_get_project_period_closure(p_project_id uuid, p_period_start date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE
  closure private.mizan_project_period_closures%ROWTYPE;
  previous private.mizan_project_period_closures%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE
    OR private.mizan_has_permission('project.read') IS NOT TRUE
  THEN RAISE EXCEPTION 'PERIOD_READ_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  SELECT * INTO closure FROM private.mizan_project_period_closures
    WHERE project_id = p_project_id AND period_start = p_period_start;
  SELECT * INTO previous FROM private.mizan_project_period_closures
    WHERE project_id = p_project_id AND period_end = p_period_start;

  RETURN jsonb_build_object(
    'closure', CASE WHEN closure.id IS NOT NULL THEN to_jsonb(closure) END,
    'opening', CASE WHEN previous.id IS NOT NULL THEN jsonb_build_object(
      'previous_closure_id', previous.id, 'period_start', p_period_start, 'state', previous.carry_forward) END
  );
END;
$$;

REVOKE ALL ON FUNCTION public.mizan_close_project_period(uuid,date,date) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.mizan_get_project_period_closure(uuid,date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_close_project_period(uuid,date,date) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mizan_get_project_period_closure(uuid,date) TO authenticated;

COMMIT;
