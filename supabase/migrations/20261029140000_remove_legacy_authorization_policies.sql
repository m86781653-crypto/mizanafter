-- Remove obsolete RLS policies that still invoke revoked legacy authorization helpers.
-- Guard every removal: a same-table, same-command policy must already cover every role
-- with the current private authorization kernel. If not, abort this migration atomically.
do $migration$
declare
  legacy_policy record;
  replacement_exists boolean;
begin
  for legacy_policy in
    select p.schemaname, p.tablename, p.policyname, p.cmd, p.roles
    from pg_catalog.pg_policies p
    where p.schemaname = 'public'
      and (
        coalesce(p.qual, '') ~* '(^|[^[:alnum:]_])(public\.)?get_user_project_id[[:space:]]*\('
        or coalesce(p.with_check, '') ~* '(^|[^[:alnum:]_])(public\.)?get_user_project_id[[:space:]]*\('
        or coalesce(p.qual, '') ~* '(^|[^[:alnum:]_])(public\.)?is_super_admin[[:space:]]*\('
        or coalesce(p.with_check, '') ~* '(^|[^[:alnum:]_])(public\.)?is_super_admin[[:space:]]*\('
      )
  loop
    select exists (
      select 1
      from pg_catalog.pg_policies current_policy
      where current_policy.schemaname = legacy_policy.schemaname
        and current_policy.tablename = legacy_policy.tablename
        and current_policy.cmd = legacy_policy.cmd
        and current_policy.roles @> legacy_policy.roles
        and (
          coalesce(current_policy.qual, '') ~* 'private\.mizan_'
          or coalesce(current_policy.with_check, '') ~* 'private\.mizan_'
        )
        and current_policy.policyname <> legacy_policy.policyname
    ) into replacement_exists;

    if not replacement_exists then
      raise exception
        'Refusing to remove legacy RLS policy %.% (command %, roles %): no same-command policy using private.mizan_* covers all roles',
        legacy_policy.tablename, legacy_policy.policyname, legacy_policy.cmd, legacy_policy.roles;
    end if;

    execute format('drop policy %I on %I.%I',
      legacy_policy.policyname, legacy_policy.schemaname, legacy_policy.tablename);
  end loop;
end
$migration$;
