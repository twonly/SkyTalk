#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
./test.sh
./build.sh --universal
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
archive="SkyTalk-$version-macOS.zip"
cd .build
ditto -c -k --norsrc --keepParent SkyTalk.app "$archive"
shasum -a 256 "$archive" > SHA256SUMS
cat SHA256SUMS
echo "Pin this digest and version in install.sh before tagging."
