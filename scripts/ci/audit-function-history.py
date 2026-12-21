"""Offline declaration review. Run at repository root with pglast==8.9."""
import argparse
import re
from collections import Counter
from pathlib import Path
from typing import NamedTuple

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


# Finding C (PR177_LIVE_CLOSURE_2026-12-22.md). A name can be absent even
# when no migration calls it. Also check direct public/private calls below.
TRACKED = {
    'public.get_user_tenant_id', 'public.is_main_tenant_user',
    'public.is_tenant_manager', 'public.validate_meter_reading_invariants',
}
COMMENTS = {'C_COMMENT', 'SQL_COMMENT'}
EMPTY_PATH = "SET search_path TO ''"


class BodyReview(NamedTuple):
    qualified: set
    calls: set
    unqualified: set
    dynamic: Counter
    guards: set


def inspect(body):
    # PostgreSQL already unwrapped the outer $$ or $tag$ in the CREATE AST.
    # Keep quoted names distinct. Never tokenize the contents of string literals.
    tokens = [token for token in scan(body) if token.name not in COMMENTS]
    words = [body[token.start:token.end + 1] for token in tokens]
    t = ['', ''] + [w if w.startswith('"') else w.lower() for w in words] + ['', '', '', '']
    ctes = {t[i] for i in range(2, len(tokens) + 2)
            if t[i+1] == 'as' and t[i+2] in ('(', 'materialized')}
    review = BodyReview(set(), set(), set(), Counter(), set())
    for i, token in enumerate(tokens, 2):
        prev, word, nxt = t[i-1:i+2]
        if token.name == 'EXECUTE' and prev != '.' and nxt != '.':
            formatted = (t[i+1:i+3] == ['format', '(']
                         or t[i+1:i+5] == ['pg_catalog', '.', 'format', '('])
            form = 'EXECUTE format(...)' if formatted else 'EXECUTE'
            review.dynamic[form] += 1
            continue
        if GUARDS.fullmatch(word.strip('"')) and nxt == '(':
            review.guards.add(word.strip('"'))
        if word == 'actor_user_id' and nxt == '=' and t[i+2:i+4] == ['auth', '.']:
            review.guards.add('actor_user_id')
        if prev == '.' or not (token.name == 'IDENT' or re.fullmatch('[a-z_][a-z0-9_]*', word)):
            continue

        # Classify the whole name at its first token. A dotted column or record
        # field by itself is not evidence of a schema-qualified call or table.
        qualified = nxt == '.' and bool(t[i+2])
        end = i + 2 if qualified else i
        name = ''.join(t[i:end+1])
        start = i - 1 if prev == 'only' else i
        prev = t[start-1]
        target = t[start-2:start] in (['insert', 'into'], ['merge', 'into'])
        relation = ((prev == 'from' and t[start-2] != 'distinct')
                    or prev in ('join', 'update', 'truncate', 'references')
                    or (prev == 'using' and 'delete' in t[max(0, i-8):i-1])
                    or target or t[end+1:end+3] in (['%', 'rowtype'], ['%', 'type']))
        call = t[end+1] == '(' and not target
        if qualified:
            if relation or call:
                review.qualified.add(name)
            if call and word.strip('"') in ('public', 'private'):
                review.calls.add(word.strip('"') + '.' + t[end].strip('"'))
            continue
        if call and word not in BUILTINS | SYNTAX:
            if not (word in ('keys', 'metadata', 'x') and prev in ('as', ')')):
                review.unqualified.add(word)
        if relation and word not in ctes | BUILTINS | {'pg_attribute', 'lateral', 'errcode', 'set', 'loop', 'only'}:
            review.unqualified.add(word)
    return review


def history_status(name, declared):
    if name in declared:
        return 'DECLARED_IN_HISTORY'
    if name.split('.', 1)[1] in declared:
        return 'UNQUALIFIED_DECLARATION_REVIEW'
    return 'NOT_IN_MIGRATIONS_HISTORY'


def canonical(signature):
    return signature.replace('timestamp with time zone', 'timestamptz').replace(' (', '(')


