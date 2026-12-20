"""Offline declaration review. Run at repository root with pglast==8.9."""
import re
from collections import Counter
from pathlib import Path

from pglast import ast, parse_sql, scan
from pglast.stream import RawStream


# Built-ins and syntax/aliases reviewed in these migrations. Unknown names
# require review rather than being assumed to belong to pg_catalog.
BUILTINS = set("""
abs array_agg array_append array_to_string avg bool_and btrim cardinality char_length
clock_timestamp coalesce count current_setting date_trunc encode extract first_value
format gen_random_uuid greatest hashtextextended isfinite jsonb_agg jsonb_array_elements
jsonb_array_length jsonb_build_array jsonb_build_object jsonb_each jsonb_object_agg
jsonb_populate_record jsonb_to_recordset jsonb_typeof least left length lower lpad
max min now nullif percentile_cont pg_advisory_xact_lock pg_try_advisory_xact_lock_shared
regexp_replace round row_number set_config split_part substring sum to_jsonb trim
unnest upper
""".split())
SYNTAX = set("""
and as conflict exists filter from group if in lateral materialized not on or over
return select then values when where
""".split())
GUARDS = re.compile(
    r"mizan_(?:can_access_project|can_write_project|require_project_manager|"
    r"authorize_period_close|has_permission|is_platform_admin|user_role|"
    r"slot_project_scope|can_manage_project_user)"
)


def inspect(body):
    tokens = [body[t.start:t.end + 1].lower().strip('"') for t in scan(body)
              if t.name not in ('C_COMMENT', 'SQL_COMMENT')]
    t = ['', ''] + tokens + ['', '', '']
    ctes = {t[i] for i in range(2, len(tokens) + 2)
            if t[i+1] == 'as' and t[i+2] in ('(', 'materialized')}
    refs, guards = set(), set()
    for i, word in enumerate(tokens, 2):
        prev, nxt = t[i-1], t[i+1]
        if GUARDS.fullmatch(word) and nxt == '(':
            guards.add(word)
        if word == 'actor_user_id' and nxt == '=' and t[i+2:i+4] == ['auth', '.']:
            guards.add('actor_user_id')
        if prev == '.' or nxt == '.' or not re.fullmatch('[a-z_][a-z0-9_]*', word):
            continue
        if nxt == '(' and word not in BUILTINS | SYNTAX:
            # Aliases with a column list in FROM clauses.
            if not (word in ('keys', 'metadata', 'x') and prev in ('as', ')')):
                refs.add(word)
        relation = ((prev == 'from' and t[i-2] != 'distinct')
                    or prev in ('join', 'update', 'truncate', 'references')
                    or (prev == 'using' and 'delete' in t[max(0, i-8):i-1])
                    or t[i-2:i] in (['insert', 'into'], ['merge', 'into'])
                    or t[i+1:i+3] in (['%', 'rowtype'], ['%', 'type']))
        if relation and word not in ctes | BUILTINS | {'pg_attribute', 'lateral', 'errcode', 'set', 'loop'}:
            refs.add(word)
    if 'execute' in tokens:
        refs.add('dynamic SQL')
    return sorted(refs), sorted(guards)


def canonical(signature):
    return signature.replace('timestamp with time zone', 'timestamptz').replace(' (', '(')


