#!/bin/bash
# What Apple platforms the macos-ci image has, and whether a CarPlay screen can be recorded.
set -u
to() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
mkdir -p rec
for x in /Applications/Xcode_*.app; do echo "== $x"; DEVELOPER_DIR=$x/Contents/Developer xcodebuild -version; done
echo "== default"; xcodebuild -version; xcode-select -p
echo "== runtimes"; xcrun simctl list runtimes
echo "== devicetypes (non-iPhone)"; xcrun simctl list devicetypes | grep -vE '^iPhone'
echo "== sdks"; xcodebuild -showsdks 2>&1 | grep -iE 'sdk'
echo "== simctl io help"; xcrun simctl io help 2>&1 | sed -n '1,80p'
ID=$(python3 scripts/apple/pick_sim.py "iPhone 17 Pro" iOS-27-2 || python3 scripts/apple/pick_sim.py "iPhone 17 Pro")
xcrun simctl boot "$ID"; to 120 xcrun simctl bootstatus "$ID" -b >/dev/null
echo "== io enumerate"; to 20 xcrun simctl io "$ID" enumerate 2>&1 | grep -vE '^\s*$' | head -120
for d in wireless0 CarPlay Wireless external-0 external; do
  echo "-- screenshot --display=$d"; to 20 xcrun simctl io "$ID" screenshot --display="$d" "rec/carplay-$d.png" 2>&1 | tail -3
done
for u in $(to 20 xcrun simctl io "$ID" enumerate 2>/dev/null | awk '/UUID:/{print $2}'); do
  echo "-- screenshot --display=$u"; to 20 xcrun simctl io "$ID" screenshot --display="$u" "rec/disp-$u.png" 2>&1 | tail -2
done
ls -la rec
echo "== Simulator.app (all Xcodes)"; ls -d /Applications/Xcode_*.app/Contents/Developer/Applications/Simulator.app 2>&1
for s in /Applications/Xcode_*.app/Contents/Developer/Applications/Simulator.app/Contents/MacOS/Simulator; do
  [ -f "$s" ] && { echo "-- $s"; strings "$s" | grep -iE 'carplay' | sort -u | head -30; }
done
ls "/Applications/Xcode_27.2.app/Contents/Developer/Applications" 2>&1
mdfind 'kMDItemFSName == "*CarPlay*"' 2>/dev/null | head
echo "== watchOS download, timed, 150 s cap"
t0=$(date +%s)
( xcodebuild -downloadPlatform watchOS > wdl.log 2>&1 ) & P=$!
( sleep 150; kill $P 2>/dev/null; pkill -P $P 2>/dev/null ) & W=$!
wait $P; rc=$?; kill $W 2>/dev/null
echo "watchOS rc=$rc after $(( $(date +%s) - t0 )) s"
tr '\r' '\n' < wdl.log | grep -v '^\s*$' | awk 'NR<=3' ; tr '\r' '\n' < wdl.log | grep -v '^\s*$' | tail -3
xcrun simctl list runtimes
