#!/bin/bash
# An unsigned ipa: whoever installs it signs it.
#   scripts/ipa.sh [version] [build number] [file.ipa]
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-$(sed -n 's/.*MARKETING_VERSION: *"\{0,1\}\([0-9.]*\).*/\1/p' project.yml | head -1)}
number=${2:-$(sed -n 's/.*CURRENT_PROJECT_VERSION: *"\{0,1\}\([0-9]*\).*/\1/p' project.yml | head -1)}
out=${3:-build/Ponpoko-$version.ipa}

mkdir -p build "$(dirname "$out")"
python3 tools/texts.py > /dev/null
xcodegen generate --quiet
app=build/release/Build/Products/Release-iphoneos/Ponpoko.app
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
for file in tree-sitter-grammars-MIT.txt JetBrainsMono.ttf world.json emoji.json; do
  [ -n "$(find "$app" -name "$file" -print -quit)" ] || { echo "no $file in the app"; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/Payload"
cp -R "$app" "$tmp/Payload/"
# names of functions are a third of the file and nobody needs them on a phone; the dSYM beside the build has them all
xcrun strip -Tx "$tmp/Payload/Ponpoko.app/Ponpoko" 2> /dev/null
(cd "$tmp" && zip -qry app.ipa Payload)
mv "$tmp/app.ipa" "$out"
echo "$out: $(($(stat -f %z "$out") / 1024)) KB, $version ($number), iOS $(get MinimumOSVersion)+"
