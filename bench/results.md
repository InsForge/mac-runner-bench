# Mac CI benchmark: InstaBox vs GitHub-hosted macOS

Measured 2026-12-12 in `InsForge/mac-runner-bench`, branch `bench/mac-ci-vs-github`. Every number below is from these runs: GitHub API job and step timestamps.

## Result

| Runner | CPU | Runs (passed) | Wall time, median | Wall time, p95 | Queue wait, median (max) | Price per minute | Billed minutes, median | Cost per run (mean) | Cost per 1,000 runs |
|---|---|---|---|---|---|---|---|---|---|
| `instabox-macos` | Apple M6 (Virtual) | 4 (4) | 107 s | 109 s | 10 s (11 s) | $0.040 | 2 | $0.080 | $80.00 |
| `instabox-macos-large` | Apple M6 (Virtual) | 4 (4) | 89 s | 91 s | 2 s (77 s) | $0.080 | 2 | $0.160 | $160.00 |
| `macos-26` | Apple M1 (Virtual) | 4 (4) | 624 s | 803 s | 3 s (3 s) | $0.062 | 11 | $0.698 | $697.50 |
| `macos-26-xlarge` | Apple M2 Pro (Virtual) | 4 (4) | 180 s | 185 s | 3 s (3 s) | $0.102 | 3.5 | $0.357 | $357.00 |

## InstaBox against GitHub, like for like

| Pair | Wall time, median | Faster by | Cost per run | Cheaper by | Queue wait, median |
|---|---|---|---|---|---|
| `instabox-macos` vs `macos-26` | 107 s vs 624 s | 83% | $0.080 vs $0.698 | 89% | 10 s vs 3 s |
| `instabox-macos-large` vs `macos-26-xlarge` | 89 s vs 180 s | 50% | $0.160 vs $0.357 | 55% | 2 s vs 3 s |

"Faster by" is (GitHub median − InstaBox median) / GitHub median; "Cheaper by" is the same on cost per run. A negative number means GitHub won.

