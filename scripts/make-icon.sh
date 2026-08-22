#!/usr/bin/env bash
# Rebuild Resources/AppIcon.icns from AppIcon-bg.jpg + Didot “Fn”.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p .build
xcrun swiftc -framework AppKit -o .build/render-app-icon scripts/render-app-icon.swift
./.build/render-app-icon "$ROOT"
PNG=Resources/AppIcon-1024.png
SET=Resources/AppIcon.iconset
rm -rf "$SET"
mkdir -p "$SET"
sips -z 16 16     "$PNG" --out "$SET/icon_16x16.png" >/dev/null
sips -z 32 32     "$PNG" --out "$SET/icon_16x16@2x.png" >/dev/null
sips -z 32 32     "$PNG" --out "$SET/icon_32x32.png" >/dev/null
sips -z 64 64     "$PNG" --out "$SET/icon_32x32@2x.png" >/dev/null
sips -z 128 128   "$PNG" --out "$SET/icon_128x128.png" >/dev/null
sips -z 256 256   "$PNG" --out "$SET/icon_128x128@2x.png" >/dev/null
sips -z 256 256   "$PNG" --out "$SET/icon_256x256.png" >/dev/null
sips -z 512 512   "$PNG" --out "$SET/icon_256x256@2x.png" >/dev/null
sips -z 512 512   "$PNG" --out "$SET/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$PNG" --out "$SET/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$SET" -o Resources/AppIcon.icns
rm -rf "$SET"
echo "wrote Resources/AppIcon.icns"
