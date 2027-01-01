#!/bin/bash
# Goes through the app as a person does, on made-up data, and leaves pictures of every step.
#   scripts/taps.sh [-d "Ponpoko iPhone"] [-o folder] [Class/testName…]
# DERIVED is where it builds. Outside the Desktop the app starts even while macOS is asking somebody
# about another program's access to that folder: until it is answered, nothing opens a file there.
set -uo pipefail
cd "$(dirname "$0")/.."
device="Ponpoko iPhone" out=build/taps
while getopts d:o: o; do case $o in d) device=$OPTARG;; o) out=$OPTARG;; *) exit 2;; esac; done
shift $((OPTIND - 1))
rm -rf "$out"; mkdir -p "$out"
only=(); for t in "$@"; do only+=("-only-testing:Taps/$t"); done
python3 tools/texts.py > /dev/null && python3 tools/common.py > /dev/null && xcodegen generate --quiet || exit 1
# widgets an earlier run has put on the home screen stand where this one wants to press
id=$(xcrun simctl list devices -j | jq -r --arg name "$device" '[.devices[][] | select(.name == $name)][0].udid')
screen="$HOME/Library/Developer/CoreSimulator/Devices/$id/data/Library/SpringBoard/IconState.plist"
if [ -f "$screen" ] && plutil -p "$screen" | grep -q "cloud.cyka.ponpoko.widgets"; then
  xcrun simctl shutdown "$id" 2> /dev/null
  python3 - "$screen" << 'PY'
import plistlib, sys
def without(x):
    if isinstance(x, list): return [without(i) for i in x if not (isinstance(i, dict) and i.get("bundleIdentifier") == "cloud.cyka.ponpoko.widgets")]
    return {k: without(v) for k, v in x.items()} if isinstance(x, dict) else x
with open(sys.argv[1], "rb") as f: screen = plistlib.load(f)
with open(sys.argv[1], "wb") as f: plistlib.dump(without(screen), f)
PY
fi
log=$(mktemp); trap 'rm -f "$log"' EXIT
case $out in /*) ;; *) out=$PWD/$out;; esac
TEST_RUNNER_SHOTS="$out" xcodebuild -project Ponpoko.xcodeproj -scheme Taps -destination "platform=iOS Simulator,name=$device" \
  -derivedDataPath "${DERIVED:-build/derived}" -configuration "${CONFIGURATION:-Debug}" -skipPackagePluginValidation CODE_SIGN_IDENTITY=- -parallel-testing-enabled NO ${only[@]+"${only[@]}"} test > "$log" 2>&1
code=$?
grep -E "^Test Case.*(passed|failed)|: error: |\.swift:[0-9]+:[0-9]+: error" "$log" | sed "s|$PWD/||; s/^Test Case '-\[//; s/\]'//" | sort -u | cut -c1-240
# when it stops before the first test, the reason is at the end of what was written
grep -q '^Test Case' "$log" || tail -n 15 "$log" | cut -c1-300
exit $code
