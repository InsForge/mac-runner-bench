"""Builds bench-<label>.json from the environment and the GitHub API. Never fails the job."""
import datetime as dt, json, os, subprocess, sys, urllib.request

def sh(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=120).stdout.strip()
    except Exception as e:
        return f"error: {e}"

def ver(cmd):
    tool = cmd.split()[0]
    if not sh(f"command -v {tool}"):
        return "missing"
    out = sh(f"{cmd} 2>&1").splitlines()
    return out[0] if out else "missing"

def ts(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None

def api(path):
    req = urllib.request.Request(
        f"{os.environ['GITHUB_API_URL']}/repos/{os.environ['GITHUB_REPOSITORY']}{path}",
        headers={"Authorization": f"Bearer {os.environ['GH_TOKEN']}", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)

label = os.environ["RUNNER_LABEL"]
now = dt.datetime.now(dt.timezone.utc)
timing = {}
try:
    run = api(f"/actions/runs/{os.environ['GITHUB_RUN_ID']}")
    jobs = api(f"/actions/runs/{os.environ['GITHUB_RUN_ID']}/attempts/{os.environ['GITHUB_RUN_ATTEMPT']}/jobs?per_page=100")["jobs"]
    job = next((j for j in jobs if j["name"] == f"bench ({label})"), None)
    run_created = ts(run["created_at"])
    if job:
        started = ts(job["started_at"])
        timing = {
            "run_created_at": run["created_at"],
            "job_created_at": job["created_at"],
            "job_started_at": job["started_at"],
            "queue_seconds_from_run_created": round((started - run_created).total_seconds()),
            "queue_seconds_from_job_created": round((started - ts(job["created_at"])).total_seconds()),
            "job_seconds_until_summary": round((now - started).total_seconds()),
        }
except Exception as e:
    timing = {"error": str(e)}

mem = sh("sysctl -n hw.memsize")
xcodes = [l for l in sh("ls /Applications").splitlines() if "xcode" in l.lower()]
data = {
    "runner_label": label,
    "runner_name": os.environ.get("RUNNER_NAME"),
    "macos": sh("sw_vers -productVersion") + " (" + sh("sw_vers -buildVersion") + ")",
    "arch": sh("uname -m"),
    "cpu": sh("sysctl -n machdep.cpu.brand_string"),
    "ncpu": int(sh("sysctl -n hw.ncpu") or 0),
    "ram_gb": round(int(mem) / 2**30, 1) if mem.isdigit() else None,
    "disk_root": sh("df -h / | tail -1"),
    "xcode_apps": xcodes,
    "xcode_selected": sh("xcode-select -p"),
    "xcodebuild_version": " ".join(sh("xcodebuild -version").splitlines()),
    "sim_runtimes": [l for l in sh("xcrun simctl list runtimes").splitlines()[1:] if l.strip()],
    "simulator_used": os.environ.get("SIM_NAME"),
    "versions": {t: ver(c) for t, c in {
        "node": "node --version", "python3": "python3 --version", "ruby": "ruby --version",
        "go": "go version", "java": "java -version", "rustc": "rustc --version",
        "dotnet": "dotnet --version", "swift": "swift --version", "brew": "brew --version",
        "pod": "pod --version", "fastlane": "fastlane --version", "gh": "gh --version",
        "aws": "aws --version", "az": "az version"}.items()},
    "brew_formula_count": len(sh("brew list --formula").split()),
    "brew_casks": sh("brew list --cask").split(),
    "timing": timing,
    "build_test_seconds": int(os.environ.get("BUILD_SECONDS") or -1),
    "build_test_result": os.environ.get("BUILD_RESULT", "unknown"),
    "sim_boot_seconds": int(os.environ.get("SIM_SECONDS") or -1),
}
out = f"bench-{label}.json"
with open(out, "w") as f:
    json.dump(data, f, indent=2)

t = timing
rows = [
    ("Runner", label), ("macOS", data["macos"]), ("CPU", f"{data['cpu']} ({data['ncpu']} cores, {data['arch']})"),
    ("RAM", f"{data['ram_gb']} GB"), ("Disk /", data["disk_root"]),
    ("Xcode", data["xcodebuild_version"]), ("Xcode apps", ", ".join(xcodes)),
    ("Sim runtimes", len(data["sim_runtimes"])), ("Simulator", data["simulator_used"]),
    ("Queue (run created to start)", f"{t.get('queue_seconds_from_run_created')} s"),
    ("Job time to summary", f"{t.get('job_seconds_until_summary')} s"),
    ("Build + test", f"{data['build_test_seconds']} s ({data['build_test_result']})"),
    ("Brew formulae", data["brew_formula_count"]),
]
with open(os.environ.get("GITHUB_STEP_SUMMARY", "/dev/stdout"), "a") as f:
    f.write(f"## {label}\n\n| | |\n|---|---|\n")
    f.writelines(f"| {k} | {v} |\n" for k, v in rows)
    f.write("\n<details><summary>Tool versions</summary>\n\n")
    f.writelines(f"- {k}: `{v}`\n" for k, v in data["versions"].items())
    f.write("\n</details>\n")
print(json.dumps(data, indent=2))
