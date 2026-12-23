#!/usr/bin/env python3
"""Sons et musiques de miniChef, synthétisés de zéro (aucun fichier extérieur).

- Bruitages : assets/audio/sfx/<nom>.wav (courts, mono, 22 050 Hz).
- Musiques  : assets/audio/music/<nom>.wav, en boucle parfaite (la queue des
  notes est repliée au début du morceau). Godot lit la boucle grâce à
  Sound.music() (loop_mode réglé au chargement).

Tout est déterministe : même script, mêmes fichiers.
Usage : python tools/gen_audio.py
"""
from __future__ import annotations

import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 22050
RNG = np.random.default_rng(7)


# =================================================================== outils
def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def env(n: int, a=0.005, d=0.08, s=0.6, r=0.1, hold=None) -> np.ndarray:
    """Enveloppe ADSR sur n échantillons (hold = durée tenue avant release)."""
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    if hold is None:
        hold_n = max(n - a_n - d_n - r_n, 0)
    else:
        hold_n = max(int(hold * SR) - a_n - d_n, 0)
    e = np.concatenate([
        np.linspace(0, 1, max(a_n, 1)),
        np.linspace(1, s, max(d_n, 1)),
        np.full(hold_n, s),
        np.linspace(s, 0, max(r_n, 1)),
    ])
    if len(e) < n:
        e = np.concatenate([e, np.zeros(n - len(e))])
    return e[:n]


def osc(kind: str, freq, t: np.ndarray, duty=0.5) -> np.ndarray:
    """freq : constante ou tableau (glissando). Phase intégrée."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = np.cumsum(f) / SR
    p = phase % 1.0
    if kind == "sine":
        return np.sin(2 * np.pi * phase)
    if kind == "square":
        return np.where(p < duty, 1.0, -1.0) * 0.6
    if kind == "saw":
        return (2 * p - 1) * 0.6
    if kind == "tri":
        return 2 * np.abs(2 * p - 1) - 1
    raise ValueError(kind)


def noise(n: int) -> np.ndarray:
    return RNG.uniform(-1, 1, n)


def lowpass(x: np.ndarray, k: float) -> np.ndarray:
    """Filtre passe-bas d'ordre 1 (k entre 0 et 1, petit = sombre)."""
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def lowpass_fast(x: np.ndarray, width: int) -> np.ndarray:
    """Moyenne glissante : passe-bas rapide pour les longs signaux."""
    if width <= 1:
        return x
    c = np.convolve(x, np.ones(width) / width, mode="same")
    return c


def highpass(x: np.ndarray, width: int) -> np.ndarray:
    return x - lowpass_fast(x, width)


