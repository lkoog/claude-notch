#!/bin/zsh
# Builds a release binary with SwiftPM and wraps it in ClaudeNotch.app (no Xcode needed).
set -euo pipefail
cd "$(dirname "$0")/.."
# Universal binary: build each architecture separately and merge (multi --arch needs full Xcode).
BIN=build/ClaudeNotch-universal
mkdir -p build
for triple in arm64-apple-macosx14.0 x86_64-apple-macosx14.0; do
  swift build -c release --triple $triple
done
lipo -create -output "$BIN" \
  "$(swift build -c release --triple arm64-apple-macosx14.0 --show-bin-path)/ClaudeNotch" \
  "$(swift build -c release --triple x86_64-apple-macosx14.0 --show-bin-path)/ClaudeNotch"
APP=build/ClaudeNotch.app
rm -rf "$APP"
VERSION=$(cat VERSION)
BUILD=$(git rev-list --count HEAD 2>/dev/null || echo 1)
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN" "$APP/Contents/MacOS/ClaudeNotch"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.koog.ClaudeNotch</string>
  <key>CFBundleName</key><string>Claude Notch</string>
  <key>CFBundleExecutable</key><string>ClaudeNotch</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>NSHumanReadableCopyright</key><string>Not affiliated with Anthropic.</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# Sign: Developer ID if SIGN_IDENTITY is set (needed for notarization), otherwise ad-hoc (local use).
codesign --force --options runtime --timestamp=none --sign "${SIGN_IDENTITY:--}" "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--zip" ]]; then
  ZIP="build/ClaudeNotch-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"   # ditto keeps the signature and extended attributes
  shasum -a 256 "$ZIP"
fi
