#!/bin/zsh
# Builds a release binary with SwiftPM and wraps it in ClaudeNotch.app (no Xcode needed).
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP=build/ClaudeNotch.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/ClaudeNotch "$APP/Contents/MacOS/ClaudeNotch"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.koog.ClaudeNotch</string>
  <key>CFBundleName</key><string>Claude Notch</string>
  <key>CFBundleExecutable</key><string>ClaudeNotch</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# Ad-hoc signature so macOS accepts launch-at-login registration locally.
codesign --force --sign - "$APP"
echo "Built $APP"
