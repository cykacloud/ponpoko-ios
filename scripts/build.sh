#!/bin/bash
# Builds the app for the simulator and prints only what is wrong.
#   scripts/build.sh [configuration]
# It is signed ad hoc: without any signature the simulator gives an app no Keychain.
set -uo pipefail
cd "$(dirname "$0")/.."
{ python3 tools/texts.py && python3 tools/common.py; } > /dev/null || { python3 tools/texts.py; python3 tools/common.py; exit 1; }
xcodegen generate --quiet || exit 1
log=$(mktemp); trap 'rm -f "$log"' EXIT
if xcodebuild -project Ponpoko.xcodeproj -scheme Ponpoko -configuration "${1:-Debug}" -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/derived -IDEBuildingContinueBuildingAfterErrors=YES -skipPackagePluginValidation ARCHS=arm64 CODE_SIGN_IDENTITY=- build > "$log" 2>&1; then
  echo "built: build/derived/Build/Products/${1:-Debug}-iphonesimulator/Ponpoko.app"
else
  grep -E '^(/Users[^ ]*: .*(error|warning)|error: |xcodebuild: error)' "$log" | sed "s|$PWD/||" | sort -u | cut -c1-260 | head -${LINES_MAX:-45}
  exit 1
fi
