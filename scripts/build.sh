#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="LidAwake"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
INSTALL_PATH="/Applications/$APP_NAME.app"

HOST_ARCH="$(uname -m)"
TARGET_TRIPLE="${LID_AWAKE_TARGET:-${HOST_ARCH}-apple-macosx14.0}"

rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

echo "==> Compiling Swift sources ($TARGET_TRIPLE)..."
swiftc \
  -O \
  -target "$TARGET_TRIPLE" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Network \
  -framework IOKit \
  -framework ServiceManagement \
  "$ROOT_DIR/Sources/L10n.swift" \
  "$ROOT_DIR/Sources/Theme.swift" \
  "$ROOT_DIR/Sources/SystemMonitor.swift" \
  "$ROOT_DIR/Sources/SleepController.swift" \
  "$ROOT_DIR/Sources/PopoverView.swift" \
  "$ROOT_DIR/Sources/main.swift" \
  -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

echo "==> Copying Info.plist & helper scripts..."
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/scripts/setup-sudoers.sh" "$APP_BUNDLE/Contents/Resources/setup-sudoers.sh"
cp "$ROOT_DIR/scripts/uninstall-sudoers.sh" "$APP_BUNDLE/Contents/Resources/uninstall-sudoers.sh"
chmod 755 "$APP_BUNDLE/Contents/Resources/setup-sudoers.sh" "$APP_BUNDLE/Contents/Resources/uninstall-sudoers.sh"

echo "==> Generating AppIcon.icns..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "==> Signing bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

if [[ "${1:-}" == "--no-install" ]]; then
  echo "==> Built at $APP_BUNDLE"
  exit 0
fi

echo "==> Stopping existing instance (if running)..."
pkill -x "$APP_NAME" 2>/dev/null || true
sleep 0.3

echo "==> Installing to $INSTALL_PATH..."
rm -rf "$INSTALL_PATH"
cp -R "$APP_BUNDLE" "$INSTALL_PATH"

echo "==> Done: $INSTALL_PATH"
