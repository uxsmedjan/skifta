#!/bin/sh
set -eu
cd "$(dirname "$0")"
module=Fonsterskift
product=Fönsterskift
out="${BUILD_DIR:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
swift build -c release --scratch-path "$out/swift"
bin="$(swift build -c release --scratch-path "$out/swift" --show-bin-path)"
stage="$(mktemp -d "$out/staging.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/$product.app"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"
cp "$bin/$module" "$app/Contents/MacOS/$module"
cp Info.plist "$app/Contents/"
cp LICENSE THIRD_PARTY_NOTICES.md "$resources/"
cp Resources/FonsterskiftIcon.icon/Assets/Mark.svg "$resources/"
xcrun actool "$PWD/Resources/FonsterskiftIcon.icon" --compile "$resources" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon FonsterskiftIcon \
  --output-partial-info-plist "$stage/icon.plist" >/dev/null
test -s "$resources/FonsterskiftIcon.icns"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict "$app"
if [ -e "$out/$product.app" ]; then
  if [ ! -f "$out/$product.app/Contents/MacOS/$module" ] || [ -L "$out/$product.app" ]; then
    echo "Expected a previous local build at $out/$product.app" >&2
    exit 1
  fi
  mv "$out/$product.app" "$stage/previous.app"
fi
if ! mv "$app" "$out/"; then
  if [ -d "$stage/previous.app" ]; then mv "$stage/previous.app" "$out/$product.app"; fi
  exit 1
fi
echo "$out/$product.app"
