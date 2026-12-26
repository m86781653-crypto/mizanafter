import runpy
from pathlib import Path
import unittest

check = runpy.run_path(str(Path(__file__).with_name("check-tap.py")))["check"]


class TapTests(unittest.TestCase):
    def test_complete(self):
        self.assertEqual(check(["1..2", "ok 1 - first", "ok 2 - second"]), 2)

    def test_truncation_and_invalid_results(self):
        for lines in (
            ["1..2", "ok 1 - first"],
            ["1..1", "ok 1", "ok 1"],
            ["1..1", "ok 2"],
            ["1..1", "not ok 1"],
            ["1..1", "ok 1 # SKIP blocked"],
            ["1..1", "ok 1 # TODO pending"],
            ["1..0 # SKIP unavailable"],
            ["1..1", "1..1", "ok 1"],
            ["1..1", "Bail out! infrastructure error"],
        ):
            with self.subTest(lines=lines), self.assertRaises(ValueError):
                check(lines)


if __name__ == "__main__":
    unittest.main()
