#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
export MACOSX_DEPLOYMENT_TARGET=14.2
export CLANG_MODULE_CACHE_PATH="$ROOT/.build/ModuleCache"
mkdir -p "$ROOT/.build"

echo "Building Kuroko (stealth NSPanel + WKWebView)..."
swiftc -O -parse-as-library \
  -framework AppKit -framework SwiftUI -framework WebKit \
  "$ROOT/src/KurokoHUD.swift" -o "$ROOT/.build/Kuroko"

echo "Building VerifyStealth (ScreenCaptureKit + CGWindowList verifier)..."
swiftc -O -parse-as-library \
  -framework AppKit -framework ScreenCaptureKit \
  "$ROOT/src/VerifyStealth.swift" -o "$ROOT/.build/VerifyStealth"

APP_DIR="$ROOT/Kuroko.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp -f "$ROOT/.build/Kuroko" "$APP_DIR/Contents/MacOS/Kuroko"
if [[ -f "$ROOT/assets/sample_masked_chat.json" ]]; then
  cp -f "$ROOT/assets/sample_masked_chat.json" "$APP_DIR/Contents/Resources/sample_masked_chat.json"
fi

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>Kuroko</string>
  <key>CFBundleIdentifier</key><string>ai.mangowhois.kuroko</string>
  <key>CFBundleName</key><string>Kuroko</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP_DIR"
codesign --verify --strict "$APP_DIR"
echo "Built and signed $APP_DIR"