def mtof(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def norm(x: np.ndarray, peak=0.85) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m < 1e-9 else x / m * peak


def save(path: str, x: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def fade_tail(x: np.ndarray, ms=8) -> np.ndarray:
    n = min(len(x), int(ms / 1000 * SR))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    return x


# ================================================================ bruitages
def sfx_pop(f0=900, f1=300, dur=0.08, kind="square", duty=0.3, noise_amt=0.15):
    t = t_axis(dur)
    f = np.geomspace(f0, f1, len(t))
    x = osc(kind, f, t, duty) + noise(len(t)) * noise_amt
    return x * env(len(t), 0.001, dur * 0.3, 0.3, dur * 0.6)


def sfx_noise_burst(dur, lp_width, a=0.002, d=0.05, s=0.4, r=0.1, f_tone=None):
    n = int(dur * SR)
    x = lowpass_fast(noise(n), lp_width)
    x = norm(x, 1.0)
    if f_tone:
        t = t_axis(dur)
        x = x * 0.7 + osc("sine", np.geomspace(f_tone, f_tone * 0.4, n), t) * 0.5
    return x * env(n, a, d, s, r)


def make_sfx() -> dict[str, np.ndarray]:
    s: dict[str, np.ndarray] = {}
    # Tirs du chef (doux pour ne pas fatiguer : on les entend souvent)
    s["shoot_pepper"] = sfx_pop(1300, 420, 0.07, "square", 0.25, 0.25) * 0.55
    s["shoot_spray"] = sfx_noise_burst(0.18, 6, 0.002, 0.05, 0.35, 0.1, 500) * 0.8
    s["shoot_olive"] = sfx_pop(520, 180, 0.1, "tri", 0.5, 0.1)
    s["shoot_flame"] = sfx_noise_burst(0.09, 12, 0.004, 0.03, 0.5, 0.05) * 0.4
    s["shoot_cork"] = np.concatenate([sfx_pop(260, 70, 0.05, "sine", 0.5, 0.6), sfx_pop(1800, 900, 0.06, "square", 0.5, 0.1) * 0.3])
    s["shoot_mixer"] = sfx_pop(1700, 900, 0.045, "square", 0.15, 0.3) * 0.45
    s["shoot_egg"] = sfx_pop(320, 120, 0.14, "sine", 0.5, 0.25) + sfx_noise_burst(0.14, 20, 0.001, 0.04, 0.2, 0.08) * 0.4
    s["shoot_baguette"] = sfx_pop(2400, 200, 0.22, "saw", 0.5, 0.05) * 0.6
    s["shoot_knife"] = sfx_noise_burst(0.12, 2, 0.02, 0.04, 0.3, 0.05) * 0.4 + sfx_pop(3200, 2600, 0.12, "sine", 0.5, 0.0) * 0.25
    s["shoot_salt"] = sfx_pop(2200, 1500, 0.06, "tri", 0.5, 0.4) * 0.5
    s["shoot_sorbet"] = sfx_pop(700, 1100, 0.09, "sine", 0.5, 0.05) * 0.7
    s["shoot_wok"] = sfx_pop(180, 260, 0.16, "saw", 0.5, 0.15) * 0.6 + sfx_pop(1500, 1450, 0.16, "sine", 0.5, 0) * 0.15
    # Combat
    s["hit"] = sfx_pop(500, 160, 0.06, "square", 0.5, 0.5) * 0.5
    s["enemy_die"] = sfx_pop(700, 90, 0.2, "square", 0.4, 0.35) * 0.7
    s["enemy_shot"] = sfx_pop(620, 380, 0.09, "tri", 0.5, 0.05) * 0.45
    s["explode"] = sfx_noise_burst(0.55, 30, 0.002, 0.1, 0.4, 0.4, 140) * 1.0
    s["hurt"] = np.concatenate([sfx_pop(420, 140, 0.14, "saw", 0.5, 0.4), sfx_pop(300, 90, 0.16, "square", 0.5, 0.2) * 0.6])
    s["dodge"] = sfx_noise_burst(0.22, 4, 0.04, 0.06, 0.25, 0.12) * 0.45
    s["spawn"] = sfx_pop(200, 900, 0.25, "sine", 0.5, 0.0) * 0.3
    s["bounce"] = sfx_pop(900, 1200, 0.04, "sine", 0.5, 0.0) * 0.35
    # Objets
    t = t_axis(0.16)
    coin = osc("square", np.where(t < 0.05, mtof(88), mtof(95)), t, 0.25) * env(len(t), 0.001, 0.05, 0.5, 0.1)
    s["coin"] = coin * 0.45
    s["heal"] = arpeggio([72, 76, 79, 84], 0.06, "tri") * 0.6
    s["pickup"] = arpeggio([79, 86], 0.05, "square", 0.3) * 0.4
    s["chest"] = np.concatenate([sfx_noise_burst(0.12, 40, 0.01, 0.04, 0.4, 0.06) * 0.6, arpeggio([67, 71, 74, 79, 83], 0.055, "tri") * 0.6])
    s["bonus"] = arpeggio([72, 79, 84, 88, 91], 0.07, "sine") * 0.7
    s["buy"] = arpeggio([84, 91], 0.07, "square", 0.25) * 0.4
    s["deny"] = (sfx_pop(180, 160, 0.1, "square", 0.5, 0.0) * 0.4)
    s["door"] = sfx_noise_burst(0.2, 60, 0.005, 0.05, 0.4, 0.12, 110) * 0.8
    s["swap"] = np.concatenate([sfx_pop(1500, 1400, 0.025, "square", 0.5, 0.2), np.zeros(int(0.03 * SR)), sfx_pop(1100, 1000, 0.03, "square", 0.5, 0.2)]) * 0.35
    s["save"] = np.concatenate([sfx_noise_burst(0.25, 80, 0.05, 0.05, 0.6, 0.1, 90) * 0.5, arpeggio([67, 72, 76, 79, 84], 0.09, "sine") * 0.7])
    s["descend"] = sfx_pop(500, 60, 0.7, "tri", 0.5, 0.05) * 0.8
    s["boss_roar"] = boss_roar()
    s["boss_die"] = np.concatenate([sfx_noise_burst(0.8, 40, 0.002, 0.2, 0.5, 0.5, 90), arpeggio([60, 64, 67, 72, 76, 79, 84], 0.08, "square", 0.3) * 0.5])
    s["victory"] = arpeggio([72, 76, 79, 84, 79, 84, 88], 0.11, "tri") * 0.7
    s["ko"] = arpeggio([67, 63, 60, 55], 0.16, "square", 0.4) * 0.5
    s["ui_move"] = sfx_pop(1200, 1150, 0.03, "square", 0.5, 0.0) * 0.25
    s["ui_click"] = sfx_pop(900, 1400, 0.05, "square", 0.3, 0.0) * 0.35
    s["dummy"] = sfx_pop(240, 120, 0.09, "sine", 0.5, 0.5) * 0.6
    return s


def arpeggio(notes, step, kind="tri", duty=0.5) -> np.ndarray:
    n_step = int(step * SR)
    total = n_step * len(notes) + int(0.2 * SR)
    out = np.zeros(total)
    for i, m in enumerate(notes):
        dur = step * 2.5
        t = t_axis(dur)
        x = osc(kind, mtof(m), t, duty) * env(len(t), 0.002, 0.04, 0.5, dur * 0.6)
        out[i * n_step:i * n_step + len(x)] += x[:total - i * n_step]
    return norm(out, 0.9)


def boss_roar() -> np.ndarray:
    dur = 0.9
    t = t_axis(dur)
    f = 90 + 30 * np.sin(2 * np.pi * 7 * t) - 40 * t
    x = osc("saw", f, t) + osc("square", f * 1.5, t, 0.3) * 0.5 + noise(len(t)) * 0.3
    x = lowpass_fast(x, 6)
    return norm(x * env(len(t), 0.05, 0.2, 0.7, 0.4), 0.9)


# ================================================================== musique
class Track:
    """Petit séquenceur : on pose des notes (en temps) dans un tampon circulaire."""

    def __init__(self, bpm: float, bars: int, beats=4):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.length = int(bars * beats * self.beat * SR)
        self.buf = np.zeros(self.length)

    def put(self, start_beat: float, x: np.ndarray, gain=1.0) -> None:
        i0 = int(start_beat * self.beat * SR) % self.length
        n = len(x)
        end = i0 + n
        if end <= self.length:
            self.buf[i0:end] += x * gain
        else:   # la queue est repliée au début : boucle sans couture
            first = self.length - i0
            self.buf[i0:] += x[:first] * gain
            rest = x[first:]
            while len(rest) > 0:
                k = min(len(rest), self.length)
                self.buf[:k] += rest[:k] * gain
                rest = rest[k:]

    def note(self, start, beats, midi, kind="tri", gain=0.3, duty=0.5, a=0.005, d=0.08, s=0.6, r=0.12, vib=0.0):
        dur = beats * self.beat
        t = t_axis(dur + r)
        f = mtof(midi) * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 3, 0, 1))
        x = osc(kind, f, t, duty) * env(len(t), a, d, s, r, hold=dur)
        self.put(start, x, gain)

    def kick(self, start, gain=0.9):
        t = t_axis(0.22)
        f = np.geomspace(150, 45, len(t))
        self.put(start, osc("sine", f, t) * env(len(t), 0.001, 0.05, 0.4, 0.15), gain)

    def snare(self, start, gain=0.4):
        n = int(0.16 * SR)
        x = highpass(noise(n), 3) * 0.8 + osc("tri", np.geomspace(240, 160, n), t_axis(0.16)) * 0.5
        self.put(start, x * env(n, 0.001, 0.04, 0.3, 0.1), gain)

    def hat(self, start, gain=0.12, open_=False):
        dur = 0.12 if open_ else 0.04
        n = int(dur * SR)
        x = highpass(noise(n), 2)
        self.put(start, x * env(n, 0.001, dur * 0.4, 0.2, dur * 0.5), gain)

    def shaker(self, start, gain=0.07):
        n = int(0.07 * SR)
        x = highpass(noise(n), 2)
        self.put(start, x * env(n, 0.02, 0.02, 0.4, 0.03), gain)

    def render(self, echo_beats=0.75, echo_gain=0.25, lp=1) -> np.ndarray:
        x = self.buf.copy()
        if echo_gain > 0:
            shift = int(echo_beats * self.beat * SR)
            e = x.copy()
            for _ in range(3):   # écho circulaire, lui aussi sans couture
                e = np.roll(e, shift) * echo_gain
                x += lowpass_fast(e, 3)
        if lp > 1:
            x = lowpass_fast(x, lp)
        return norm(x, 0.8)


SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "harm": [0, 2, 3, 5, 7, 8, 11],
    "mixo": [0, 2, 4, 5, 7, 9, 10],
}


def chord_tones(root: int, quality: str) -> list[int]:
    q = {"maj": [0, 4, 7], "min": [0, 3, 7], "maj7": [0, 4, 7, 11], "min7": [0, 3, 7, 10], "dom7": [0, 4, 7, 10],
         "dim": [0, 3, 6], "sus": [0, 5, 7]}[quality]
    return [root + i for i in q]


def melody(rng, tr: Track, bar0: int, chords, key: int, scale: str, octave: int, kind: str, gain: float,
           density=0.6, duty=0.5, vib=0.004, rhythm=None):
    """Mélodie : marche aléatoire sur la gamme, attirée par les notes de l'accord sur les temps forts."""
    sc = SCALES[scale]
    pool = [key + octave * 12 + o * 12 + d for o in (-1, 0, 1) for d in sc]
    cur = key + octave * 12 + sc[2]
    for bi, (root, q) in enumerate(chords):
        tones = [p for p in pool if (p - root) % 12 in [(c - root) % 12 for c in chord_tones(root, q)]]
        steps = rhythm or [1, 0.5, 0.5, 1, 1]
        b = 0.0
        while b < 4.0 - 1e-6:
            length = steps[int(rng.integers(0, len(steps)))]
            length = min(length, 4.0 - b)
            if rng.random() < density or b == 0:
                if b % 1 == 0:   # temps fort : note de l'accord la plus proche
                    cur = min(tones, key=lambda p: abs(p - cur) + rng.random() * 3)
                else:
                    idx = min(range(len(pool)), key=lambda i: abs(pool[i] - cur))
                    idx = int(np.clip(idx + rng.choice([-2, -1, 1, 1, 2]), 0, len(pool) - 1))
                    cur = pool[idx]
                tr.note((bar0 + bi) * 4 + b, length * 0.9, cur, kind, gain, duty, vib=vib)
            b += length


