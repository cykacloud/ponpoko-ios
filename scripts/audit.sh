#!/bin/bash
# Asks the system what is wrong with the screens for people who use VoiceOver, or need contrast and large targets.
#   [WITH=contrast] scripts/audit.sh [-d "Ponpoko iPhone"] [names of scripts/shots.sh…]
# What it finds is in build/audit/audit.txt, a line for each thing.
set -euo pipefail
cd "$(dirname "$0")/.."
device="Ponpoko iPhone"
while getopts d: o; do case $o in d) device=$OPTARG;; *) exit 2;; esac; done
shift $((OPTIND - 1))
web=https://gitlab.example/hoshi/planetarium/-
eval "$(sed -n '/^screens=(/,/^)/p' scripts/shots.sh)"
list=()
for s in "${screens[@]}"; do if [ $# -eq 0 ] || printf '%s\n' "$@" | grep -qx "${s%%|*}"; then list+=("$s"); fi; done
export TEST_RUNNER_WITH=${WITH:-} TEST_RUNNER_SCREENS; TEST_RUNNER_SCREENS=$(printf '%s\n' "${list[@]}")
scripts/taps.sh -d "$device" -o build/audit Audit/testScreens
grep -v " = " build/audit/audit.txt | cut -d'|' -f2 | sort | uniq -c | sort -rn || true
