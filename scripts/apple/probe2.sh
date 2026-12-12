#!/bin/bash
# Probe 2: how long the watchOS and visionOS simulators take to fetch, and whether Simulator.app can be
# told to open the iPhone's CarPlay screen (menu click or its stored preferences).
set -u
to() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
mkdir -p rec
T0=$(date +%s); el() { echo $(( $(date +%s) - T0 )); }
for p in tvOS watchOS visionOS; do
  ( t=$(date +%s); xcodebuild -downloadPlatform $p > dl-$p.log 2>&1; echo "__DONE__ rc=$? $(( $(date +%s) - t )) s" >> dl-$p.log ) &
done
SIM=/Applications/Xcode_26.6.app/Contents/Developer/Applications/Simulator.app
echo "== Simulator strings (prefs keys)"
strings "$SIM/Contents/MacOS/Simulator" | grep -E '^(Sim|External|Show|Connect|Device|CarPlay)[A-Za-z]{3,40}$' | sort -u | head -80
ID=$(python3 scripts/apple/pick_sim.py "iPhone 17 Pro" iOS-27-2)
xcrun simctl boot "$ID"; to 150 xcrun simctl bootstatus "$ID" -b >/dev/null; echo "booted +$(el) s"
shot() { rm -f "rec/$1.png"; to 12 xcrun simctl io "$ID" screenshot --display=wireless0 "rec/$1.png" >/dev/null 2>&1; echo "$1: $(stat -f%z "rec/$1.png" 2>/dev/null || echo none) bytes"; }
echo "== A: open Simulator.app, click I/O > External Displays > CarPlay"
open -a "$SIM" --args -CurrentDeviceUDID "$ID"; sleep 12
to 20 osascript -e 'tell application "System Events" to tell process "Simulator" to get name of every menu bar item of menu bar 1' 2>&1 | tail -2
to 20 osascript -e 'tell application "System Events" to tell process "Simulator" to get name of every menu item of menu 1 of menu bar item "I/O" of menu bar 1' 2>&1 | tail -2
to 20 osascript -e 'tell application "System Events" to tell process "Simulator" to get name of every menu item of menu 1 of menu item "External Displays" of menu 1 of menu bar item "I/O" of menu bar 1' 2>&1 | tail -2
to 20 osascript -e 'tell application "Simulator" to activate' -e 'tell application "System Events" to tell process "Simulator" to click menu item "CarPlay" of menu 1 of menu item "External Displays" of menu 1 of menu bar item "I/O" of menu bar 1' 2>&1 | tail -2
sleep 6; shot carplay-A
screencapture -x rec/desktop-A.png 2>&1 | tail -1
echo "== prefs after A"; defaults read com.apple.iphonesimulator 2>&1 | head -60
echo "== B: quit, write prefs, reopen"
osascript -e 'tell application "Simulator" to quit' 2>&1 | tail -1; sleep 4
defaults write com.apple.iphonesimulator CarPlay -bool YES
defaults write com.apple.iphonesimulator CarPlayExtraOptions -bool YES
defaults write com.apple.iphonesimulator DevicePreferences -dict-add "$ID" '{ SimulatorExternalDisplay = 4; ConnectHardwareKeyboard = 0; }'
open -a "$SIM" --args -CurrentDeviceUDID "$ID"; sleep 14
shot carplay-B
for v in 1 2 3 5 6; do
  osascript -e 'tell application "Simulator" to quit' >/dev/null 2>&1; sleep 3
  defaults write com.apple.iphonesimulator DevicePreferences -dict-add "$ID" "{ SimulatorExternalDisplay = $v; }"
  open -a "$SIM" --args -CurrentDeviceUDID "$ID"; sleep 10
  shot carplay-B$v
done
screencapture -x rec/desktop-B.png 2>&1 | tail -1
echo "== io enumerate (wireless)"; to 20 xcrun simctl io "$ID" enumerate 2>&1 | grep -A8 -i 'wireless' | head -30
echo "== C: launch CarPlay app + Maps, power on"
to 15 xcrun simctl io "$ID" screenConfig --display=wireless0 power on 2>&1 | tail -1
to 10 xcrun simctl launch "$ID" com.apple.Maps 2>&1 | tail -1; sleep 4; shot carplay-C
echo "== runtime downloads at +$(el) s"
for i in $(seq 330); do [ "$(cat dl-*.log | grep -c __DONE__)" -ge 3 ] && break; sleep 1; done
for p in tvOS watchOS visionOS; do echo "-- $p"; tr '\r' '\n' < dl-$p.log | grep -v '^\s*$' | tail -2; done
echo "end +$(el) s"; xcrun simctl list runtimes; xcrun simctl list devicetypes | grep -iE 'watch|vision' | tail -8
ls -la rec; df -h / | tail -1
