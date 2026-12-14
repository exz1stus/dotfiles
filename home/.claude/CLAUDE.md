# Global instructions

## System configuration goes into ~/.dotfiles
Every system configuration change must also be recorded in `~/.dotfiles` (git repo, GNU Stow, bootstrapped by `~/.dotfiles/install.sh`) so a fresh machine reproduces it. Don't only run the command or edit the live file.

- Packages: add to a list in `packages/` (`rice.txt`, `audio.txt`, …), not just `pacman -S`.
- User configs (`~/.config/...`, `~/.local/bin/...`): put them under `home/` and `stow -R -t ~ home`.
- Files for `/etc`: keep them in `etc/`, install with `sudo install -Dm644` from a script.
- Imperative steps (usermod/groups, systemctl enable, locale, package conflicts): a script in `scripts/` that is safe to run again (check state first), called as a numbered step from `install.sh`. Follow `scripts/locale.sh` / `scripts/audio.sh` style.
- Update the table in `README.md` when adding a piece.
- Work in a branch/worktree and commit; the user's `main` may have unpushed commits and uncommitted work, so don't push without asking.
