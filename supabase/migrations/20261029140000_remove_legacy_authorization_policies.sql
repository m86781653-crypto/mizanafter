-- Remove obsolete RLS policies that still invoke revoked legacy authorization helpers.
-- Guard every removal: an equivalent current-kernel policy must already cover the same
-- table, command, policy mode, and roles. Any unproven replacement aborts the transaction.
do $migration$
declare
  legacy_policy record;
  replacement_exists boolean;
begin
  for legacy_policy in
    select p.schemaname, p.tablename, p.policyname, p.cmd, p.roles, p.permissive
    from pg_catalog.pg_policies p
    where p.schemaname = 'public'
      and (
        coalesce(p.qual, '') ~* '(^|[^[:alnum:]_.])(public\.)?get_user_project_id[[:space:]]*\('
        or coalesce(p.with_check, '') ~* '(^|[^[:alnum:]_.])(public\.)?get_user_project_id[[:space:]]*\('
        or coalesce(p.qual, '') ~* '(^|[^[:alnum:]_.])(public\.)?is_super_admin[[:space:]]*\('
        or coalesce(p.with_check, '') ~* '(^|[^[:alnum:]_.])(public\.)?is_super_admin[[:space:]]*\('
      )
  loop
    select exists (
      select 1
      from pg_catalog.pg_policies current_policy
      where current_policy.schemaname = legacy_policy.schemaname
        and current_policy.tablename = legacy_policy.tablename
        and current_policy.cmd = legacy_policy.cmd
        and current_policy.permissive = legacy_policy.permissive
        and current_policy.roles @> legacy_policy.roles
        and current_policy.policyname <> legacy_policy.policyname
        and (
          (legacy_policy.cmd = 'SELECT'
            and coalesce(current_policy.qual, '') ~* 'private\.mizan_')
          or (legacy_policy.cmd = 'INSERT'
            and coalesce(current_policy.with_check, '') ~* 'private\.mizan_')
          or (legacy_policy.cmd = 'UPDATE'
            and coalesce(current_policy.qual, '') ~* 'private\.mizan_'
            and coalesce(current_policy.with_check, '') ~* 'private\.mizan_')
          or (legacy_policy.cmd = 'DELETE'
            and coalesce(current_policy.qual, '') ~* 'private\.mizan_')
          or (legacy_policy.cmd = 'ALL'
            and coalesce(current_policy.qual, '') ~* 'private\.mizan_'
            and coalesce(current_policy.with_check, '') ~* 'private\.mizan_')
        )
    ) into replacement_exists;

    if not replacement_exists then
      raise exception
        'Refusing to remove legacy RLS policy %.% (command %, mode %, roles %): no equivalent current-kernel policy covers this boundary',
        legacy_policy.tablename, legacy_policy.policyname, legacy_policy.cmd,
        legacy_policy.permissive, legacy_policy.roles;
    end if;

    execute format('drop policy %I on %I.%I',
      legacy_policy.policyname, legacy_policy.schemaname, legacy_policy.tablename);
  end loop;
end
$migration$;