def inventory(*, summary=False):
    declared, callers = set(), {}
    review_rows = []
    rows, changes, rpc, paths, acl = [], [], {}, {}, {}
    files = sorted(Path('supabase/migrations').glob('*.sql'))
    if not files:
        print('NO_DATA — no migration files found in supabase/migrations/.')
        return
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
            first = next(token for token in scan(source) if token.name not in COMMENTS)
            line = text.count('\n', 0, start + first.start) + 1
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
            if node.is_procedure:
                continue
            declared.add(name)
            args = [RawStream()(p.argType) for p in node.parameters or ()
                    if p.mode.name not in ('FUNC_PARAM_OUT', 'FUNC_PARAM_TABLE')]
            signature = f"{name}({', '.join(args)})"
            signature = canonical(signature)
            options = {x.defname: x.arg for x in node.options}
            setting = next((RawStream()(x.arg) for x in node.options
                            if x.defname == 'set' and x.arg.name == 'search_path'), 'UNSET')
            paths[signature] = (location, setting)
            review = inspect(options['as'][0].sval)
            for callee in review.calls:
                callers.setdefault(callee, location)
            status = 'EMPTY' if setting == EMPTY_PATH else 'PATH REVIEW'
            needs_review = bool(review.unqualified or review.dynamic)
            if needs_review:
                status += ' / REVIEW'
            dynamic = ', '.join(f'{kind} × {count}' for kind, count in sorted(review.dynamic.items()))
            rows.append((signature, location, setting, ', '.join(sorted(review.qualified)) or '—',
                         ', '.join(sorted(review.unqualified)) or '—', dynamic or '—', status))
            if needs_review:
                review_rows.append(rows[-1])
            if name.startswith('public.') and node.returnType.names[-1].sval != 'trigger':
                rpc[signature] = (location, ', '.join(sorted(review.guards)) or '—')
    print('# §10.3 declaration history and §3.6 public function review\n')
    print('Regenerate with `python3 scripts/ci/audit-function-history.py` '
          'from the repository root (pglast 8.9). Locations are relative to `supabase/migrations/`.')
    print(f'\n{len(files)} migration files, {len(rows)} CREATE / CREATE OR REPLACE declarations, '
          f'{len(set(r[0] for r in rows))} distinct input signatures, {len(changes)} ALTER / DROP actions.')
    for setting, count in sorted(Counter(r[2] for r in rows).items()):
        print(f'- {setting} — {count}')
    print(f'- Declarations with unqualified candidates or dynamic SQL — {len(review_rows)}')
    print(f'- Remaining path exceptions after replay — '
          f'{sum(setting != EMPTY_PATH for _, setting in paths.values())}')
    print("""
## Migration history by function name

Finding C and unresolved public/private calls, by name across all overloads.
Only explicit CREATE declarations count, including later drops. A call site
identifies the enclosing declaration. Live catalog and permissions are NOT VERIFIED.

| function | status | first caller file:line |
|---|---|---|""")
    for name in sorted(TRACKED | (callers.keys() - declared)):
        print(f'| {name} | {history_status(name, declared)} | {callers.get(name, "—")} |')
    print("""
## Body references

EMPTY concerns the declared path only. Qualified names are call or relation
candidates. Unqualified names exclude reviewed built-ins, syntax and CTEs.
Dynamic SQL is flagged without resolving or executing it. Token checks do not
certify casts, operator lookup, nested references or the installed catalog.
Summary mode shows only bodies requiring reference review.

| function | file:line | search_path | qualified | unqualified | dynamic SQL | status |
|---|---|---|---|---|---|---|""")
    for row in review_rows if summary else rows:
        print('| ' + ' | '.join(row) + ' |')
    if summary:
        return
    print('\n## Subsequent ALTER and DROP actions\n\n| function | file:line | setting |\n|---|---|---|')
    for row in changes:
        print('| ' + ' | '.join(row) + ' |')
    print('\n## Remaining path exceptions after textual CREATE, ALTER and DROP replay\n')
    for signature, (loc, setting) in sorted(paths.items()):
        if setting != EMPTY_PATH:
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
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--summary', action='store_true', help='show counts, history flags and body review candidates')
    inventory(summary=parser.parse_args().summary)
