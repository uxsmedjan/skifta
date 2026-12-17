#!/bin/sh
# Builds the app into build/. With --install, also copies it to /Applications and starts it.
set -eu
cd "$(dirname "$0")"
module=Skifta
product=Skifta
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
cp Resources/SkiftaIcon.icon/Assets/Mark.svg "$resources/"
xcrun actool "$PWD/Resources/SkiftaIcon.icon" --compile "$resources" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon SkiftaIcon \
  --output-partial-info-plist "$stage/icon.plist" >/dev/null
test -s "$resources/SkiftaIcon.icns"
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

if [ "${1:-}" = "--install" ]; then
  installed="/Applications/$product.app"
  if pkill -f "^$installed/"; then sleep 1; fi
  rm -rf "$installed"
  ditto "$out/$product.app" "$installed"
  open "$installed"
  echo "Installed $installed"
fi
