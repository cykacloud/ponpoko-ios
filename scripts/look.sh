#!/bin/bash
# All the screens on a phone and on a tablet at once.
#   scripts/look.sh [light|dark] [en|ru] [text size] [names…]
cd "$(dirname "$0")/.."
theme=${1:-light} lang=${2:-en} size=${3:-large}; shift 3 2>/dev/null || shift $#
rm -rf "build/look-iphone" "build/look-ipad"
scripts/shots.sh -d "Ponpoko iPhone" -t "$theme" -l "$lang" -s "$size" -o build/look-iphone "$@" &
scripts/shots.sh -d "Ponpoko iPad" -t "$theme" -l "$lang" -s "$size" -o build/look-ipad "$@" &
wait
