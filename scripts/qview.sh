#!/usr/bin/env bash
# qView: Escape closes the window (besides Ctrl+W). qView rewrites its own qView.conf
# (geometry, recent files), so it is not stowed; this sets only the shortcut. Safe to run again.
set -euo pipefail
CONF="$HOME/.config/qView/qView.conf"
WANT='closewindow=Ctrl+W, Esc'
if pgrep -x qview >/dev/null; then echo "   qView is running; close it and run again"; exit 0; fi
mkdir -p "$(dirname "$CONF")"; touch "$CONF"
if grep -qxF "$WANT" "$CONF"; then echo "   qView: Escape already closes the window"; exit 0; fi
sed -i '/^closewindow=/d' "$CONF"
if grep -qx '\[shortcuts\]' "$CONF"; then
  sed -i "/^\[shortcuts\]$/a $WANT" "$CONF"
else
  printf '\n[shortcuts]\n%s\n' "$WANT" >> "$CONF"
fi
echo "   qView: Escape closes the window"
