#!/usr/bin/env bash
# Rust: rustup from pacman, with the stable toolchain as default (cargo, rustc, clippy, rustfmt).
# Needs sudo. Safe to run again.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
sudo -v

# rustup conflicts with the distro's rust package; --noconfirm would answer "no" to that
if pacman -Q rust &>/dev/null; then
  sudo pacman -Rdd --noconfirm rust
fi
grep -vE '^\s*(#|$)' "$DOT/packages/rust.txt" | sudo pacman -S --needed --noconfirm -

if ! rustup default &>/dev/null; then
  rustup default stable
fi
rustup component add clippy rustfmt >/dev/null
echo "Rust ready: $(rustc --version)"