def inventory():
    rows, changes, rpc, paths, acl = [], [], {}, {}, {}
    files = sorted(Path('supabase/migrations').glob('*.sql'))
    for path in files:
        text = path.read_text(encoding='utf-8')
        for statement in parse_sql(text):
            node = statement.stmt
            drop = isinstance(node, ast.DropStmt) and node.removeType.name == 'OBJECT_FUNCTION'
            grant = isinstance(node, ast.GrantStmt) and node.objtype.name == 'OBJECT_FUNCTION'
            if not (drop or grant or isinstance(node, (ast.CreateFunctionStmt, ast.AlterFunctionStmt))):
                continue
            start = statement.stmt_location
            source = text[start:start + statement.stmt_len if statement.stmt_len else None]
            line = text.count('\n', 0, start + scan(source)[0].start) + 1
            location = f'{path.name}:{line}'
            if drop or grant:
                for obj in node.objects or ():
                    key = canonical(RawStream()(obj))
                    if drop:
                        changes.append((key, location, 'DROP'))
                        paths.pop(key, None)
                        rpc.pop(key, None)
                        acl.pop(key, None)
                    elif any(g.rolename == 'authenticated' for g in node.grantees):
                        acl[key] = ('GRANT' if node.is_grant else 'REVOKE') + ' ' + location
                continue
            if isinstance(node, ast.AlterFunctionStmt):
                for action in node.actions:
                    key = canonical(RawStream()(node.func))
                    setting = RawStream()(action.arg)
                    changes.append((key, location, setting))
                    if setting.startswith('SET search_path'):
                        paths[key] = (location, setting)
                continue
            name = '.'.join(x.sval for x in node.funcname)
            args = [RawStream()(p.argType) for p in node.parameters or ()
                    if p.mode.name not in ('FUNC_PARAM_OUT', 'FUNC_PARAM_TABLE')]
            signature = f"{name}({', '.join(args)})"
            signature = canonical(signature)
            options = {x.defname: x.arg for x in node.options}
            setting = next((RawStream()(x.arg) for x in node.options
                            if x.defname == 'set' and x.arg.name == 'search_path'), 'UNSET')
            paths[signature] = (location, setting)
            refs, guards = inspect(options['as'][0].sval)
            status = 'EMPTY' if setting == "SET search_path TO ''" else 'PATH REVIEW'
            if refs:
                status += ' / REVIEW'
            rows.append((signature, location, setting, ', '.join(refs) or 'no flag', status))
            if name.startswith('public.') and node.returnType.names[-1].sval != 'trigger':
                rpc[signature] = (location, ', '.join(guards) or '—')
    print('# §10.3 declaration history and §3.6 public function review\n')
    print('Regenerate with `python3 scripts/ci/audit-function-history.py` '
          'from the repository root (pglast 8.9). Locations are relative to `supabase/migrations/`.')
    print(f'\n{len(files)} migration files, {len(rows)} CREATE / CREATE OR REPLACE declarations, '
          f'{len(set(r[0] for r in rows))} distinct input signatures, {len(changes)} ALTER / DROP actions.')
    for setting, count in sorted(Counter(r[2] for r in rows).items()):
        print(f'- {setting} — {count}')
    print("""
Each row is the declaration at that line, including replaced, retired and deferred SQL.
Signatures normalize timestamp with time zone to timestamptz.
EMPTY concerns the declared path only. The qualified column lists review candidates
from PostgreSQL tokens in bodies (relation positions, row types and calls). A no flag
result means no candidate in that scan. It does not certify casts, operator lookup,
dynamic SQL, every nested reference or the installed catalog. PostgreSQL built-ins
use implicit pg_catalog. Bare digest/gen_random_bytes are extension calls to review.
Current grants, production installation and live behavior are NOT VERIFIED.

| function | file:line | search_path | qualified | status |
|---|---|---|---|---|""")
    for row in rows:
        print('| ' + ' | '.join(row) + ' |')
    print('\n## Subsequent ALTER and DROP actions\n\n| function | file:line | setting |\n|---|---|---|')
    for row in changes:
        print('| ' + ' | '.join(row) + ' |')
    print('\n## Remaining path exceptions after textual CREATE, ALTER and DROP replay\n')
    for signature, (loc, setting) in sorted(paths.items()):
        if setting != "SET search_path TO ''":
            print(f'- {signature} — {loc} — {setting}')
    print(f"""
## Public non-trigger candidates by input signature

{len(rpc)} candidates after explicit drops in filename order, including technical and
revoked functions. The ACL column records the last direct top-level statement naming
authenticated. Dynamic, inherited and PUBLIC privileges require catalog checks.
Markers are direct references only. A dash requires inspection of grants,
delegation or function-specific checks. Project access and permission checks alone
do not prove denial. See [the §3.6 review](PLATFORM_ADMIN_REVIEW.md) for interpretation.

| function | file:line | guard references | authenticated |
|---|---|---|---|""")
    for signature, (loc, markers) in sorted(rpc.items()):
        print(f'| {signature} | {loc} | {markers} | {acl.get(signature, "—")} |')


if __name__ == '__main__':
    inventory()
