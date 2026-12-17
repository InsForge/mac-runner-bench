"""Offline interface and validation tests. No downloads or jobs needed."""
import json
from pathlib import Path
import tempfile
import unittest

import rb


class TestSubset(unittest.TestCase):
    def call(self, mutate=None):
        order = []
        meta = {}

        def step(name, argv, cwd):
            self.assertEqual(name, argv[-2])
            order.append(name)
            sample = dict(rb.EXPECTED[name], seconds=5.5)
            if mutate:
                mutate(name, sample)
            Path(argv[-1]).write_text(json.dumps(sample))
            return "unused merged output"

        with tempfile.TemporaryDirectory() as td:
            rb.run("E", Path(td), step, meta)
        return order, meta

    def test_subset(self):
        order, meta = self.call()
        self.assertEqual(order, ["compile_redis", "posthog_lint", "zod_test"])
        self.assertEqual(meta["tests"], 8323)
        self.assertEqual(meta["ci_seconds"], 16.5)

    def test_bad_data(self):
        for key, value in [("seconds", None), ("seconds", -1), ("seconds", float("nan")),
                           ("seconds", True), ("seconds", float("inf")), ("error", "failed"),
                           ("skipped", "missing"), ("commit", "x"), ("tests", 8322), ("node", "25")]:
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                self.call(lambda name, row: name == "zod_test" and row.update({key: value}))

    def test_no_script_drift(self):
        with tempfile.TemporaryDirectory() as td:
            script = Path(td) / "bench" / "run.py"
            script.parent.mkdir()
            script.write_text("raise RuntimeError('should not be executed')")
            with self.assertRaisesRegex(ValueError, "script differs"):
                rb._load(Path(td))


if __name__ == "__main__":
    unittest.main()
