#!/bin/bash
# Goes through the app as a person does, on made-up data, and leaves pictures of every step.
#   scripts/taps.sh [-d "Ponpoko iPhone"] [-o folder] [Class/testName…]
set -uo pipefail
cd "$(dirname "$0")/.."
device="Ponpoko iPhone" out=build/taps
while getopts d:o: o; do case $o in d) device=$OPTARG;; o) out=$OPTARG;; *) exit 2;; esac; done
shift $((OPTIND - 1))
rm -rf "$out"; mkdir -p "$out"
only=(); for t in "$@"; do only+=("-only-testing:Taps/$t"); done
python3 tools/texts.py > /dev/null && xcodegen generate --quiet || exit 1
log=$(mktemp); trap 'rm -f "$log"' EXIT
TEST_RUNNER_SHOTS="$PWD/$out" xcodebuild -project Ponpoko.xcodeproj -scheme Taps -destination "platform=iOS Simulator,name=$device" \
  -derivedDataPath build/derived -configuration "${CONFIGURATION:-Debug}" -skipPackagePluginValidation CODE_SIGN_IDENTITY=- -parallel-testing-enabled NO ${only[@]+"${only[@]}"} test > "$log" 2>&1
code=$?
grep -E "^Test Case.*(passed|failed)|: error: |\.swift:[0-9]+:[0-9]+: error" "$log" | sed "s|$PWD/||; s/^Test Case '-\[//; s/\]'//" | sort -u | cut -c1-240
exit $code
