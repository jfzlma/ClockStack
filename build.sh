#!/bin/bash
# Builds dist/ClockStack.app (universal: Apple silicon and Intel).
set -euo pipefail
cd "$(dirname "$0")"

ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

APP="dist/ClockStack.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/ClockStack" "$APP/Contents/MacOS/"
swift Scripts/make-icon.swift .build/ClockStack.iconset
iconutil -c icns .build/ClockStack.iconset -o "$APP/Contents/Resources/ClockStack.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ClockStack</string>
<key>CFBundleIdentifier</key><string>io.github.jfzlma.clockstack</string>
<key>CFBundleName</key><string>ClockStack</string>
<key>CFBundleIconFile</key><string>ClockStack</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
