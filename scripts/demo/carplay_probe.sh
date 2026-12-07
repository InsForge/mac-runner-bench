#!/bin/bash
# Can a CarPlay screen be attached and recorded without GUI scripting?
set -u
to() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
ID=$(python3 scripts/demo/pick_sim.py "iPhone 18 Pro" iOS-27-2)
to 60 xcrun simctl bootstatus "$ID" -b >/dev/null 2>&1 || { xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID" -b >/dev/null; }
echo "== io enumerate (before)"; to 20 xcrun simctl io "$ID" enumerate 2>&1 | head -60
echo "== simctl help io"; xcrun simctl help io 2>&1 | grep -iE 'display|carplay' | head
echo "== Simulator defaults"; defaults read com.apple.iphonesimulator 2>&1 | head -40
open -a Simulator --args -CurrentDeviceUDID "$ID"; sleep 10
echo "== Simulator defaults after open"; defaults read com.apple.iphonesimulator 2>&1 | head -60
strings "$(xcode-select -p)/Applications/Simulator.app/Contents/MacOS/Simulator" | grep -iE 'carplay|ExternalDisplay' | sort -u | head -40
echo "== CuaDriver"; ls /Applications/CuaDriver.app/Contents/MacOS 2>&1; ls /Applications/CuaDriver.app/Contents/Resources 2>&1 | head
echo "== io enumerate (after open)"; to 20 xcrun simctl io "$ID" enumerate 2>&1 | grep -iE 'display|name|class|carplay' | head -40
