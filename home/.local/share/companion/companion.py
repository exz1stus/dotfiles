"""Voice companion: talk into the mic, she answers in voice and in the window.

Local only: Qwen2.5 3B (llama.cpp), faster-whisper for speech-to-text, Piper for the voice.
Settings and persona live in ~/.config/companion/. Chat history is kept between runs.
"""
import json
import os
import queue
import threading
import tkinter as tk
import tomllib
from pathlib import Path

import numpy as np
import sounddevice as sd

CONF = Path.home() / ".config/companion"
DATA = Path.home() / ".local/share/companion"
MODELS = DATA / "models"
HISTORY = DATA / "history.json"
RATE = 16000
KEEP = 24  # messages of history sent to the model

cfg = tomllib.loads((CONF / "config.toml").read_text())
persona = (CONF / "persona.md").read_text()
NAME = cfg.get("name", "Мара")


def find(pattern):
    hits = sorted(MODELS.rglob(pattern))
    if not hits:
        raise SystemExit(f"Model {pattern} missing: run ~/.dotfiles/scripts/companion.sh")
    return hits[0]


class Brain:
    def __init__(self):
        from llama_cpp import Llama
        self.llm = Llama(model_path=str(find("qwen2.5-3b-instruct-q4_k_m.gguf")),
                         n_ctx=4096, n_threads=max(1, os.cpu_count() // 2), verbose=False)
        self.history = json.loads(HISTORY.read_text()) if HISTORY.exists() else []

    def reply(self, text):
        self.history.append({"role": "user", "content": text})
        msgs = [{"role": "system", "content": persona}] + self.history[-KEEP:]
        out = self.llm.create_chat_completion(msgs, max_tokens=160, temperature=0.85)
        answer = out["choices"][0]["message"]["content"].strip()
        self.history.append({"role": "assistant", "content": answer})
        HISTORY.write_text(json.dumps(self.history[-200:], ensure_ascii=False, indent=1))
        return answer


class Ears:
    def __init__(self):
        from faster_whisper import WhisperModel
        self.model = WhisperModel("small", device="cpu", compute_type="int8",
                                  download_root=str(MODELS / "whisper"))
        self.muted = threading.Event()  # set while she speaks, so she doesn't hear herself

    def listen(self):
        """Block until a phrase is spoken, return its text."""
        thr, quiet_max = cfg.get("mic_threshold", 0.02), cfg.get("silence_seconds", 1.0)
        block = int(RATE * 0.1)
        chunks, quiet, talking = [], 0.0, False
        with sd.InputStream(samplerate=RATE, channels=1, dtype="float32", blocksize=block) as mic:
            while True:
                data, _ = mic.read(block)
                if self.muted.is_set():
                    chunks, quiet, talking = [], 0.0, False
                    continue
                loud = float(np.sqrt(np.mean(data ** 2))) > thr
                if loud:
                    talking, quiet = True, 0.0
                if talking:
                    chunks.append(data[:, 0].copy())
                    if not loud:
                        quiet += 0.1
                        if quiet >= quiet_max:
                            break
        audio = np.concatenate(chunks)
        if len(audio) < RATE * 0.5:
            return ""
        segs, _ = self.model.transcribe(audio, beam_size=1, vad_filter=True)
        return " ".join(s.text for s in segs).strip()


class Voice:
    def __init__(self):
        from piper import PiperVoice
        self.voice = PiperVoice.load(str(find(cfg.get("voice", "ru_RU-irina-medium") + ".onnx")))

    def say(self, text):
        chunks = list(self.voice.synthesize(text))
        if not chunks:
            return
        audio = np.concatenate([c.audio_int16_array for c in chunks])
        sd.play(audio, chunks[0].sample_rate)
        sd.wait()


class App:
    BG, FG, ACC = "#11111b", "#cdd6f4", "#cba6f7"

    def __init__(self):
        self.root = tk.Tk(className="companion")
        self.root.title(NAME)
        self.root.configure(bg=self.BG)
        self.root.geometry("460x680")
        self.q = queue.Queue()

        avatar = Path(os.path.expanduser(cfg.get("avatar", ""))) if cfg.get("avatar") else None
        if avatar and avatar.exists():
            from PIL import Image, ImageTk
            img = Image.open(avatar)
            img.thumbnail((420, 360))
            self.photo = ImageTk.PhotoImage(img)
            tk.Label(self.root, image=self.photo, bg=self.BG).pack(pady=8)
        else:
            tk.Label(self.root, text=f"🖤 {NAME}", font=("sans", 26, "bold"),
                     fg=self.ACC, bg=self.BG).pack(pady=16)

        self.status = tk.Label(self.root, text="загружаюсь…", fg="#6c7086", bg=self.BG)
        self.status.pack()
        self.log = tk.Text(self.root, wrap="word", bg="#1e1e2e", fg=self.FG, relief="flat",
                           font=("sans", 12), padx=10, pady=8, state="disabled")
        self.log.tag_configure("her", foreground=self.ACC)
        self.log.pack(fill="both", expand=True, padx=10, pady=8)
        self.entry = tk.Entry(self.root, bg="#313244", fg=self.FG, insertbackground=self.FG,
                              relief="flat", font=("sans", 12))
        self.entry.pack(fill="x", padx=10, pady=(0, 10), ipady=6)
        self.entry.bind("<Return>", self.typed)

        threading.Thread(target=self.worker, daemon=True).start()
        self.root.after(100, self.pump)

    # UI updates come from the worker thread through the queue
    def pump(self):
        while not self.q.empty():
            kind, text = self.q.get()
            if kind == "status":
                self.status.config(text=text)
            else:
                self.log.config(state="normal")
                who = NAME if kind == "her" else "Ты"
                self.log.insert("end", f"{who}: {text}\n\n", "her" if kind == "her" else ())
                self.log.see("end")
                self.log.config(state="disabled")
        self.root.after(100, self.pump)

    def typed(self, _):
        text = self.entry.get().strip()
        self.entry.delete(0, "end")
        if text:
            self.inbox.put(text)

    def worker(self):
        self.inbox = queue.Queue()
        brain, ears, voice = Brain(), Ears(), Voice()

        def answer(text):
            self.q.put(("you", text))
            self.q.put(("status", "думает…"))
            reply = brain.reply(text)
            self.q.put(("her", reply))
            self.q.put(("status", "говорит…"))
            ears.muted.set()
            voice.say(reply)
            ears.muted.clear()
            self.q.put(("status", "слушает 🎙"))

        def mic_loop():
            while True:
                heard = ears.listen()
                if heard:
                    self.inbox.put(heard)

        if cfg.get("greet", True):
            answer("(я только что включил компьютер, поздоровайся коротко)")
        self.q.put(("status", "слушает 🎙"))
        threading.Thread(target=mic_loop, daemon=True).start()
        while True:
            answer(self.inbox.get())

    def run(self):
        self.root.mainloop()


if __name__ == "__main__":
    App().run()
