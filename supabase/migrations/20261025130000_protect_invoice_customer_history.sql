-- Financial-history invariant: invoices must survive customer deletion attempts.
-- RESTRICT prevents deleting a customer that has invoice history; this migration
-- changes the FK action only and does not delete or rewrite business records.
BEGIN;

ALTER TABLE public.invoices
  DROP CONSTRAINT IF EXISTS invoices_customer_id_fkey;

ALTER TABLE public.invoices
  ADD CONSTRAINT invoices_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES public.customers(id)
  ON DELETE RESTRICT;

COMMIT;
