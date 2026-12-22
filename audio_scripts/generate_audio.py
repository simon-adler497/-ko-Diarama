#!/usr/bin/env python3
"""
Erzeugt dezente, klassenzimmertaugliche .wav-Sounddateien für
'Öko-Diorama 3D: Lebensräume entdecken'.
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
    print(f"[audio] {filename:24s} ({len(samples)/SAMPLE_RATE:.2f}s, {size_kb:.1f} KB)")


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
    """Crossfade tail into head for click-free seamless looping."""
    fade_n = int(fade_sec * SAMPLE_RATE)
    n = len(samples) - fade_n
    if n <= fade_n:
        return samples
    out = samples[:n]
    for i in range(fade_n):
        t = i / fade_n
        # Equal-power crossfade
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


def gen_ui_click() -> list[float]:
    dur = 0.075
    n = int(dur * SAMPLE_RATE)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 58.0) * min(1.0, t / 0.003)
        # Soft warm marimba tap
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
        # Friendly upward pitch bubble pop
        freq = 360.0 + 340.0 * (1.0 - math.exp(-t * 28.0))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        s = math.sin(phase) + 0.2 * math.sin(phase * 2.0)
        out.append(s * env * 0.45)
    return out


def gen_prediction_chime() -> list[float]:
    # Gentle inquisitive 2-note chime: C5 -> G5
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
    # Warm soft double-tone swell: D5 -> A4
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
    # Pleasant warm C-major arpeggio: C5, E5, G5, C6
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
    # Warm neutral encouragement chime: E5 -> D5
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


def gen_ambient_wiese() -> list[float]:
    rng = random.Random(101)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    breeze = highpass(lowpass(noise, 480.0), 110.0)
    # Slow gentle wind swell
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.65 + 0.35 * math.sin(2.0 * math.pi * t / 6.0)
        # Very soft distant cricket pulses
        cricket_gate = max(0.0, math.sin(2.0 * math.pi * 2.5 * t)) ** 4
        cricket_mod = 0.5 + 0.5 * math.sin(2.0 * math.pi * 38.0 * t)
        cricket = (
            math.sin(2.0 * math.pi * 3650.0 * t)
            * cricket_gate
            * cricket_mod
            * 0.012
        )
        out.append(breeze[i] * swell * 0.28 + cricket)
    return normalize(make_seamless_loop(out, 0.6), peak=0.18)


def gen_ambient_wald() -> list[float]:
    rng = random.Random(202)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    leaves = highpass(lowpass(noise, 780.0), 180.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.55 + 0.45 * math.sin(2.0 * math.pi * t / 3.0 + 0.7)
        out[i] = leaves[i] * swell * 0.25
    # Add 3 gentle distant bird chirps
    chirps = [(1.1, 2150.0, 2650.0, 0.16), (2.9, 2400.0, 1950.0, 0.19), (4.6, 2250.0, 2750.0, 0.15)]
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
            out[idx] += math.sin(phase) * env * 0.035
    return normalize(make_seamless_loop(out, 0.6), peak=0.18)


def gen_ambient_stadt() -> list[float]:
    rng = random.Random(303)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    hum = highpass(lowpass(noise, 240.0), 55.0)
    park_air = highpass(lowpass(noise, 620.0), 220.0)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.78 + 0.22 * math.sin(2.0 * math.pi * t / 6.0)
        warm = 0.015 * math.sin(2.0 * math.pi * 110.0 * t)
        out.append(hum[i] * 0.35 * swell + park_air[i] * 0.10 + warm)
    return normalize(make_seamless_loop(out, 0.6), peak=0.15)


def gen_ambient_gewaesser() -> list[float]:
    rng = random.Random(404)
    dur = 6.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    water = highpass(lowpass(noise, 950.0), 260.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        lap = 0.55 + 0.45 * math.sin(2.0 * math.pi * t / 2.0) * math.cos(
            2.0 * math.pi * t / 3.0
        )
        out[i] = water[i] * lap * 0.24
    # Gentle soft water droplets / bubbles
    drops = [0.7, 1.8, 2.6, 3.9, 5.1]
    for start in drops:
        i0 = int(start * SAMPLE_RATE)
        dn = int(0.08 * SAMPLE_RATE)
        phase = 0.0
        for j in range(dn):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SAMPLE_RATE
            env = math.exp(-t * 42.0) * min(1.0, t / 0.004)
            freq = 620.0 + 480.0 * (t / 0.08)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            out[idx] += math.sin(phase) * env * 0.055
    return normalize(make_seamless_loop(out, 0.6), peak=0.18)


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
    print("Fertig! Alle 10 WAV-Dateien wurden erzeugt.")


if __name__ == "__main__":
    main()
