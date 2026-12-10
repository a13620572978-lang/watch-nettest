#!/usr/bin/env bash
# Builds both deliverables without signing:
#   dist/WatchNetTest.zip         - standalone watchOS WatchNetTest.app (unsigned)
#   dist/WatchNetTest-unsigned.ipa - iOS host with the REAL watchOS app embedded (unsigned)
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "installing xcodegen..."
  brew install xcodegen
fi

xcodegen generate
rm -rf dist build
mkdir -p dist

echo "== watchOS app =="
xcodebuild -project WatchNetTest.xcodeproj \
  -target WatchNetTest -configuration Release -sdk watchos \
  SYMROOT=build CODE_SIGNING_ALLOWED=NO build
WATCH_APP="$(find build -path '*Release-watchos*' -name 'WatchNetTest.app' -type d | head -1)"
echo "watch app: $WATCH_APP"
cp -R "$WATCH_APP" dist/
(cd dist && zip -qry WatchNetTest.zip WatchNetTest.app)

echo "== iOS host =="
xcodebuild -project WatchNetTest.xcodeproj \
  -target WatchNetTestIOS -configuration Release -sdk iphoneos \
  SYMROOT=build CODE_SIGNING_ALLOWED=NO build
IOS_APP="$(find build -path '*Release-iphoneos*' -name 'WatchNetTestIOS.app' -type d | head -1)"
echo "ios app: $IOS_APP"

# The iOS build re-compiles the dependency for iphoneos; replace the embedded
# Watch/ payload with the real watchOS build so the binary is WatchOS, not iOS.
rm -rf "$IOS_APP/Watch/WatchNetTest.app"
mkdir -p "$IOS_APP/Watch"
cp -R "$WATCH_APP" "$IOS_APP/Watch/WatchNetTest.app"

mkdir -p dist/Payload
cp -R "$IOS_APP" dist/Payload/
(cd dist && zip -qry WatchNetTest-unsigned.ipa Payload)
rm -rf dist/Payload

ls -la dist
