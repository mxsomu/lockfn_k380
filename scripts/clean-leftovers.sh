#!/usr/bin/env bash
# Remove identity/rebuild leftovers. Does not delete dist/K380Fn.app or the source tree.
set -u

echo "==> old UserDefaults (previous bundle ids)"
defaults delete app.k380fnbar 2>/dev/null && echo "    deleted app.k380fnbar" || echo "    app.k380fnbar already gone"
defaults delete app.k380fn 2>/dev/null && echo "    deleted app.k380fn" || echo "    app.k380fn already gone"

echo "==> TCC for retired bundle ids (not com.github.cobalto.k380fn)"
tccutil reset ListenEvent app.k380fnbar >/dev/null 2>&1 && echo "    ListenEvent app.k380fnbar" || true
tccutil reset ListenEvent app.k380fn >/dev/null 2>&1 && echo "    ListenEvent app.k380fn" || true
tccutil reset Notifications app.k380fnbar >/dev/null 2>&1 || true
tccutil reset Notifications app.k380fn >/dev/null 2>&1 || true

echo "==> repo build artifacts (.build: certs, keychain, test bins)"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ -f "$ROOT/.build/K380Fn.keychain-db" ]]; then
  security delete-keychain "$ROOT/.build/K380Fn.keychain-db" 2>/dev/null || true
fi
rm -rf "$ROOT/.build"
echo "    removed $ROOT/.build"

echo
echo "Kept: $ROOT/dist/K380Fn.app  (current app, bundle com.github.cobalto.k380fn)"
echo
echo "Do this yourself in System Settings (no CLI for extra list rows):"
echo "  Privacy & Security → Input Monitoring"
echo "  Remove extra K380 Fn lines with −  Keep only …/dist/K380Fn.app if you use that copy."
echo "  Notifications: same, drop old K380 Fn rows if any."
echo "  General → Login Items: remove duplicate K380 Fn if you enabled login on an old copy."
echo
echo "Current prefs (keep):"
defaults read com.github.cobalto.k380fn 2>/dev/null || echo "  (none yet)"
