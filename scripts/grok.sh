#!/usr/bin/env bash
# Grok Build: xAI's coding agent CLI, from the official installer (binary in ~/.grok, updates itself).
# No sudo. Safe to run again. Sign in once by running: grok
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo."; exit 1; }

GROK="$HOME/.grok/bin/grok"
if [[ ! -x $GROK ]]; then
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  curl -fsSL https://x.ai/cli/install.sh -o "$tmp"
  bash "$tmp"
fi
echo "Grok Build ready: $("$GROK" --version)"
