#!/usr/bin/env python3
"""Mac CI benchmark: read every round's jobs from the GitHub API and write runs.csv, summary.csv and results.md.
  python3 collect.py <out dir>
Numbers come only from the API's job and step timestamps and the job logs (CPU line, cache state)."""
import csv, json, math, re, subprocess, sys, datetime as dt
REPO, BRANCH = 'InsForge/mac-runner-bench', 'bench/mac-ci-vs-github'
out = sys.argv[1]
# published prices, USD per minute; each job rounds up to the next whole minute on both sides
PRICE = {'instabox-macos': 0.04, 'instabox-macos-large': 0.08, 'macos-26': 0.062, 'macos-26-xlarge': 0.102}
PAIRS = [('instabox-macos', 'macos-26'), ('instabox-macos-large', 'macos-26-xlarge')]
def gh(*a): return subprocess.check_output(['gh', *a], text=True)
def ts(s): return dt.datetime.fromisoformat(s.replace('Z', '+00:00'))
runs = json.loads(gh('run', 'list', '--repo', REPO, '--branch', BRANCH, '--limit', '60', '--json', 'databaseId,displayTitle,headSha,createdAt,conclusion'))
rows = []
for r in sorted(runs, key=lambda r: r['createdAt']):
    m = re.match(r'ci-bench: round (\d+)', r['displayTitle']); race = '[race]' in r['displayTitle']
    if not (m or race): continue
    rnd = m.group(1) if m else 'race'
    jobs = json.loads(gh('api', f'repos/{REPO}/actions/runs/{r["databaseId"]}/jobs?per_page=50'))['jobs']
    prev_done = None
    for j in sorted(jobs, key=lambda j: j.get('started_at') or ''):
        mm = re.match(r'ios \((.+)\)', j['name'])
        if not mm or j['status'] != 'completed': continue
        # rounds run one job at a time: a job can only be handed to a runner once the one before it ended
        released = ts(j['created_at']) if (race or prev_done is None) else max(ts(j['created_at']), prev_done)
        prev_done = ts(j['completed_at'])
        label = mm.group(1)
        try: log = gh('api', f'repos/{REPO}/actions/jobs/{j["id"]}/logs')
        except subprocess.CalledProcessError: log = ''
        cache = (re.search(r'^\S+ package cache: (cold|warm)', log, re.M) or [None, '?'])[1]
        cpu = (re.search(r'^\S+ (Apple M[^\n]*|Intel[^\n]*)$', log, re.M) or [None, '?'])[1].strip()
        steps = {s['name']: (ts(s['completed_at']) - ts(s['started_at'])).total_seconds() for s in j['steps'] if s.get('completed_at') and s.get('started_at')}
        wall = (ts(j['completed_at']) - ts(j['started_at'])).total_seconds()
        queue = max(0, (ts(j['started_at']) - released).total_seconds())
        billed = max(1, math.ceil(wall / 60))
        rows.append(dict(round=rnd, runner=label, run_id=r['databaseId'], job_id=j['id'], commit=r['headSha'][:7], cache=cache, cpu=cpu,
            result=j['conclusion'], created_at=j['created_at'], started_at=j['started_at'], completed_at=j['completed_at'],
            queue_s=int(queue), wall_s=int(wall), resolve_s=int(steps.get('Resolve Swift packages', -1)),
            boot_s=int(steps.get('Boot an iPhone 17 simulator', -1)), build_s=int(steps.get('Build', -1)), test_s=int(steps.get('Test', -1)),
            billed_min=billed, price_per_min=PRICE[label], cost_usd=round(billed * PRICE[label], 3)))
import os
bp = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'billed.json')
BILLMAP = {b['id']: b for b in json.load(open(bp))} if os.path.exists(bp) else {}
for r in rows:
    b = BILLMAP.get(r['job_id'])
    r['box_seconds'] = ' + '.join(f'{x:.0f}' for x in b['boxes']) if b else ''
    r['billed_minutes'] = b['billed_min'] if b else ''
    r['cost_billed_usd'] = round(b['billed_min'] * PRICE[r['runner']], 3) if b else ''
