#!/bin/bash
# run.sh <tag> <device type id> <runtime platform> <app dir> [seconds] [runtime id suffix]
# Create a simulator, boot it, install and launch Pulse, record its real screen to rec/<tag>.mp4.
set -euo pipefail
TAG=$1; DT=$2; PLAT=$3; APP=$4; SECS=${5:-6}; WANT=${6:-}
to() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
mkdir -p rec
RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=sorted(x['identifier'] for x in json.load(sys.stdin)['runtimes'] if x['platform']=='$PLAT' and x.get('isAvailable')); w=[i for i in r if i.endswith('$WANT')] if '$WANT' else r; print(w[-1] if w else (r[-1] if r else ''))")
[ -n "$RT" ] || { echo "no $PLAT runtime: $TAG skipped"; exit 0; }
ID=$(xcrun simctl create "Pulse $TAG" "$DT" "$RT")
t0=$(date +%s)
xcrun simctl boot "$ID"; to 150 xcrun simctl bootstatus "$ID" -b >/dev/null
echo "$TAG booted in $(( $(date +%s) - t0 )) s ($RT)"
[ "$PLAT" = iOS ] && to 15 xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
to 60 xcrun simctl install "$ID" "$APP"
to 30 xcrun simctl launch "$ID" sh.instabox.demo.pulse
sleep 1.5
xcrun simctl io "$ID" recordVideo --codec=h264 --force "rec/$TAG.mp4" & REC=$!
sleep "$SECS"
to 15 xcrun simctl io "$ID" screenshot "rec/$TAG.png" >/dev/null 2>&1 || true
kill -INT $REC; wait $REC || true
ls -la "rec/$TAG.mp4"
echo "$ID" > "rec/$TAG.udid"
