import tempfile
import unittest
from pathlib import Path

from migration_lint import DIRECTORY, check, lint


class MigrationLintTests(unittest.TestCase):
    def test_ticket_31_replay(self):
        path, = DIRECTORY.glob("20261221001003_*.sql")
        self.assertEqual([line for line, _ in lint(path.read_text())], [5, 21, 42, 46, 50])

    def test_guarded_objects(self):
        self.assertEqual(list(lint("""
            DROP POLICY IF EXISTS "p" ON public.t;
            CREATE POLICY p ON public.t USING (true);
            DROP TRIGGER IF EXISTS t ON public.t;
            CREATE TRIGGER t BEFORE INSERT ON public.t EXECUTE FUNCTION f();
            CREATE OR REPLACE FUNCTION f() RETURNS void LANGUAGE sql AS
            $body$ SELECT 'x; CREATE TABLE foo(i int);'; $body$;
            CREATE OR REPLACE TRIGGER t BEFORE INSERT ON public.t EXECUTE FUNCTION f();
            CREATE TABLE IF NOT EXISTS public.t(i int);
            CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS ix ON public.t(i);
        """)), [])

    def test_guard_scope_and_consumption(self):
        errors = list(lint("""
            DROP POLICY IF EXISTS p ON a.t;
            CREATE POLICY p ON b.t;
            CREATE POLICY p ON a.t;
            CREATE POLICY p ON a.t;
            DROP TRIGGER IF EXISTS "T" ON a.t;
            CREATE TRIGGER t BEFORE INSERT ON a.t EXECUTE FUNCTION f();
        """))
        self.assertEqual([line for line, _ in errors], [3, 5, 7])

    def test_lexical_boundaries(self):
        errors = list(lint("""
            -- CREATE POLICY p ON t;
            /* outer /* ; */ CREATE TRIGGER t ON x; */
            SELECT 'a'';create function x()', $$;create table foo;$$;
            cReAtE /* test */ FUNCTION f() RETURNS void AS $$BEGIN END$$ LANGUAGE plpgsql;
            CREATE
            UNIQUE INDEX i ON t(x);
            CREATE TABLE "a;b" (i int)
        """))
        self.assertEqual([line for line, _ in errors], [5, 6, 8])

    def test_prospective_only(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            old = root / "20261221001007_old.sql"
            old.write_text("create table t(i int)")
            history = {old.name}
            self.assertEqual(list(check(root, history)), [])
            (root / "20261221001008_new.sql").write_text(old.read_text())
            (root / "20261221001006_backdated.sql").write_text("select 1")
            self.assertEqual(len(list(check(root, history))), 2)

    def test_unterminated_body_fails_closed(self):
        with self.assertRaises(ValueError):
            list(lint("DO $block$ BEGIN"))


if __name__ == "__main__":
    unittest.main()
