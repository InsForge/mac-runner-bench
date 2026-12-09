#!/bin/bash
# Try to light up the iPhone simulator's CarPlay screen (Screen Type: CarPlay, "wireless0") and record it.
set -u
to() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
ID=$(cat rec/iphone.udid)
shot() { rm -f rec/carplay.png; to 12 xcrun simctl io "$ID" screenshot --display=wireless0 rec/carplay.png >/dev/null 2>&1 && [ -s rec/carplay.png ]; }
echo "-- power on"; to 15 xcrun simctl io "$ID" screenConfig --display=wireless0 power on 2>&1 | tail -2
shot && echo "screenshot after power on: ok" || {
  echo "-- Simulator.app (Xcode 26.6)"
  open -a /Applications/Xcode_26.6.app/Contents/Developer/Applications/Simulator.app --args -CurrentDeviceUDID "$ID"
  sleep 12
  to 15 xcrun simctl io "$ID" screenConfig --display=wireless0 power on 2>&1 | tail -2
  shot && echo "screenshot with Simulator.app: ok" || { echo "no CarPlay frame"; exit 0; }
}
to 10 xcrun simctl launch "$ID" com.apple.Maps >/dev/null 2>&1 || true
xcrun simctl io "$ID" recordVideo --codec=h264 --display=wireless0 --force rec/carplay.mp4 & REC=$!
sleep 6; kill -INT $REC; wait $REC || true
ls -la rec/carplay.*
