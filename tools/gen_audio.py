#!/usr/bin/env python3
"""Synthesizes the original music loops + UI sound effects used by AudioManager.
Run:  python3 tools/gen_audio.py   (needs numpy, scipy, ffmpeg)
All audio is generated from scratch, so there are no licensing concerns.
"""
import os, subprocess, wave
import numpy as np
from scipy import signal

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC_DIR = os.path.join(ROOT, "assets", "music")
SFX_DIR = os.path.join(ROOT, "assets", "sfx_ui")
rng = np.random.default_rng(7)


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def env(n, a, r, curve=2.0):
    e = np.ones(n)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    na, nr = min(na, n), min(nr, n)
    e[:na] = np.linspace(0, 1, na) ** 1.0
    e[n - nr:] *= np.linspace(1, 0, nr) ** curve
    return e


def wave_(freq, n, kind):
    t = np.arange(n) / SR
    ph = 2 * np.pi * freq * t
    if kind == "sine":
        return np.sin(ph)
    if kind == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    if kind == "square":
        return np.sign(np.sin(ph)) * 0.6
    if kind == "saw":
        return 2 * ((freq * t) % 1.0) - 1
    if kind == "bell":
        return (np.sin(ph) + 0.5 * np.sin(2.76 * ph) + 0.25 * np.sin(5.4 * ph)) * np.exp(-t * 2.2)
    if kind == "pluck":
        return (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)) * np.exp(-t * 4.5)
    return np.sin(ph)


def lowpass(x, cutoff, order=2):
    b, a = signal.butter(order, min(cutoff, SR / 2 - 100) / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def highpass(x, cutoff, order=2):
    b, a = signal.butter(order, cutoff / (SR / 2), "high")
    return signal.lfilter(b, a, x)


class Track:
    def __init__(self, seconds, tail=4.0):
        self.n = int(seconds * SR)
        self.tail = int(tail * SR)
        self.buf = np.zeros((2, self.n + self.tail))

    def add(self, start, dur, freq, amp=0.2, kind="sine", a=0.05, r=0.3, pan=0.0, detune=0.0, cutoff=None, vib=0.0):
        s = int(start * SR)
        n = int(dur * SR)
        if s >= self.buf.shape[1]:
            return
        n = min(n, self.buf.shape[1] - s)
        if n <= 8:
            return
        w = wave_(freq, n, kind)
        if detune:
            w = 0.5 * (w + wave_(freq * (1 + detune), n, kind))
        if vib:
            t = np.arange(n) / SR
            w = w * (1 + vib * np.sin(2 * np.pi * 5.0 * t))
        if cutoff:
            w = lowpass(w, cutoff)
        if kind not in ("bell", "pluck"):
            w = w * env(n, a, r)
        else:
            w = w * env(n, 0.003, min(r, 0.2))
        w = w * amp
        l = np.cos((pan + 1) * np.pi / 4)
        rr = np.sin((pan + 1) * np.pi / 4)
        self.buf[0, s:s + n] += w * l
        self.buf[1, s:s + n] += w * rr

    def noise(self, start, dur, amp=0.1, lp=None, hp=None, a=0.01, r=0.2, pan=0.0):
        s = int(start * SR)
        n = int(dur * SR)
        if s >= self.buf.shape[1]:
            return
        n = min(n, self.buf.shape[1] - s)
        if n <= 8:
            return
        w = rng.standard_normal(n)
        if lp:
            w = lowpass(w, lp)
        if hp:
            w = highpass(w, hp)
        w = w * env(n, a, r) * amp
        l = np.cos((pan + 1) * np.pi / 4)
        rr = np.sin((pan + 1) * np.pi / 4)
        self.buf[0, s:s + n] += w * l
        self.buf[1, s:s + n] += w * rr

    def kick(self, start, amp=0.5):
        n = int(0.28 * SR)
        s = int(start * SR)
        if s + n >= self.buf.shape[1]:
            return
        t = np.arange(n) / SR
        f = 45 + 110 * np.exp(-t * 22)
        w = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) * amp
        self.buf[0, s:s + n] += w
        self.buf[1, s:s + n] += w

    def snare(self, start, amp=0.25):
        self.noise(start, 0.18, amp=amp, hp=1500, a=0.001, r=0.16)
        self.add(start, 0.12, 190, amp=amp * 0.6, kind="tri", a=0.001, r=0.1)

    def hat(self, start, amp=0.06):
        self.noise(start, 0.05, amp=amp, hp=6500, a=0.001, r=0.04)

    def tom(self, start, f=90, amp=0.4):
        n = int(0.4 * SR)
        s = int(start * SR)
        if s + n >= self.buf.shape[1]:
            return
        t = np.arange(n) / SR
        fr = f * (1 + 0.6 * np.exp(-t * 14))
        w = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 6) * amp
        self.buf[0, s:s + n] += w
        self.buf[1, s:s + n] += w

    def reverb(self, wet=0.35, seconds=2.2):
        n = int(seconds * SR)
        ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 3.2)
        ir = lowpass(ir, 5000)
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        for ch in range(2):
            ir_c = np.roll(ir, ch * 37)
            wetsig = signal.fftconvolve(self.buf[ch], ir_c)[: self.buf.shape[1]]
            self.buf[ch] = (1 - wet) * self.buf[ch] + wet * wetsig * 1.4

    def finish(self):
        b = self.buf
        b[:, : self.tail] += b[:, self.n: self.n + self.tail]
        out = b[:, : self.n]
        out = highpass(out, 25, 1)
        peak = np.max(np.abs(out)) + 1e-9
        out = out / peak * 0.6
        return out


