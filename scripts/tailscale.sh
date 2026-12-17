#!/usr/bin/env bash
# Tailscale (mesh VPN, Radmin/Hamachi replacement; keyshare's default VPN): package, daemon,
# you as operator (tailscale up/down without sudo), resolv.conf -> systemd-resolved stub so
# MagicDNS works next to NetworkManager, and the WireGuard UDP port in ufw for direct links.
# Needs sudo. Safe to run again. First login:  tailscale up   (opens a browser link)
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
sudo -v

grep -vE '^\s*(#|$)' "$DOT/packages/tailscale.txt" | sudo pacman -S --needed --noconfirm -

# NetworkManager writes a plain resolv.conf (nameserver 127.0.0.53); tailscaled only hands
# MagicDNS to resolved when resolv.conf is resolved's own stub, otherwise it rewrites the file.
stub=/run/systemd/resolve/stub-resolv.conf
if systemctl is-active --quiet systemd-resolved && [[ $(readlink /etc/resolv.conf) != "$stub" ]]; then
  sudo ln -sf "$stub" /etc/resolv.conf
  echo "   /etc/resolv.conf -> $stub"
fi

sudo systemctl enable --now tailscaled.service

# direct (peer-to-peer) WireGuard instead of DERP relays when ufw is on
if command -v ufw >/dev/null && sudo ufw status | grep -q '^Status: active'; then
  sudo ufw allow 41641/udp comment tailscale >/dev/null
  echo "   ufw: udp 41641 open (tailscale direct connections)"
fi

# let this user run tailscale up/down/set without sudo (works before login too)
for _ in {1..20}; do [[ -S /run/tailscale/tailscaled.sock ]] && break; sleep 0.5; done
sudo tailscale set --operator="$USER" 2>/dev/null \
  || echo "   (operator not set yet: run 'sudo tailscale set --operator=$USER' after 'sudo tailscale up')"

if tailscale status &>/dev/null; then
  echo "Tailscale up: $(tailscale ip -4 2>/dev/null | head -1)"
else
  echo "Tailscale installed. Log in once:  tailscale up   (then share the tailnet / invite friends at login.tailscale.com)"
fi
