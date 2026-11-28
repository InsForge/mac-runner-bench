"""Side-by-side table of every bench-*.json, with final job times from the API."""
import glob, json, os, sys, urllib.request, datetime as dt

def api(path):
    req = urllib.request.Request(
        f"{os.environ['GITHUB_API_URL']}/repos/{os.environ['GITHUB_REPOSITORY']}{path}",
        headers={"Authorization": f"Bearer {os.environ['GH_TOKEN']}", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)

ts = lambda s: dt.datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None
run = api(f"/actions/runs/{os.environ['GITHUB_RUN_ID']}")
jobs = api(f"/actions/runs/{os.environ['GITHUB_RUN_ID']}/attempts/{os.environ['GITHUB_RUN_ATTEMPT']}/jobs?per_page=100")["jobs"]
byname = {j["name"]: j for j in jobs}
results = {}
for p in glob.glob("results/**/bench-*.json", recursive=True):
    d = json.load(open(p)); results[d["runner_label"]] = d

labels = json.loads(os.environ["RUNNERS"])
hdr = "| Runner | Status | Queue s | Job total s | Build+test s | macOS | CPU | Cores | RAM GB | Xcode | Free disk |"
lines = [hdr, "|---" * 11 + "|"]
for l in labels:
    j = byname.get(f"bench ({l})", {}); d = results.get(l, {})
    q = tot = ""
    if j.get("started_at"):
        q = round((ts(j["started_at"]) - ts(run["created_at"])).total_seconds())
        if j.get("completed_at"):
            tot = round((ts(j["completed_at"]) - ts(j["started_at"])).total_seconds())
    disk = (d.get("disk_root") or "").split()
    lines.append("| " + " | ".join(str(x) for x in [
        l, j.get("conclusion") or j.get("status", "?"), q, tot, d.get("build_test_seconds", ""),
        d.get("macos", ""), d.get("cpu", ""), d.get("ncpu", ""), d.get("ram_gb", ""),
        d.get("xcodebuild_version", ""), disk[3] if len(disk) > 3 else ""]) + " |")
md = "## Runner comparison\n\n" + "\n".join(lines) + "\n"
open(os.environ["GITHUB_STEP_SUMMARY"], "a").write(md)
print(md)
json.dump({"run": run["html_url"], "jobs": {l: {k: byname.get(f"bench ({l})", {}).get(k) for k in ("status","conclusion","created_at","started_at","completed_at")} for l in labels}, "results": results}, open("combined.json", "w"), indent=2)
