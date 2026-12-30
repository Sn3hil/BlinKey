#!/bin/zsh
# Builds build/BlinKey.app for this Mac. Needs only the Xcode command line tools.
#   --dmg   build for Apple silicon and Intel, and package build/BlinKey.dmg
set -euo pipefail
cd "${0:A:h}"
app=build/BlinKey.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
binary="$app/Contents/MacOS/BlinKey"

if [[ "${1:-}" == --dmg ]]; then
  slices=()
  for arch in arm64 x86_64; do
    flags=(-c release --triple "$arch-apple-macosx14.0" --scratch-path ".build/$arch")
    swift build $flags
    slices+=("$(swift build $flags --show-bin-path)/BlinKey")
  done
  lipo -create $slices -output "$binary"
else
  swift build -c release
  cp .build/release/BlinKey "$binary"
fi

cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == --dmg ]]; then
  staging=$(mktemp -d)
  trap 'rm -rf "$staging"' EXIT
  cp -R "$app" "$staging/"
  ln -s /Applications "$staging/Applications"
  hdiutil create -quiet -volname BlinKey -srcfolder "$staging" -format UDZO -ov build/BlinKey.dmg
  echo "Built build/BlinKey.dmg"
fi
