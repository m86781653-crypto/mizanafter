-- A3 RLS authorization behavior fixture.
-- Synthetic identities and rows only; apply only to ephemeral local Supabase CI.
-- No service-role token is used as an authorization identity.

DO $fixture$
DECLARE
  v_password CONSTANT text := 'A3IsolatedOnly#Run463165#2026';
  v_user record;
  v_hash text;
BEGIN
  FOR v_user IN
    SELECT * FROM (VALUES
      ('00000000-0000-4000-8000-000000000929'::uuid,'a3-project-manager@test.invalid','project_manager','A3 Project Manager'),
      ('00000000-0000-4000-8000-000000000930'::uuid,'a3-collector@test.invalid','collection_officer','A3 Collection Officer')
    ) AS seed(id,email,role,full_name)
  LOOP
    v_hash := extensions.crypt(v_password, extensions.gen_salt('bf', 10));
    IF v_hash IS NULL OR v_hash <> extensions.crypt(v_password, v_hash) THEN
      RAISE EXCEPTION 'A3 authorization fixture password hash self-verification failed';
    END IF;

    INSERT INTO auth.users(
      id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
      confirmation_token,recovery_token,email_change,email_change_token_new,
      email_change_token_current,phone_change,phone_change_token,reauthentication_token,
      raw_app_meta_data,raw_user_meta_data,created_at,updated_at
    ) VALUES (
      v_user.id,'00000000-0000-0000-0000-000000000000',
      'authenticated','authenticated',v_user.email,v_hash,now(),
      '','','','','','','','',
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('full_name',v_user.full_name,'must_change_password',false),
      now(),now()
    )
    ON CONFLICT (id) DO UPDATE SET
      email=excluded.email,
      encrypted_password=excluded.encrypted_password,
      email_confirmed_at=excluded.email_confirmed_at,
      raw_app_meta_data=excluded.raw_app_meta_data,
      raw_user_meta_data=excluded.raw_user_meta_data,
      updated_at=now();

    INSERT INTO auth.identities(provider_id,user_id,identity_data,provider,created_at,updated_at)
    VALUES (
      v_user.id::text,v_user.id,
      jsonb_build_object('sub',v_user.id::text,'email',v_user.email,'email_verified',true),
      'email',now(),now()
    )
    ON CONFLICT DO NOTHING;
  END LOOP;
END
$fixture$;

INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password)
VALUES
 ('00000000-0000-4000-8000-000000000929','a3-project-manager@test.invalid','A3 Project Manager','project_manager','00000000-0000-4000-8000-000000000922','00000000-0000-4000-8000-000000000924',false),
 ('00000000-0000-4000-8000-000000000930','a3-collector@test.invalid','A3 Collection Officer','collection_officer','00000000-0000-4000-8000-000000000922','00000000-0000-4000-8000-000000000924',false)
ON CONFLICT (id) DO UPDATE SET
  email=excluded.email,full_name=excluded.full_name,role=excluded.role,
  tenant_id=excluded.tenant_id,project_id=excluded.project_id,must_change_password=false;

INSERT INTO public.customers(id,project_id,customer_number,name_ar,status)
VALUES
 ('00000000-0000-4000-8000-000000000940','00000000-0000-4000-8000-000000000924','A3-DELETE-CUSTOMER','A3 Delete Customer','active'),
 ('00000000-0000-4000-8000-000000000942','00000000-0000-4000-8000-000000000924','A3-PAYMENT-CUSTOMER','A3 Payment Customer','active'),
 ('00000000-0000-4000-8000-000000000948','00000000-0000-4000-8000-000000000925','A3-BETA-CUSTOMER','A3 Beta Customer','active')
ON CONFLICT (id) DO UPDATE SET
 project_id=excluded.project_id,customer_number=excluded.customer_number,name_ar=excluded.name_ar,status=excluded.status;

INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,status)
VALUES
 ('00000000-0000-4000-8000-000000000941','00000000-0000-4000-8000-000000000924','00000000-0000-4000-8000-000000000940','A3-DELETE-METER','A3-DELETE-SERIAL','active')
ON CONFLICT (id) DO UPDATE SET
 project_id=excluded.project_id,customer_id=excluded.customer_id,meter_number=excluded.meter_number,serial_number=excluded.serial_number,status=excluded.status;

INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,status)
VALUES ('00000000-0000-4000-8000-000000000949','00000000-0000-4000-8000-000000000924',
  '00000000-0000-4000-8000-000000000942','A3-PAYMENT-METER','A3-PAYMENT-SERIAL','active');

INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,previous_reading,reading_date,reading_method,status)
VALUES
 ('00000000-0000-4000-8000-000000000950','00000000-0000-4000-8000-000000000924',
  '00000000-0000-4000-8000-000000000949','00000000-0000-4000-8000-000000000942',10,0,'2026-10-30','manual','recorded'),
 ('00000000-0000-4000-8000-000000000951','00000000-0000-4000-8000-000000000924',
  '00000000-0000-4000-8000-000000000949','00000000-0000-4000-8000-000000000942',20,10,'2026-11-29','manual','recorded');

INSERT INTO public.invoices(
 id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,
 grand_total,amount_paid,balance,status,meter_id,current_reading
)
VALUES
 ('00000000-0000-4000-8000-000000000944','00000000-0000-4000-8000-000000000924','00000000-0000-4000-8000-000000000942','A3-AUTH-PAYMENT','2026-11-01','2026-11-30',100,0,100,'unpaid','00000000-0000-4000-8000-000000000949',20),
 ('00000000-0000-4000-8000-000000000945','00000000-0000-4000-8000-000000000924','00000000-0000-4000-8000-000000000942','A3-AUTH-SELF-APPROVAL','2026-10-01','2026-10-31',100,0,100,'unpaid','00000000-0000-4000-8000-000000000949',10)
ON CONFLICT (id) DO UPDATE SET
 project_id=excluded.project_id,customer_id=excluded.customer_id,invoice_number=excluded.invoice_number,
 billing_period_start=excluded.billing_period_start,billing_period_end=excluded.billing_period_end,
 grand_total=excluded.grand_total,amount_paid=excluded.amount_paid,balance=excluded.balance,status=excluded.status;

INSERT INTO public.payments(
 id,project_id,invoice_id,customer_id,receipt_number,amount,payment_method,
 approval_status,recorded_by
)
VALUES (
 '00000000-0000-4000-8000-000000000946',
 '00000000-0000-4000-8000-000000000924',
 '00000000-0000-4000-8000-000000000945',
 '00000000-0000-4000-8000-000000000942',
 'A3-SELF-APPROVAL-RECEIPT',10,'cash','pending',
 '00000000-0000-4000-8000-000000000929'
)
ON CONFLICT (id) DO UPDATE SET
 project_id=excluded.project_id,invoice_id=excluded.invoice_id,customer_id=excluded.customer_id,
 receipt_number=excluded.receipt_number,amount=excluded.amount,payment_method=excluded.payment_method,
 approval_status='pending',recorded_by=excluded.recorded_by,approved_by=NULL,approved_at=NULL;

INSERT INTO public.service_interruptions(
 id,project_id,interruption_number,interruption_type,severity,status,description,interruption_class
)
VALUES (
 '00000000-0000-4000-8000-000000000947',
 '00000000-0000-4000-8000-000000000924',
 'A3-REV02-001','service_stop','medium','open','Synthetic preserved-B-policy authorization fixture','unplanned'
)
ON CONFLICT (id) DO UPDATE SET
 project_id=excluded.project_id,interruption_number=excluded.interruption_number,
 interruption_type=excluded.interruption_type,severity=excluded.severity,status=excluded.status,
 description=excluded.description;

DO $verify$
BEGIN
  IF (SELECT count(*) FROM auth.users WHERE id IN (
    '00000000-0000-4000-8000-000000000929',
    '00000000-0000-4000-8000-000000000930'
  ) AND email_confirmed_at IS NOT NULL) <> 2 THEN
    RAISE EXCEPTION 'A3 authorization Auth fixture cardinality mismatch';
  END IF;
  IF (SELECT count(*) FROM public.profiles WHERE id IN (
    '00000000-0000-4000-8000-000000000929',
    '00000000-0000-4000-8000-000000000930'
  ) AND tenant_id='00000000-0000-4000-8000-000000000922'
    AND project_id='00000000-0000-4000-8000-000000000924') <> 2 THEN
    RAISE EXCEPTION 'A3 authorization profile scope fixture mismatch';
  END IF;
END
$verify$;
