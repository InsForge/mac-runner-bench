# The same macOS CI jobs on GitHub M1 and InstaBox M6

**December 17, 2026 · 10:33–12:12 UTC · Measured by InstaBox**

We ran five workloads on two standard Mac runner configurations, ten times each. Both jobs in each pair used the same commit, Xcode build and commands. 100 of 100 jobs succeeded. InstaBox returned a result first in **50 of 50 comparable pairs** across all five workloads.

For a clean iOS build with XcodeBenchmark, median time to a result went from **20m 8.5s to 3m 28.5s**. For Nuke, a real open-source image library, the time to build and run 810 tests went from **10m 59.5s to 1m 59s**. Those numbers include queueing, setup and cleanup.

[All job records](data/jobs.csv) · [Machine-readable measurements](data/current.jsonl) · [Analysis](analyze.py) · [Protocol](PROTOCOL.md) · [Paired runs](#inspect-the-runs) · [Check the observed ranges](#did-the-times-overlap)

## Did the times overlap?

For every workload in this sample, **InstaBox’s slowest result arrived sooner than GitHub’s fastest**. These are the observed extremes of ten runs per provider and workload, with queueing included. They are not bounds on future results.

| Workload | Slowest InstaBox | Fastest GitHub | Gap |
|---|---:|---:|---:|
| XcodeBenchmark | 4m 8s | 12m 42s | 8m 34s |
| Nuke iOS | 2m 10s | 5m 28s | 3m 18s |
| SwiftFormat | 1m 36s | 3m 13s | 1m 37s |
| ripgrep | 39s | 44s | 5s |
| RunnersBench CI | 2m 2s | 4m 52s | 2m 50s |

In [Nuke pair 1](https://github.com/InsForge/mac-runner-bench/actions/runs/50032784710), InstaBox finished at 10:36:36 UTC. GitHub’s iPhone simulator readiness command completed at 10:38:10 UTC. The [replay markers](data/nuke-pair-01.json) come from that one pair. Across [all ten Nuke pairs](data/nuke-boot.csv), the InstaBox job finished before GitHub logged simulator readiness eight times. This cross-runner check uses wall-clock timestamps, which can differ slightly between machines. The primary timing metric uses GitHub API timestamps for both runners.

## Time to a result

| Workload | Pairs | GitHub M1 median | InstaBox M6 median | Ratio of medians | Paired speedup | Approx. 95% interval |
|---|---:|---:|---:|---:|---:|---:|
| XcodeBenchmark | 10 | 20m 8.5s | 3m 28.5s | 5.80× | 5.47× | 4.79–6.23× |
| Nuke iOS | 10 | 10m 59.5s | 1m 59s | 5.54× | 5.00× | 4.10–6.10× |
| SwiftFormat | 10 | 4m 28s | 1m 23.5s | 3.21× | 3.10× | 2.78–3.45× |
| ripgrep | 10 | 1m 1.5s | 29s | 2.12× | 1.92× | 1.62–2.27× |
| RunnersBench CI | 10 | 5m 32s | 1m 51.5s | 2.98× | 3.16× | 2.86–3.48× |

The primary measure starts when GitHub creates the workflow and stops when the **individual** job finishes. A pair shares one start timestamp. Each project's paired speedup is the geometric mean of GitHub time divided by InstaBox time in each valid pair. The ratio of the two medians is shown separately.

Across the first four projects, the equally weighted paired speedup was **3.57×** with an approximate 95% interval of **3.30–3.86×**. The additional RunnersBench replication is reported separately. We used 10 complete repetitions of the four projects. Overlapping runs, time of day and provider load affect the uncertainty. A single campaign cannot establish long-term performance.

## Estimated cost for 1,000 successful jobs

| Workload | GitHub M1 | InstaBox M6 | Est. reduction | If M6 billing adds 30s per job | If M6 billing adds 60s per job |
|---|---:|---:|---:|---:|---:|
| XcodeBenchmark | $1,252.40 | $160.00 | 87.2% | $164.00 | $200.00 |
| Nuke iOS | $657.20 | $80.00 | 87.8% | $120.00 | $120.00 |
| SwiftFormat | $303.80 | $80.00 | 73.7% | $80.00 | $120.00 |
| ripgrep | $80.60 | $40.00 | 50.4% | $40.00 | $80.00 |
| RunnersBench CI | $359.60 | $80.00 | 77.8% | $104.00 | $120.00 |
| 250 each of A–D | $573.50 | $90.00 | 84.3% | $101.00 | $130.00 |

For an equal mix of the first four workflows, our model estimates **84.3% lower compute cost**. If each InstaBox VM is billed for one additional minute beyond job time, the difference becomes **77.3% lower**. The extra-time columns are sensitivity scenarios.

These prices apply to a **private repository after included usage**. [GitHub](https://docs.github.com/en/billing/reference/actions-runner-pricing) lists $0.062/min and [InstaBox](https://instabox.sh/docs/use-cases/ci) lists $0.040/min. We round each individual job duration up to whole minutes, multiply by the rate, then divide total estimated spend across all attempts by valid successes. Queue time is excluded from the billing proxy. Actual VM start-to-delete times may differ. Figures exclude plan fees, credits, storage, optional extra starts and discounts.

The study itself ran in a public repository. [GitHub standard runners are free for public repositories](https://docs.github.com/en/billing/concepts/product-billing/github-actions). InstaBox Mac CI requires a paid plan. The table is a paid-use estimate and does not represent this project's invoice.

## Where time went

| Workload | M1 queue | M6 queue | M1 job | M6 job | Paired job speedup |
|---|---:|---:|---:|---:|---:|
| XcodeBenchmark | 3s | 10s | 20m 4.5s | 3m 18s | 5.78× |
| Nuke iOS | 4s | 9s | 10m 55s | 1m 48.5s | 5.48× |
| SwiftFormat | 4s | 9s | 4m 23s | 1m 14s | 3.51× |
| ripgrep | 3s | 11.5s | 57s | 17s | 3.16× |
| RunnersBench CI | 3.5s | 10s | 5m 25.5s | 1m 42s | 3.49× |

Columns show medians. Queue runs from job creation through start. Job time includes checkout, setup, measurement and cleanup. There is also a small delay between workflow and job creation. Medians of parts do not generally sum to the median total.

| Selected phase | GitHub M1 median | InstaBox M6 median |
|---|---:|---:|
| Xcode build reported by Xcode | 18m 57.23s | 2m 57.93s |
| Nuke simulator discovery | 28.82s | 0.31s |
| Nuke simctl bootstatus -b | 2m 5.58s | 7.38s |
| SwiftFormat build | 1m 50.55s | 22.79s |
| SwiftFormat test | 2m 13.64s | 40.98s |
| ripgrep offline compile | 42.30s | 8.49s |
| Redis compile | 55.44s | 12.69s |
| PostHog lint | 27.28s | 4.96s |
| Zod tests | 1m 50.38s | 16.91s |
| Three RunnersBench tasks, excluding setup | 3m 10.46s | 34.78s |

## Controls and limitations

| | GitHub | InstaBox |
|---|---|---|
| Label | `macos-26` | `instabox-macos` |
| Reported chip | Apple M1 | Apple M6 |
| CPU / memory | 3 vCPU / 7 GiB | 6 vCPU / 8 GiB |
| macOS | 26.7.3 | 26.6.2 |
| Xcode | 26.6 (17F113) | 26.6 (17F113) |
| Image version | 20261207.0551.1 (40 jobs), 20261215.0569.1 (10 jobs) | unknown (50 jobs) |

This compares two products as shipped. The results reflect CPU count, OS image, VM setup, network, and other differences. No isolated chip-performance claim is implied. This study used default runner images, fresh project checkouts and no shared build-output cache. Both runners reported the selected simulator as shut down before the run. A provider may have prepared it in the stock image. All image revisions were retained. InstaBox did not expose an image version in ImageVersion. For Nuke, both sides selected an iPhone 17 on iOS 26.5 and checked the identities and outcomes of tests in all three schemes. Five skipped tests were recorded separately from the 810 passes on successful jobs.

The sample covers one measurement window. To keep both queues usable we issued 37 staggered workflow runs via branch pushes, with up to five outstanding jobs per provider. Each repetition index identifies a matched pair within a workload. Different workloads could overlap. The initial validation runs used the same measurement code and are included. A 60-minute execution limit applied per job. No automatic retries and no trimming of slow runs.

Workload E is our replication of three tasks using [RunnersBench v6](https://github.com/lockyer-labs/runnersbench/tree/05af19d4eb45aab99dc9f96590a3d99394cef942). We pin downloads and skip diagnostics and the 1 GiB cache probes. Its full job includes setup. The timings above were collected by InstaBox, independently of the RunnersBench leaderboard.

## Reproduce or audit

From the repository root with Python 3.9 or later, run the following commands. The first two are offline and use only the standard library.

```sh
python3 -m unittest discover -s study
python3 study/analyze.py --release
# Optional authenticated comparison against GitHub while logs are retained
python3 study/verify.py --logs
```

For a fresh pair, copy the [workflow template](reproduce.yml) to `.github/workflows/reproduce-mac.yml` on your own default branch alongside this study directory. Enable the InstaBox GitHub App, check the pinned toolchain is present and use **Run workflow**. One dispatch starts two potentially billable jobs. The selected images must have Xcode 26.6, the matching iOS runtime for Nuke and Rust 1.100.1 for ripgrep. If the stock images have moved on, report any new toolchain version as a separate experiment.

Each job emits `MAC_SAMPLE` followed by JSON, and uploads `sample.json`. The [ledger](data/current.jsonl) combines that JSON with the Actions API timestamps. [summary.json](data/summary.json) includes all timing intervals and billing sensitivity scenarios.

## Inspect the runs

Each link opens the public GitHub workflow for both runners. Workloads share a run when dispatched together.

| Rep | XcodeBenchmark | Nuke | SwiftFormat | ripgrep | RunnersBench CI |
|---:|---:|---:|---:|---:|---:|
| 1 | [50032784710](https://github.com/InsForge/mac-runner-bench/actions/runs/50032784710) | [50032784710](https://github.com/InsForge/mac-runner-bench/actions/runs/50032784710) | [50032784710](https://github.com/InsForge/mac-runner-bench/actions/runs/50032784710) | [50032621635](https://github.com/InsForge/mac-runner-bench/actions/runs/50032621635) | [50032784710](https://github.com/InsForge/mac-runner-bench/actions/runs/50032784710) |
| 2 | [50036415445](https://github.com/InsForge/mac-runner-bench/actions/runs/50036415445) | [50034850010](https://github.com/InsForge/mac-runner-bench/actions/runs/50034850010) | [50033870477](https://github.com/InsForge/mac-runner-bench/actions/runs/50033870477) | [50033870477](https://github.com/InsForge/mac-runner-bench/actions/runs/50033870477) | [50033870477](https://github.com/InsForge/mac-runner-bench/actions/runs/50033870477) |
| 3 | [50036526329](https://github.com/InsForge/mac-runner-bench/actions/runs/50036526329) | [50035064029](https://github.com/InsForge/mac-runner-bench/actions/runs/50035064029) | [50034699342](https://github.com/InsForge/mac-runner-bench/actions/runs/50034699342) | [50034699342](https://github.com/InsForge/mac-runner-bench/actions/runs/50034699342) | [50035064029](https://github.com/InsForge/mac-runner-bench/actions/runs/50035064029) |
| 4 | [50036821503](https://github.com/InsForge/mac-runner-bench/actions/runs/50036821503) | [50037513492](https://github.com/InsForge/mac-runner-bench/actions/runs/50037513492) | [50035955748](https://github.com/InsForge/mac-runner-bench/actions/runs/50035955748) | [50037513492](https://github.com/InsForge/mac-runner-bench/actions/runs/50037513492) | [50036294476](https://github.com/InsForge/mac-runner-bench/actions/runs/50036294476) |
| 5 | [50040240501](https://github.com/InsForge/mac-runner-bench/actions/runs/50040240501) | [50038875995](https://github.com/InsForge/mac-runner-bench/actions/runs/50038875995) | [50039935228](https://github.com/InsForge/mac-runner-bench/actions/runs/50039935228) | [50040340599](https://github.com/InsForge/mac-runner-bench/actions/runs/50040340599) | [50037747139](https://github.com/InsForge/mac-runner-bench/actions/runs/50037747139) |
| 6 | [50040672629](https://github.com/InsForge/mac-runner-bench/actions/runs/50040672629) | [50040340599](https://github.com/InsForge/mac-runner-bench/actions/runs/50040340599) | [50040991438](https://github.com/InsForge/mac-runner-bench/actions/runs/50040991438) | [50041663926](https://github.com/InsForge/mac-runner-bench/actions/runs/50041663926) | [50040672629](https://github.com/InsForge/mac-runner-bench/actions/runs/50040672629) |
| 7 | [50042016332](https://github.com/InsForge/mac-runner-bench/actions/runs/50042016332) | [50042685657](https://github.com/InsForge/mac-runner-bench/actions/runs/50042685657) | [50042991308](https://github.com/InsForge/mac-runner-bench/actions/runs/50042991308) | [50043283319](https://github.com/InsForge/mac-runner-bench/actions/runs/50043283319) | [50042016332](https://github.com/InsForge/mac-runner-bench/actions/runs/50042016332) |
| 8 | [50043620577](https://github.com/InsForge/mac-runner-bench/actions/runs/50043620577) | [50044775413](https://github.com/InsForge/mac-runner-bench/actions/runs/50044775413) | [50045146024](https://github.com/InsForge/mac-runner-bench/actions/runs/50045146024) | [50045146024](https://github.com/InsForge/mac-runner-bench/actions/runs/50045146024) | [50043902956](https://github.com/InsForge/mac-runner-bench/actions/runs/50043902956) |
| 9 | [50045470596](https://github.com/InsForge/mac-runner-bench/actions/runs/50045470596) | [50046076027](https://github.com/InsForge/mac-runner-bench/actions/runs/50046076027) | [50046743662](https://github.com/InsForge/mac-runner-bench/actions/runs/50046743662) | [50047036711](https://github.com/InsForge/mac-runner-bench/actions/runs/50047036711) | [50045930630](https://github.com/InsForge/mac-runner-bench/actions/runs/50045930630) |
| 10 | [50046743662](https://github.com/InsForge/mac-runner-bench/actions/runs/50046743662) | [50047646293](https://github.com/InsForge/mac-runner-bench/actions/runs/50047646293) | [50048164007](https://github.com/InsForge/mac-runner-bench/actions/runs/50048164007) | [50048666465](https://github.com/InsForge/mac-runner-bench/actions/runs/50048666465) | [50047364113](https://github.com/InsForge/mac-runner-bench/actions/runs/50047364113) |
