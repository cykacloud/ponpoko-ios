#!/bin/bash
# An ipa without anybody's certificate: whoever installs it signs it.
#   scripts/ipa.sh [version] [build number] [file.ipa]
#   WATCH=YES scripts/ipa.sh   a second file beside it, with the app for the watch in it
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-$(sed -n 's/.*MARKETING_VERSION: *"\{0,1\}\([0-9.]*\).*/\1/p' project.yml | head -1)}
number=${2:-$(sed -n 's/.*CURRENT_PROJECT_VERSION: *"\{0,1\}\([0-9]*\).*/\1/p' project.yml | head -1)}
out=${3:-build/Ponpoko-$version.ipa}

mkdir -p build "$(dirname "$out")"
python3 tools/texts.py > /dev/null
python3 tools/common.py > /dev/null
xcodegen generate --quiet
app=build/release/Build/Products/Release-iphoneos/Ponpoko.app
parts="Widgets Share Files"
# the app itself is made from scratch, the packages are not
rm -rf "$app" "$app.dSYM"
xcodebuild build -project Ponpoko.xcodeproj -scheme Ponpoko -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/release -skipMacroValidation \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$number" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  > build/ipa.log 2>&1 || { grep -E "error:|BUILD" build/ipa.log | sort -u | head -40; exit 1; }

# what came out is what was asked for
get() { /usr/libexec/PlistBuddy -c "Print $1" "$app/Info.plist"; }
[ "$(get CFBundleShortVersionString)" = "$version" ] || { echo "the version in the app is $(get CFBundleShortVersionString), not $version"; exit 1; }
[ "$(get CFBundleVersion)" = "$number" ] || { echo "the build in the app is $(get CFBundleVersion), not $number"; exit 1; }
[ "$(lipo -archs "$app/Ponpoko")" = arm64 ] || { echo "not only arm64: $(lipo -archs "$app/Ponpoko")"; exit 1; }
for part in $parts; do
  [ "$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$app/PlugIns/$part.appex/Info.plist")" = "$number" ] || { echo "$part has another build number"; exit 1; }
done
# a library that is linked and isn't there stops the app before its first screen
for binary in "$app/Ponpoko" "$app"/PlugIns/*.appex/{Widgets,Share,Files}; do
  [ -f "$binary" ] || continue
  for lib in $(otool -L "$binary" | sed -n 's|.*@rpath/\([^ ]*\).*|\1|p'); do [ -f "$app/Frameworks/$lib" ] || { echo "$(basename "$binary") needs $lib, and it isn't in the app"; exit 1; }; done
done
for file in tree-sitter-grammars-MIT.txt JetBrainsMono.ttf world.json emoji.json; do
  [ -n "$(find "$app" -name "$file" -print -quit)" ] || { echo "no $file in the app"; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/Payload"
cp -R "$app" "$tmp/Payload/"
# the demo is for the app alone, and Xcode sometimes copies it into an extension after the target's own script has cleaned up
rm -rf "$tmp"/Payload/Ponpoko.app/PlugIns/*.appex/PonpokoCore_Demo.bundle
# names of functions are a third of the file and nobody needs them on a phone; the dSYM beside the build has them all.
# The signature is nobody's (ad hoc): it is there to say which App Group the parts share, and signing tools read it from it.
for lib in "$tmp"/Payload/Ponpoko.app/Frameworks/*.framework; do
  xcrun strip -Sx "$lib/$(basename "$lib" .framework)" 2> /dev/null
  codesign --force --sign - "$lib" 2> /dev/null
done
sign() {
  local part=$1 at name
  if [ $part = App ]; then at="$tmp/Payload/Ponpoko.app" name=Ponpoko; else at="$tmp/Payload/Ponpoko.app/PlugIns/$part.appex" name=$part; fi
  xcrun strip -Tx "$at/$name" 2> /dev/null
  codesign --force --sign - --entitlements "Config/$part.entitlements" "$at" 2> /dev/null
  codesign -d --entitlements - --xml "$at" 2> /dev/null | grep -q group.cloud.cyka.ponpoko || { echo "$part doesn't name the App Group"; exit 1; }
}
pack() {
  sign App
  rm -f "$tmp/app.ipa"
  (cd "$tmp" && zip -qry app.ipa Payload)
  mv "$tmp/app.ipa" "$1"
  echo "$1: $(($(stat -f %z "$1") / 1024)) KB, $version ($number), iOS $(get MinimumOSVersion)+"
}
for part in $parts; do sign $part; done
# Most signing tools don't know what to do with an app for the watch, so the one for everybody has none.
if [ "${WATCH:-NO}" = YES ]; then
  watch="$tmp/Payload/Ponpoko.app/Watch/Watch.app"
  [ "$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$watch/Info.plist")" = "$number" ] || { echo "the watch has another build number"; exit 1; }
  rm -rf "$watch/PonpokoCore_Demo.bundle"
  xcrun strip -Tx "$watch/Watch" 2> /dev/null
  for lib in "$watch"/Frameworks/*.framework; do
    [ -d "$lib" ] || continue
    xcrun strip -Sx "$lib/$(basename "$lib" .framework)" 2> /dev/null
    codesign --force --sign - "$lib" 2> /dev/null
  done
  codesign --force --sign - "$watch" 2> /dev/null
  pack "${out%.ipa}-watch.ipa"
  rm -rf "$tmp/Payload/Ponpoko.app/Watch"
fi
pack "$out"
