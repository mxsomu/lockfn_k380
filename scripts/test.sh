#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SDK="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
case "$ARCH" in
  arm64) TARGET="arm64-apple-macos13" ;;
  x86_64) TARGET="x86_64-apple-macos13" ;;
  *) echo "unsupported arch: $ARCH" >&2; exit 1 ;;
esac

OUT="$ROOT/.build/tests/K380FnTests"
mkdir -p "$(dirname "$OUT")"

echo "==> tests ($TARGET)"
xcrun swiftc \
  -O \
  -sdk "$SDK" \
  -target "$TARGET" \
  -parse-as-library \
  -o "$OUT" \
  Tests/K380FnTests/main.swift \
  Sources/K380Fn/HIDReport.swift \
  Sources/K380Fn/ApplyStatus.swift \
  Sources/K380Fn/NotificationPolicy.swift \
  Sources/K380Fn/StatusPresentation.swift \
  Sources/K380Fn/Language.swift \
  Sources/K380Fn/Preferences.swift \
  Sources/K380Fn/AppConstants.swift

"$OUT" "$ROOT/Resources"