Queue wait is from the moment the job could be handed to a runner (the run's creation, or the end of the job before it, since rounds run one job at a time) to its start. Wall time is job start to job end. Billed minutes are wall time rounded up to the next whole minute, as both price lists say.

## Every run

| Round | Runner | Cache | Queue | Wall | Resolve | Sim boot | Build | Test | Billed min | Cost | Result |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `instabox-macos` | cold | 8 s | 108 s | 10 s | 24 s | 45 s | 14 s | 2 | $0.080 | success |
| 1 | `macos-26` | cold | 3 s | 567 s | 39 s | 262 s | 140 s | 84 s | 10 | $0.620 | success |
| 1 | `instabox-macos-large` | cold | 77 s | 86 s | 10 s | 22 s | 29 s | 13 s | 2 | $0.160 | success |
| 1 | `macos-26-xlarge` | cold | 3 s | 178 s | 18 s | 62 s | 46 s | 20 s | 3 | $0.306 | success |
| 2 | `instabox-macos` | warm | 11 s | 105 s | 6 s | 23 s | 45 s | 19 s | 2 | $0.080 | success |
| 2 | `macos-26` | warm | 3 s | 681 s | 30 s | 334 s | 213 s | 71 s | 12 | $0.744 | success |
| 2 | `instabox-macos-large` | warm | 1 s | 91 s | 6 s | 21 s | 40 s | 14 s | 2 | $0.160 | success |
| 2 | `macos-26-xlarge` | warm | 3 s | 181 s | 11 s | 60 s | 69 s | 27 s | 4 | $0.408 | success |
| 3 | `instabox-macos` | warm | 10 s | 109 s | 6 s | 23 s | 42 s | 22 s | 2 | $0.080 | success |
| 3 | `macos-26` | warm | 3 s | 488 s | 27 s | 262 s | 116 s | 54 s | 9 | $0.558 | success |
| 3 | `instabox-macos-large` | warm | 1 s | 89 s | 5 s | 22 s | 31 s | 19 s | 2 | $0.160 | success |
| 3 | `macos-26-xlarge` | warm | 2 s | 185 s | 12 s | 49 s | 82 s | 28 s | 4 | $0.408 | success |
| 4 | `instabox-macos` | warm | 10 s | 106 s | 6 s | 25 s | 45 s | 19 s | 2 | $0.080 | success |
| 4 | `macos-26` | warm | 3 s | 803 s | 29 s | 403 s | 223 s | 116 s | 14 | $0.868 | success |
| 4 | `instabox-macos-large` | warm | 2 s | 89 s | 6 s | 21 s | 37 s | 16 s | 2 | $0.160 | success |
| 4 | `macos-26-xlarge` | warm | 3 s | 174 s | 11 s | 41 s | 65 s | 35 s | 3 | $0.306 | success |
| race | `macos-26` | warm | 3 s | 611 s | 42 s | 307 s | 139 s | 92 s | 11 | $0.682 | success |
| race | `instabox-macos` | warm | 9 s | 108 s | 6 s | 23 s | 52 s | 17 s | 2 | $0.080 | success |

## The side-by-side run (both jobs at once, same commit; not in the medians above)

| Runner | Queue | Wall | Billed min | Cost | Result |
|---|---|---|---|---|---|
| `macos-26` | 3 s | 611 s | 11 | $0.682 | success |
| `instabox-macos` | 9 s | 108 s | 2 | $0.080 | success |

## What was run

One job, the same on every runner and commit: checkout, restore the Swift package cache (`actions/cache`), resolve 5 Swift packages (Alamofire, swift-collections, swift-algorithms, swift-numerics, swift-async-algorithms), create and boot an iPhone 17 simulator on iOS 26.5, `xcodebuild build-for-testing`, then 23 XCTest tests. Xcode 26.6 (17F113) everywhere. Workflow: `.github/workflows/ci-bench.yml`; workload: `bench/Workload`.

Four rounds, one job at a time. Round 1 had an empty package cache on every runner (cold); rounds 2 to 4 restored it (warm). Build products are never cached.

## Prices

- GitHub: $0.062 a minute for the standard macOS runner (`macos-26`, 3-core M1, 7 GB) and $0.102 for the 5-core M2 Pro larger runner (`macos-26-xlarge`). "GitHub rounds the minutes and partial minutes each job uses up to the nearest whole minute." Source: https://docs.github.com/en/billing/reference/actions-runner-pricing (hardware: https://docs.github.com/en/actions/reference/runners/github-hosted-runners), read 2026-12-12. The repository is private, so these minutes are billed.
- InstaBox: $0.04 a minute for `instabox-macos` (6 vCPU, 8 GiB) and $0.08 for `instabox-macos-large` (a whole Mac: 12 vCPU, 16 GiB), "rounded up to the next whole minute per job". Source: https://instabox.sh/docs, pages Pricing and CI (repo files `docs-site/account/pricing.mdx`, `docs-site/use-cases/ci.mdx` on main), read 2026-12-12.
- Cost per run = billed minutes × price, averaged over the runs. Cost per 1,000 runs = that × 1,000. Plan credits and GitHub's included minutes are not counted on either side.

## Read this before quoting the numbers

- **Small sample.** 4 runs per runner on one afternoon, one workload. With 4 runs the p95 is simply the slowest run.
- **Where GitHub's time goes.** On `macos-26` the simulator's first boot took 262 to 403 s, more than the build and the tests together. Build plus test alone, median: `instabox-macos` 64 s, `instabox-macos-large` 49 s, `macos-26` 254 s, `macos-26-xlarge` 94 s. A workload that boots no simulator would show a smaller gap.
- **GitHub won on queue wait for the standard pair** (3 s against about 10 s for `instabox-macos`). One `instabox-macos-large` job waited 77 s (round 1); the other three waited 1 to 2 s.
- **InstaBox billed minutes are computed here from the job's wall time.** InstaBox bills the job's sandbox from start to delete, which can be a few seconds longer than the job GitHub reports. The `instabox-macos` jobs ran 105 to 109 s; if the sandbox outlived a job by more than about 11 s, that run bills 3 minutes ($0.12), not 2 ($0.08). At 3 minutes every run it would be $0.12 a run against $0.698: 83% cheaper instead of 89%. The workspace's Usage page has the billed figure; it was not readable from this session.
- **Hardware differs, on purpose.** This compares what each price buys: `instabox-macos` is 6 vCPU of an M6-class Mac, `macos-26` is 3 cores of an M1. It is a price and time comparison of the two offerings, not of equal hardware.
- The CPU names are what `sysctl` printed inside each VM.