def write_wav(path, data):
    d = (np.clip(data.T, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(d.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(d.tobytes())


def to_ogg(wav_path, ogg_path, q=3):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", str(q), ogg_path], check=True)
    os.remove(wav_path)


def chord(root, kind):
    sets = {"min": [0, 3, 7], "maj": [0, 4, 7], "min7": [0, 3, 7, 10], "sus": [0, 5, 7], "dim": [0, 3, 6], "maj7": [0, 4, 7, 11]}
    return [root + i for i in sets[kind]]


def pad_progression(tr, prog, bar, bars, amp=0.07, kind="saw", cutoff=1400, octave=0, detune=0.004):
    for i in range(bars):
        root, ck = prog[i % len(prog)]
        for j, note in enumerate(chord(root, ck)):
            f = mtof(note + octave)
            tr.add(i * bar, bar * 1.15, f, amp=amp, kind=kind, a=bar * 0.35, r=bar * 0.4, pan=-0.5 + 0.5 * j, detune=detune, cutoff=cutoff)


def drone(tr, midi, seconds, amp=0.12, cutoff=300):
    tr.add(0, seconds, mtof(midi), amp=amp, kind="saw", a=1.0, r=1.0, detune=0.003, cutoff=cutoff)
    tr.add(0, seconds, mtof(midi + 7), amp=amp * 0.5, kind="sine", a=1.0, r=1.0)


def wind(tr, seconds, amp=0.04, lo=300, hi=2500):
    step = 4.0
    t = 0.0
    while t < seconds:
        tr.noise(t, step + 2, amp=amp, lp=rng.uniform(lo, hi), hp=120, a=2.0, r=2.0, pan=rng.uniform(-0.8, 0.8))
        t += step


def arp(tr, prog, bar, bars, pattern, kind="pluck", amp=0.1, octave=12, step=None, pan=0.4):
    step = step or bar / len(pattern)
    for i in range(bars):
        root, ck = prog[i % len(prog)]
        notes = chord(root, ck)
        for k, idx in enumerate(pattern):
            if idx is None:
                continue
            note = notes[idx % len(notes)] + octave + 12 * (idx // len(notes))
            tr.add(i * bar + k * step, 1.2, mtof(note), amp=amp, kind=kind, r=0.8, pan=pan * (1 if k % 2 else -1))


def sparse_notes(tr, scale, seconds, count, kind="bell", amp=0.09, octave=0):
    for _ in range(count):
        tr.add(rng.uniform(0, seconds - 3), 3.0, mtof(rng.choice(scale) + octave), amp=amp, kind=kind, r=2.0, pan=rng.uniform(-0.7, 0.7))


# ----------------------------------------------------------------- themes
def theme_menu():
    bpm = 72; bar = 4 * 60 / bpm; bars = 16; sec = bar * bars
    tr = Track(sec)
    prog = [(57, "min"), (53, "maj"), (60, "maj"), (55, "maj")]
    pad_progression(tr, prog, bar, bars, amp=0.06, kind="saw", cutoff=1100, octave=-12)
    pad_progression(tr, prog, bar, bars, amp=0.035, kind="sine", octave=0)
    arp(tr, prog, bar, bars, [0, 1, 2, 3, 2, 1, 2, 1], kind="bell", amp=0.07, octave=24)
    for i in range(bars):
        tr.add(i * bar, bar, mtof(prog[i % 4][0] - 24), amp=0.14, kind="sine", a=0.05, r=0.6)
    wind(tr, sec, amp=0.02)
    tr.reverb(0.4, 2.6)
    return tr.finish()


def theme_overworld():
    bpm = 92; bar = 4 * 60 / bpm; bars = 16; sec = bar * bars
    tr = Track(sec)
    prog = [(62, "maj"), (67, "maj"), (59, "min"), (64, "min")]
    pad_progression(tr, prog, bar, bars, amp=0.045, kind="tri", cutoff=2500, octave=-12)
    arp(tr, prog, bar, bars, [0, 2, 1, 2, 3, 2, 1, 2], kind="pluck", amp=0.1, octave=12)
    for i in range(bars):
        tr.add(i * bar, 0.8, mtof(prog[i % 4][0] - 24), amp=0.15, kind="sine", r=0.5)
        tr.add(i * bar + bar / 2, 0.6, mtof(prog[i % 4][0] - 24 + 7), amp=0.1, kind="sine", r=0.4)
    wind(tr, sec, amp=0.015, lo=600, hi=4000)
    tr.reverb(0.3, 2.0)
    return tr.finish()


def theme_dungeon():
    bpm = 58; bar = 4 * 60 / bpm; bars = 12; sec = bar * bars
    tr = Track(sec)
    drone(tr, 38, sec, amp=0.13, cutoff=260)
    prog = [(50, "min"), (46, "maj"), (48, "maj"), (45, "min")]
    pad_progression(tr, prog, bar, bars, amp=0.04, kind="saw", cutoff=700, octave=-12)
    sparse_notes(tr, [62, 65, 67, 69, 72, 74], sec, 9, "bell", 0.08)
    for i in range(0, bars, 2):
        tr.noise(i * bar + bar * 0.9, 0.5, amp=0.03, lp=200, a=0.2, r=0.3)
    wind(tr, sec, amp=0.035, lo=200, hi=1600)
    tr.reverb(0.45, 3.2)
    return tr.finish()


def theme_frost():
    bpm = 62; bar = 4 * 60 / bpm; bars = 12; sec = bar * bars
    tr = Track(sec)
    prog = [(64, "min"), (60, "maj7"), (67, "maj"), (62, "sus")]
    pad_progression(tr, prog, bar, bars, amp=0.04, kind="sine", octave=0)
    pad_progression(tr, prog, bar, bars, amp=0.03, kind="tri", octave=12, detune=0.006)
    arp(tr, prog, bar, bars, [0, None, 2, None, 1, None, 3, None], kind="bell", amp=0.1, octave=24)
    drone(tr, 40, sec, amp=0.07, cutoff=240)
    wind(tr, sec, amp=0.05, lo=1500, hi=6000)
    tr.reverb(0.55, 3.6)
    return tr.finish()


def theme_venom():
    bpm = 70; bar = 4 * 60 / bpm; bars = 12; sec = bar * bars
    tr = Track(sec)
    drone(tr, 37, sec, amp=0.14, cutoff=320)
    drone(tr, 38, sec, amp=0.06, cutoff=300)
    prog = [(49, "dim"), (50, "min"), (46, "maj"), (49, "dim")]
    pad_progression(tr, prog, bar, bars, amp=0.045, kind="saw", cutoff=900, octave=-12, detune=0.012)
    for i in range(bars * 4):
        if i % 3 != 2:
            tr.add(i * bar / 4, 0.4, mtof(prog[(i // 4) % 4][0] - 12 + (1 if i % 5 == 0 else 0)), amp=0.12, kind="pluck", r=0.3, pan=0.0)
    for i in range(14):
        tr.add(rng.uniform(0, sec - 2), 1.6, mtof(rng.choice([73, 74, 77, 80])), amp=0.05, kind="sine", a=0.3, r=1.0, vib=0.04, pan=rng.uniform(-0.8, 0.8))
    wind(tr, sec, amp=0.03, lo=250, hi=1200)
    tr.reverb(0.42, 2.8)
    return tr.finish()


def theme_ember():
    bpm = 84; beat = 60 / bpm; bar = 4 * beat; bars = 12; sec = bar * bars
    tr = Track(sec)
    prog = [(41, "min"), (44, "maj"), (46, "maj"), (43, "maj")]
    pad_progression(tr, prog, bar, bars, amp=0.05, kind="saw", cutoff=800, octave=-12)
    for i in range(bars):
        root = prog[i % 4][0]
        for b in range(8):
            tr.add(i * bar + b * beat / 2, beat * 0.45, mtof(root - 12 + (7 if b % 4 == 3 else 0)), amp=0.14, kind="saw", a=0.01, r=0.1, cutoff=500)
        tr.kick(i * bar, 0.35)
        tr.kick(i * bar + 2 * beat, 0.3)
        tr.noise(i * bar + beat, 0.25, amp=0.1, hp=2500, lp=9000, a=0.001, r=0.22)
        tr.noise(i * bar + 3 * beat, 0.25, amp=0.1, hp=2500, lp=9000, a=0.001, r=0.22)
        if i % 2 == 0:
            tr.add(i * bar + 2.5 * beat, 1.5, mtof(root + 24), amp=0.06, kind="bell", pan=0.5)
    tr.reverb(0.28, 1.8)
    return tr.finish()


def theme_vault():
    bpm = 78; bar = 4 * 60 / bpm; bars = 16; sec = bar * bars
    tr = Track(sec)
    prog = [(57, "min"), (52, "maj"), (57, "min"), (53, "maj"), (50, "min"), (52, "maj"), (57, "min"), (52, "maj")]
    pad_progression(tr, prog, bar, bars, amp=0.045, kind="tri", cutoff=1800, octave=-12)
    arp(tr, prog, bar, bars, [0, 1, 2, 1, 3, 2, 1, 2], kind="pluck", amp=0.11, octave=24, pan=0.5)
    for i in range(bars):
        tr.add(i * bar, 1.4, mtof(prog[i % 8][0] - 24), amp=0.16, kind="sine", r=0.8)
    for i in range(0, bars, 4):
        tr.add(i * bar + bar * 0.5, 3.0, mtof(81), amp=0.05, kind="bell", pan=0.0)
    tr.reverb(0.4, 2.8)
    return tr.finish()


def theme_battle():
    bpm = 142; beat = 60 / bpm; bar = 4 * beat; bars = 16; sec = bar * bars
    tr = Track(sec, tail=1.5)
    prog = [(50, "min"), (46, "maj"), (48, "maj"), (45, "min")]
    pad_progression(tr, prog, bar, bars, amp=0.035, kind="saw", cutoff=1600, octave=-12, detune=0.008)
    for i in range(bars):
        root = prog[i % 4][0]
        tr.kick(i * bar, 0.5); tr.kick(i * bar + 2 * beat, 0.45)
        if i % 2: tr.kick(i * bar + 3.5 * beat, 0.35)
        tr.snare(i * bar + beat, 0.25); tr.snare(i * bar + 3 * beat, 0.25)
        for b in range(8):
            tr.hat(i * bar + b * beat / 2, 0.05 if b % 2 else 0.08)
        for b in range(16):
            n = root - 12 + (0, 0, 12, 0, 7, 0, 10, 0, 0, 0, 12, 0, 7, 5, 3, 0)[b]
            tr.add(i * bar + b * beat / 4, beat / 4 * 0.9, mtof(n), amp=0.12, kind="saw", a=0.005, r=0.05, cutoff=900)
        if i % 4 in (0, 2):
            for note in chord(root + 12, "min" if prog[i % 4][1] == "min" else "maj"):
                tr.add(i * bar, beat * 0.9, mtof(note), amp=0.07, kind="square", a=0.005, r=0.2, cutoff=2400, pan=0.3)
    tr.reverb(0.15, 1.2)
    return tr.finish()


def theme_boss():
    bpm = 118; beat = 60 / bpm; bar = 4 * beat; bars = 16; sec = bar * bars
    tr = Track(sec, tail=2.0)
    drone(tr, 36, sec, amp=0.15, cutoff=240)
    prog = [(48, "min"), (44, "maj"), (46, "maj"), (43, "dim")]
    pad_progression(tr, prog, bar, bars, amp=0.05, kind="saw", cutoff=1100, octave=-12, detune=0.012)
    for i in range(bars):
        root = prog[i % 4][0]
        tr.kick(i * bar, 0.55); tr.kick(i * bar + 1.5 * beat, 0.4); tr.kick(i * bar + 2 * beat, 0.5)
        tr.tom(i * bar + 3 * beat, 80, 0.4); tr.tom(i * bar + 3.5 * beat, 65, 0.4)
        tr.snare(i * bar + beat, 0.3)
        tr.snare(i * bar + 3 * beat, 0.3)
        for b in range(8):
            tr.add(i * bar + b * beat / 2, beat * 0.4, mtof(root - 12 + (0, 0, 0, 1, 0, 0, 3, 0)[b]), amp=0.15, kind="saw", a=0.005, r=0.08, cutoff=450)
        if i % 2 == 0:
            for note in chord(root + 12, "dim" if i % 4 == 2 else "min"):
                tr.add(i * bar + 2 * beat, beat * 1.8, mtof(note), amp=0.08, kind="saw", a=0.02, r=0.6, cutoff=1800, pan=0.3)
    tr.reverb(0.22, 1.8)
    return tr.finish()


def theme_death():
    sec = 9.0
    tr = Track(sec, tail=1.0)
    for i, m in enumerate([62, 60, 57, 53, 50]):
        tr.add(i * 1.2, 3.0, mtof(m), amp=0.12, kind="tri", a=0.1, r=1.6, cutoff=1500)
    drone(tr, 38, sec, amp=0.1, cutoff=200)
    tr.reverb(0.5, 3.0)
    out = tr.finish()
    return out


MUSIC = {
    "menu": theme_menu, "overworld": theme_overworld, "dungeon": theme_dungeon, "frost": theme_frost,
    "venom": theme_venom, "ember": theme_ember, "vault": theme_vault, "battle": theme_battle,
    "boss": theme_boss, "death": theme_death,
}


# -------------------------------------------------------------------- SFX
def sfx_tone(freqs, dur_each, kind="sine", amp=0.5, gap=0.0, decay=14):
    parts = []
    for f in freqs:
        n = int(dur_each * SR)
        t = np.arange(n) / SR
        w = wave_(f, n, kind) * np.exp(-t * decay) * env(n, 0.002, 0.01, 1)
        parts.append(w)
        if gap:
            parts.append(np.zeros(int(gap * SR)))
    w = np.concatenate(parts) * amp
    return np.stack([w, w])


def sfx_sweep(f0, f1, dur, amp=0.4, noise=0.0, kind="sine"):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.linspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    w = np.sin(ph) if kind == "sine" else signal.sawtooth(ph) * 0.6
    if noise:
        w = w * (1 - noise) + rng.standard_normal(n) * noise
    w = w * np.sin(np.pi * np.linspace(0, 1, n)) ** 1.5 * amp
    return np.stack([w, w])


def sfx_noise_whoosh(dur=0.45, amp=0.3):
    n = int(dur * SR)
    w = rng.standard_normal(n)
    out = np.zeros(n)
    chunks = 24
    for c in range(chunks):
        s, e = c * n // chunks, (c + 1) * n // chunks
        cutoff = 300 + 5000 * np.sin(np.pi * c / chunks)
        out[s:e] = lowpass(w[s:e], cutoff)
    out *= np.sin(np.pi * np.linspace(0, 1, n)) ** 2 * amp
    return np.stack([out, out])


def make_sfx():
    sfx = {
        "ui_hover": sfx_tone([1100], 0.05, "sine", 0.18, decay=40),
        "ui_click": sfx_tone([780, 1180], 0.045, "sine", 0.4, decay=28),
        "ui_confirm": sfx_tone([523, 659, 784], 0.09, "tri", 0.45, decay=10),
        "ui_back": sfx_tone([659, 494], 0.08, "tri", 0.4, decay=12),
        "ui_error": sfx_tone([180, 150], 0.14, "saw", 0.25, decay=8),
        "puzzle_correct": sfx_tone([659, 784, 988, 1319], 0.1, "bell", 0.5, decay=6),
        "puzzle_wrong": sfx_tone([196, 147], 0.2, "saw", 0.28, decay=6),
        "pause_open": sfx_sweep(700, 260, 0.22, 0.35),
        "pause_close": sfx_sweep(260, 700, 0.22, 0.35),
        "whoosh": sfx_noise_whoosh(0.45, 0.28),
        "stairs": np.concatenate([sfx_tone([110, 98, 87], 0.12, "tri", 0.5, decay=9), sfx_noise_whoosh(0.35, 0.12)], axis=1),
        "dialogue_blip": sfx_tone([440], 0.035, "square", 0.12, decay=30),
        "banner": np.concatenate([sfx_tone([392, 523], 0.22, "bell", 0.35, decay=3)], axis=1),
        "card_flip": sfx_noise_whoosh(0.12, 0.2),
        "gold": sfx_tone([1568, 2093], 0.07, "bell", 0.35, decay=9),
    }
    for name, data in sfx.items():
        data = data / (np.max(np.abs(data)) + 1e-9) * 0.8
        write_wav(os.path.join(SFX_DIR, name + ".wav"), data)


if __name__ == "__main__":
    os.makedirs(MUSIC_DIR, exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)
    for name, fn in MUSIC.items():
        print("music:", name)
        wav_path = os.path.join(MUSIC_DIR, name + ".wav")
        write_wav(wav_path, fn())
        to_ogg(wav_path, os.path.join(MUSIC_DIR, name + ".ogg"))
    print("sfx...")
    make_sfx()
    print("done")
