-- Restore safe polymorphic dispatch for operational numbering.
-- The previous implementation referenced NEW.code in a compound IF before
-- reaching the service_interruptions branch. PL/pgSQL RECORD fields are table
-- specific; convert NEW to JSONB and populate only the selected known column.

CREATE OR REPLACE FUNCTION public.mizan_assign_operational_number()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_row jsonb;
  v_project_id uuid;
  v_number_column text;
  v_sequence_name text;
  v_prefix text;
  v_existing_number text;
BEGIN
  CASE TG_TABLE_NAME
    WHEN 'wells' THEN
      v_number_column := 'code';
      v_sequence_name := 'well';
      v_prefix := 'WELL-';
    WHEN 'pumps' THEN
      v_number_column := 'code';
      v_sequence_name := 'pump';
      v_prefix := 'PUMP-';
    WHEN 'tanks' THEN
      v_number_column := 'code';
      v_sequence_name := 'tank';
      v_prefix := 'TANK-';
    WHEN 'assets' THEN
      v_number_column := 'asset_code';
      v_sequence_name := 'asset';
      v_prefix := 'AST-';
    WHEN 'customers' THEN
      v_number_column := 'customer_number';
      v_sequence_name := 'customer';
      v_prefix := 'CUS-';
    WHEN 'meters' THEN
      v_number_column := 'meter_number';
      v_sequence_name := 'meter';
      v_prefix := 'MTR-';
    WHEN 'faults' THEN
      v_number_column := 'fault_number';
      v_sequence_name := 'fault';
      v_prefix := 'FLT-';
    WHEN 'maintenance_work_orders' THEN
      v_number_column := 'work_order_number';
      v_sequence_name := 'work_order';
      v_prefix := 'WO-';
    WHEN 'service_interruptions' THEN
      v_number_column := 'interruption_number';
      v_sequence_name := 'interruption';
      v_prefix := 'INT-';
    WHEN 'field_tasks' THEN
      v_number_column := 'task_number';
      v_sequence_name := 'field_task';
      v_prefix := 'TASK-';
    WHEN 'invoices' THEN
      v_number_column := 'invoice_number';
      v_sequence_name := 'invoice';
      v_prefix := 'INV-';
    ELSE
      RAISE EXCEPTION 'Operational numbering is not configured for table %', TG_TABLE_NAME;
  END CASE;

  v_row := to_jsonb(NEW);

  IF NOT (v_row ? 'project_id') OR NOT (v_row ? v_number_column) THEN
    RAISE EXCEPTION
      'Operational numbering contract mismatch for table %: expected project_id and %',
      TG_TABLE_NAME, v_number_column;
  END IF;

  v_project_id := nullif(v_row ->> 'project_id', '')::uuid;
  IF v_project_id IS NULL THEN
    RAISE EXCEPTION 'project_id is required for operational numbering on table %', TG_TABLE_NAME;
  END IF;

  v_existing_number := nullif(btrim(v_row ->> v_number_column), '');
  IF v_existing_number IS NULL THEN
    NEW := jsonb_populate_record(
      NEW,
      jsonb_build_object(
        v_number_column,
        public.mizan_next_project_code(v_project_id, v_sequence_name, v_prefix)
      )
    );
  END IF;

  RETURN NEW;
END;
$$;
