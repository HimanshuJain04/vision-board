#!/bin/zsh
set -euo pipefail

cd "$(dirname "$0")"
APP="build/Vision Board.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"

swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
  -o "$APP/Contents/MacOS/VisionBoard" VisionBoard.swift

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Vision Board</string>
  <key>CFBundleDisplayName</key><string>Vision Board</string>
  <key>CFBundleIdentifier</key><string>local.visionboard</string>
  <key>CFBundleExecutable</key><string>VisionBoard</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"

mkdir -p ~/Applications
rm -rf ~/Applications/"Vision Board.app"
cp -R "$APP" ~/Applications/
echo "Installed to ~/Applications/Vision Board.app"
