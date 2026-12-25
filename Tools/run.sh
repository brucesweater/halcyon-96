#!/bin/zsh
# Build, install and launch Halcyon 96 on a simulator, always silent.
#   Tools/run.sh [extra launch args…]     e.g.  Tools/run.sh -fastboot YES -open paint
# SIM overrides the device (default: iPhone 17 Pro, iOS 26.5).
set -e
cd "$(dirname "$0")/.."
SIM=${SIM:-26F62EB3-2D46-4EF2-A826-E9E8F81E13F4}
xcrun simctl boot "$SIM" 2>/dev/null || true
xcodebuild -project Halcyon96.xcodeproj -scheme Halcyon96 -destination "platform=iOS Simulator,id=$SIM" \
  -derivedDataPath build/DD build 2>&1 | grep -E "error:|warning: .*swift|BUILD (SUCCEEDED|FAILED)" | sed "s|$PWD/||" | sort -u | head -40
xcrun simctl terminate "$SIM" com.brucegao.halcyon96 2>/dev/null || true
xcrun simctl install "$SIM" build/DD/Build/Products/Debug-iphonesimulator/Halcyon96.app
xcrun simctl launch "$SIM" com.brucegao.halcyon96 -sound NO "$@" >/dev/null
echo "launched $*"
