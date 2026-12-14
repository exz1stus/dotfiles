#!/usr/bin/env bash
# Rewrite packages/pacman.txt (explicit repo pkgs) and packages/aur.txt (explicit foreign pkgs).
# Installed as /usr/local/bin/dotfiles-pkglist by scripts/pkglist-hook.sh and run as root by the
# pacman hook; reads the repo path from /etc/dotfiles-pkglist.conf and writes as the repo's owner.
# Never fails the pacman transaction, never commits.
set -uo pipefail
DOT=
[[ -r /etc/dotfiles-pkglist.conf ]] && . /etc/dotfiles-pkglist.conf
dir="$DOT/packages"
[[ -n $DOT && -d $dir ]] || exit 0
owner=$(stat -c %U "$dir")

record() {  # record FILE pacman-flags
  local f="$dir/$1" new cur=
  new=$(pacman "$2")                # -Qqem exits 1 when there are no foreign packages
  [[ -f $f ]] && cur=$(<"$f")
  [[ -f $f && $new == "$cur" ]] && return 0
  if [[ -n $new ]]; then printf '%s\n' "$new"; fi | runuser -u "$owner" -- tee "$f" >/dev/null
  echo "  updated ${f/#\/home\/$owner/\~}"
}
record pacman.txt -Qqen
record aur.txt -Qqem
exit 0
