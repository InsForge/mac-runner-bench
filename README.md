# mac-runner-bench

Runs the same macOS CI job on several runner providers and records, per runner:

- queue time (run created to job started) and total job time
- hardware and OS: CPU, cores, RAM, macOS version, free disk
- what is installed: Xcode versions, simulator runtimes, Homebrew formulae and casks, language toolchains
- a real build: a tiny Swift package (`BenchKit`) built and tested with `xcodebuild test` on an iOS simulator

Each runner writes `bench-<label>.json` as an artifact and a table to the job summary. A final `summary` job puts all runners side by side.

## Run it

```sh
# GitHub-hosted baseline
gh workflow run bench.yml -R InsForge/mac-runner-bench -f runners='["macos-26"]'

# compare providers (their GitHub Apps must be installed on this repo first)
gh workflow run bench.yml -R InsForge/mac-runner-bench \
  -f runners='["macos-26","blacksmith-6vcpu-macos-26","depot-macos-26"]'
```

Any runner label works in the list, for example a self-hosted `instabox-macos`.