def bassline(tr: Track, bar0: int, chords, pattern: str, kind="tri", gain=0.45, octave=2):
    for bi, (root, q) in enumerate(chords):
        r = root % 12 + octave * 12 + 12
        ct = chord_tones(r, q)
        beat = (bar0 + bi) * 4
        if pattern == "walk":
            seq = [ct[0], ct[1], ct[2], ct[1] + (1 if bi % 2 else -1)]
            for k, m in enumerate(seq):
                tr.note(beat + k, 0.85, m, kind, gain)
        elif pattern == "drive":
            for k in range(8):
                m = ct[0] if k % 4 != 3 else ct[2] - 12 + 12
                tr.note(beat + k * 0.5, 0.4, m, kind, gain, s=0.5)
        elif pattern == "bossa":
            for k, (b, m) in enumerate([(0, ct[0]), (1.5, ct[2] - 12), (2, ct[0]), (3.5, ct[2] - 12)]):
                tr.note(beat + b, 0.9 if k % 2 == 0 else 0.45, m, kind, gain)
        elif pattern == "slow":
            tr.note(beat, 1.8, ct[0], kind, gain)
            tr.note(beat + 2, 1.8, ct[2] - 12, kind, gain)


def pads(tr: Track, bar0: int, chords, kind="saw", gain=0.06, octave=4):
    for bi, (root, q) in enumerate(chords):
        for m in chord_tones(root % 12 + octave * 12, q):
            tr.note((bar0 + bi) * 4, 3.9, m, kind, gain, a=0.25, d=0.3, s=0.8, r=0.3)


def comp(tr: Track, bar0: int, chords, hits, kind="square", gain=0.07, octave=4, duty=0.25):
    for bi, (root, q) in enumerate(chords):
        for b in hits:
            for m in chord_tones(root % 12 + octave * 12, q):
                tr.note((bar0 + bi) * 4 + b, 0.3, m, kind, gain, duty, d=0.05, s=0.3, r=0.08)


def arp(tr: Track, bar0: int, chords, step=0.25, kind="square", gain=0.06, octave=5, duty=0.2):
    for bi, (root, q) in enumerate(chords):
        ct = chord_tones(root % 12 + octave * 12, q)
        seq = ct + [ct[1] + 12] + ct[::-1]
        n = int(4 / step)
        for k in range(n):
            tr.note((bar0 + bi) * 4 + k * step, step * 0.8, seq[k % len(seq)], kind, gain, duty, d=0.04, s=0.4, r=0.05)


