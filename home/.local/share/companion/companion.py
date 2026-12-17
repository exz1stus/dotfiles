"""Voice companion: talk into the mic, she answers in voice and in the window.

Local only: Qwen2.5 3B (llama.cpp), faster-whisper for speech-to-text, Piper for the voice.
Settings and persona live in ~/.config/companion/. Chat history is kept between runs.
"""
import json
import os
import queue
import threading
import random
import time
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
        hits = sorted(MODELS.glob(cfg.get("model", "Qwen2.5-7B-Instruct-Q4_K_M.gguf")))
        path = hits[0] if hits else find("qwen2.5-3b-instruct-q4_k_m.gguf")  # fallback: small model
        self.llm = Llama(model_path=str(path), n_ctx=4096, n_gpu_layers=cfg.get("gpu_layers", -1),
                         n_threads=max(1, os.cpu_count() // 2), verbose=False)
        self.history = json.loads(HISTORY.read_text()) if HISTORY.exists() else []

    def reply(self, text):
        self.history.append({"role": "user", "content": text})
        msgs = [{"role": "system", "content": persona}] + self.history[-KEEP:]
        out = self.llm.create_chat_completion(msgs, max_tokens=160, temperature=0.7)
        answer = out["choices"][0]["message"]["content"].strip()
        self.history.append({"role": "assistant", "content": answer})
        HISTORY.write_text(json.dumps(self.history[-200:], ensure_ascii=False, indent=1))
        return answer


class Ears:
    def __init__(self):
        from faster_whisper import WhisperModel
        self.model = WhisperModel(cfg.get("whisper", "small"), device="cpu", compute_type="int8",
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
        segs, _ = self.model.transcribe(audio, language=cfg.get("language", "ru") or None,
                                        beam_size=5, vad_filter=True,
                                        condition_on_previous_text=False)
        return " ".join(s.text for s in segs).strip()


class Voice:
    def __init__(self):
        try:
            from piper_tts import PiperVoice
        except ImportError:
            from piper import PiperVoice
        self.voice = PiperVoice.load(str(find(cfg.get("voice", "ru_RU-irina-medium") + ".onnx")))

    def say(self, text, on_start=None):
        chunks = list(self.voice.synthesize(text))
        if not chunks:
            return
        audio = np.concatenate([c.audio_int16_array for c in chunks])
        rate = chunks[0].sample_rate
        # loudness every 1/30 s, 0..1, drives the mouth
        step = rate // 30
        f = audio[: len(audio) // step * step].astype(np.float32).reshape(-1, step) / 32768
        env = np.sqrt((f ** 2).mean(axis=1))
        env = np.clip(env / (env.max() + 1e-6) * 1.2, 0, 1)
        if on_start:
            on_start(env)
        sd.play(audio, rate)
        sd.wait()


class Face:
    """Drawn goth girl: black hair with a purple streak, eyeliner, dark lips.
    Blinks on her own; the mouth follows the loudness of her voice."""
    W, H = 420, 360

    def __init__(self, root, bg):
        c = self.c = tk.Canvas(root, width=self.W, height=self.H, bg=bg, highlightthickness=0)
        c.pack(pady=6)
        cx = self.W // 2
        self.speech = None
        self.blink_at = time.monotonic() + 3
        # hair behind, hoodie, neck, choker
        c.create_oval(cx-120, 30, cx+120, 280, fill="#0b0b10", outline="")
        c.create_polygon(cx-150, 360, cx-120, 290, cx+120, 290, cx+150, 360, fill="#1e1e2e", outline="#45475a")
        c.create_rectangle(cx-28, 240, cx+28, 300, fill="#efe1e6", outline="")
        c.create_rectangle(cx-30, 278, cx+30, 287, fill="#11111b", outline="")
        c.create_oval(cx-5, 285, cx+5, 295, fill="#cba6f7", outline="")
        # face, ears with rings
        c.create_oval(cx-82, 70, cx+82, 270, fill="#f3e6ea", outline="")
        for sx in (-1, 1):
            c.create_oval(cx+sx*84-6, 175, cx+sx*84+6, 187, outline="#bac2de", width=2)
        # bangs + purple streak
        c.create_polygon(cx-95, 140, cx-80, 60, cx, 40, cx+80, 60, cx+95, 140, cx+55, 105,
                         cx+20, 125, cx-15, 100, cx-50, 128, fill="#0b0b10", smooth=True)
        c.create_polygon(cx+30, 50, cx+60, 60, cx+75, 120, cx+52, 100, fill="#8839ef", smooth=True)
        # brows
        for sx in (-1, 1):
            c.create_line(cx+sx*55, 140, cx+sx*22, 136, fill="#11111b", width=4, capstyle="round")
        self.eyes = []
        for sx in (-1, 1):
            ex = cx + sx * 38
            white = c.create_oval(ex-18, 152, ex+18, 172, fill="#ffffff", outline="#11111b", width=3)
            iris = c.create_oval(ex-8, 154, ex+8, 170, fill="#6c3483", outline="")
            pupil = c.create_oval(ex-3, 159, ex+3, 165, fill="#11111b", outline="")
            c.create_line(ex+sx*16, 156, ex+sx*30, 146, fill="#11111b", width=3)  # winged liner
            lid = c.create_line(ex-18, 162, ex+18, 162, fill="#11111b", width=3, state="hidden")
            self.eyes.append((white, iris, pupil, lid))
        c.create_line(cx, 180, cx-4, 205, cx+3, 207, fill="#d9c3ca", width=2)  # nose
        c.create_oval(cx+12, 198, cx+16, 202, fill="#bac2de", outline="")       # nose stud
        self.mouth = c.create_oval(cx-20, 224, cx+20, 230, fill="#3b0a2e", outline="#5c1349", width=2)
        self.cx = cx
        self.tick()

    def tick(self):
        now = time.monotonic()
        closed = self.blink_at <= now < self.blink_at + 0.14
        if now >= self.blink_at + 0.14:
            self.blink_at = now + random.uniform(2.5, 6)
        for white, iris, pupil, lid in self.eyes:
            for item in (white, iris, pupil):
                self.c.itemconfigure(item, state="hidden" if closed else "normal")
            self.c.itemconfigure(lid, state="normal" if closed else "hidden")
        open_ = 0.0
        if self.speech:
            start, env = self.speech
            i = int((now - start) * 30)
            if i < len(env):
                open_ = float(env[i])
            else:
                self.speech = None
        h = 3 + open_ * 16
        self.c.coords(self.mouth, self.cx - 20 + open_ * 4, 227 - h / 2, self.cx + 20 - open_ * 4, 227 + h / 2)
        self.c.after(33, self.tick)


class App:
    BG, FG, ACC = "#11111b", "#cdd6f4", "#cba6f7"

    def __init__(self):
        self.root = tk.Tk(className="companion")
        self.root.title(NAME)
        self.root.configure(bg=self.BG)
        self.root.geometry("460x760")
        self.q = queue.Queue()

        avatar = Path(os.path.expanduser(cfg.get("avatar", ""))) if cfg.get("avatar") else None
        if avatar and avatar.exists():
            from PIL import Image, ImageTk
            img = Image.open(avatar)
            img.thumbnail((420, 360))
            self.photo = ImageTk.PhotoImage(img)
            tk.Label(self.root, image=self.photo, bg=self.BG).pack(pady=8)
        else:
            self.face = Face(self.root, self.BG)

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

        def answer(text, show=True):
            if show:
                self.q.put(("you", text))
            self.q.put(("status", "думает…"))
            reply = brain.reply(text)
            self.q.put(("her", reply))
            self.q.put(("status", "говорит…"))
            ears.muted.set()
            voice.say(reply, on_start=self.start_mouth)
            ears.muted.clear()
            self.q.put(("status", "слушает 🎙"))

        def mic_loop():
            while True:
                heard = ears.listen()
                if heard:
                    self.inbox.put(heard)

        if cfg.get("greet", True):
            answer("(я только что включил компьютер, поздоровайся коротко)", show=False)
        self.q.put(("status", "слушает 🎙"))
        threading.Thread(target=mic_loop, daemon=True).start()
        while True:
            answer(self.inbox.get())

    def start_mouth(self, env):
        if hasattr(self, "face"):
            self.face.speech = (time.monotonic(), env)

    def run(self):
        self.root.mainloop()


if __name__ == "__main__":
    App().run()
