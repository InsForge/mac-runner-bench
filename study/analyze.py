"""Offline audit of the paired Mac CI study. Run with Python 3.9+."""
import argparse
import csv
import json
import math
import statistics as st
from datetime import datetime
from pathlib import Path
from run import SOURCES, require

BASE = Path(__file__).resolve().parent
GH, IB = "macos-26", "instabox-macos"
NAMES = dict(A="XcodeBenchmark", B="Nuke", C="SwiftFormat", D="ripgrep", E="RunnersBench CI")
# USD per minute in thousandths of a dollar. Round seconds independently for every attempt.
RATE = {GH: 62, IB: 40}
T = [None, 12.7062, 4.3027, 3.1824, 2.7764, 2.5706, 2.4469, 2.3646, 2.3060, 2.2622]
URL = "https://github.com/InsForge/mac-runner-bench/actions/runs/"

def seconds(a,b):
    if not a or not b:
        return None
    dt = lambda t: datetime.fromisoformat(t.replace('Z','+00:00'))
    delta = (dt(b) - dt(a)).total_seconds()
    require(delta >= 0, 'Timestamp order')
    return delta

def estimate(seconds,runner,extra=0):
    if seconds is None:
        return None
    return math.ceil((seconds+extra)/60) * RATE[runner]

def ratio(values):
    if not values:
        return None
    result = dict(n=len(values),factor=math.exp(st.mean(values)))
    if len(values)>1:
        h = T[len(values)-1] * st.stdev(values) / math.sqrt(len(values))
        result['ci95'] = [result['factor'] * math.exp(d) for d in (-h,h)]
    return result

def parse(record):
    s = record['sample'] or {}
    case, n, runner = record['name'].split(' / ')
    n = int(n)
    require(runner == record['label'] and runner in RATE, 'Invalid runner')
    require(case in SOURCES and 1 <= n <= 10 and record['attempt']==1,'Bad assignment')
    ok = record['status']=='success'
    if s:
        require((case,n,runner,record['run'],record['commit'],record['attempt']) ==
                (s['case'],s['rep'],s['runner'],int(s['run']),s['commit'],s['attempt']), 'Assignment mismatch')
        require((s['repository'],s['sha']) == SOURCES[case], 'Pin changed')
    stages={t['name']:t['seconds'] for t in s.get('steps', [])}
    if ok:
        require(s.get('success') and stages and all(x['code']==0 for x in s['steps']), 'No valid sample')
        require(s['arch']=='arm64' and s['macos'].startswith('26.') and
                s['xcode']=='Xcode 26.6\nBuild version 17F113', 'Toolchain drift')
        if case=='A':
            require(0 < s['xcode_build_seconds'] <= stages['xcodebenchmark']+2, 'Invalid Xcode time')
        if case in 'BC':
            require(s['test_count']>0 and s['test_digest'] and
                    all(x['failed']==[] for x in s['suites'].values()), 'Test failure')
        if case=='B':
            require(s['simulator']['runtime'].endswith('iOS-26-5') and
                    s['simulator']['device_type'].endswith('iPhone-17'), 'Simulator mismatch')
        if case=='D':
            require(s['output_sha256']=='5fcfe64b976a1048b1935793b76745392a740530cd9c206e36882d4a3bce295c' and
                    'arm64' in s['binary'] and s['version'].startswith('ripgrep 15.1.0'), 'Rust output mismatch')
        if case=='E':
            from rb import _validate, EXPECTED
            for k in EXPECTED:
                _validate(k, s['runnersbench'][k])
            require(math.isclose(sum(v['seconds'] for v in s['runnersbench'].values()),s['ci_seconds']), 'Subtotal mismatch')
    job=seconds(record['started'],record['ended'])
    wait=seconds(record['run_created'],record['ended'])
    queue=seconds(record['created'],record['started'])
    if ok:
        require(job and wait >= job and job >= sum(stages.values())-2, 'Invalid duration')
    price=estimate(job, runner)
    return dict(case=case, workload=NAMES[case], rep=n, runner=runner, status=record['status'],
                id=record['id'], run=record['run'], url=URL+str(record['run'])+'/job/'+str(record['id']),
                commit=record['commit'], source=SOURCES[case][1], run_created=record['run_created'],
                created=record['created'], started=record['started'], ended=record['ended'],
                cpu=s.get('cpu'), vcpu=s.get('cores'), ram_gib=s.get('bytes',0)/2**30, os=s.get('macos'),
                image=s.get('image'), python=s.get('python'), simulator_initial=s.get('simulator',{}).get('initial_state'),
                list_s=stages.get('simulator_list'), xcode=s.get('xcode','').replace('\n',' '), wait_s=wait, queue_s=queue, job_s=job,
                tests=s.get('test_count',s.get('tests')), digest=s.get('test_digest',s.get('output_sha256')),
                skipped=sum(len(x['skipped']) for x in s['suites'].values()) if s.get('suites') else None,
                boot_s=stages.get('simulator_boot'), xcode_build_s=s.get('xcode_build_seconds'),
                swift_build_s=stages.get('swift_build'), swift_test_s=stages.get('swift_test'),
                rust_build_s=stages.get('cargo-build'), ci_subtotal_s=s.get('ci_seconds'),
                redis_s=s.get('runnersbench',{}).get('compile_redis',{}).get('seconds'),
                posthog_s=s.get('runnersbench',{}).get('posthog_lint',{}).get('seconds'),
                zod_s=s.get('runnersbench',{}).get('zod_test',{}).get('seconds'),
                rate_usd_min=RATE[runner]/1000, rounded_min=math.ceil(job/60) if job is not None else None,
                modeled_usd=price/1000 if price is not None else None, error=s.get('error'))

