"""Pinned Apple workloads. The driver supplies a fresh checkout and validates Xcode."""

import hashlib
import json
import re

RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-26-5"
DEVICE_TYPE = "com.apple.CoreSimulator.SimDeviceType.iPhone-17"
SCHEMES = ("Nuke", "NukeUI", "NukeExtensions")


def _json(text, key):
    """simctl and xcresulttool can write warnings alongside a JSON document."""
    decoder = json.JSONDecoder()
    for start in re.finditer(r"(?m)^\s*\{", text):
        try:
            obj, _end = decoder.raw_decode(text, start.end() - 1)
        except ValueError:
            continue
        if isinstance(obj, dict) and key in obj:
            return obj
    raise ValueError(f"Missing JSON object with {key}")


def _digest(value):
    payload = json.dumps(value, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def _record(metadata, suite, cases):
    """Use outcomes as well as IDs so runners skipping different tests never match."""
    rows = sorted(cases)
    if not rows or any(not key for key, _ in rows):
        raise ValueError(f"{suite} has no tests or missing test identifiers")
    if len({key for key, _ in rows}) != len(rows):
        raise ValueError(f"Duplicate tests in {suite}")
    passed = sum(status == "Passed" for _, status in rows)
    skipped = [key for key, status in rows if status == "Skipped"]
    failed = [key for key, status in rows if status not in ("Passed", "Skipped")]
    suites = metadata.setdefault("suites", {})
    suites[suite] = {"passed": passed, "skipped": skipped, "failed": failed,
                     "digest": _digest(rows)}
    metadata["test_count"] = sum(s["passed"] + len(s["failed"]) for s in suites.values())
    metadata["test_digest"] = _digest({k: v["digest"] for k, v in suites.items()})
    if failed or not passed:
        raise ValueError(f"{suite} has {passed} passes and {len(failed)} failures or unexpected results")


def _xcode_benchmark(root, step, metadata):
    text = step("xcodebenchmark", ["sh", "benchmark.sh"], cwd=root)
    durations = re.findall(r"(?m)^\*\* BUILD SUCCEEDED \*\* \[([0-9]+(?:\.[0-9]+)?) sec\]\s*$", text)
    if (len(durations) != 1 or float(durations[0]) <= 0
            or "XcodeBenchmark has completed" not in text):
        raise ValueError("Expected a single successful timed XcodeBenchmark build")
    metadata["xcode_build_seconds"] = float(durations[0])


def _phone(inventory):
    devices = [
        device for device in inventory["devices"].get(RUNTIME, [])
        if device.get("deviceTypeIdentifier") == DEVICE_TYPE and device.get("isAvailable")
    ]
    if not devices:
        raise ValueError("Missing available iPhone 17 on iOS 26.5")
    # Prefer the factory-booted device, then the stock name and a stable tie-breaker.
    return min(devices, key=lambda d: (
        d["state"] != "Booted", d["name"] != "iPhone 17", d["udid"]
    ))


def _xc_cases(nodes):
    for node in nodes:
        if node["nodeType"] == "Test Case":
            yield node["nodeIdentifier"], node["result"]
        else:
            yield from _xc_cases(node.get("children", []))


def _read_result(root, step, metadata, scheme, bundle):
    def read(kind, key):
        text = step(f"{scheme}_{kind}", [
            "xcrun", "xcresulttool", "get", "test-results", kind, "--path", str(bundle)
        ], cwd=root)
        return _json(text, key)

    summary = read("summary", "passedTests")
    tree = read("tests", "testNodes")
    _record(metadata, scheme, _xc_cases(tree["testNodes"]))
    entry = metadata["suites"][scheme]
    if (summary["passedTests"] != entry["passed"] or summary["failedTests"] != 0
            or summary.get("skippedTests", 0) != len(entry["skipped"])
            or summary.get("expectedFailures", 0) != 0):
        raise ValueError(f"{scheme} has conflicting test results or failures")


def _nuke(root, step, metadata):
    inventory = step("simulator_list", ["xcrun", "simctl", "list", "devices", "available", "-j"], cwd=root)
    device = _phone(_json(inventory, "devices"))
    udid = device["udid"]
    metadata["simulator"] = {
        "runtime": RUNTIME, "device_type": DEVICE_TYPE,
        "name": device["name"], "initial_state": device["state"], "udid": udid,
    }
    # -b boots the specified device if necessary and waits until it is ready.
    step("simulator_boot", ["xcrun", "simctl", "bootstatus", udid, "-b"], cwd=root)
    scratch = root / ".ci-results"
    scratch.mkdir()
    for scheme in SCHEMES:
        common = ["-project", "Nuke.xcodeproj", "-scheme", scheme,
                  "-destination", f"platform=iOS Simulator,id={udid}",
                  "-derivedDataPath", str(scratch / "DerivedData")]
        step(f"{scheme}_build", ["xcodebuild", "build-for-testing", *common], cwd=root)
        bundle = scratch / f"{scheme}.xcresult"
        try:
            step(f"{scheme}_test", [
                "xcodebuild", "test-without-building", *common,
                "-parallel-testing-enabled", "NO", "-test-timeouts-enabled", "YES",
                "-default-test-execution-time-allowance", "120", "-resultBundlePath", str(bundle),
            ], cwd=root)
        except Exception:
            # Preserve the first test failure, even if the partial result is unreadable.
            if bundle.is_dir():
                try:
                    _read_result(root, step, metadata, scheme, bundle)
                except Exception as error:
                    metadata["result_read_error"] = str(error)
            raise
        _read_result(root, step, metadata, scheme, bundle)


def _swift_results(text, metadata):
    # SwiftFormat has only XCTest targets. Ignore the trailing Swift Testing "0 tests".
    text = re.sub(r"\x1b\[[0-9;]*m", "", text)
    cases = re.findall(r"Test Case '([^'\r\n]+)' (passed|skipped|failed)\b", text)
    counts = re.findall(r"\bExecuted (\d+) tests?,", text)
    if not counts or int(counts[-1]) != len(cases):
        raise ValueError("SwiftPM XCTest total disagrees with the individual outcomes")
    if "SwiftFormatTests" not in text:
        raise ValueError("Missing SwiftFormatTests output")
    _record(metadata, "SwiftFormatTests", ((key, status.title()) for key, status in cases))


def _swiftformat(root, step, metadata):
    if (root / ".build").exists():
        raise ValueError("SwiftFormat requires an empty build directory")
    step("swift_build", ["xcrun", "swift", "build", "--build-tests"], cwd=root)
    # Upstream sets a Git identity for the fixture commits. Scope it to this process.
    env = {"GIT_CONFIG_COUNT": "2", "GIT_CONFIG_KEY_0": "user.name",
           "GIT_CONFIG_VALUE_0": "test user", "GIT_CONFIG_KEY_1": "user.email",
           "GIT_CONFIG_VALUE_1": "test.user@noreply.com"}
    text = step("swift_test", ["xcrun", "swift", "test", "--skip-build"], cwd=root, env=env)
    _swift_results(text, metadata)


def run(case, root, step, metadata):
    """Run the entire job's workload or raise on failure or invalid evidence."""
    implementations = {"A": _xcode_benchmark, "B": _nuke, "C": _swiftformat}
    implementations[case](root.resolve(), step, metadata)
