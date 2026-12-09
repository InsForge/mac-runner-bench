#!/bin/bash
# build.sh <ios|tvos|watchos|xros> <commit>: compile apps/Pulse/Pulse.swift into build/<plat>/Pulse.app
set -euo pipefail
P=$1; SHA=$2
case $P in
  ios)     SDK=iphonesimulator;   TGT=arm64-apple-ios17.0-simulator;     FAM='<integer>1</integer><integer>2</integer>'; MIN=17.0; PLAT=iPhoneSimulator;;
  tvos)    SDK=appletvsimulator;  TGT=arm64-apple-tvos17.0-simulator;    FAM='<integer>3</integer>'; MIN=17.0; PLAT=AppleTVSimulator;;
  watchos) SDK=watchsimulator;    TGT=arm64-apple-watchos10.0-simulator; FAM='<integer>4</integer>'; MIN=10.0; PLAT=WatchSimulator;;
  xros)    SDK=xrsimulator;       TGT=arm64-apple-xros1.0-simulator;     FAM='<integer>7</integer>'; MIN=1.0;  PLAT=XRSimulator;;
esac
APP=build/$P/Pulse.app
mkdir -p "$APP"
EXTRA=""
[ "$P" = watchos ] && EXTRA='<key>WKApplication</key><true/><key>WKWatchOnly</key><true/>'
cat > "$APP/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>sh.instabox.demo.pulse</string>
<key>CFBundleExecutable</key><string>Pulse</string>
<key>CFBundleName</key><string>Pulse</string>
<key>CFBundleDisplayName</key><string>Pulse</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleSupportedPlatforms</key><array><string>$PLAT</string></array>
<key>MinimumOSVersion</key><string>$MIN</string>
<key>UIDeviceFamily</key><array>$FAM</array>
<key>UILaunchScreen</key><dict/>
<key>PulseCommit</key><string>$SHA</string>
$EXTRA
</dict></plist>
PL
xcrun --sdk $SDK swiftc -parse-as-library -O -target $TGT apps/Pulse/Pulse.swift -o "$APP/Pulse"
codesign -s - --force "$APP" >/dev/null 2>&1 || true
echo "built $APP"
