"""Offline §10.3 checks. Run with the same pglast as audit-function-history.py."""
import importlib.util
import io
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

source = Path(__file__).with_name('audit-function-history.py')
spec = importlib.util.spec_from_file_location('function_history', source)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


def report(sql, *, summary=False):
    output = io.StringIO()
    with patch.object(Path, 'glob', return_value=[Path('fixture.sql')]), \
            patch.object(Path, 'read_text', return_value=sql), redirect_stdout(output):
        audit.inventory(summary=summary)
    return output.getvalue()


class FunctionHistoryTests(unittest.TestCase):
    def test_empty_scan_does_not_claim_missing_history(self):
        output = io.StringIO()
        with patch.object(Path, 'glob', return_value=[]), redirect_stdout(output):
            audit.inventory(summary=True)
        self.assertIn('NO_DATA', output.getvalue())
        self.assertNotIn('NOT_IN_MIGRATIONS_HISTORY', output.getvalue())

    def test_plain_and_tagged_bodies(self):
        result = report("""-- leading comment
CREATE FUNCTION public.check_one() RETURNS int LANGUAGE sql SET search_path = ''
AS $$ SELECT private.lookup(), public.helper(), raw_call() FROM public.items $$;
CREATE FUNCTION public.check_two() RETURNS int LANGUAGE plpgsql AS $tag$
BEGIN EXECUTE format('select %I()', v_name); RETURN 1; END;
$tag$;""")
        self.assertIn('public.check_one() | fixture.sql:2', result)
        self.assertIn('private.lookup, public.helper, public.items | raw_call | — | EMPTY / REVIEW', result)
        self.assertIn('public.check_two() | fixture.sql:4', result)
        self.assertIn('EXECUTE format(...) × 1 | PATH REVIEW / REVIEW', result)
        self.assertIn('private.lookup | NOT_IN_MIGRATIONS_HISTORY | fixture.sql:2', result)

    def test_literals_comments_and_quoted_identifiers(self):
        review = audit.inspect("""
            -- execute format('ignored')
            /* public.ignored() */ SELECT 'private.fake()', $q$execute sql$q$,
            "private"."Lookup"(), "execute"(), r.id FROM "My Table" r;
        """)
        self.assertEqual(review.qualified, {'"private"."Lookup"'})
        self.assertEqual(review.unqualified, {'"execute"', '"My Table"'})
        self.assertEqual(review.calls, {'private.Lookup'})
        self.assertFalse(review.dynamic)

    def test_cte_columns_and_insert_targets_are_not_function_calls(self):
        review = audit.inspect("""
            WITH recent AS (SELECT id FROM public.items)
            INSERT INTO public.archive(id) SELECT r.id FROM recent r JOIN other o ON o.id=r.id;
        """)
        self.assertEqual(review.qualified, {'public.items', 'public.archive'})
        self.assertEqual(review.unqualified, {'other'})
        self.assertFalse(review.calls)

    def test_guard_and_row_type_evidence(self):
        review = audit.inspect("""
            DECLARE x public.records%ROWTYPE;
            BEGIN IF private.mizan_can_access_project(x.id) THEN
              UPDATE ONLY records SET actor_user_id = auth.uid(); END IF; END;
        """)
        self.assertEqual(review.guards, {'mizan_can_access_project', 'actor_user_id'})
        self.assertEqual(review.qualified, {'public.records', 'private.mizan_can_access_project', 'auth.uid'})
        self.assertEqual(review.unqualified, {'records'})

    def test_dynamic_sites_do_not_imply_static_targets(self):
        review = audit.inspect("""
            RETURN QUERY EXECUTE 'select private.fake()';
            EXECUTE sql_text USING param;
            EXECUTE format('select %I()', name);
        """)
        self.assertEqual(review.dynamic, {'EXECUTE': 2, 'EXECUTE format(...)': 1})
        self.assertFalse(review.calls)
        self.assertFalse(review.unqualified)

    def test_finding_c_requires_declarations_even_without_callers(self):
        result = report("""CREATE FUNCTION private.get_user_tenant_id() RETURNS int
            LANGUAGE sql AS $$ SELECT 1 $$;
            GRANT EXECUTE ON FUNCTION public.is_tenant_manager() TO authenticated;
            -- CREATE FUNCTION public.is_main_tenant_user()
            """, summary=True)
        for name in ('get_user_tenant_id', 'is_main_tenant_user', 'is_tenant_manager',
                     'validate_meter_reading_invariants'):
            self.assertIn(f'public.{name} | NOT_IN_MIGRATIONS_HISTORY | —', result)

    def test_later_definition_and_drop_preserve_history_and_replay(self):
        result = report("""
            CREATE FUNCTION public.caller() RETURNS int LANGUAGE sql
            AS $$ SELECT public.is_tenant_manager() $$;
            ALTER FUNCTION public.caller() SET search_path = '';
            CREATE FUNCTION public.is_tenant_manager() RETURNS int LANGUAGE sql AS $$ SELECT 1 $$;
            DROP FUNCTION public.is_tenant_manager();
            GRANT EXECUTE ON FUNCTION public.caller() TO authenticated;
        """)
        self.assertIn('public.is_tenant_manager | DECLARED_IN_HISTORY | fixture.sql:2', result)
        self.assertIn('Remaining path exceptions after replay — 0', result)
        self.assertIn('public.caller() | fixture.sql:2 | — | GRANT fixture.sql:7', result)
        self.assertIn('public.is_tenant_manager() | fixture.sql:6 | DROP', result)

    def test_unqualified_declaration_needs_schema_review(self):
        result = report('CREATE FUNCTION is_tenant_manager() RETURNS int LANGUAGE sql AS $$ SELECT 1 $$;')
        self.assertIn('public.is_tenant_manager | UNQUALIFIED_DECLARATION_REVIEW', result)


if __name__ == '__main__':
    unittest.main()
