#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 5 Core/Model.swift Tests/Check.swift -o "$work/check"
"$work/check" "$@"
xcodebuild -project DriveLab.xcodeproj -scheme DriveLab -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$work/Build" \
  CODE_SIGNING_ALLOWED=NO build
app="$work/Build/Build/Products/Debug-iphonesimulator/DriveLab.app"
test -f "$app/PlugIns/DriveWidgets.appex/DriveWidgets"
test -s "$app/Signal.mp4"
echo "OK • app, extensão e mídia no simulador"
