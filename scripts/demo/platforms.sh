#!/bin/bash
# Boot several Apple devices at once in one job and record each real screen
# while it opens built-in apps. Output: rec/<name>.mp4
set -u
mkdir -p rec
# every simctl call gets a deadline: a hung call must not hold the recorders open
to() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
declare -a IDS KINDS TAGS
add() { IDS+=("$1"); KINDS+=("$2"); TAGS+=("$3"); }
add "$(python3 scripts/demo/pick_sim.py "iPhone 18 Pro" iOS-27-2)" ios iphone
add "$(python3 scripts/demo/pick_sim.py "iPad Pro 13-inch (M5)" iOS-27-2)" ios ipad
TVRT=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x["identifier"] for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="tvOS" and x.get("isAvailable")]; print(r[-1] if r else "")')
if [ -n "$TVRT" ]; then
  TV=$(xcrun simctl create "Apple TV 4K" com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-4th-generation-1080p "$TVRT")
  add "$TV" tvos appletv
else
  echo "no tvOS runtime: Apple TV left out"
fi
t0=$(date +%s)
for id in "${IDS[@]}"; do xcrun simctl boot "$id" & done; wait
for id in "${IDS[@]}"; do to 120 xcrun simctl bootstatus "$id" -b >/dev/null & done; wait
echo "all ${#IDS[@]} booted in $(( $(date +%s) - t0 )) s"
for i in "${!IDS[@]}"; do
  [ "${KINDS[$i]}" = ios ] && to 15 xcrun simctl status_bar "${IDS[$i]}" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
done
[ -n "$TVRT" ] && { echo "== tvOS apps"; xcrun simctl listapps "$TV" | grep CFBundleIdentifier | sort -u; }
sleep 3
PIDS=()
for i in "${!IDS[@]}"; do
  xcrun simctl io "${IDS[$i]}" recordVideo --codec=h264 --force "rec/${TAGS[$i]}.mp4" & PIDS+=($!)
done
sleep 2
tour_ios() {
  local id=$1 a
  for a in com.apple.mobilecal com.apple.mobileslideshow com.apple.Fitness com.apple.Preferences com.apple.reminders; do
    to 8 xcrun simctl launch "$id" "$a" >/dev/null 2>&1; sleep 2.2
  done
}
tour_tv() {
  local id=$1 a
  sleep 2.5
  for a in com.apple.TVSettings com.apple.Sing; do
    to 8 xcrun simctl launch "$id" "$a" >/dev/null 2>&1; sleep 3.5
  done
}
for i in "${!IDS[@]}"; do
  if [ "${KINDS[$i]}" = tvos ]; then tour_tv "${IDS[$i]}" & else tour_ios "${IDS[$i]}" & fi
done
sleep 15   # fixed clock: stop the recorders whatever the tours are doing
for p in "${PIDS[@]}"; do kill -INT "$p"; done
sleep 5
ls -la rec
