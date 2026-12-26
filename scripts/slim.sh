#!/bin/bash
# Takes the pictures of icons nobody needs out of a built catalog, see tools/slim_car.m.
#   scripts/slim.sh <Assets.car> [folder for the tool]
set -euo pipefail
tool=${2:-$(mktemp -d)}/slim_car source=$(cd "$(dirname "$0")/.." && pwd)/tools/slim_car.m
if [ ! -x "$tool" ] || [ "$source" -nt "$tool" ]; then
  mkdir -p "$(dirname "$tool")"
  # the tool runs on this Mac, whatever the app is built for
  env -i PATH="$PATH" HOME="$HOME" xcrun --sdk macosx clang -fobjc-arc -framework Foundation -o "$tool" "$source"
fi
# a build that goes through Apple has to keep the main icon as a picture
"$tool" "$1" ${PONPOKO_STORE:+AppIcon}
