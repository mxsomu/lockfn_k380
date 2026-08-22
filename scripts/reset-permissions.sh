#!/usr/bin/env bash
# Stop any running K380 Fn and drop its Input Monitoring TCC row so the next
# launch can show a fresh Allow prompt (needed after every ad-hoc rebuild).
set -u

BUNDLE_ID="com.github.cobalto.k380fn"

echo "==> quitting K380 Fn"
osascript -e 'tell application "K380 Fn" to quit' >/dev/null 2>&1 || true
# Give the accessory app a moment to leave the menu bar.
sleep 0.3
killall K380Fn K380FnBar >/dev/null 2>&1 || true
pkill -f '/K380Fn.app/Contents/MacOS/K380Fn' >/dev/null 2>&1 || true
pkill -f '/K380FnBar.app/Contents/MacOS/K380FnBar' >/dev/null 2>&1 || true
sleep 0.2

tccutil reset ListenEvent app.k380fnbar >/dev/null 2>&1 || true
tccutil reset ListenEvent app.k380fn >/dev/null 2>&1 || true
echo "==> tccutil reset ListenEvent ${BUNDLE_ID}"
if tccutil reset ListenEvent "$BUNDLE_ID"; then
  echo "    Input Monitoring entries for ${BUNDLE_ID} were cleared."
else
  echo "    tccutil failed (status $?). Reset from the app (Reset Input Monitoring prompt) or run the command in Terminal." >&2
fi
