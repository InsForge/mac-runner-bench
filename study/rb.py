"""Workload E. Run the three RunnersBench v6 CI functions on macOS arm64.

The caller checks out lockyer-labs/runnersbench at 05af19d4eb45aab99dc9f96590a3d99394cef942.
Use its original timing regions. Skip unrelated warmups, diagnostics and cache IO.
Tool verification runs as setup and is included in whole-job time.
"""
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import platform
import sys
import tempfile

SCRIPT_SHA256 = "1195ed5cbbd9a3c77f017760cd4afd09ee2aa2664f717ffeef9d67579ec169b6"
REDIS = "1a2574ce1551d3de6e0b4a56756c0fdbc6659e4f"
POSTHOG = "d6c597dcce1ddda132844d43f99c90a604fef6df"
ZOD = "b500a2ee95134f81d74da7911d7378dd2853d042"
# Digests from the corresponding GitHub release assets and the signed Node.js
# 24.23.0 release manifest. The pinned Zod install uses its frozen lockfile.
TOOLS = {
    "ruff-aarch64-apple-darwin.tar.gz": "a2881af26fd1d19f4932c4ddf1e70b4e0efcf48513c5dae082564e03f0b467a3",
    "oxlint-aarch64-apple-darwin.tar.gz": "6045c729ac1d31f2a7f02ec784c5c56199d0ae1065ddf6515b0f0271e320ad73",
    "nub-darwin-arm64.tar.gz": "9d27ebec48e3d90e86ea35c088ddaf2f87b8b466e047722cb9c96e333e5a5252",
    "node-v24.23.0-darwin-arm64.tar.gz": "fceeebf57c1f4f18aa6aa92114e60e3a55fa8a31210fffac52a2886b24a957c6",
}
EXPECTED = {
    "compile_redis": {"version": "8.10.3", "commit": REDIS},
    "posthog_lint": {"commit": POSTHOG, "ruff": "0.15.22", "oxlint": "1.78.0"},
    "zod_test": {"commit": ZOD, "tests": 8323, "node": "24.23.0", "nub": "0.8.3"},
}


def _sha(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _load(root):
    script = root / "bench" / "run.py"
    if _sha(script) != SCRIPT_SHA256:
        raise ValueError("RunnersBench script differs from the pinned version")
    spec = importlib.util.spec_from_file_location("runnersbench_v6", str(script))
    rb = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rb)
    if rb.BENCHMARK_VERSION != 6:
        raise ValueError("Expected RunnersBench v6")

    # The upstream VERSION string selects the directory produced by tar.
    # Use an immutable commit as its name, corresponding to the tag 8.10.3.
    rb.REDIS_VERSION = REDIS
    rb.REDIS_URL = f"https://codeload.github.com/redis/redis/tar.gz/{REDIS}"
    sources = {rb.REDIS_URL, rb.POSTHOG_URL, rb.ZOD_URL}
    curl = rb.curl

    def checked(url, dest):
        filename = url.rsplit("/", 1)[-1]
        if url not in sources and filename not in TOOLS:
            raise ValueError(f"Unexpected RunnersBench download: {url}")
        info = curl(url, dest)
        if filename in TOOLS and _sha(dest) != TOOLS[filename]:
            raise ValueError(f"SHA-256 verification failed for {filename}")
        return info

    rb.curl = checked
    return rb


def _validate(name, data):
    seconds = data.get("seconds")
    if ("error" in data or "skipped" in data or type(seconds) not in (int, float)
            or not math.isfinite(seconds) or seconds <= 0):
        raise ValueError(f"Invalid RunnersBench result for {name}: {data!r}")
    for k, value in EXPECTED[name].items():
        if data.get(k) != value:
            raise ValueError(f"{name} {k} expected {value!r}, got {data.get(k)!r}")


def _single(root, name, output):
    if (platform.system(), platform.machine()) != ("Darwin", "arm64"):
        raise RuntimeError("This workload expects a native Apple Silicon macOS process")
    if name not in EXPECTED:
        raise ValueError(name)
    rb = _load(root)
    with tempfile.TemporaryDirectory(prefix="rb-") as work:
        data = getattr(rb, "bench_" + name)(work)
    if name == "compile_redis":
        data["commit"] = data["version"]
        data["version"] = "8.10.3"
    _validate(name, data)
    result = json.dumps(data, allow_nan=False, sort_keys=True)
    print(result, flush=True)
    output.write_text(result, encoding="utf-8")


def run(case, root, step, metadata):
    if case != "E":
        raise ValueError(case)
    root = Path(root).resolve()
    results = metadata["runnersbench"] = {}
    metadata["runnersbench_scope"] = "v6-ci-subset"
    with tempfile.TemporaryDirectory(prefix="rb-results-") as temp:
        for name in EXPECTED:
            output = Path(temp) / f"{name}.json"
            step(name, [sys.executable, "-I", "-B", str(Path(__file__).resolve()),
                        str(root), name, str(output)], cwd=root)
            data = json.loads(output.read_text(encoding="utf-8"))
            _validate(name, data)
            results[name] = data
    metadata["tests"] = results["zod_test"]["tests"]
    metadata["ci_seconds"] = sum(r["seconds"] for r in results.values())


if __name__ == "__main__":
    _single(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]))
