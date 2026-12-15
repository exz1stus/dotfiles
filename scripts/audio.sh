#!/usr/bin/env bash
# Pro-audio setup: PipeWire as JACK (low-latency, the Linux "ASIO") + realtime
# priority + REAPER. Interface: Behringer UMC202HD (class-compliant, no driver).
# Needs sudo. Safe to run again. Log out/in afterwards for the group change.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
sudo -v

# pipewire-jack replaces jack2; --noconfirm would answer "no" to that conflict
if pacman -Q jack2 &>/dev/null; then
  sudo pacman -Rdd --noconfirm jack2
fi
grep -vE '^\s*(#|$)' "$DOT/packages/audio.txt" | sudo pacman -S --needed --noconfirm -

# realtime-privileges ships the group + rtprio/memlock limits
# (CachyOS also gives @audio rtprio 99 via cachyos-settings; this keeps it distro-independent)
if ! id -nG "$USER" | tr ' ' '\n' | grep -qx realtime; then
  sudo usermod -aG realtime "$USER"
  echo "   added $USER to group 'realtime' (log out/in to apply)"
fi

systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service 2>/dev/null || true
echo "Audio ready. In REAPER: Preferences -> Audio -> Device -> Audio system: JACK."
