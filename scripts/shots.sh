#!/bin/bash
# Pictures of every screen on made-up data.
#   scripts/shots.sh [-d "Ponpoko iPhone"] [-t light|dark] [-l en|ru] [-s text size] [-o folder] [names…]
# The app has to be built first: scripts/build.sh
set -euo pipefail
cd "$(dirname "$0")/.."
device="Ponpoko iPhone" theme=light lang=en size=large out=build/shots
while getopts d:t:l:s:o: o; do case $o in d) device=$OPTARG;; t) theme=$OPTARG;; l) lang=$OPTARG;; s) size=$OPTARG;; o) out=$OPTARG;; *) exit 2;; esac; done
shift $((OPTIND - 1))
app=build/derived/Build/Products/Debug-iphonesimulator/Ponpoko.app id=cloud.cyka.ponpoko
web=https://gitlab.example/hoshi/planetarium/-

screens=(
  "welcome|-fresh"
  "sign-in|-add ponpoko://add?url=https://gitlab.example.org"
  "sign-in-browser|-add ponpoko://add?url=https://gitlab.example.org&client=1"
  "home|"
  "inbox|-section inbox"
  "reviews|-section reviews"
  "issues|-section issues"
  "projects|-section projects"
  "pipelines|-section pipelines"
  "activity|-section activity"
  "settings|-section settings"
  "profile|-section profile"
  "subgroup|-open https://gitlab.example/groups/hoshi/instruments"
  "deep-project|-open https://gitlab.example/hoshi/instruments/mounts/firmware/tracker"
  "search|-section search"
  "set-account|-section settings -page account"
  "set-home|-section settings -page home"
  "set-appearance|-section settings -page appearance"
  "set-tabs|-section settings -page tabs"
  "set-questions|-section settings -page questions"
  "set-notices|-section settings -page notices"
  "set-outside|-section settings -page outside"
  "set-code|-section settings -page code"
  "set-swipes|-section settings -page swipes"
  "set-storage|-section settings -page storage"
  "set-news|-section settings -page news"
  "set-about|-section settings -page about"
  "query|-door ponpoko://question?id=0F0F0F0F-0000-4000-8000-000000000001"
  "query-edit|-sheet query"
  "new-issue|-door ponpoko://new-issue"
  "mr|-open $web/merge_requests/214"
  "mr-changes|-open $web/merge_requests/214/diffs"
  "mr-commits|-open $web/merge_requests/214/commits"
  "mr-merge|-open $web/merge_requests/214 -sheet merge"
  "mr-finish|-open $web/merge_requests/214 -sheet finish"
  "mr-comment|-open $web/merge_requests/214 -sheet comment"
  "issue|-open $web/issues/31"
  "project-issues|-open $web/issues"
  "boards|-open $web/boards"
  "milestones|-open $web/milestones"
  "milestone|-open $web/milestones/4"
  "wiki|-open $web/wikis"
  "wiki-page|-open $web/wikis/guide/observing"
  "wiki-query|-open $web/wikis/triage"
  "snippets|-section snippets"
  "snippet|-open https://gitlab.example/-/snippets/52"
  "epics|-open https://gitlab.example/groups/hoshi/-/epics"
  "epic|-open https://gitlab.example/groups/hoshi/-/epics/2"
  "group-board|-open https://gitlab.example/groups/hoshi/-/boards"
  "group-milestones|-open https://gitlab.example/groups/hoshi/-/milestones"
  "pipeline|-open $web/pipelines/9215"
  "pipeline-running|-open https://gitlab.example/hoshi/ephemeris/-/pipelines/9076"
  "job|-open $web/jobs/612"
  "project|-open https://gitlab.example/hoshi/planetarium"
  "tree|-open $web/tree/main/Sources"
  "file|-open $web/blob/main/Sources/Sky/SkyRenderer.swift"
  "commit|-open $web/commit/9b7e51d0"
  "commits|-open $web/commits/main"
  "readme|-open $web/blob/main/README.md"
  "blame|-open $web/blame/main/Sources/Sky/SkyRenderer.swift"
  "branches|-open $web/branches"
  "tags|-open $web/tags"
  "compare|-open $web/compare/main...sky-tiles"
  "conflicts|-open https://gitlab.example/hoshi/website/-/merge_requests/41/conflicts"
  "root|-changed -open $web/tree/main"
  "edited|-changed -edit -open $web/blob/main/Sources/Sky/SkyRenderer.swift"
  "changes|-changed -sheet changes"
  "releases|-open $web/releases"
  "release|-open $web/releases/v3.1.2"
  "environments|-open $web/environments"
  "environment|-open $web/environments/32"
  "packages|-open $web/packages"
  "package|-open $web/packages/61"
  "images|-open $web/container_registry"
  "image|-open $web/container_registry/1"
  "members|-open $web/project_members"
  "manage|-open $web/settings"
  "m-general|-open https://gitlab.example/hoshi/planetarium/edit"
  "m-features|-open https://gitlab.example/hoshi/planetarium/edit#js-shared-permissions"
  "m-merging|-open $web/settings/merge_requests"
  "m-ci|-open $web/settings/ci_cd#js-general-pipeline-settings"
  "m-variables|-open $web/settings/ci_cd"
  "m-schedules|-open $web/pipeline_schedules"
  "m-triggers|-open $web/settings/ci_cd#js-pipeline-triggers"
  "m-runners|-open $web/settings/ci_cd#js-runners-settings"
  "runner|-open $web/runners/11"
  "m-branches|-open $web/settings/repository"
  "m-tags|-open $web/settings/repository#js-protected-tags-settings"
  "m-hooks|-open $web/hooks"
  "hook|-open $web/hooks/21"
  "m-deploy-keys|-open $web/settings/repository#js-deploy-keys-settings"
  "m-deploy-tokens|-open $web/settings/repository#js-deploy-tokens"
  "m-access-tokens|-open $web/settings/access_tokens"
  "m-flags|-open $web/feature_flags"
  "m-terraform|-open $web/terraform"
  "m-pages|-open $web/pages"
  "group-manage|-open https://gitlab.example/groups/hoshi/-/settings"
  "group|-open https://gitlab.example/groups/hoshi"
  "user|-open https://gitlab.example/users/mika"
)
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" > /dev/null
xcrun simctl ui "$device" appearance "$theme"
xcrun simctl ui "$device" content_size "$size"
# the next one to use the simulator expects letters of the usual size
trap 'xcrun simctl ui "$device" content_size large' EXIT
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 > /dev/null 2>&1 || true
xcrun simctl install "$device" "$app"
mkdir -p "$out"
for s in "${screens[@]}"; do
  name=${s%%|*} args=${s#*|}
  if [ $# -gt 0 ] && ! printf '%s\n' "$@" | grep -qx "$name"; then continue; fi
  [[ $name = welcome ]] || args="-demo $args"
  # shellcheck disable=SC2086
  pid=$(xcrun simctl launch --terminate-running-process "$device" "$id" $args -AppleLanguages "($lang)" -AppleLocale "$lang" | awk '{print $NF}')
  sleep "${WAIT:-3.2}"
  kill -0 "$pid" 2>/dev/null || { echo "$name: the app is not running, see ~/Library/Logs/DiagnosticReports"; exit 1; }
  xcrun simctl io "$device" screenshot "$out/$name.png" > /dev/null 2>&1
done
echo "$out: $(ls "$out" | wc -l | tr -d ' ') pictures"
