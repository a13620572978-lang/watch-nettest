#!/usr/bin/env bash
# 构建 watchOS 独立 App（无签名）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen >/dev/null 2>&1 || true
fi

xcodegen generate

rm -rf build
xcodebuild \
  -project WatchNetTest.xcodeproj \
  -scheme WatchNetTest \
  -destination 'generic/platform=watchOS' \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build | tee build.log

APP="$(find build -name 'WatchNetTest.app' -maxdepth 8 -type d | head -1)"
if [ -z "$APP" ]; then
  echo "ERROR: WatchNetTest.app not found"
  exit 1
fi

mkdir -p dist
rm -f dist/WatchNetTest.zip
ditto -c -k --sequesterRsrc --keepParent "$APP" dist/WatchNetTest.zip
ls -l dist/WatchNetTest.zip
