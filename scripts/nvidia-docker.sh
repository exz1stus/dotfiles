#!/usr/bin/env bash
# NVIDIA GPU in Docker (compose `gpus: all`, docker run --gpus all): container toolkit and
# the "nvidia" runtime in /etc/docker/daemon.json. Skipped without the NVIDIA driver.
# Needs sudo; run after scripts/docker.sh. Safe to run again.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
CONF=/etc/docker/daemon.json
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }

if ! pacman -Qq nvidia-utils &>/dev/null; then
  echo "   no NVIDIA driver installed, skipped"
  exit 0
fi
sudo -v

grep -vE '^\s*(#|$)' "$DOT/packages/nvidia-docker.txt" | sudo pacman -S --needed --noconfirm -

if ! grep -qs nvidia-container-runtime "$CONF"; then
  sudo install -d -m755 /etc/docker
  sudo nvidia-ctk runtime configure --runtime=docker --config="$CONF"   # keeps other settings
  if systemctl is-active --quiet docker.service; then
    # the restart stops every container; bring back those without a restart policy too
    mapfile -t running < <(sudo docker ps -q)
    sudo systemctl restart docker.service
    if ((${#running[@]})); then
      sudo docker start "${running[@]}" >/dev/null
      echo "   restarted docker and its ${#running[@]} running containers"
    fi
  fi
fi
echo "Docker GPU support ready: $(nvidia-ctk --version | head -1)"
