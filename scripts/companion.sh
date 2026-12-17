#!/usr/bin/env bash
# Voice companion: local LLM (Qwen2.5 3B, GGUF from Hugging Face) + Whisper speech-to-text
# + Piper voice, in its own venv (~/.local/share/companion/venv, Python 3.12 via uv).
# Downloads ~3 GB the first time. Needs sudo for packages. Safe to run again.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }

missing=$(grep -vE '^\s*(#|$)' "$DOT/packages/companion.txt" | while read -r p; do pacman -Q "$p" &>/dev/null || echo "$p"; done)
if [[ -n $missing ]]; then
  sudo pacman -S --needed --noconfirm $missing
fi

DATA="$HOME/.local/share/companion"
VENV="$DATA/venv"
if [[ ! -x $VENV/bin/python ]]; then
  uv venv --python 3.12 "$VENV"
fi
# llama-cpp-python: prebuilt CPU wheel (no CUDA toolkit needed)
VIRTUAL_ENV="$VENV" uv pip install --quiet \
  --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu \
  llama-cpp-python faster-whisper piper-tts sounddevice numpy huggingface_hub pillow

# models (skipped when already downloaded)
mkdir -p "$DATA/models"
"$VENV/bin/python" - "$DATA/models" <<'PY'
import sys
from huggingface_hub import hf_hub_download
from faster_whisper import WhisperModel
d = sys.argv[1]
hf_hub_download("Qwen/Qwen2.5-3B-Instruct-GGUF", "qwen2.5-3b-instruct-q4_k_m.gguf", local_dir=d)
for ext in (".onnx", ".onnx.json"):
    hf_hub_download("rhasspy/piper-voices", "ru/ru_RU/irina/medium/ru_RU-irina-medium" + ext, local_dir=d)
    hf_hub_download("rhasspy/piper-voices", "uk/uk_UA/ukrainian_tts/medium/uk_UA-ukrainian_tts-medium" + ext, local_dir=d)
WhisperModel("small", device="cpu", compute_type="int8", download_root=d + "/whisper")
PY
echo "Companion ready: run 'companion' (it also starts at login)."
