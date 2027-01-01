#!/bin/bash
# Builds the app of the watch and takes pictures of its pages on made-up data.
#   scripts/watch.sh [-d "Ponpoko Watch"] [-l en|ru] [-o folder] [pages…]
set -uo pipefail
cd "$(dirname "$0")/.."
device="Ponpoko Watch" lang=en out=build/watch-shots
while getopts d:l:o: o; do case $o in d) device=$OPTARG;; l) lang=$OPTARG;; o) out=$OPTARG;; *) exit 2;; esac; done
shift $((OPTIND - 1))
[ $# -gt 0 ] || set -- home inbox reviews review pipelines pipeline
python3 tools/texts.py > /dev/null && python3 tools/common.py > /dev/null && WATCH=YES xcodegen generate --quiet || exit 1
log=$(mktemp); trap 'rm -f "$log"' EXIT
xcodebuild -project Ponpoko.xcodeproj -scheme Watch -configuration Debug -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath build/derived -skipPackagePluginValidation ARCHS=arm64 CODE_SIGN_IDENTITY=- build > "$log" 2>&1 \
  || { grep -E '^(/Users[^ ]*: .*error|error: )|: error:' "$log" | sed "s|$PWD/||" | sort -u | cut -c1-260 | head -30; exit 1; }
app=build/derived/Build/Products/Debug-watchsimulator/Watch.app id=cloud.cyka.ponpoko.watchkitapp
xcrun simctl boot "$device" 2> /dev/null || true
xcrun simctl bootstatus "$device" > /dev/null
xcrun simctl install "$device" "$app" || exit 1
mkdir -p "$out"
for page in "$@"; do
  xcrun simctl launch --terminate-running-process "$device" "$id" -demo -page "$page" -AppleLanguages "($lang)" -AppleLocale "$lang" > /dev/null || exit 1
  sleep "${WAIT:-4}"
  xcrun simctl io "$device" screenshot "$out/$page.png" > /dev/null 2>&1
done
echo "$out: $(ls "$out" | wc -l | tr -d ' ') pictures"
