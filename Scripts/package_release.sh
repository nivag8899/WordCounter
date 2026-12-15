#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEFAULT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/Resources/Info.plist")"
VERSION="${1:-$DEFAULT_VERSION}"

RELEASE_DIR="$ROOT_DIR/build/release"
WORK_DIR="$RELEASE_DIR/work"
APP_BUNDLE="$RELEASE_DIR/WordCounter.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$WORK_DIR/AppIcon.iconset"
DMG_STAGE="$WORK_DIR/dmg_stage"

ZIP_NAME="WordCounter-${VERSION}-macOS-universal.zip"
DMG_NAME="WordCounter-${VERSION}-macOS-universal.dmg"

rm -rf "$RELEASE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$ICONSET_DIR" "$DMG_STAGE"

echo "==> Generating AppIcon.icns..."
swift "$ROOT_DIR/Scripts/make_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

SWIFT_SOURCES=(
  "$ROOT_DIR/Sources/LiquidGlass.swift"
  "$ROOT_DIR/Sources/FrogSystem.swift"
  "$ROOT_DIR/Sources/MilkFrogView.swift"
  "$ROOT_DIR/Sources/PinyinEstimator.swift"
  "$ROOT_DIR/Sources/TextDeltaAnalyzer.swift"
  "$ROOT_DIR/Sources/StatsStore.swift"
  "$ROOT_DIR/Sources/InputTracker.swift"
  "$ROOT_DIR/Sources/ShareCardView.swift"
  "$ROOT_DIR/Sources/PopoverView.swift"
  "$ROOT_DIR/Sources/AppDelegate.swift"
  "$ROOT_DIR/Sources/main.swift"
)

FRAMEWORKS=(
  -framework AppKit
  -framework SwiftUI
  -framework Carbon
  -framework ApplicationServices
  -framework Foundation
  -framework UniformTypeIdentifiers
)

echo "==> Compiling arm64 slice..."
swiftc -O -swift-version 5 -target arm64-apple-macosx13.0 \
  "${SWIFT_SOURCES[@]}" "${FRAMEWORKS[@]}" \
  -o "$WORK_DIR/WordCounter-arm64"

echo "==> Compiling x86_64 slice..."
swiftc -O -swift-version 5 -target x86_64-apple-macosx13.0 \
  "${SWIFT_SOURCES[@]}" "${FRAMEWORKS[@]}" \
  -o "$WORK_DIR/WordCounter-x86_64"

echo "==> Creating Universal Binary..."
lipo -create \
  "$WORK_DIR/WordCounter-arm64" \
  "$WORK_DIR/WordCounter-x86_64" \
  -output "$MACOS_DIR/WordCounter"
lipo -info "$MACOS_DIR/WordCounter"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [ -d "$ROOT_DIR/Resources/Frogs" ]; then
  cp -R "$ROOT_DIR/Resources/Frogs" "$RESOURCES_DIR/Frogs"
fi

echo "==> Ad-hoc code signing..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Packaging $ZIP_NAME..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$RELEASE_DIR/$ZIP_NAME"

echo "==> Packaging $DMG_NAME..."
cp -R "$APP_BUNDLE" "$DMG_STAGE/WordCounter.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create \
  -volname "WordCounter" \
  -srcfolder "$DMG_STAGE" \
  -ov -format UDZO \
  "$RELEASE_DIR/$DMG_NAME"

echo "==> Generating SHA256SUMS.txt..."
(
  cd "$RELEASE_DIR"
  shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt
)

rm -rf "$WORK_DIR"

echo "==> Release artifacts ready in $RELEASE_DIR:"
ls -lh "$RELEASE_DIR/$DMG_NAME" "$RELEASE_DIR/$ZIP_NAME" "$RELEASE_DIR/SHA256SUMS.txt"
cat "$RELEASE_DIR/SHA256SUMS.txt"
