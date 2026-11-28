#!/bin/bash
# Prints what is installed on this macOS runner. Never fails.
set +e
sec() { echo; echo "== $1 =="; }
v() { printf '%-10s ' "$1"; shift; out=$("$@" 2>&1 | head -1); [ -n "$out" ] && command -v "${1}" >/dev/null && echo "$out" || echo missing; }

sec "host"
echo "runner label: ${RUNNER_LABEL}"
echo "runner name:  ${RUNNER_NAME}"
sw_vers
uname -m
sysctl -n hw.ncpu hw.memsize machdep.cpu.brand_string
df -h /

sec "xcode"
ls /Applications | grep -i xcode
xcode-select -p
xcodebuild -version

sec "simulator runtimes"
xcrun simctl list runtimes

sec "languages and tools"
v node node --version
v python3 python3 --version
v ruby ruby --version
v go go version
v java java -version
v rustc rustc --version
v dotnet dotnet --version
v swift swift --version
v brew brew --version
v pod pod --version
v fastlane fastlane --version
v gh gh --version
v aws aws --version
v az az version

sec "brew"
echo "formulae: $(brew list --formula 2>/dev/null | wc -l | tr -d ' ')"
echo "casks:"
brew list --cask 2>/dev/null || echo missing
exit 0
