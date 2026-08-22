#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="K380Fn"
DISPLAY_NAME="K380 Fn"
DIST="$ROOT/dist"
APP="$DIST/${APP_NAME}.app"
BIN_DIR="$ROOT/.build/swiftc"
BIN="$BIN_DIR/$APP_NAME"

mkdir -p "$BIN_DIR"

SDK="$(xcrun --show-sdk-path)"
# macOS 13+; actual SDK may be newer.
ARCH="$(uname -m)"
case "$ARCH" in
  arm64) TARGET="arm64-apple-macos13" ;;
  x86_64) TARGET="x86_64-apple-macos13" ;;
  *) echo "unsupported arch: $ARCH" >&2; exit 1 ;;
esac

if [[ "${SKIP_TESTS:-}" != "1" ]]; then
  "$ROOT/scripts/test.sh"
fi

echo "==> swiftc ($TARGET)"
xcrun swiftc \
  -O \
  -sdk "$SDK" \
  -target "$TARGET" \
  -framework AppKit \
  -framework IOKit \
  -framework ServiceManagement \
  -framework UserNotifications \
  -o "$BIN" \
  Sources/K380Fn/*.swift

echo "==> assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
rsync -a --include='*/' --include='*.lproj/***' --exclude='*' "$ROOT/Resources/" "$APP/Contents/Resources/"
if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

xattr -cr "$APP" 2>/dev/null || true

echo "==> ad-hoc codesign (bundle id com.github.cobalto.k380fn)"
codesign --force --deep --sign - --identifier com.github.cobalto.k380fn "$APP"

if [[ "${SKIP_RESET:-}" != "1" ]]; then
  "$ROOT/scripts/reset-permissions.sh"
fi

echo
echo "Built: $APP"
echo "Run:   open \"$APP\""
echo "Click Allow on Input Monitoring, then enable ${DISPLAY_NAME} in"
echo "System Settings → Privacy & Security → Input Monitoring if the list still shows it off."
echo "Standalone reset (kills the app):  ./scripts/reset-permissions.sh"
