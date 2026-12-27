#!/usr/bin/env bash
# Bootstrap: snapshot -> packages -> drop Noctalia -> link dotfiles -> theme settings.
# Safe to run again.  Usage:  ~/.dotfiles/install.sh
set -euo pipefail
DOT="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.dotfiles-backup/$STAMP"
say() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }

[[ $EUID -ne 0 ]] || { echo "Run as your user, not root (sudo is used where needed)."; exit 1; }
sudo -v

say "1/14  Btrfs snapshot of / (rollback: pick it in the Limine boot menu, or snapper rollback)"
if command -v snapper >/dev/null; then
  sudo snapper -c root create -d "dotfiles install.sh $STAMP" --print-number
fi

say "2/14  Installing packages"
# full upgrade + install (Arch does not support partial upgrades)
grep -vE '^\s*(#|$)' "$DOT/packages/rice.txt" | sudo pacman -Syu --needed --noconfirm -
if [[ -f "$DOT/packages/pacman.txt" && "${FULL:-0}" == 1 ]]; then
  # FULL=1 ./install.sh  -> also install every package recorded from the old machine
  sudo pacman -S --needed - < "$DOT/packages/pacman.txt"
fi

say "3/14  Removing Noctalia (keeping everything else it pulled in)"
if pacman -Q cachyos-hypr-noctalia &>/dev/null; then
  keep=()
  for d in $(LC_ALL=C pacman -Qi cachyos-hypr-noctalia | sed -n 's/^Depends On *: //p'); do
    [[ $d == noctalia ]] && continue
    r=$(pacman -Qq "$d" 2>/dev/null) && keep+=("$r")
  done
  sudo pacman -D --asexplicit "${keep[@]}" >/dev/null
  sudo pacman -R --noconfirm cachyos-hypr-noctalia
fi
if pacman -Q noctalia &>/dev/null; then
  sudo pacman -Rns --noconfirm noctalia
fi

say "4/14  Linking dotfiles with stow (old files -> $BACKUP)"
mkdir -p "$HOME/.claude" "$HOME/.local/bin" "$HOME/.config" "$HOME/Pictures/Screenshots" "$HOME/Pictures/Wallpapers"
cd "$DOT/home"
# move away anything that is in the way and not already our symlink
while IFS= read -r item; do
  target="$HOME/${item#./}"
  if [[ -e $target || -L $target ]]; then
    if [[ -L $target && $(readlink -f "$target") == "$DOT"/* ]]; then continue; fi
    mkdir -p "$BACKUP/$(dirname "${item#./}")"
    mv "$target" "$BACKUP/${item#./}"
    echo "   backed up ~/${item#./}"
  fi
done < <(find . -mindepth 2 -maxdepth 2 \( -path './.config/*' -o -path './.local/*' \) ! -path './.local/bin' ; \
         find ./.local/bin -mindepth 1 -maxdepth 1 ; \
         find ./.claude -mindepth 1 -maxdepth 1 ; \
         find . -mindepth 1 -maxdepth 1 -type f)
cd "$DOT"
stow --restow --target="$HOME" home
git -C "$DOT" config core.hooksPath hooks   # pre-push: regenerate README keybinds

say "5/14  GTK / icon / cursor theme, English locale, fish login shell, qView keys"
"$DOT/scripts/gsettings.sh"
"$DOT/scripts/locale.sh"
"$DOT/scripts/shell.sh"
"$DOT/scripts/qview.sh"

say "6/14  Pro-audio (PipeWire JACK, realtime group, REAPER)"
"$DOT/scripts/audio.sh"

say "7/14  Rust toolchain (rustup, stable)"
"$DOT/scripts/rust.sh"

say "8/14  Tailscale (mesh VPN)"
"$DOT/scripts/tailscale.sh"

say "9/14  Docker (engine, compose, on-demand socket, docker group, NVIDIA GPU)"
"$DOT/scripts/docker.sh"
"$DOT/scripts/nvidia-docker.sh"

say "10/14  Shared Windows games drive (Kladez NTFS -> /mnt/kladez, Steam libraries)"
"$DOT/scripts/kladez.sh"

say "11/14  Battery charge limit (Acer, 80%)"
"$DOT/scripts/battery-care.sh"

say "12/14  Grok Build (xAI coding agent CLI)"
"$DOT/scripts/grok.sh"

say "13/14  User services"
systemctl --user daemon-reload
systemctl --user enable hyprpolkitagent.service 2>/dev/null || echo "   (hyprpolkitagent.service not found, skipped)"
fc-cache -f >/dev/null

say "14/14  Recording package lists (+ pacman hook that keeps them current)"
"$DOT/scripts/pkglist-hook.sh"
sudo /usr/local/bin/dotfiles-pkglist

say "Done. Log out (SUPER+Escape -> Logout, or: uwsm stop) and log back in."
