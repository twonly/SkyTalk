#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
app=".build/SkyTalk.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/AppIcon.iconset
plutil -lint Info.plist
cp LICENSE "$app/Contents/Resources/LICENSE"
cp Info.plist "$app/Contents/Info.plist"
swift Tools/Icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
archs=($(uname -m))
if [[ "${1:-}" == --universal ]]; then archs=(arm64 x86_64); fi
binaries=()
for cpu in $archs; do
  bin=".build/SkyTalk-$cpu"
  swiftc -target "$cpu-apple-macosx14.0" -swift-version 6 -O -parse-as-library Sources/*.swift -o "$bin"
  binaries+=("$bin")
done
lipo -create $binaries -output "$app/Contents/MacOS/SkyTalk"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
echo "已构建 $PWD/$app"
