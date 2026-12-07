#!/bin/bash
# Measured download of the tvOS simulator runtime (not on the macos-ci image).
# Gives up after $1 seconds (default 600) so the job stays in budget.
set -u
LIMIT=${1:-600}
df -h / | tail -1
t0=$(date +%s)
( xcodebuild -downloadPlatform tvOS > tvos-dl.log 2>&1 ) & P=$!
( sleep "$LIMIT"; kill $P 2>/dev/null; pkill -P $P 2>/dev/null ) & W=$!
wait $P; rc=$?
kill $W 2>/dev/null
echo "xcodebuild -downloadPlatform tvOS rc=$rc after $(( $(date +%s) - t0 )) s"
tr '\r' '\n' < tvos-dl.log | grep -v '^\s*$' | awk 'NR<=15 || /[Ss]ize|GB|MB|Install|rror|Done|Finish/' | tail -40
df -h / | tail -1
xcrun simctl runtime list -v 2>/dev/null | grep -iE -A12 'tvOS' | head -40
xcrun simctl list runtimes
