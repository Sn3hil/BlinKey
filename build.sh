#!/bin/zsh
# Builds build/Blinky.app for this Mac. Needs only the Xcode command line tools.
#   --dmg   build for Apple silicon and Intel, and package build/Blinky.dmg
set -euo pipefail
cd "${0:A:h}"
app=build/Blinky.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
binary="$app/Contents/MacOS/Blinky"

if [[ "${1:-}" == --dmg ]]; then
  slices=()
  for arch in arm64 x86_64; do
    flags=(-c release --triple "$arch-apple-macosx14.0" --scratch-path ".build/$arch")
    swift build $flags
    slices+=("$(swift build $flags --show-bin-path)/Blinky")
  done
  lipo -create $slices -output "$binary"
else
  swift build -c release
  cp .build/release/Blinky "$binary"
fi

cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == --dmg ]]; then
  staging=$(mktemp -d)
  trap 'rm -rf "$staging"' EXIT
  cp -R "$app" "$staging/"
  ln -s /Applications "$staging/Applications"
  hdiutil create -quiet -volname Blinky -srcfolder "$staging" -format UDZO -ov build/Blinky.dmg
  echo "Built build/Blinky.dmg"
fi