def summarize(records, partial=False):
    rows, index={}, {}
    for raw in records:
        x=parse(raw)
        key=(x['case'],x['rep'],x['runner'])
        require(key not in rows and x['id'] not in index,'Duplicate assignment')
        rows[key]=x
        index[x['id']]=raw['sample']
    require(partial or len(rows)==100, 'Expected exactly 100 unique attempts')
    results,logs={},{}
    for case in NAMES:
        pairs=[]
        same = []
        for n in range(1,11):
            g,i=(rows.get((case,n,lab)) for lab in (GH,IB))
            if not g or not i:
                continue
            require(g['run']==i['run'] and g['commit']==i['commit'] and g['run_created']==i['run_created'],
                    'Do not pair different dispatches')
            if g['status']!='success' or i['status']!='success':
                continue
            gs,ins = index[g['id']],index[i['id']]
            cols=['locks','xcode','test_count','test_digest','tests','output_sha256','rustc','cargo']
            valid=all(gs.get(k)==ins.get(k) for k in cols)
            if not valid:
                same.append(n)
                continue
            pairs.append((g,i))
            logs[case,n]={k:math.log(g[k]/i[k]) for k in ('wait_s','job_s')}
        if not pairs and partial:
            continue
        obj=results[case]=dict(paired=len(pairs),non_equivalent_rounds=same,
                                valid_rounds=[p[0]['rep'] for p in pairs])
        for which, lab in enumerate((GH,IB)):
            attempts = [row for (letter,_,name),row in rows.items() if name==lab and case==letter]
            success=sum(x['status']=='success' and x['rep'] not in same for x in attempts)
            times=[p[which] for p in pairs]
            stats=obj[lab]=dict(attempts=len(attempts),success=success)
            cols=['job_s','wait_s','queue_s','list_s','boot_s','xcode_build_s','swift_build_s','swift_test_s','rust_build_s',
                  'ci_subtotal_s','redis_s','posthog_s','zod_s']
            for col in cols:
                vals=[t[col] for t in times if t[col] is not None]
                if vals:
                    stats[col] = dict(p50=st.median(vals),min=min(vals),max=max(vals),mean=st.mean(vals))
            if success and all(a['job_s'] is not None for a in attempts):
                for extra in (0,15,30,60):
                    stats['usd_per_1k_plus_'+str(extra)] = sum(estimate(a['job_s'],lab,extra) for a in attempts)/success
        for col in ('wait_s','job_s'):
            values=[logs[case,g['rep']][col] for g,i in pairs]
            obj[col]=ratio(values)
            if values:
                obj[col].update(wins=sum(v>0 for v in values),ties=values.count(0),
                                ratio_of_medians=obj[GH][col]['p50']/obj[IB][col]['p50'])
        if all('usd_per_1k_plus_0' in obj[r] for r in (GH,IB)):
            obj['modeled_savings']=1-obj[IB]['usd_per_1k_plus_0']/obj[GH]['usd_per_1k_plus_0']
    if all(c in results for c in 'ABCD'):
        valid=[n for n in range(1,11) if all((c,n) in logs for c in 'ABCD')]
        mix=results['ABCD']=dict(valid_rounds=valid)
        for col in ('wait_s','job_s'):
            mix[col]=ratio([st.mean(logs[c,n][col] for c in 'ABCD') for n in valid])
        if all('usd_per_1k_plus_0' in results[c][r] for c in 'ABCD' for r in (GH,IB)):
            for r in (GH,IB):
                mix[r]={f'usd_per_1k_plus_{x}':st.mean(results[c][r][f'usd_per_1k_plus_{x}'] for c in 'ABCD')
                        for x in (0,15,30,60)}
            mix['modeled_savings']=1-mix[IB]['usd_per_1k_plus_0']/mix[GH]['usd_per_1k_plus_0']
    return [rows[k] for k in sorted(rows)],results

