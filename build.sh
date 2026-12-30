#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/WordCounter.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"

if [[ $# -gt 1 || ( $# -gt 0 && "$1" != "--build-only" ) ]]; then
  echo "Usage: ./build.sh [--build-only]" >&2
  exit 2
fi

rm -rf "$APP_BUNDLE" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$ICONSET_DIR"

echo "==> Generating AppIcon.icns..."
swift "$ROOT_DIR/Scripts/make_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "==> Compiling WordCounter..."
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx13.0" \
  "$ROOT_DIR/Sources/LiquidGlass.swift" \
  "$ROOT_DIR/Sources/FrogSystem.swift" \
  "$ROOT_DIR/Sources/MilkFrogView.swift" \
  "$ROOT_DIR/Sources/PinyinEstimator.swift" \
  "$ROOT_DIR/Sources/TextDeltaAnalyzer.swift" \
  "$ROOT_DIR/Sources/StatsStore.swift" \
  "$ROOT_DIR/Sources/InputTracker.swift" \
  "$ROOT_DIR/Sources/ShareCardView.swift" \
  "$ROOT_DIR/Sources/PopoverView.swift" \
  "$ROOT_DIR/Sources/AppDelegate.swift" \
  "$ROOT_DIR/Sources/main.swift" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Carbon \
  -framework ApplicationServices \
  -framework Foundation \
  -framework UniformTypeIdentifiers \
  -o "$MACOS_DIR/WordCounter"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [ -d "$ROOT_DIR/Resources/Frogs" ]; then
  cp -R "$ROOT_DIR/Resources/Frogs" "$RESOURCES_DIR/Frogs"
fi

echo "==> Code signing bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"

codesign --verify --deep --strict "$APP_BUNDLE"
if [[ "${1:-}" == "--build-only" ]]; then
  echo "Built $APP_BUNDLE"
  exit 0
fi

INSTALL_TARGET="/Applications/WordCounter.app"
if [ ! -w "/Applications" ]; then
  mkdir -p "$HOME/Applications"
  INSTALL_TARGET="$HOME/Applications/WordCounter.app"
fi

echo "==> Stopping any running WordCounter instance..."
pkill -x WordCounter >/dev/null 2>&1 || true
sleep 0.3

echo "==> Installing to $INSTALL_TARGET..."
rm -rf "$INSTALL_TARGET"
cp -R "$APP_BUNDLE" "$INSTALL_TARGET"

echo "==> Verifying signature..."
codesign --verify --deep --strict "$INSTALL_TARGET"

echo "DONE: Installed $INSTALL_TARGET"
