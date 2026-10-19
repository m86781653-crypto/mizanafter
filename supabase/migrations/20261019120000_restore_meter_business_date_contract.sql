-- Restore meter-reading fields that exist in production and are required by the canonical MRX RPC.
-- Production inspection found these fields/triggers/indexes absent from the repository's clean chain.
ALTER TABLE public.meter_readings
  ADD COLUMN IF NOT EXISTS business_date date,
  ADD COLUMN IF NOT EXISTS ai_detected_meter_number text;

CREATE OR REPLACE FUNCTION public.set_meter_reading_business_date()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_timezone text;
BEGIN
  SELECT COALESCE(t.timezone, 'Asia/Aden')
    INTO v_timezone
  FROM public.projects AS p
  LEFT JOIN public.tenants AS t ON t.id = p.tenant_id
  WHERE p.id = NEW.project_id;

  NEW.business_date :=
    (COALESCE(NEW.reading_date, now()) AT TIME ZONE COALESCE(v_timezone, 'Asia/Aden'))::date;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_meter_reading_business_date ON public.meter_readings;
CREATE TRIGGER trg_meter_reading_business_date
BEFORE INSERT OR UPDATE OF reading_date, project_id
ON public.meter_readings
FOR EACH ROW
EXECUTE FUNCTION public.set_meter_reading_business_date();

UPDATE public.meter_readings AS mr
SET business_date =
  (COALESCE(mr.reading_date, now()) AT TIME ZONE COALESCE(t.timezone, 'Asia/Aden'))::date
FROM public.projects AS p
LEFT JOIN public.tenants AS t ON t.id = p.tenant_id
WHERE p.id = mr.project_id
  AND mr.business_date IS DISTINCT FROM
      (COALESCE(mr.reading_date, now()) AT TIME ZONE COALESCE(t.timezone, 'Asia/Aden'))::date;

CREATE UNIQUE INDEX IF NOT EXISTS ux_meter_readings_meter_business_day
ON public.meter_readings (meter_id, business_date)
WHERE status NOT IN ('exception', 'void');

REVOKE ALL ON FUNCTION public.set_meter_reading_business_date() FROM PUBLIC, anon, authenticated;
