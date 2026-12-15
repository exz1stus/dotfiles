#!/usr/bin/env bash
# qView (pictures opened from Dolphin, floated by the "media-preview" rule in hypr/conf/rules.lua):
#   - Escape closes the window (besides Ctrl+W)
# (qView can't size its own window on Wayland; ~/.local/bin/qview-preview does that.)
# qView rewrites its own qView.conf (geometry, recent files), so it is not stowed; this sets
# only these keys. Safe to run again.
set -euo pipefail
CONF="$HOME/.config/qView/qView.conf"
if pgrep -x qview >/dev/null; then echo "   qView is running; close it and run scripts/qview.sh again"; exit 0; fi
mkdir -p "$(dirname "$CONF")"; touch "$CONF"

set_key() {  # set_key SECTION KEY VALUE
  local sec=$1 key=$2 val=$3
  if ! grep -qx "\[$sec\]" "$CONF"; then printf '\n[%s]\n' "$sec" >> "$CONF"; fi
  # drop the key inside this section, then add it right after the section header
  awk -v s="[$sec]" -v k="$key" '
    /^\[/ { in_sec = ($0 == s) }
    !(in_sec && index($0, k "=") == 1)' "$CONF" > "$CONF.tmp" && mv "$CONF.tmp" "$CONF"
  sed -i "/^\[$sec\]$/a $key=$val" "$CONF"
}

set_key shortcuts closewindow 'Ctrl+W, Esc'
echo "   qView: Escape closes the window"
