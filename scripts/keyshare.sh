#!/usr/bin/env bash
# keyshare (share one game window with a friend over a VPN): packages, uinput access for the
# friend's virtual keyboard, firewall ports on the VPN interface, and the xdph picker reload.
# Needs sudo. Safe to run again.
#   KEYSHARE_VPN_IFACE=zt0 scripts/keyshare.sh    # default tailscale0 (ZeroTier: zt*, WireGuard: wg0)
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
IFACE="${KEYSHARE_VPN_IFACE:-tailscale0}"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
sudo -v

grep -vE '^\s*(#|$)' "$DOT/packages/keyshare.txt" | sudo pacman -S --needed --noconfirm -

rule=/etc/udev/rules.d/70-keyshare-uinput.rules
if ! cmp -s "$DOT/etc/udev/rules.d/70-keyshare-uinput.rules" "$rule"; then
  sudo install -Dm644 "$DOT/etc/udev/rules.d/70-keyshare-uinput.rules" "$rule"
  sudo udevadm control --reload
  sudo modprobe uinput
  sudo udevadm trigger --name-match=uinput
fi
echo uinput | sudo tee /etc/modules-load.d/keyshare-uinput.conf >/dev/null

# web page (tcp 8765) + WebRTC media (udp 8766-8786), only on the VPN interface
if command -v ufw >/dev/null && sudo ufw status | grep -q '^Status: active'; then
  sudo ufw allow in on "$IFACE" to any port 8765 proto tcp comment keyshare >/dev/null
  sudo ufw allow in on "$IFACE" to any port 8766:8786 proto udp comment keyshare >/dev/null
  echo "   ufw: keyshare ports open on $IFACE"
fi

# xdph reads xdph.conf (custom_picker_binary = keyshare-picker) only at start
if systemctl --user is-active --quiet xdg-desktop-portal-hyprland.service; then
  systemctl --user restart xdg-desktop-portal-hyprland.service
fi
echo "keyshare ready: run 'keyshare' (or SUPER + SHIFT + / -> keyshare). Friend's keys: SUPER+F12 pause, SUPER+SHIFT+F12 kick."
