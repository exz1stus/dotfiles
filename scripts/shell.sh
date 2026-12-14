#!/usr/bin/env bash
# Make fish the login shell (config: home/.config/fish). Needs sudo. Safe to run again.
set -euo pipefail
fish=$(command -v fish) || { echo "fish not installed (packages/rice.txt)"; exit 1; }
cur=$(getent passwd "$USER" | cut -d: -f7)
if [[ $(readlink -f "$cur") == $(readlink -f "$fish") ]]; then
  echo "Login shell already fish ($cur)."; exit 0
fi
grep -qx "$fish" /etc/shells || echo "$fish" | sudo tee -a /etc/shells >/dev/null
sudo chsh -s "$fish" "$USER"
echo "Login shell set to $fish (applies at next login)."
