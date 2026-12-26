#!/bin/bash
# The tests of everything without a screen. They run on the Mac itself, no simulator needed.
#   scripts/test.sh [part of a test's name]
set -uo pipefail
cd "$(dirname "$0")/../Packages/PonpokoCore"
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if ! NO_COLOR=1 swift build --build-tests > "$log" 2>&1; then
  grep -E '^ *[0-9]+:[0-9]+: |^/.*\.swift|(^|: )(error|warning): ' "$log" | grep -v 'Command line' | sed 's/: FixIt(.*//' | cut -c1-240 | sort -u | head -40
  exit 1
fi
NO_COLOR=1 swift test --skip-build ${1:+--filter "$1"} > "$log" 2>&1
code=$?
grep -E '✘|recorded an issue|Test run with|Fatal|signal' "$log" | cut -c1-400 | head -40
exit $code
