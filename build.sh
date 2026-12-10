#!/usr/bin/env bash
# Builds both deliverables without signing:
#   dist/WatchNetTest.zip        - watchOS WatchNetTest.app (unsigned)
#   dist/WatchNetTest-unsigned.ipa - iOS WatchNetTestIOS.app (unsigned, sideloadable)
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "installing xcodegen..."
  brew install xcodegen
fi

xcodegen generate
rm -rf dist build
mkdir -p dist

echo "== watchOS =="
xcodebuild -project WatchNetTest.xcodeproj \
  -target WatchNetTest -configuration Release -sdk watchos \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
WATCH_APP="$(find build/Build/Products -maxdepth 2 -name 'WatchNetTest.app' -type d | head -1)"
echo "watch app: $WATCH_APP"
cp -R "$WATCH_APP" dist/
(cd dist && zip -qry WatchNetTest.zip WatchNetTest.app)

echo "== iOS =="
xcodebuild -project WatchNetTest.xcodeproj \
  -target WatchNetTestIOS -configuration Release -sdk iphoneos \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
IOS_APP="$(find build/Build/Products -maxdepth 2 -name 'WatchNetTestIOS.app' -type d | head -1)"
echo "ios app: $IOS_APP"
mkdir -p dist/Payload
cp -R "$IOS_APP" dist/Payload/
(cd dist && zip -qry WatchNetTest-unsigned.ipa Payload)
rm -rf dist/Payload

ls -la dist