def release_check(rows, summary):
    """Block publication of the fixed all-success headline if any premise changes."""
    require(len(rows)==100 and len({r['id'] for r in rows})==100, 'Incomplete ledger')
    require(all(r['status']=='success' for r in rows), 'Failures must be reviewed before release')
    for label,cpu,cores,ram in [(GH,'Apple M1 (Virtual)',3,7),(IB,'Apple M6 (Virtual)',6,8)]:
        machines=[r for r in rows if r['runner']==label]
        require(len(machines)==50 and all((r['cpu'],int(r['vcpu']),float(r['ram_gib']))==
                (cpu,cores,ram) for r in machines), 'Runner configuration changed')
    for case in NAMES:
        items=[r for r in rows if r['case']==case]
        require(len(items)==20 and summary[case]['paired']==10, 'Check pair exclusions')
        if case in 'BC':
            require(len({r['digest'] for r in items})==1, 'Test set changed between repetitions')
            require({int(r['tests']) for r in items}=={810 if case=='B' else 4881}, 'Test count changed')
        if case=='B':
            require({int(r['skipped']) for r in items}=={5}, 'Skip count changed')
            require({r['simulator_initial'] for r in items}=={'Shutdown'}, 'Check simulator state')
    require(len(summary['ABCD']['valid_rounds'])==10, 'Incomplete aggregate')

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--partial',action='store_true',help='Validate a work in progress without claiming a full panel')
    ap.add_argument('--data',type=Path,default=BASE/'data')
    ap.add_argument('--release',action='store_true',help='Also verify every claim in the all-success report')
    args=ap.parse_args()
    records=[json.loads(s) for s in (args.data/'current.jsonl').read_text().splitlines()]
    rows,summary=summarize(records,args.partial)
    if args.release:
        release_check(rows,summary)
    with (args.data/'jobs.csv').open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    (args.data/'summary.json').write_text(json.dumps(summary,indent=2,allow_nan=False)+'\n')
    print(len(rows),'unique jobs')
    for letter,obj in summary.items():
        print(letter, obj['valid_rounds'],obj['wait_s'],obj.get('modeled_savings'))

if __name__=='__main__':
    main()
