#!/bin/bash
# open.sh <simulator id> <build number>: compile the app, install it, open it, take a picture of the real screen.
set -euo pipefail
cd "$(dirname "$0")"; A=build/Phone.app; mkdir -p $A
cat > $A/Info.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>sh.instabox.demo.phone</string><key>CFBundleExecutable</key><string>Phone</string>
<key>CFBundleName</key><string>Phone</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
<key>MinimumOSVersion</key><string>17.0</string><key>UIDeviceFamily</key><array><integer>1</integer></array><key>UILaunchScreen</key><dict/>
</dict></plist>
PL
xcrun --sdk iphonesimulator swiftc -parse-as-library -O -target arm64-apple-ios17.0-simulator Phone.swift -o $A/Phone
codesign -s - --force $A 2>/dev/null
xcrun simctl status_bar "$1" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
xcrun simctl install "$1" $A; xcrun simctl launch "$1" sh.instabox.demo.phone "$2"
sleep 2; xcrun simctl io "$1" screenshot phone.png; ls -la phone.png
