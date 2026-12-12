#!/usr/bin/env python3
"""Follow one job of the newest ci-bench run of this commit: print each step as it ends, with its seconds.
  python3 bench/watch_job.py <runner label>
Reads only the GitHub API (job and step timestamps)."""
import json, subprocess, sys, time, datetime as dt
REPO = 'InsForge/mac-runner-bench'
label = sys.argv[1]
def gh(*a):
    try: return subprocess.check_output(['gh', *a], text=True, stderr=subprocess.DEVNULL)
    except subprocess.CalledProcessError: return ''
def ts(s): return dt.datetime.fromisoformat(s.replace('Z', '+00:00'))
def mmss(s): s = int(s); return f'{s // 60}:{s % 60:02d}'
G, D, B, Y, X = '\033[32m', '\033[2m', '\033[1m', '\033[33m', '\033[0m'
sha = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
print(f'{B}runs-on: {label}{X}   {D}commit {sha[:7]}{X}')
job = None
while job is None:
    runs = json.loads(gh('run', 'list', '--repo', REPO, '--commit', sha, '--workflow', 'ci-bench.yml', '--json', 'databaseId', '--limit', '1') or '[]')
    if runs:
        jobs = json.loads(gh('api', f'repos/{REPO}/actions/runs/{runs[0]["databaseId"]}/jobs') or '{"jobs":[]}')['jobs']
        job = next((j for j in jobs if j['name'] == f'ios ({label})'), None)
    if job is None: time.sleep(1.5)
jid, seen, waited = job['id'], set(), False
SKIP = ('Post ', 'Complete job')
while True:
    j = json.loads(gh('api', f'repos/{REPO}/actions/jobs/{jid}') or 'null')
    if not j: time.sleep(1.5); continue
    now = dt.datetime.now(dt.timezone.utc)
    if j['status'] == 'queued':
        sys.stdout.write(f'\r{Y}●{X} waiting for a machine  {mmss((now - ts(j["created_at"])).total_seconds())} '); sys.stdout.flush(); time.sleep(1); continue
    if not waited:
        waited = True
        print(f'\r{G}✓{X} machine ready            {D}waited {int((ts(j["started_at"]) - ts(j["created_at"])).total_seconds())} s{X}   ')
    running = ''
    for s in j['steps']:
        if s['name'].startswith(SKIP): continue
        if s['status'] == 'completed' and s['name'] not in seen:
            seen.add(s['name'])
            secs = int((ts(s['completed_at']) - ts(s['started_at'])).total_seconds())
            mark = f'{G}✓{X}' if s['conclusion'] == 'success' else '✗'
            print(f'\r{mark} {s["name"][:34]:<34} {secs:>4} s   ')
        elif s['status'] == 'in_progress': running = s['name']
    if j['status'] == 'completed':
        wall = int((ts(j['completed_at']) - ts(j['started_at'])).total_seconds())
        print(f'\r{B}{G if j["conclusion"] == "success" else ""}{j["conclusion"]} in {wall // 60}m{wall % 60:02d}s{X}                         ')
        break
    sys.stdout.write(f'\r{Y}●{X} {running[:34]:<34} {D}{mmss((now - ts(j["started_at"])).total_seconds())}{X} '); sys.stdout.flush()
    time.sleep(1)
