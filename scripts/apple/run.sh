#!/bin/bash
# run.sh <tag> <device type id> <runtime platform> <app dir> [runtime id suffix]
# Create a simulator, boot it, install and launch Pulse, and take a screenshot of its real screen.
# The simulator stays booted; record.sh records all of them together afterwards.
set -euo pipefail
TAG=$1; DT=$2; PLAT=$3; APP=$4; WANT=${5:-}
to() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
mkdir -p rec
RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=sorted(x['identifier'] for x in json.load(sys.stdin)['runtimes'] if x['platform']=='$PLAT' and x.get('isAvailable')); w=[i for i in r if i.endswith('$WANT')] if '$WANT' else r; print(w[-1] if w else (r[-1] if r else ''))")
[ -n "$RT" ] || { echo "no $PLAT runtime: $TAG skipped"; exit 1; }
ID=$(xcrun simctl create "Pulse $TAG" "$DT" "$RT")
t0=$(date +%s)
xcrun simctl boot "$ID"; to ${BOOT_SECS:-240} xcrun simctl bootstatus "$ID" -b >/dev/null
echo "$TAG booted in $(( $(date +%s) - t0 )) s ($RT)"
ts() { echo "$TAG +$(( $(date +%s) - t0 )) s: $*"; }
ts install; to 150 xcrun simctl install "$ID" "$APP" || { ts "install failed"; to 20 xcrun simctl spawn "$ID" log show --last 3m --style compact --predicate 'process == "installd"' 2>&1 | tail -25; exit 1; }
ts launch
# a freshly booted Vision Pro refuses the first launches while its shell is still starting (dry run 3)
for try in 1 2 3 4 5 6; do
  to 90 xcrun simctl launch "$ID" sh.instabox.demo.pulse && break
  [ $try = 6 ] && { ts "launch failed"; exit 1; }
  ts "launch try $try failed, again in 20 s"; sleep 20
done
[ "$PLAT" = iOS ] && { to 30 xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || ts "status_bar timed out"; }
sleep 2
to 20 xcrun simctl io "$ID" screenshot "rec/$TAG.png" >/dev/null 2>&1 || ts "screenshot timed out"
echo "$ID" > "rec/$TAG.udid"
ts "running ($(stat -f%z "rec/$TAG.png" 2>/dev/null || echo 0) byte screenshot)"
