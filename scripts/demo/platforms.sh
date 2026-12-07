#!/bin/bash
# Boot several Apple devices at once in one job and record each real screen
# while it opens built-in apps. Output: rec/<name>.mp4
set -u
mkdir -p rec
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
for id in "${IDS[@]}"; do xcrun simctl bootstatus "$id" -b >/dev/null & done; wait
echo "all ${#IDS[@]} booted in $(( $(date +%s) - t0 )) s"
for i in "${!IDS[@]}"; do
  [ "${KINDS[$i]}" = ios ] && xcrun simctl status_bar "${IDS[$i]}" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
done
[ -n "$TVRT" ] && { echo "== tvOS apps"; xcrun simctl listapps "$TV" | grep CFBundleIdentifier | sort -u; }
sleep 3
PIDS=()
for i in "${!IDS[@]}"; do
  xcrun simctl io "${IDS[$i]}" recordVideo --codec=h264 --force "rec/${TAGS[$i]}.mp4" & PIDS+=($!)
done
sleep 2
tour_ios() {
  local id=$1
  xcrun simctl openurl "$id" "maps://?ll=37.7955,-122.3937&z=15&t=k"; sleep 4
  xcrun simctl openurl "$id" "https://www.apple.com/"; sleep 5
  xcrun simctl launch "$id" com.apple.mobilecal >/dev/null; sleep 2.5
  xcrun simctl launch "$id" com.apple.Health >/dev/null; sleep 2.5
  xcrun simctl launch "$id" com.apple.Preferences >/dev/null; sleep 2.5
}
tour_tv() {
  local id=$1 apps
  apps=$(xcrun simctl listapps "$id" | grep CFBundleIdentifier | sed -E 's/.*= "?([^";]+)"?;/\1/')
  sleep 2
  for a in com.apple.TVSettings com.apple.TVPhotos com.apple.TVSearch com.apple.TVAppStore com.apple.TVWatchList; do
    if echo "$apps" | grep -qx "$a"; then xcrun simctl launch "$id" "$a" >/dev/null && sleep 3.5; fi
  done
}
for i in "${!IDS[@]}"; do
  if [ "${KINDS[$i]}" = tvos ]; then tour_tv "${IDS[$i]}" & else tour_ios "${IDS[$i]}" & fi
done; wait
sleep 1
for p in "${PIDS[@]}"; do kill -INT "$p"; done; wait
ls -la rec
