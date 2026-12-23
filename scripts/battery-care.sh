#!/usr/bin/env bash
# "Protect battery on charger" switch in the waybar battery menu: Acer firmware can stop
# charging at 80%, but the kernel has no driver for it. Installs acer-wmi-battery (AUR, DKMS:
# rebuilt on kernel updates) and a unit that lets group wheel flip it without sudo.
# Does not turn the limit on. Needs sudo. Safe to run again. Skips on other laptops.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
UNIT=battery-care.service
MODE=/sys/bus/wmi/drivers/acer-wmi-battery/health_mode

if ! compgen -G '/sys/bus/wmi/devices/79772EC5-04B1-4BFD-843C-61E7F77B6CC9*' >/dev/null; then
  echo "   no Acer battery interface on this machine, skipped"; exit 0
fi
sudo -v

# DKMS needs the headers of every installed kernel
mapfile -t headers < <(cat /usr/lib/modules/*/pkgbase 2>/dev/null | sort -u | sed 's/$/-headers/')
{ grep -vE '^\s*(#|$)' "$DOT/packages/battery-care.txt"; printf '%s\n' "${headers[@]}"; } |
  sudo pacman -S --needed --noconfirm -
if ! pacman -Q acer-wmi-battery-dkms &>/dev/null; then
  paru -S --needed --noconfirm --skipreview acer-wmi-battery-dkms
fi

if ! cmp -s "$DOT/etc/systemd/system/$UNIT" "/etc/systemd/system/$UNIT"; then
  sudo install -Dm644 "$DOT/etc/systemd/system/$UNIT" "/etc/systemd/system/$UNIT"
  sudo systemctl daemon-reload
fi
sudo systemctl enable "$UNIT" >/dev/null 2>&1
if ! sudo systemctl restart "$UNIT"; then
  sudo journalctl -u "$UNIT" -b -n 5 --no-pager -o cat || true
  echo "   The driver did not load. If the kernel was just updated, reboot and run this again."
  exit 1
fi

case "$(cat "$MODE")" in
  1) echo "   Charge limit ready, currently ON (stops at 80%)" ;;
  0) echo "   Charge limit ready, currently off: turn it on in the waybar battery menu" ;;
  *) echo "   The driver loaded, but this laptop reports no charge limit support" ;;
esac
