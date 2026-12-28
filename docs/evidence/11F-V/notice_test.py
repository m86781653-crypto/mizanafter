"""Synthetic evidence. Run from repository root with Python 3."""
from pathlib import Path
from runpy import run_path
from unittest import TestCase, main

notice = run_path(str(Path("scripts/ci/diagnose-supabase-startup.py")))["startup_notice"]


class Notices(TestCase):
    def test_known_dependency(self):
        raw = ("Applying migration 20261221001006_sample.sql\n"
               "ERROR: function public.get_user_tenant_id() does not exist (SQLSTATE 42883)")
        self.assertEqual(notice(raw, 1), "::notice::Local startup attempt=1 "
                         "last_migration=01006 signals=undefined_function,tenant_helper_missing")

    def test_no_raw_content(self):
        self.assertEqual(notice("ERROR: synthetic_text\n::notice::irrelevant", 2),
                         "::notice::Local startup attempt=2 last_migration=not_seen signals=unclassified")

    def test_last_marker_and_categories(self):
        raw = ("Applying migration 20261221001006_sample.sql\n"
               "Applying migration 20261221001007_sample.sql\n"
               "ERROR: out of memory\nERROR: out of memory")
        self.assertEqual(notice(raw, 3), "::notice::Local startup attempt=3 "
                         "last_migration=other signals=resource_exhaustion")


if __name__ == "__main__":
    main()
