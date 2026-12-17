# Paired macOS CI study

We compare two commercially available runner configurations in the same GitHub
Actions repository. This is a vendor-run comparison. InstaBox operates the M6
pool. Hardware, OS patch level, default image preparation, I/O and network can
all affect the result. These measurements cannot isolate CPU architecture.

## Design

We planned 10 attempts per label and workload in advance. Each pair shares
one commit, workflow creation time, identical measurement code and upstream
revision. We use the normal production labels, with no host selection, cache
restore, special image, or telemetry token for the workload. We stagger small
batches to avoid flooding either queue. Round is the repetition index within
a workload. Different workloads may run concurrently or start at different
times. These are observations from a single campaign, not an uptime estimate.

| ID | Work | Required output |
|---|---|---|
| A | [XcodeBenchmark](https://github.com/devMEremenko/XcodeBenchmark/tree/c1a951ac67aaaf05b558851de94c1f7dba2fa20f), clean generic iOS build with vendored Pods | Successful upstream build and Xcode duration |
| B | [Nuke 13](https://github.com/kean/Nuke/tree/569994959b7b8a79559cd6237cab788c1ff9a420), iPhone 17, iOS 26.5, three schemes in order | Matching XCTest / Swift Testing identifiers and outcomes in xcresult, nonzero passes |
| C | [SwiftFormat](https://github.com/nicklockwood/SwiftFormat/tree/9c82dcb15307ba06795d31788d3467d9a375e3e7), debug build and SwiftPM test | Matching XCTest identifiers, pass and skip results |
| D | [ripgrep](https://github.com/BurntSushi/ripgrep/tree/af60c2de9d85e7f3d81c78601669468cf02dabab), fetch lockfile dependencies, then build frozen release with Rust 1.100.1 | arm64, expected version and search output |
| E | [RunnersBench v6](https://github.com/lockyer-labs/runnersbench/tree/05af19d4eb45aab99dc9f96590a3d99394cef942), three CI tasks | Redis build, PostHog lint, 8,323 Zod tests, identical pinned tool versions |

All jobs select Xcode 26.6 build 17F113 on arm64 macOS 26. No shared project
build cache or custom runner warm-up. Setup and cleanup count. For Nuke we
use the stock simulator device, including any preparation in the vendor image.
The entire job includes the simulator readiness check, building, running and
validating the three schemes. We log its initial state. A is a synthetic build.
E uses the upstream timing functions with immutable versions and download
checks. It skips unrelated diagnostic, network and cache benchmarks. Its
job time includes setup, while its separately reported CI subtotal does not.
This replication is our own work. The independent RunnersBench dataset is
a separate sample.

## Outcomes

- Wait for a result is the individual job completion timestamp less the
  common workflow creation timestamp. This includes queueing and scheduling.
  Job duration runs from job start to completion, including checkout, uploading
  a small measurement and runner teardown reported to GitHub. Queue measures
  job creation to start. Phase times are from a monotonic clock in the VM.
- The primary endpoints are A and B. We also report each of C, D and E.
  We use each runner’s median on complete pairs for a reader-friendly comparison of typical times,
  showing the two medians directly. The speed statistic uses the geometric
  mean of within-pair time ratios, GitHub / InstaBox. The two calculations
  need not produce the same number. We report all measured pairs.
- For the A–D aggregate, average the four log ratios per complete repetition,
  then exponentiate the mean over complete repetitions. Approximate 95%
  intervals use Student's t on those per-repetition logs, assuming independent
  repetitions and roughly symmetric log ratios. Overlapping runs and shared
  infrastructure may cause correlation. Treat intervals as descriptive.
  E is kept separate. No inference about P95, P99 or long-term availability.
- Each attempt counts, including timeouts and failures, with a 60-minute
  execution cap and no automatic retries. No slow outlier is trimmed. Only
  pairs that both finish successfully with matching outputs enter timing
  summaries. Report failures and mismatches separately. Below eight valid
  pairs, label the corresponding comparison exploratory.
- Estimate incremental private-repository compute after included minutes
  using USD 0.062/min on [GitHub](https://docs.github.com/en/billing/reference/actions-runner-pricing)
  and USD 0.040/min on [InstaBox](https://instabox.sh/docs/use-cases/ci).
  For each job use ceiling(job seconds / 60) multiplied by that provider's
  rate. Divide all estimated charges by the number of valid successes.
  The A–D estimate per 1,000 successes assumes 250 of each workload. Excludes
  subscriptions, credits, storage, optional start fees and negotiated discounts.
  Public repositories get standard GitHub-hosted runners free. InstaBox Mac CI
  requires a paid plan. This is a modeled comparison, not an invoice.
  Actual InstaBox sandbox lifetime may differ from GitHub job seconds, so
  the analysis also adds 15, 30 and 60 seconds to each InstaBox job before rounding.
