#!/bin/zsh
# Build Breaks.app without Xcode (only the command line tools) and install it
# to ~/Applications. Usage: ./scripts/build-local.sh [--run]
set -euo pipefail
cd "${0:A:h}/.."

OUT=build/local
APP=$OUT/Breaks.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "Compiling…"
swiftc -parse-as-library -swift-version 5 -O \
  -default-isolation MainActor \
  -enable-upcoming-feature NonisolatedNonsendingByDefault \
  -enable-upcoming-feature InferIsolatedConformances \
  -enable-upcoming-feature MemberImportVisibility \
  -target arm64-apple-macos13.0 \
  Breaks/*.swift Breaks/*/*.swift \
  -o "$APP/Contents/MacOS/Breaks"

# App icon: appiconset PNGs -> .icns
ICONSET=$OUT/AppIcon.iconset
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
SRC=Breaks/Assets.xcassets/AppIcon.appiconset
for n in 16 32 128 256 512; do
  cp "$SRC/icon-$n.png" "$ICONSET/icon_${n}x${n}.png"
  cp "$SRC/icon-$n@2x.png" "$ICONSET/icon_${n}x${n}@2x.png"
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

# Voice clips (natural voice, made with the free Google Chirp 3 HD "Zephyr")
cp Breaks/Sounds/*.wav "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.arieel-ost.Breaks</string>
  <key>CFBundleName</key><string>Breaks</string>
  <key>CFBundleDisplayName</key><string>Breaks</string>
  <key>CFBundleExecutable</key><string>Breaks</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0-float</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSCalendarsUsageDescription</key><string>Breaks logs your completed focus sessions to your calendar.</string>
  <key>NSCalendarsWriteOnlyAccessUsageDescription</key><string>Breaks logs your completed focus sessions to your calendar.</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"

mkdir -p ~/Applications
pkill -x Breaks 2>/dev/null || true
rm -rf ~/Applications/Breaks.app
cp -R "$APP" ~/Applications/Breaks.app
echo "Installed: ~/Applications/Breaks.app"

if [[ "${1:-}" == "--run" ]]; then open ~/Applications/Breaks.app; fi
