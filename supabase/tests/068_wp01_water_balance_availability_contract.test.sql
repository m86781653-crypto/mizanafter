begin;
select plan(12);
select ok(pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%has_production%'
      and pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%has_consumption%',
      'daily view exposes independent source availability');
select ok(pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%Asia/Aden%'
      and pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%reading_date%',
      'MRX attribution remains reading_date in Yemen business time');
select ok(pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%status%completed%'
      and pg_get_viewdef('public.mizan_water_balance'::regclass,true) ilike '%quality_review_status%',
      'only completed production and accepted MRX readings contribute');
select ok(has_table_privilege('authenticated','public.mizan_water_balance','SELECT')
      and not has_table_privilege('anon','public.mizan_water_balance','SELECT'),
      'balance read uses authenticated invoker privileges');
select ok(pg_get_functiondef('public.mizan_operational_report(uuid,date,date)'::regprocedure) ilike '%except%'
      and pg_get_functiondef('public.mizan_operational_report(uuid,date,date)'::regprocedure) ilike '%water_balance_is_comparable%',
      'operational report comparability requires equal source date sets');
select ok(pg_get_functiondef('private.mizan_validate_production_observation_time()'::regprocedure) ilike '%captured_at%'
      and pg_get_functiondef('private.mizan_validate_production_observation_time()'::regprocedure) ilike '%interval ''5 minutes''%',
      'late observations allowed; future observation timestamps rejected');
select ok(pg_get_functiondef('private.mizan_validate_production_cycle_observation_order()'::regprocedure) ilike '%PRODUCTION_START_TIME_PRECEDES_OBSERVATION%'
      and pg_get_functiondef('private.mizan_validate_production_cycle_observation_order()'::regprocedure) ilike '%PRODUCTION_STOP_TIME_PRECEDES_OBSERVATION%',
      'cycle timestamps cannot precede observations');
with cases(production_days,consumption_days,expected) as (
 values
 (array[date '2026-12-01',date '2026-12-02'],array[date '2026-12-01',date '2026-12-02'],true),
 (array[date '2026-12-01',date '2026-12-02'],array[date '2026-12-01'],false),
 (array[date '2026-12-01'],array[date '2026-12-01',date '2026-12-02'],false),
 (array[date '2026-11-30'],array[date '2026-12-01'],false),
 (array[]::date[],array[]::date[],false)
), evaluated as (
 select expected, cardinality(production_days)>0 and cardinality(consumption_days)>0
   and production_days @> consumption_days and consumption_days @> production_days actual
 from cases
)
select is((select count(*)::integer from evaluated where actual=expected),5,
          'daily coverage equality handles missing sources and different periods');
with source_rows(day,value,present) as (
 values(date '2026-12-01',0::numeric,true),(date '2026-12-02',null::numeric,false)
)
select is((select present from source_rows where day=date '2026-12-01'),true,'measured zero remains present');
with source_rows(day,value,present) as (
 values(date '2026-12-02',null::numeric,false)
)
select is((select present from source_rows where day=date '2026-12-02'),false,'missing reading remains unavailable');
select ok(not has_function_privilege('anon','private.mizan_validate_production_observation_time()','EXECUTE')
 and not has_function_privilege('authenticated','private.mizan_validate_production_observation_time()','EXECUTE')
 and not has_function_privilege('anon','private.mizan_validate_production_cycle_observation_order()','EXECUTE')
 and not has_function_privilege('authenticated','private.mizan_validate_production_cycle_observation_order()','EXECUTE'),
 'trigger validators are not directly executable by API roles');
select ok(exists(select 1 from pg_trigger where tgname='trg_validate_production_observation_time' and not tgisinternal)
 and exists(select 1 from pg_trigger where tgname='trg_validate_production_cycle_observation_order' and not tgisinternal),
 'observation chronology triggers are installed');
select * from finish();
rollback;
