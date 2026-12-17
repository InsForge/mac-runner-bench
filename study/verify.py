"""Optionally recheck the input ledger against GitHub Actions while logs are retained.
Requires authenticated gh with actions:read. This makes no remote changes.
"""
import argparse
import json
import subprocess
from collections import defaultdict
from pathlib import Path

REPO = 'InsForge/mac-runner-bench'

def api(path, raw=False):
    out=subprocess.check_output(['gh','api','--hostname','github.com','repos/'+REPO+'/actions/'+path], text=True)
    return out if raw else json.loads(out)

def check(data,logs):
    by_run=defaultdict(dict)
    for row in data:
        by_run[row['run']][row['id']]=row
    for run, rows in by_run.items():
        src=api(f'runs/{run}')
        jobs=api(f'runs/{run}/attempts/1/jobs?per_page=100')
        if jobs['total_count']!=len(rows) or set(rows)!={job['id'] for job in jobs['jobs']}:
            raise ValueError(f'Job set changed on {run}')
        for j in jobs['jobs']:
            row=rows[j['id']]
            fields=dict(name=j['name'], run=run, commit=src['head_sha'], run_created=src['created_at'],
                        label=j['labels'][0],created=j['created_at'], started=j['started_at'], ended=j['completed_at'],
                        status=j['conclusion'], attempt=j['run_attempt'])
            for k,v in fields.items():
                if v!=row[k]:
                    raise ValueError(f"Job {j['id']} mismatch for {k}")
            if logs:
                lines=api(f"jobs/{j['id']}/logs",raw=True).splitlines()
                records=[json.loads(x.split('MAC_SAMPLE ',1)[1]) for x in lines if 'MAC_SAMPLE {' in x]
                if records!=([row['sample']] if row['sample'] is not None else []):
                    raise ValueError(f"Log mismatch for {j['id']}")
        print(run,'ok',len(rows),'jobs')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--logs', action='store_true',help='Also compare each logged JSON measurement')
    args=parser.parse_args()
    raw=Path(__file__).resolve().parent/'data'/'current.jsonl'
    check([json.loads(s) for s in raw.read_text().splitlines()],args.logs)