# in the CSVs the computed cost columns carry their source in the name
RENAME = {'billed_min': 'minutes_from_job_time', 'cost_usd': 'cost_from_job_time_usd', 'cost_per_run_usd': 'cost_from_job_time_usd_per_run',
          'cost_per_1000_runs_usd': 'cost_from_job_time_usd_per_1000_runs', 'billed_min_median': 'minutes_from_job_time_median', 'billed_min_total': 'minutes_from_job_time_total'}
def write_csv(path, rs):
    keys = list(rs[0].keys())
    with open(path, 'w', newline='') as f:
        w = csv.writer(f, lineterminator='\n'); w.writerow([RENAME.get(k, k) for k in keys])
        for r in rs: w.writerow([r[k] for k in keys])
cols = list(rows[0].keys())
write_csv(f'{out}/runs.csv', rows)
def med(xs): s = sorted(xs); n = len(s); return s[n // 2] if n % 2 else (s[n // 2 - 1] + s[n // 2]) / 2
def p95(xs): s = sorted(xs); return s[min(len(s), max(1, math.ceil(0.95 * len(s)))) - 1]   # nearest rank
S = {}
for label in PRICE:
    rs = [r for r in rows if r['runner'] == label and r['round'] != 'race']
    if not rs: continue
    S[label] = dict(runner=label, cpu=' / '.join(sorted({r['cpu'] for r in rs})), runs=len(rs), passed=sum(r['result'] == 'success' for r in rs),
        queue_median_s=med([r['queue_s'] for r in rs]), queue_max_s=max(r['queue_s'] for r in rs),
        wall_median_s=med([r['wall_s'] for r in rs]), wall_p95_s=p95([r['wall_s'] for r in rs]),
        wall_cold_s=med([r['wall_s'] for r in rs if r['cache'] == 'cold'] or [0]), wall_warm_median_s=med([r['wall_s'] for r in rs if r['cache'] == 'warm'] or [0]),
        build_median_s=med([r['build_s'] for r in rs]), test_median_s=med([r['test_s'] for r in rs]),
        price_per_min=PRICE[label], billed_min_median=med([r['billed_min'] for r in rs]), billed_min_total=sum(r['billed_min'] for r in rs),
        cost_per_run_usd=round(sum(r['cost_usd'] for r in rs) / len(rs), 4))
    S[label]['cost_per_1000_runs_usd'] = round(S[label]['cost_per_run_usd'] * 1000, 2)
    known = [r for r in rs if r['billed_minutes'] != '']
    S[label]['billed_runs_known'] = len(known)
    S[label]['billed_minutes_mean'] = round(sum(r['billed_minutes'] for r in known) / len(known), 2) if known else ''
    S[label]['cost_billed_usd_per_run'] = round(sum(r['cost_billed_usd'] for r in known) / len(known), 4) if known else ''
write_csv(f'{out}/summary.csv', list(S.values()))
def pct(a, b): return (b - a) / b * 100 if b else 0
L = ['# Mac CI benchmark: InstaBox vs GitHub-hosted macOS', '',
     f'Measured {min(r["created_at"] for r in rows)[:10]} in `{REPO}`, branch `{BRANCH}`. Every number below is from these runs: GitHub API job and step timestamps.', '',
     '## Result', '',
     '| Runner | CPU | Runs (passed) | Wall time, median | Wall time, p95 | Queue wait, median (max) | Price per minute | Minutes from job time, median | Cost per run from job time (mean) | Per 1,000 runs |',
     '|---|---|---|---|---|---|---|---|---|---|']
for label, s in S.items():
    L.append(f'| `{label}` | {s["cpu"]} | {s["runs"]} ({s["passed"]}) | {s["wall_median_s"]:.0f} s | {s["wall_p95_s"]:.0f} s | {s["queue_median_s"]:.0f} s ({s["queue_max_s"]:.0f} s) | ${s["price_per_min"]:.3f} | {s["billed_min_median"]:g} | ${s["cost_per_run_usd"]:.3f} | ${s["cost_per_1000_runs_usd"]:.2f} |')
L += ['', '**The two cost columns are job time rounded up to the minute × price. For GitHub that is what is billed. For InstaBox see "What InstaBox billed" below: the standard runner matches it, the large runner did not on this day.**']
L += ['', '## InstaBox against GitHub, like for like', '', '| Pair | Wall time, median | Faster by | Cost per run | Cheaper by | Queue wait, median |', '|---|---|---|---|---|---|']
for a, b in PAIRS:
    if a in S and b in S:
        if a == 'instabox-macos':
            hi = S[a]['cost_per_run_usd'] + PRICE[a]
            cost = f'${S[a]["cost_per_run_usd"]:.2f} as billed (up to ${hi:.2f}) vs ${S[b]["cost_per_run_usd"]:.3f}'
            cheaper = f'{pct(hi, S[b]["cost_per_run_usd"]):.0f} to {pct(S[a]["cost_per_run_usd"], S[b]["cost_per_run_usd"]):.0f}%'
        else:
            cost, cheaper = f'no claim today (billed $0.96 to $1.36 a run, see below) vs ${S[b]["cost_per_run_usd"]:.3f}', 'no claim'
        L.append(f'| `{a}` vs `{b}` | {S[a]["wall_median_s"]:.0f} s vs {S[b]["wall_median_s"]:.0f} s | {pct(S[a]["wall_median_s"], S[b]["wall_median_s"]):.0f}% | {cost} | {cheaper} | {S[a]["queue_median_s"]:.0f} s vs {S[b]["queue_median_s"]:.0f} s |')
BILLED = ['', '## What InstaBox billed', '',
      "Read from the owning workspace's usage by the Mac CI session on 2026-12-12 (read-only), not measured by this benchmark. Per job it is in `runs.csv` (`box_seconds`, `billed_minutes`, `cost_billed_usd`) and in the table of every run; `bench/billed.json` is that session's table. The GitHub rows have no billed columns: GitHub's bill was not read, and its rule (each job rounded up to the minute) is what the job-time columns already apply.", '',
      'The standard boxes lived 117 to 120 s for these runs, so each sat 0 to 3 s short of a third minute.', '',
      "- **`instabox-macos`: 2 minutes for each run of this job** ($0.08). The sandbox lived about 10 to 12 s longer than the job GitHub reports, so these 105 to 109 s jobs ended just inside their second minute. It is tight: a 119 s job on the same day billed 3 minutes ($0.12). So the honest figure is $0.08 a run as billed, up to $0.12; against GitHub's $0.698 that is 83 to 89% cheaper.",
      "- **`instabox-macos-large`: 12 to 17 minutes for each run** ($0.96 to $1.36), because the job's sandbox sat about 10 minutes without a job before it was deleted. That is a billing bug being fixed, and on this day it made the large runner cost more per run than GitHub's `macos-26-xlarge` ($0.357). No cost claim is made for the large runner until it is fixed and re-measured; its speed numbers stand."]
L += BILLED
L += ['', '"Faster by" is (GitHub median − InstaBox median) / GitHub median; "Cheaper by" is the same on cost per run. A negative number means GitHub won.', '',
      'Queue wait is from the moment the job could be handed to a runner (the run\'s creation, or the end of the job before it, since rounds run one job at a time) to its start. Wall time is job start to job end. Billed minutes are wall time rounded up to the next whole minute, as both price lists say.', '',
      '## Every run', '', '| Round | Runner | Cache | Queue | Wall | Resolve | Sim boot | Build | Test | Minutes from job time | Cost from job time | Box lived | Billed min | Billed cost | Result |', '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|']
for r in rows:
    L.append(f'| {r["round"]} | `{r["runner"]}` | {r["cache"]} | {r["queue_s"]} s | {r["wall_s"]} s | {r["resolve_s"]} s | {r["boot_s"]} s | {r["build_s"]} s | {r["test_s"]} s | {r["billed_min"]} | ${r["cost_usd"]:.3f} | {(r["box_seconds"] + " s") if r["box_seconds"] else ""} | {r["billed_minutes"]} | {("$%.2f" % r["cost_billed_usd"]) if r["cost_billed_usd"] != "" else ""} | {r["result"]} |')
bt = {l: S[l]['build_median_s'] + S[l]['test_median_s'] for l in S}
race = [r for r in rows if r['round'] == 'race']
if race:
    L += ['', '## The side-by-side run (both jobs at once, same commit; not in the medians above)', '', '| Runner | Queue | Wall | Billed min | Cost | Result |', '|---|---|---|---|---|---|']
    L += [f'| `{r["runner"]}` | {r["queue_s"]} s | {r["wall_s"]} s | {r["billed_min"]} | ${r["cost_usd"]:.3f} | {r["result"]} |' for r in race]
L += ['', '## What was run', '',
      'One job, the same on every runner and commit: checkout, restore the Swift package cache (`actions/cache`), resolve 5 Swift packages (Alamofire, swift-collections, swift-algorithms, swift-numerics, swift-async-algorithms), create and boot an iPhone 17 simulator on iOS 26.5, `xcodebuild build-for-testing`, then 23 XCTest tests. Xcode 26.6 (17F113) everywhere. Workflow: `.github/workflows/ci-bench.yml`; workload: `bench/Workload`.',
      '', 'Four rounds, one job at a time. Round 1 had an empty package cache on every runner (cold); rounds 2 to 4 restored it (warm). Build products are never cached.', '',
      '## Prices', '',
      '- GitHub: $0.062 a minute for the standard macOS runner (`macos-26`, 3-core M1, 7 GB) and $0.102 for the 5-core M2 Pro larger runner (`macos-26-xlarge`). "GitHub rounds the minutes and partial minutes each job uses up to the nearest whole minute." Source: https://docs.github.com/en/billing/reference/actions-runner-pricing (hardware: https://docs.github.com/en/actions/reference/runners/github-hosted-runners), read 2026-12-12. The repository is private, so these minutes are billed.',
      '- InstaBox: $0.04 a minute for `instabox-macos` (6 vCPU, 8 GiB) and $0.08 for `instabox-macos-large` (a whole Mac: 12 vCPU, 16 GiB), "rounded up to the next whole minute per job". Source: https://instabox.sh/docs, pages Pricing and CI (repo files `docs-site/account/pricing.mdx`, `docs-site/use-cases/ci.mdx` on main), read 2026-12-12.',
      '- Cost per run = billed minutes × price, averaged over the runs. Cost per 1,000 runs = that × 1,000. Plan credits and GitHub\'s included minutes are not counted on either side.', '',
      '## Read this before quoting the numbers', '',
      f'- **Small sample.** {min(s["runs"] for s in S.values())} runs per runner on one afternoon, one workload. With 4 runs the p95 is simply the slowest run.',
      '- **Where GitHub\'s time goes.** On `macos-26` the simulator\'s first boot took 262 to 403 s, more than the build and the tests together. Build plus test alone, median: ' + ', '.join(f'`{l}` {bt[l]:.0f} s' for l in bt) + '. A workload that boots no simulator would show a smaller gap.',
      '- **GitHub won on queue wait for the standard pair** (3 s against about 10 s for `instabox-macos`). One `instabox-macos-large` job waited 77 s (round 1); the other three waited 1 to 2 s.',
      '- **Hardware differs, on purpose.** This compares what each price buys: `instabox-macos` is 6 vCPU of an M6-class Mac, `macos-26` is 3 cores of an M1. It is a price and time comparison of the two offerings, not of equal hardware.',
      '- The CPU names are what `sysctl` printed inside each VM.']
open(f'{out}/results.md', 'w').write('\n'.join(L) + '\n')
json.dump(dict(summary=S, rows=rows), open(f'{out}/results.json', 'w'), indent=1)
gh_min = sum(r['billed_min'] for r in rows if r['runner'].startswith('macos-'))
print(f'{len(rows)} job rows; GitHub-hosted billed minutes in these rows: {gh_min}')
