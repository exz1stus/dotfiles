#!/usr/bin/env bash
# Voice companion: local LLM (Qwen2.5 7B on an NVIDIA GPU, else 3B; GGUF from Hugging Face) + Whisper speech-to-text
# + Piper voice, in its own venv (~/.local/share/companion/venv, Python 3.12 via uv).
# Downloads ~3 GB (~8 GB with a GPU) the first time. Needs sudo for packages. Safe to run again.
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
VIRTUAL_ENV="$VENV" uv pip install --quiet faster-whisper piper-tts sounddevice numpy huggingface_hub pillow
# llama-cpp-python, prebuilt (no CUDA toolkit needed): CUDA 12.4 wheel + runtime libs from pip
# on an NVIDIA machine (7B model on the GPU), otherwise the CPU wheel (3B model).
LLAMA_VER=0.3.19
GPU=0; command -v nvidia-smi >/dev/null && nvidia-smi -L &>/dev/null && GPU=1
if [[ $GPU == 1 ]]; then
  if ! "$VENV/bin/python" -c "import llama_cpp; assert llama_cpp.__version__ == '$LLAMA_VER'" 2>/dev/null \
     || [[ ! -d $(echo "$VENV"/lib/python3*/site-packages/nvidia/cublas) ]]; then
    VIRTUAL_ENV="$VENV" uv pip install --quiet --reinstall-package llama-cpp-python \
      "llama-cpp-python @ https://github.com/abetlen/llama-cpp-python/releases/download/v$LLAMA_VER-cu124/llama_cpp_python-$LLAMA_VER-cp312-cp312-linux_x86_64.whl" \
      nvidia-cuda-runtime-cu12 nvidia-cublas-cu12
  fi
elif ! "$VENV/bin/python" -c "import llama_cpp" 2>/dev/null; then
  VIRTUAL_ENV="$VENV" uv pip install --quiet \
    --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu llama-cpp-python
fi

# models (skipped when already downloaded)
mkdir -p "$DATA/models"
"$VENV/bin/python" - "$DATA/models" "$GPU" <<'PY'
import sys
from huggingface_hub import hf_hub_download
from faster_whisper import WhisperModel
d = sys.argv[1]
hf_hub_download("Qwen/Qwen2.5-3B-Instruct-GGUF", "qwen2.5-3b-instruct-q4_k_m.gguf", local_dir=d)
if sys.argv[2] == "1":  # 7B (4.7 GB) fits a 6 GB GPU
    hf_hub_download("bartowski/Qwen2.5-7B-Instruct-GGUF", "Qwen2.5-7B-Instruct-Q4_K_M.gguf", local_dir=d)
for ext in (".onnx", ".onnx.json"):
    hf_hub_download("rhasspy/piper-voices", "ru/ru_RU/irina/medium/ru_RU-irina-medium" + ext, local_dir=d)
    hf_hub_download("rhasspy/piper-voices", "uk/uk_UA/ukrainian_tts/medium/uk_UA-ukrainian_tts-medium" + ext, local_dir=d)
WhisperModel("small", device="cpu", compute_type="int8", download_root=d + "/whisper")
PY
echo "Companion ready: run 'companion' (it also starts at login)."
