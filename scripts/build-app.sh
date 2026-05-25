#!/usr/bin/env bash
set -euo pipefail

APP_NAME="KeyboardAutoSwitch"
BUNDLE_ID="com.vaso.KeyboardAutoSwitch"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="$(uname -m)-apple-macosx"
RELEASE_DIR="$ROOT/.build/$ARCH/release"
APP="$ROOT/$APP_NAME.app"

echo "==> Building release binary"
swift build -c release --product KeyboardAutoSwitch --package-path "$ROOT"

echo "==> Assembling $APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$RELEASE_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

echo "==> Ad-hoc code signing"
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"

echo "==> Done: $APP"
echo "    Move it to /Applications, then grant Input Monitoring on first run."
