#!/usr/bin/env bash
# Make the whole system English (see etc/locale.conf). Needs sudo. Log out/in afterwards.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
sudo -v
for l in en_US en_GB; do
  sudo sed -i "s/^#\s*${l}.UTF-8 UTF-8/${l}.UTF-8 UTF-8/" /etc/locale.gen
done
sudo locale-gen
sudo install -Dm644 "$DOT/etc/locale.conf" /etc/locale.conf
echo "Locale set:"; cat /etc/locale.conf | grep -v '^#'
echo "Log out and back in (SUPER+Escape -> Logout) to apply everywhere."
