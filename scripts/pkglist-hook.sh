#!/usr/bin/env bash
# Install the pacman hook that keeps packages/pacman.txt + aur.txt current after every
# install/upgrade/removal (etc/pacman.d/hooks/zz-dotfiles-pkglist.hook). Needs sudo. Safe to run again.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
# record into the main checkout even when run from a git worktree
MAIN="$(dirname "$(git -C "$DOT" rev-parse --path-format=absolute --git-common-dir)")"
sudo -v
conf="DOT=$(printf '%q' "$MAIN")"
if [[ "$(cat /etc/dotfiles-pkglist.conf 2>/dev/null)" != "$conf" ]]; then
  echo "$conf" | sudo tee /etc/dotfiles-pkglist.conf >/dev/null
fi
sudo install -Dm755 "$DOT/scripts/pkglist-record.sh" /usr/local/bin/dotfiles-pkglist
sudo install -Dm644 "$DOT/etc/pacman.d/hooks/zz-dotfiles-pkglist.hook" /etc/pacman.d/hooks/zz-dotfiles-pkglist.hook
echo "pacman hook installed: $MAIN/packages/{pacman,aur}.txt now update after every pacman transaction."
