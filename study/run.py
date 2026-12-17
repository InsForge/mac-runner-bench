"""Measure pinned macOS workloads in a fresh GitHub Actions job. Python 3.9+."""
import hashlib
import json
import os
import platform
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

SOURCES = {
    "A": ("devMEremenko/XcodeBenchmark", "c1a951ac67aaaf05b558851de94c1f7dba2fa20f"),
    "B": ("kean/Nuke", "569994959b7b8a79559cd6237cab788c1ff9a420"),
    "C": ("nicklockwood/SwiftFormat", "9c82dcb15307ba06795d31788d3467d9a375e3e7"),
    "D": ("BurntSushi/ripgrep", "af60c2de9d85e7f3d81c78601669468cf02dabab"),
    "E": ("lockyer-labs/runnersbench", "05af19d4eb45aab99dc9f96590a3d99394cef942"),
}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def rust(root, step, m):
    # The runner images already ship this exact Rust version. Fail on drift.
    info = step("rust-toolchain", ["rustc", "-vV"], cwd=root)
    cargo = step("cargo-toolchain", ["cargo", "--version"], cwd=root)
    m.update(rustc=info.strip(), cargo=cargo.strip())
    require("release: 1.100.1" in info and "host: aarch64-apple-darwin" in info
            and "20ddd0171" in info and "cargo 1.100." in cargo, "unexpected Rust")
    env = dict(CARGO_HOME=str(root.parent / "cargo"),
               CARGO_TARGET_DIR=str(root / "target"), RUSTC_WRAPPER="",
               CARGO_INCREMENTAL="0", CARGO_TERM_COLOR="never")
    step("cargo-fetch", ["cargo", "fetch", "--locked"], cwd=root, env=env)
    step("cargo-build", ["cargo", "build", "--release", "--frozen", "--bin", "rg"], cwd=root, env=env)
    exe = str(root / "target/release/rg")
    m["binary"] = step("artifact", ["file", exe]).strip().split(": ")[-1]
    require("arm64" in m["binary"], "wrong binary architecture")
    m["version"] = step("version", [exe, "--version"]).splitlines()[0]
    require(m["version"].startswith("ripgrep 15.1.0"), "wrong binary")
    sample = root / "fixture.txt"
    sample.write_text("skip\nmacOS CI\nmacOS CI 2\nCI\n")
    results = step("validate", [exe, "-n", "^macOS CI", str(sample)])
    require(results.splitlines() == ["2:macOS CI", "3:macOS CI 2"], "incorrect search result")
    m["output_sha256"] = hashlib.sha256(results.encode()).hexdigest()

def run(case, rep, label):
    repo, sha = SOURCES[case]
    require(label in ("macos-26", "instabox-macos") and 1 <= rep <= 10, "invalid assignment")
    base = Path(tempfile.mkdtemp(dir=os.environ["RUNNER_TEMP"]))
    root = base / "source"
    out = Path("measurements").absolute()
    out.mkdir(exist_ok=False)
    m = dict(case=case, rep=rep, runner=label, repository=repo, sha=sha, success=False,
             commit=os.environ["GITHUB_SHA"], run=os.environ["GITHUB_RUN_ID"],
             attempt=int(os.environ["GITHUB_RUN_ATTEMPT"]), steps=[], python=platform.python_version())
    def step(name, argv, cwd=None, env=None):
        print(f"+ {name}", flush=True)
        start = time.monotonic()
        p = subprocess.run(argv, cwd=cwd or root, env={**os.environ, **(env or {})},
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        elapsed = round(time.monotonic() - start, 4)
        m["steps"].append(dict(name=name, seconds=elapsed, code=p.returncode))
        s = p.stdout.decode(errors="replace")
        print(f"  {elapsed:.3f}s | exit {p.returncode}", flush=True)
        # All transcripts are ephemeral. Only the compact result is uploaded.
        (base / f"{len(m['steps']):02}.log").write_bytes(p.stdout)
        if p.returncode:
            print("\n".join("  | " + line[:500] for line in s[-4000:].splitlines()), flush=True)
            raise RuntimeError(f"{name} failed ({p.returncode})")
        return s
    def get(*args):
        return subprocess.check_output(args, text=True).strip()
    try:
        m.update(cpu=get("sysctl", "-n", "machdep.cpu.brand_string"),
                 cores=int(get("sysctl", "-n", "hw.logicalcpu")),
                 bytes=int(get("sysctl", "-n", "hw.memsize")), arch=get("uname", "-m"),
                 macos=get("sw_vers", "-productVersion"), os_build=get("sw_vers", "-buildVersion"),
                 disk_free=shutil.disk_usage(base).free, image=os.getenv("ImageVersion", "unknown"))
        require(m["arch"] == "arm64" and m["macos"].startswith("26."), "wrong platform")
        root.mkdir()
        m["xcode"] = step("xcode", ["xcodebuild", "-version"]).strip()
        require(m["xcode"].splitlines() == ["Xcode 26.6", "Build version 17F113"], "different Xcode")
        if case in "ABC":
            m["swift"] = step("swift", ["xcrun", "swift", "--version"]).strip()
        step("init", ["git", "init", "-q"])
        step("fetch", ["git", "fetch", "--no-tags", "--depth=1", f"https://github.com/{repo}.git", sha])
        step("checkout", ["git", "checkout", "--detach", "-q", "FETCH_HEAD"])
        require(get("git", "-C", str(root), "rev-parse", "HEAD") == sha, "source drift")
        m["locks"] = {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
                      for name in ("Package.resolved", "Podfile.lock", "Cargo.lock")
                      for p in root.rglob(name)}
        if case in "ABC":
            import apple
            apple.run(case, root, step, m)
        elif case == "D":
            rust(root, step, m)
        elif case == "E":
            import rb
            rb.run(case, root, step, m)
        m["success"] = True
    except Exception as exc:
        m["error"] = str(exc)[:500]
        raise
    finally:
        encoded = json.dumps(m, separators=(",", ":"), allow_nan=False)
        (out / "sample.json").write_text(encoded + "\n")
        print("MAC_SAMPLE " + encoded, flush=True)

if __name__ == "__main__":
    run(sys.argv[1], int(sys.argv[2]), sys.argv[3])
