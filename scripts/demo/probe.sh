#!/bin/bash
# What the job VM has for Apple platforms, and whether a GUI session is usable.
set -u
echo "== runtimes"; xcrun simctl list runtimes
echo "== devicetypes"; xcrun simctl list devicetypes
echo "== devices"; xcrun simctl list devices available
echo "== session"; id -un; launchctl managername 2>&1; who 2>&1 | head
echo "== Simulator.app"; ls -d "$(xcode-select -p)/Applications/Simulator.app" 2>&1
ls /Applications 2>&1 | head -40
mdfind -name "CarPlay Simulator" 2>/dev/null | head
echo "== screencapture"; screencapture -x /tmp/probe-shot.png 2>&1; ls -la /tmp/probe-shot.png 2>&1
echo "== System Events"; ( osascript -e 'tell application "System Events" to get name of every process whose background only is false' 2>&1 ) & P=$!; ( sleep 20; kill $P 2>/dev/null ) & wait $P
echo "== apps on a booted iPhone / TV / Watch"
for n in "iPhone 17 Pro" "Apple TV 4K (3rd generation)" "Apple Watch Series 11 (46mm)"; do
  id=$(python3 scripts/demo/pick_sim.py "$n" 2>/dev/null) || { echo "no $n"; continue; }
  xcrun simctl boot "$id" 2>&1; xcrun simctl bootstatus "$id" -b >/dev/null 2>&1
  echo "-- $n"; xcrun simctl listapps "$id" 2>/dev/null | grep -E 'CFBundleIdentifier' | sort -u
done
