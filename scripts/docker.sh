#!/usr/bin/env bash
# Docker: engine + compose, started on demand by docker.socket, and you in the docker group
# (docker without sudo; note that this group is effectively root).
# Needs sudo. Safe to run again. The group applies after the next login (or: newgrp docker).
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
sudo -v

grep -vE '^\s*(#|$)' "$DOT/packages/docker.txt" | sudo pacman -S --needed --noconfirm -

systemctl is-enabled --quiet docker.socket && systemctl is-active --quiet docker.socket \
  || sudo systemctl enable --now docker.socket

if ! id -nG "$USER" | grep -qw docker; then
  sudo usermod -aG docker "$USER"
  echo "   added $USER to the docker group (log out and in to use it)"
fi
echo "Docker ready: $(docker --version)"