def drums(tr: Track, bars: int, style: str, fill_every=8):
    for bar in range(bars):
        b0 = bar * 4
        fill = (bar % fill_every) == fill_every - 1
        if style == "bossa":
            for b in (0, 1.5, 2, 3.5):
                tr.kick(b0 + b, 0.55)
            for b in (0.75, 1.75, 2.5, 3.25):
                tr.hat(b0 + b, 0.06)
            for k in range(8):
                tr.shaker(b0 + k * 0.5 + 0.25, 0.05)
            tr.snare(b0 + 3, 0.12)
        elif style == "rock":
            tr.kick(b0, 0.8)
            tr.kick(b0 + 2.5, 0.6)
            tr.snare(b0 + 1, 0.35)
            tr.snare(b0 + 3, 0.35)
            for k in range(8):
                tr.hat(b0 + k * 0.5, 0.09 if k % 2 == 0 else 0.05)
            if fill:
                for k in range(4):
                    tr.snare(b0 + 3 + k * 0.25, 0.2 + k * 0.05)
        elif style == "march":
            for b in (0, 1, 2, 3):
                tr.kick(b0 + b, 0.55 if b % 2 == 0 else 0.35)
            for b in (1, 3):
                tr.snare(b0 + b, 0.25)
            for k in range(16):
                tr.hat(b0 + k * 0.25, 0.05 if k % 4 else 0.08)
            if fill:
                for k in range(8):
                    tr.snare(b0 + 2 + k * 0.25, 0.15 + k * 0.03)
        elif style == "soft":
            tr.kick(b0, 0.45)
            tr.kick(b0 + 2.5, 0.3)
            tr.hat(b0 + 1, 0.05, True)
            tr.hat(b0 + 3, 0.05, True)
            for k in range(4):
                tr.shaker(b0 + k + 0.5, 0.04)
        elif style == "boss":
            for k in range(8):
                tr.kick(b0 + k * 0.5, 0.7 if k % 2 == 0 else 0.4)
            tr.snare(b0 + 1, 0.4)
            tr.snare(b0 + 3, 0.4)
            for k in range(16):
                tr.hat(b0 + k * 0.25, 0.07 if k % 2 == 0 else 0.04)
            if fill:
                for k in range(8):
                    tr.snare(b0 + 2 + k * 0.25, 0.2 + k * 0.04)


def prog(key: int, spec: list[tuple[int, str]]) -> list[tuple[int, str]]:
    return [(key + d, q) for d, q in spec]


def song(name: str, bpm: int, key: int, scale: str, sections, drum_style: str, bass: str, lead_kind: str,
         seed: int, extras: dict) -> np.ndarray:
    rng = np.random.default_rng(seed)
    bars = sum(len(c) for _, c in sections)
    tr = Track(bpm, bars)
    bar = 0
    motifs = {}
    for label, chords in sections:
        bassline(tr, bar, chords, bass, extras.get("bass_kind", "tri"), extras.get("bass_gain", 0.42))
        if extras.get("pads"):
            pads(tr, bar, chords, extras.get("pad_kind", "saw"), extras["pads"], extras.get("pad_oct", 4))
        if extras.get("comp"):
            comp(tr, bar, chords, extras["comp"], gain=extras.get("comp_gain", 0.06))
        if extras.get("arp"):
            arp(tr, bar, chords, extras["arp"], gain=extras.get("arp_gain", 0.05), octave=extras.get("arp_oct", 5))
        # Mélodie : chaque lettre de section garde la même graine, pour que le thème revienne.
        mseed = motifs.setdefault(label[0], int(rng.integers(0, 1_000_000)))
        mrng = np.random.default_rng(mseed + (1 if "'" in label else 0))
        if not label.startswith("i"):   # « i » : intro sans mélodie
            melody(mrng, tr, bar, chords, key, scale, extras.get("lead_oct", 5), lead_kind,
                   extras.get("lead_gain", 0.16), extras.get("density", 0.65), extras.get("duty", 0.5),
                   extras.get("vib", 0.004), extras.get("rhythm"))
        bar += len(chords)
    drums(tr, bars, drum_style)
    return tr.render(extras.get("echo", 0.75), extras.get("echo_gain", 0.22), extras.get("lp", 1))


