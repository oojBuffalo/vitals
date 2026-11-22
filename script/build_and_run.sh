#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-run}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
case "$MODE" in run|--verify|--debug|--logs|--telemetry|--build) ;; *) echo "Usage: $0 [--verify|--debug|--logs|--telemetry|--build]"; exit 2;; esac
if [[ "$MODE" != "--build" ]]; then pkill -x Vitals >/dev/null 2>&1 || true; fi
swift build --disable-sandbox
APP_BUNDLE="$ROOT_DIR/dist/Vitals.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
cp "$(swift build --disable-sandbox --show-bin-path)/Vitals" "$APP_BUNDLE/Contents/MacOS/Vitals"
cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Vitals</string>
<key>CFBundleIdentifier</key><string>local.vitals.app</string>
<key>CFBundleName</key><string>Vitals</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP_BUNDLE"
case "$MODE" in
  --build) echo "$APP_BUNDLE" ;;
  --debug) lldb -- "$APP_BUNDLE/Contents/MacOS/Vitals" ;;
  --logs|--telemetry) open -n "$APP_BUNDLE"; /usr/bin/log stream --info --style compact --predicate 'process == "Vitals"' ;;
  --verify) open -n "$APP_BUNDLE"; sleep 2; pgrep -x Vitals ;;
  run) open -n "$APP_BUNDLE" ;;
esac
