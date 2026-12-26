#!/bin/bash
# Takes the pictures of icons nobody needs out of a built catalog, see tools/slim_car.m.
#   scripts/slim.sh <Assets.car> [folder for the tool]
set -euo pipefail
# Apple refuses a build where an icon has no picture, so what goes through it keeps them all
[ -z "${PONPOKO_STORE:-}" ] || exit 0
tool=${2:-$(mktemp -d)}/slim_car source=$(cd "$(dirname "$0")/.." && pwd)/tools/slim_car.m
if [ ! -x "$tool" ] || [ "$source" -nt "$tool" ]; then
  mkdir -p "$(dirname "$tool")"
  # the tool runs on this Mac, whatever the app is built for
  env -i PATH="$PATH" HOME="$HOME" xcrun --sdk macosx clang -fobjc-arc -framework Foundation -o "$tool" "$source"
fi
"$tool" "$1"