def make_music() -> dict[str, np.ndarray]:
    m: dict[str, np.ndarray] = {}
    # La Brigade (hub + titre) : bossa détendue, accords de septième.
    k = 62  # ré
    A = prog(k, [(0, "maj7"), (5, "min7"), (-2, "maj7"), (-5, "dom7")])
    B = prog(k, [(4, "min7"), (9, "dom7"), (2, "min7"), (7, "dom7")])
    m["hub"] = song("hub", 96, k, "major", [("A", A), ("A'", A), ("B", B), ("A", A)], "bossa", "bossa", "sine", 11,
                    {"pads": 0.035, "pad_kind": "tri", "comp": [1.5, 3.5], "comp_gain": 0.035, "lead_gain": 0.14,
                     "lead_oct": 0, "density": 0.55, "vib": 0.006, "echo_gain": 0.25, "rhythm": [1, 1, 0.5, 1.5, 2]})
    # Garde-manger : sautillant, mineur dorien.
    k = 57  # la
    A = prog(k, [(0, "min"), (5, "maj"), (3, "maj"), (7, "maj")])
    B = prog(k, [(8, "maj"), (3, "maj"), (5, "min"), (7, "sus")])
    m["pantry"] = song("pantry", 124, k, "dorian", [("i", A), ("A", A), ("A'", A), ("B", B), ("A", A), ("B'", B)], "rock",
                       "drive", "square", 21, {"arp": 0.25, "arp_gain": 0.035, "lead_gain": 0.13, "duty": 0.3,
                                                "lead_oct": 0, "density": 0.7, "rhythm": [0.5, 0.5, 1, 0.25, 0.75]})
    # Fourneaux : plus nerveux, mineur harmonique.
    k = 52  # mi
    A = prog(k, [(0, "min"), (0, "min"), (8, "maj"), (7, "maj")])
    B = prog(k, [(5, "min"), (0, "min"), (2, "dim"), (7, "dom7")])
    m["kitchen"] = song("kitchen", 140, k, "harm", [("i", A), ("A", A), ("A'", A), ("B", B), ("A", A), ("B'", B)], "march",
                        "drive", "saw", 31, {"comp": [0.5, 1.5, 2.5, 3.5], "comp_gain": 0.035, "lead_gain": 0.11,
                                             "lead_oct": 1, "density": 0.75, "lp": 2, "rhythm": [0.25, 0.25, 0.5, 1]})
    # Chambre froide : lent, cristallin.
    k = 54  # fa#
    A = prog(k, [(0, "min7"), (-4, "maj7"), (-7, "maj7"), (-2, "sus")])
    B = prog(k, [(3, "maj7"), (-2, "maj"), (-4, "maj7"), (-5, "sus")])
    m["cold"] = song("cold", 108, k, "minor", [("i", A), ("A", A), ("B", B), ("A'", A), ("B'", B)], "soft", "slow", "tri", 41,
                     {"pads": 0.05, "pad_kind": "tri", "arp": 0.5, "arp_gain": 0.05, "arp_oct": 6, "lead_gain": 0.14,
                      "lead_oct": 1, "density": 0.5, "echo": 1.5, "echo_gain": 0.35, "rhythm": [1, 2, 0.5, 1.5]})
    # Boss : rapide, menaçant.
    k = 50  # ré
    A = prog(k, [(0, "min"), (1, "maj"), (0, "min"), (-2, "maj")])
    B = prog(k, [(-4, "maj"), (-2, "maj"), (0, "min"), (1, "maj")])
    m["boss"] = song("boss", 156, k, "harm", [("A", A), ("A'", A), ("B", B), ("A", A), ("B'", B)], "boss", "drive", "square", 51,
                     {"arp": 0.25, "arp_gain": 0.04, "arp_oct": 4, "lead_gain": 0.12, "duty": 0.4, "lead_oct": 1,
                      "density": 0.8, "bass_kind": "saw", "bass_gain": 0.3, "rhythm": [0.25, 0.5, 0.25, 1]})
    return m


def main() -> None:
    print("Bruitages :")
    for name, x in make_sfx().items():
        save(os.path.join(OUT, "sfx", name + ".wav"), fade_tail(norm(x, min(0.9, np.max(np.abs(x)) or 0.9))))
        print(f"  {name}")
    print("Musiques :")
    for name, x in make_music().items():
        save(os.path.join(OUT, "music", name + ".wav"), x)
        print(f"  {name} ({len(x) / SR:.1f} s)")


if __name__ == "__main__":
    main()
