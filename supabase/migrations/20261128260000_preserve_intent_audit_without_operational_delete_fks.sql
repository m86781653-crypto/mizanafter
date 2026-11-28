-- Intent rows are durable audit records, not ownership constraints on core operational rows.
-- Avoid introducing new blockers for project, interruption, meter, reading, or user lifecycle deletion.
-- The RPCs validate relationships at creation/finalization; retained UUIDs preserve audit linkage.

do $migration$
declare
  v_constraint record;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.interruption_evidence_upload_intents'::regclass
      and contype = 'f'
  loop
    execute format(
      'alter table public.interruption_evidence_upload_intents drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$migration$;

comment on column public.interruption_evidence_upload_intents.project_id is
  'Historical project UUID retained for audit; relationship is validated by governed RPCs and does not block project lifecycle deletion.';
comment on column public.interruption_evidence_upload_intents.interruption_id is
  'Historical interruption UUID retained for audit; relationship is validated by governed RPCs and does not block interruption lifecycle deletion.';
comment on column public.interruption_evidence_upload_intents.production_meter_id is
  'Historical production meter UUID retained for audit; relationship is validated by governed RPCs and does not block meter lifecycle deletion.';
comment on column public.interruption_evidence_upload_intents.actor_user_id is
  'Authenticated actor UUID retained as an audit identifier without a foreign key that blocks account lifecycle operations.';
comment on column public.interruption_evidence_upload_intents.reading_id is
  'Committed reading UUID retained as an audit identifier; cleanup logic treats any non-NULL value as a permanent-reference guard.';
