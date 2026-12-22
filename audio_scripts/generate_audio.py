#!/usr/bin/env python3
"""
Erzeugt dezente, klassenzimmertaugliche .wav-Sounddateien für
'Öko-Diorama 3D: Lebensräume entdecken':
- UI- & Feedback-Sounds
- Stummschaltbare Natur-/Ambiente-Loops je Lebensraum
- Kurze, dezente Tier- & Pflanzengeräusche beim Anklicken im 3D-Raum
Verwendet nur die Python-Standardbibliothek (math, random, struct, wave).
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets", "audio")
)


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    clamped = [max(-0.98, min(0.98, s)) for s in samples]
    frames = struct.pack(f"<{len(clamped)}h", *[int(s * 32767.0) for s in clamped])
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(frames)
    size_kb = os.path.getsize(path) / 1024.0
    print(f"[audio] {filename:26s} ({len(samples)/SAMPLE_RATE:.2f}s, {size_kb:.1f} KB)")


def lowpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = dt / (rc + dt)
    out = [0.0] * len(samples)
    y = 0.0
    for i, x in enumerate(samples):
        y = y + alpha * (x - y)
        out[i] = y
    return out


def highpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = rc / (rc + dt)
    out = [0.0] * len(samples)
    y = 0.0
    prev_x = 0.0
    for i, x in enumerate(samples):
        y = alpha * (y + x - prev_x)
        prev_x = x
        out[i] = y
    return out


def make_seamless_loop(samples: list[float], fade_sec: float = 0.6) -> list[float]:
    fade_n = int(fade_sec * SAMPLE_RATE)
    n = len(samples) - fade_n
    if n <= fade_n:
        return samples
    out = samples[:n]
    for i in range(fade_n):
        t = i / fade_n
        w_head = math.sin(t * math.pi * 0.5)
        w_tail = math.cos(t * math.pi * 0.5)
        out[i] = out[i] * w_head + samples[n + i] * w_tail
    return out


def normalize(samples: list[float], peak: float = 0.5) -> list[float]:
    m = max((abs(s) for s in samples), default=1.0)
    if m < 1e-6:
        return samples
    scale = peak / m
    return [s * scale for s in samples]


# --- UI- & Feedback-Sounds ---

def gen_ui_click() -> list[float]:
    dur = 0.075
    n = int(dur * SAMPLE_RATE)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 58.0) * min(1.0, t / 0.003)
        freq = 680.0 - 140.0 * (t / dur)
        s = (
            0.75 * math.sin(2.0 * math.pi * freq * t)
            + 0.25 * math.sin(2.0 * math.pi * freq * 2.02 * t) * math.exp(-t * 90.0)
        )
        out.append(s * env * 0.42)
    return out


def gen_animal_pop() -> list[float]:
    dur = 0.14
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 26.0) * min(1.0, t / 0.005)
        freq = 360.0 + 340.0 * (1.0 - math.exp(-t * 28.0))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = math.sin(phase) + 0.2 * math.sin(phase * 2.0)
        out.append(s * env * 0.45)
    return out


def gen_prediction_chime() -> list[float]:
    dur = 0.58
    n = int(dur * SAMPLE_RATE)
    notes = [(0.0, 523.25, 0.34), (0.14, 783.99, 0.42)]
    out = [0.0] * n
    for start, freq, length in notes:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = min(1.0, t / 0.012) * math.exp(-t * 7.5)
            tone = (
                0.78 * math.sin(2.0 * math.pi * freq * t)
                + 0.16 * math.sin(2.0 * math.pi * freq * 2.0 * t) * math.exp(-t * 14.0)
                + 0.06 * math.sin(2.0 * math.pi * freq * 3.0 * t) * math.exp(-t * 20.0)
            )
            out[idx] += tone * env * 0.38
    return out


def gen_event_alert() -> list[float]:
    dur = 0.46
    n = int(dur * SAMPLE_RATE)
    notes = [(0.0, 587.33, 0.25), (0.13, 440.0, 0.32)]
    out = [0.0] * n
    for start, freq, length in notes:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = min(1.0, t / 0.018) * math.exp(-t * 8.5)
            tone = 0.85 * math.sin(2.0 * math.pi * freq * t) + 0.15 * math.sin(
                2.0 * math.pi * freq * 2.0 * t
            )
            out[idx] += tone * env * 0.34
    return out


def gen_success_jingle() -> list[float]:
    dur = 0.95
    n = int(dur * SAMPLE_RATE)
    notes = [
        (0.00, 523.25, 0.38),
        (0.11, 659.25, 0.38),
        (0.22, 783.99, 0.42),
        (0.34, 1046.50, 0.58),
    ]
    out = [0.0] * n
    for start, freq, length in notes:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = min(1.0, t / 0.01) * math.exp(-t * 5.8)
            tone = (
                0.76 * math.sin(2.0 * math.pi * freq * t)
                + 0.18 * math.sin(2.0 * math.pi * freq * 2.0 * t) * math.exp(-t * 11.0)
                + 0.06 * math.sin(2.0 * math.pi * freq * 3.0 * t) * math.exp(-t * 18.0)
            )
            out[idx] += tone * env * 0.34
    return out


def gen_soft_hint() -> list[float]:
    dur = 0.45
    n = int(dur * SAMPLE_RATE)
    notes = [(0.0, 659.25, 0.24), (0.14, 587.33, 0.30)]
    out = [0.0] * n
    for start, freq, length in notes:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = min(1.0, t / 0.015) * math.exp(-t * 8.0)
            out[idx] += math.sin(2.0 * math.pi * freq * t) * env * 0.30
    return out


# --- Natur- & Ambiente-Loops ---

def gen_ambient_wiese() -> list[float]:
    rng = random.Random(101)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    breeze = highpass(lowpass(noise, 520.0), 110.0)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.65 + 0.35 * math.sin(2.0 * math.pi * t / 6.0)
        cricket_gate = max(0.0, math.sin(2.0 * math.pi * 2.5 * t)) ** 4
        cricket_mod = 0.5 + 0.5 * math.sin(2.0 * math.pi * 38.0 * t)
        cricket = (
            math.sin(2.0 * math.pi * 3550.0 * t)
            * cricket_gate
            * cricket_mod
            * 0.025
        )
        out.append(breeze[i] * swell * 0.32 + cricket)
    return normalize(make_seamless_loop(out, 0.6), peak=0.34)


def gen_ambient_wald() -> list[float]:
    rng = random.Random(202)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    leaves = highpass(lowpass(noise, 820.0), 180.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.55 + 0.45 * math.sin(2.0 * math.pi * t / 3.0 + 0.7)
        out[i] = leaves[i] * swell * 0.28
    chirps = [(1.0, 2100.0, 2650.0, 0.16), (2.7, 2400.0, 1920.0, 0.19), (4.5, 2250.0, 2780.0, 0.16)]
    for start, f0, f1, cdur in chirps:
        i0 = int(start * SAMPLE_RATE)
        cn = int(cdur * SAMPLE_RATE)
        phase = 0.0
        for j in range(cn):
            idx = i0 + j
            if idx >= n:
                break
            u = j / cn
            env = math.sin(math.pi * u) ** 1.5
            freq = f0 + (f1 - f0) * u
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env * 0.06
    return normalize(make_seamless_loop(out, 0.6), peak=0.34)


def gen_ambient_stadt() -> list[float]:
    rng = random.Random(303)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    hum = highpass(lowpass(noise, 260.0), 55.0)
    park_air = highpass(lowpass(noise, 640.0), 220.0)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.78 + 0.22 * math.sin(2.0 * math.pi * t / 6.0)
        warm = 0.02 * math.sin(2.0 * math.pi * 110.0 * t)
        out.append(hum[i] * 0.38 * swell + park_air[i] * 0.12 + warm)
    return normalize(make_seamless_loop(out, 0.6), peak=0.30)


def gen_ambient_gewaesser() -> list[float]:
    rng = random.Random(404)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    water = highpass(lowpass(noise, 980.0), 260.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        lap = 0.55 + 0.45 * math.sin(2.0 * math.pi * t / 2.0) * math.cos(
            2.0 * math.pi * t / 3.0
        )
        out[i] = water[i] * lap * 0.28
    drops = [0.7, 1.8, 2.6, 3.9, 5.1]
    for start in drops:
        i0 = int(start * SAMPLE_RATE)
        dn = int(0.09 * SAMPLE_RATE)
        phase = 0.0
        for j in range(dn):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = math.exp(-t * 38.0) * min(1.0, t / 0.004)
            freq = 600.0 + 500.0 * (t / 0.09)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env * 0.08
    return normalize(make_seamless_loop(out, 0.6), peak=0.34)


# --- Kurze Tier- & Pflanzengeräusche beim Anklicken ---

def gen_sfx_raptor() -> list[float]:
    # Greifvogel-Ruf (Mäusebussard / Wanderfalke): abfallendes "Hiäääh"
    dur = 0.52
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.sin(math.pi * u) ** 0.85 * math.exp(-u * 1.4)
        freq = 2550.0 - 950.0 * (u ** 0.75) + 45.0 * math.sin(2.0 * math.pi * 24.0 * t)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = 0.72 * math.sin(phase) + 0.22 * math.sin(phase * 2.0) + 0.06 * math.sin(phase * 3.0)
        out.append(s * env)
    return normalize(out, peak=0.34)


def gen_sfx_pigeon() -> list[float]:
    # Sanftes Gurren (Stadttaube): "Ruu-ruu"
    dur = 0.58
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    for start, length, f0, f1 in [(0.02, 0.22, 430.0, 490.0), (0.28, 0.26, 460.0, 390.0)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            t = j / SAMPLE_RATE
            env = math.sin(math.pi * u) ** 1.1
            flutter = 0.78 + 0.22 * math.sin(2.0 * math.pi * 26.0 * t)
            freq = f0 + (f1 - f0) * u
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += (0.85 * math.sin(phase) + 0.15 * math.sin(phase * 2.0)) * env * flutter
    return normalize(out, peak=0.34)


def gen_sfx_heron() -> list[float]:
    # Klarer, melodischer Wasservogel-Ruf für den Graureiher (zwei helle Vogel-Silben)
    dur = 0.56
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    syllables = [
        (0.02, 0.20, 1480.0, 1980.0, 1320.0),
        (0.26, 0.25, 1620.0, 1280.0, 1080.0),
    ]
    for start, length, f0, f_mid, f1 in syllables:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            t = j / SAMPLE_RATE
            env = (math.sin(math.pi * u) ** 0.9) * math.exp(-u * 0.45)
            if u < 0.45:
                freq = f0 + (f_mid - f0) * (u / 0.45)
            else:
                freq = f_mid + (f1 - f_mid) * ((u - 0.45) / 0.55)
            freq += 35.0 * math.sin(2.0 * math.pi * 28.0 * t)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            s = (
                0.76 * math.sin(phase)
                + 0.18 * math.sin(phase * 2.0)
                + 0.06 * math.sin(phase * 3.0)
            )
            out[idx] += s * env
    return normalize(out, peak=0.34)


def gen_sfx_rodent() -> list[float]:
    # Kurzes doppeltes Piepsen (Feldmaus / Wanderratte)
    dur = 0.32
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    for start, f0, f1 in [(0.02, 2600.0, 3400.0), (0.15, 2900.0, 3700.0)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(0.095 * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            env = math.sin(math.pi * u) ** 1.2
            freq = f0 + (f1 - f0) * math.sin(math.pi * u)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env
    return normalize(out, peak=0.32)


def gen_sfx_hare() -> list[float]:
    # Weiches Hoppel-Klopfen + kurzes Rascheln (Feldhase)
    rng = random.Random(520)
    dur = 0.34
    n = int(dur * SAMPLE_RATE)
    rustle = highpass(lowpass([rng.uniform(-1.0, 1.0) for _ in range(n)], 1800.0), 400.0)
    out = [0.0] * n
    for start, f_start in [(0.02, 165.0), (0.15, 195.0)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(0.11 * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = math.exp(-t * 34.0) * min(1.0, t / 0.004)
            freq = f_start * math.exp(-t * 9.0) + 55.0
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env * 0.85
    for i in range(n):
        u = i / n
        out[i] += rustle[i] * math.sin(math.pi * u) * 0.22
    return normalize(out, peak=0.34)


def gen_sfx_fox_marten() -> list[float]:
    # Kurzes helles Fuchs-Bellen / Marder-Keckern
    dur = 0.36
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    for start, length, f0, f1 in [(0.02, 0.13, 520.0, 860.0), (0.18, 0.14, 620.0, 440.0)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            env = math.sin(math.pi * u) ** 0.9
            freq = f0 + (f1 - f0) * u
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            s = 0.70 * math.sin(phase) + 0.22 * math.sin(phase * 2.0) + 0.08 * math.sin(phase * 3.0)
            out[idx] += s * env
    return normalize(out, peak=0.34)


def gen_sfx_wolf() -> list[float]:
    # Kurzes, freundliches entferntes Wolfsheulen
    dur = 0.78
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.sin(math.pi * u) ** 1.15
        # Steigt an und fällt weich ab
        freq = 340.0 + 190.0 * math.sin(math.pi * (u ** 0.85))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = 0.78 * math.sin(phase) + 0.17 * math.sin(phase * 2.0) + 0.05 * math.sin(phase * 3.0)
        out.append(s * env)
    return normalize(out, peak=0.34)


def gen_sfx_lynx() -> list[float]:
    # Kurzer sanfter Luchs-Laut (weiches Katzen-Maunzen / Gurren)
    dur = 0.44
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.sin(math.pi * u) ** 1.0
        freq = 540.0 + 160.0 * math.sin(math.pi * u) - 110.0 * u
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = 0.75 * math.sin(phase) + 0.20 * math.sin(phase * 2.0) + 0.05 * math.sin(phase * 3.0)
        out.append(s * env)
    return normalize(out, peak=0.34)


def gen_sfx_deer() -> list[float]:
    # Sanfter kurzer Reh-Laut
    dur = 0.40
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.sin(math.pi * u) ** 1.0
        freq = 640.0 - 150.0 * u + 20.0 * math.sin(2.0 * math.pi * 16.0 * t)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = 0.76 * math.sin(phase) + 0.24 * math.sin(phase * 2.0)
        out.append(s * env)
    return normalize(out, peak=0.33)


def gen_sfx_boar() -> list[float]:
    # Kurzes tiefes Wildschwein-Grunzen (2 kurze Impulse)
    rng = random.Random(530)
    dur = 0.42
    n = int(dur * SAMPLE_RATE)
    noise = lowpass([rng.uniform(-1.0, 1.0) for _ in range(n)], 420.0)
    out = [0.0] * n
    for start, length in [(0.02, 0.14), (0.20, 0.17)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(length * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            env = math.sin(math.pi * u) ** 0.85
            freq = 135.0 - 35.0 * u
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            s = 0.60 * math.sin(phase) + 0.25 * math.sin(phase * 2.0) + 0.15 * noise[idx]
            out[idx] += s * env
    return normalize(out, peak=0.36)


def gen_sfx_fish() -> list[float]:
    # Freundliches, helles Wasser-Blubb für Kleinfisch / Rotauge
    dur = 0.30
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    for start, f0, f1 in [(0.01, 380.0, 820.0), (0.13, 520.0, 1040.0)]:
        i0 = int(start * SAMPLE_RATE)
        ln = int(0.11 * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            u = j / ln
            env = math.sin(math.pi * u) * math.exp(-t * 14.0)
            freq = f0 + (f1 - f0) * (u ** 1.3)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env
    return normalize(out, peak=0.35)


def gen_sfx_pike() -> list[float]:
    # Kraftvoller Raubfisch-Stoß & tiefes Unterwasser-Zuschnappen für den Hecht
    rng = random.Random(555)
    dur = 0.44
    n = int(dur * SAMPLE_RATE)
    whoosh = highpass(lowpass([rng.uniform(-1.0, 1.0) for _ in range(n)], 1150.0), 140.0)
    out = [0.0] * n
    # Tiefer kräftiger Wasser-Schlag (Schwanzflossen-Antritt) + Schnapp-Impuls
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        # Kraftvoller tiefer Schwung (165 Hz -> 62 Hz)
        thump_env = math.exp(-t * 9.5) * min(1.0, t / 0.008)
        freq = 165.0 * math.exp(-t * 6.0) + 58.0
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        thump = (0.78 * math.sin(phase) + 0.22 * math.sin(phase * 2.0)) * thump_env
        # Wasser-Wusch beim Vorstoßen
        surge_env = math.sin(math.pi * min(1.0, u * 1.15)) ** 1.3 * math.exp(-u * 1.2)
        out[i] = thump * 0.72 + whoosh[i] * surge_env * 0.55
    # Kurzer knackiger Kiefer-Schnapp bei t = 0.14s
    i0 = int(0.14 * SAMPLE_RATE)
    ln = int(0.065 * SAMPLE_RATE)
    p2 = 0.0
    for j in range(ln):
        idx = i0 + j
        if idx >= n:
            break
        t = j / SAMPLE_RATE
        env = math.exp(-t * 52.0) * min(1.0, t / 0.003)
        f2 = 420.0 * math.exp(-t * 18.0) + 120.0
        p2 += 2.0 * math.pi * f2 / SAMPLE_RATE
        out[idx] += math.sin(p2) * env * 0.55
    return normalize(out, peak=0.38)


def gen_sfx_daphnia() -> list[float]:
    # Zartes, hohes, schnelles Mini-Perlen für den Wasserfloh-Schwarm
    dur = 0.34
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    bubbles = [(0.01, 950.0, 1650.0), (0.08, 1250.0, 2100.0), (0.16, 1100.0, 1950.0), (0.23, 1400.0, 2350.0)]
    for start, f0, f1 in bubbles:
        i0 = int(start * SAMPLE_RATE)
        ln = int(0.065 * SAMPLE_RATE)
        phase = 0.0
        for j in range(ln):
            idx = i0 + j
            if idx >= n:
                break
            u = j / ln
            env = math.sin(math.pi * u) ** 1.3
            freq = f0 + (f1 - f0) * (u ** 1.4)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env
    return normalize(out, peak=0.30)


def gen_sfx_plant() -> list[float]:
    # Sanftes Blätterrauschen beim Anklicken einer Pflanze
    rng = random.Random(540)
    dur = 0.24
    n = int(dur * SAMPLE_RATE)
    rustle = highpass(lowpass([rng.uniform(-1.0, 1.0) for _ in range(n)], 2400.0), 650.0)
    out = [rustle[i] * (math.sin(math.pi * i / n) ** 1.2) for i in range(n)]
    return normalize(out, peak=0.28)


def main() -> None:
    print(f"Generiere Audio-Assets nach: {OUT_DIR}")
    write_wav("ui_click.wav", gen_ui_click())
    write_wav("animal_pop.wav", gen_animal_pop())
    write_wav("prediction_chime.wav", gen_prediction_chime())
    write_wav("event_alert.wav", gen_event_alert())
    write_wav("success_jingle.wav", gen_success_jingle())
    write_wav("soft_hint.wav", gen_soft_hint())

    write_wav("ambient_wiese.wav", gen_ambient_wiese())
    write_wav("ambient_wald.wav", gen_ambient_wald())
    write_wav("ambient_stadt.wav", gen_ambient_stadt())
    write_wav("ambient_gewaesser.wav", gen_ambient_gewaesser())

    write_wav("sfx_raptor.wav", gen_sfx_raptor())
    write_wav("sfx_pigeon.wav", gen_sfx_pigeon())
    write_wav("sfx_heron.wav", gen_sfx_heron())
    write_wav("sfx_rodent.wav", gen_sfx_rodent())
    write_wav("sfx_hare.wav", gen_sfx_hare())
    write_wav("sfx_fox_marten.wav", gen_sfx_fox_marten())
    write_wav("sfx_wolf.wav", gen_sfx_wolf())
    write_wav("sfx_lynx.wav", gen_sfx_lynx())
    write_wav("sfx_deer.wav", gen_sfx_deer())
    write_wav("sfx_boar.wav", gen_sfx_boar())
    write_wav("sfx_fish.wav", gen_sfx_fish())
    write_wav("sfx_pike.wav", gen_sfx_pike())
    write_wav("sfx_daphnia.wav", gen_sfx_daphnia())
    write_wav("sfx_plant.wav", gen_sfx_plant())
    print("Fertig! Alle 24 WAV-Dateien wurden erzeugt.")


if __name__ == "__main__":
    main()
