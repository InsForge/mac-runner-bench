#!/bin/bash
# Probe 3: which stored SimulatorExternalDisplay value makes Simulator.app open the iPhone's CarPlay screen.
set -u
to() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
mkdir -p rec
SIM=/Applications/Xcode_26.6.app/Contents/Developer/Applications/Simulator.app
RT=com.apple.CoreSimulator.SimRuntime.iOS-27-2
ID=$(xcrun simctl create "Pulse probe" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro "$RT"); echo "device $ID"
xcrun simctl boot "$ID"; to 150 xcrun simctl bootstatus "$ID" -b >/dev/null; echo booted
stopsim() { for p in $(pgrep -f "$SIM/Contents/MacOS/Simulator"); do kill "$p" 2>/dev/null; done; sleep 3; }
shot() { rm -f "rec/$1.png"; to 12 xcrun simctl io "$ID" screenshot --display=wireless0 "rec/$1.png" >/dev/null 2>&1; echo "$1: $(stat -f%z "rec/$1.png" 2>/dev/null || echo none) bytes"; }
open -a "$SIM" --args -CurrentDeviceUDID "$ID"; sleep 12
echo "== prefs as Simulator wrote them"; defaults read com.apple.iphonesimulator DevicePreferences 2>&1 | head -12
shot base
for v in 2110 2111 2112 2113 2115 2116 2117 2118 2119 2120 2121 2122; do
  stopsim
  defaults write com.apple.iphonesimulator DevicePreferences -dict "$ID" "{ SimulatorExternalDisplay = $v; }"
  open -a "$SIM" --args -CurrentDeviceUDID "$ID"; sleep 9
  shot "v$v"
  echo "  after: $(defaults read com.apple.iphonesimulator DevicePreferences 2>/dev/null | grep ExternalDisplay | tr -d ' ')  ports: $(to 15 xcrun simctl io "$ID" enumerate 2>/dev/null | grep -c 'Class: Display$')"
done
ls -la rec
