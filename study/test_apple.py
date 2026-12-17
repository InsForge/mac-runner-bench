"""Pure fixture tests. No subprocesses, Swift builds or devices are used."""

import json
import tempfile
import unittest
from pathlib import Path

import apple


DEVICE = {"name": "iPhone 17", "udid": "D1", "deviceTypeIdentifier": apple.DEVICE_TYPE,
          "state": "Shutdown", "isAvailable": True}

SWIFT = """Test Suite 'SwiftFormatTests.xctest' started
Test Case '-[SwiftFormatTests.RuleA testName]' started.
Test Case '-[SwiftFormatTests.RuleA testName]' passed (0.010 seconds).
Test Case '-[SwiftFormatTests.RuleB testName]' skipped (0.001 seconds).
Executed 2 tests, with 1 test skipped and 0 failures (0 unexpected) in 0.01 seconds
✔ Test run with 0 tests passed after 0.001 seconds.
"""


def nuke_fixture(name, argv, cwd):
    if name == "simulator_list":
        return "simctl warning\n" + json.dumps({"devices": {apple.RUNTIME: [DEVICE]}})
    if name.endswith("_summary"):
        return '{"passedTests": 1, "failedTests": 0}'
    if name.endswith("_tests"):
        return json.dumps({"testNodes": [{"nodeType": "Test Plan", "children": [
            {"nodeType": "Test Case", "nodeIdentifier": "Suite/testA()", "result": "Passed"}
        ]}]})
    return ""


class AppleTests(unittest.TestCase):
    def setUp(self):
        workdir = tempfile.TemporaryDirectory()
        self.addCleanup(workdir.cleanup)
        self.root = Path(workdir.name)
        self.meta = {}

    def test_compile(self):
        text = "** BUILD SUCCEEDED ** [56.23 sec]\n✅ XcodeBenchmark has completed\n"
        apple.run("A", self.root, lambda *a, **kw: text, self.meta)
        self.assertEqual(self.meta["xcode_build_seconds"], 56.23)
        for candidate in [text * 2, text.replace("56.23", "0"), "BUILD SUCCEEDED"]:
            with self.assertRaises(ValueError):
                apple.run("A", self.root, lambda *a, **kw: candidate, {})

    def test_nuke(self):
        calls = []

        def fake(name, argv, cwd):
            calls.append(argv)
            return nuke_fixture(name, argv, cwd)

        apple.run("B", self.root, fake, self.meta)
        self.assertEqual(self.meta["test_count"], 3)
        self.assertEqual(self.meta["simulator"]["initial_state"], "Shutdown")
        self.assertEqual(list(self.meta["suites"]), list(apple.SCHEMES))
        self.assertEqual(calls[1][-3:], ["bootstatus", "D1", "-b"])
        tests = [cmd for cmd in calls if "test-without-building" in cmd]
        self.assertEqual(len(tests), 3)
        for command in tests:
            self.assertIn("platform=iOS Simulator,id=D1", command)
            self.assertNotIn("-retry-tests-on-failure", command)
            self.assertEqual(command[command.index("-parallel-testing-enabled") + 1], "NO")

    def test_bad_xcresult(self):
        def fake(name, argv, cwd):
            if name.endswith("_summary"):
                return '{"passedTests": 2, "failedTests": 0}'
            return nuke_fixture(name, argv, cwd)
        with self.assertRaisesRegex(ValueError, "conflicting"):
            apple.run("B", self.root, fake, self.meta)

    def test_phone(self):
        with self.assertRaises(ValueError):
            apple._phone({"devices": {"iOS-27": [DEVICE]}})
        with self.assertRaises(ValueError):
            apple._phone({"devices": {apple.RUNTIME: [dict(DEVICE, isAvailable=False)]}})
        devices = [DEVICE, dict(DEVICE, udid="D2", state="Booted")]
        self.assertEqual(apple._phone({"devices": {apple.RUNTIME: devices}})["udid"], "D2")

    def test_swift(self):
        apple.run("C", self.root, lambda *a, **kw: SWIFT, self.meta)
        self.assertEqual(self.meta["test_count"], 1)
        self.assertEqual(len(self.meta["suites"]["SwiftFormatTests"]["skipped"]), 1)
        second = {}
        apple._swift_results(SWIFT.replace("RuleB", "RuleC"), second)
        self.assertNotEqual(self.meta["test_digest"], second["test_digest"])
        for candidate in ["", SWIFT.replace("2 tests", "4 tests"),
                          SWIFT.replace("passed", "failed"), SWIFT.replace("RuleB", "RuleA")]:
            with self.assertRaises(ValueError):
                apple._swift_results(candidate, {})

    def test_reject_old_build(self):
        (self.root / ".build").mkdir()
        with self.assertRaises(ValueError):
            apple.run("C", self.root, None, self.meta)

    def test_digest_order(self):
        rows = [("b", "Passed"), ("a", "Passed")]
        apple._record(self.meta, "fixture", rows)
        second = {}
        apple._record(second, "fixture", reversed(rows))
        self.assertEqual(self.meta, second)
        for candidate in [[], [("a", "Skipped")], [("a", "Failed")]]:
            with self.assertRaises(ValueError):
                apple._record({}, "fixture", candidate)


if __name__ == "__main__":
    unittest.main()
