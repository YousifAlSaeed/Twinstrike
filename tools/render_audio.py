#!/usr/bin/env python3
"""Renders every sound in TwinStrike from code: the three music stems and all sound effects.

    python tools/render_audio.py          everything
    python tools/render_audio.py music    just the song
    python tools/render_audio.py sfx      just the effects
    python tools/render_audio.py calibration   just the beat of the calibration screen

Needs Python 3.10+, numpy, and ffmpeg on PATH (for Ogg Vorbis).

The striker and warden stems are generated from songs/iron_cantor.json, so they always
play exactly the notes in the chart. Change the chart, run this again, and the music follows.
The game mutes a stem when that role misses, so each player can hear their own part.
"""
import json
import re
import subprocess
import sys
import tempfile
import wave
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
CHART = ROOT / "songs" / "iron_cantor.json"
MUSIC_DIR = ROOT / "audio" / "music"
SFX_DIR = ROOT / "audio" / "sfx"

SR = 44100
BPM = 126
SPB = SR * 60 // BPM  # exactly 21000 samples per beat, so nothing ever drifts
BEATS_PER_BAR = 4

rng = np.random.default_rng(BPM)


# ---------------------------------------------------------------- building blocks

def seconds(s):
    return int(round(s * SR))


def axis(n):
    return np.arange(n) / SR


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def saw(freq, n, phase=0.0):
    """Band-limited saw (polyBLEP). freq can be a number or an array of length n."""
    dt = np.broadcast_to(np.asarray(freq, dtype=np.float64) / SR, (n,))
    ph = (phase + np.cumsum(dt) - dt[0]) % 1.0
    y = 2.0 * ph - 1.0
    lo = ph < dt
    x = ph[lo] / dt[lo]
    y[lo] -= x + x - x * x - 1.0
    hi = ph > 1.0 - dt
    x = (ph[hi] - 1.0) / dt[hi]
    y[hi] -= x * x + x + x + 1.0
    return y


def sine(freq, n, phase=0.0):
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    return np.sin(2 * np.pi * (phase + np.cumsum(f) / SR))


def noise(n):
    return rng.uniform(-1.0, 1.0, n)


@lru_cache(None)
def fft_size(n):
    """Smallest 2^a * 3^b * 5^c that is at least n. Much faster than always rounding up to a power of two."""
    best = 1 << int(np.ceil(np.log2(max(n, 2))))
    five = 1
    while five < best:
        three = five
        while three < best:
            size = three << max(0, int(np.ceil(np.log2(n / three))))
            if n <= size < best:
                best = size
            three *= 3
        five *= 5
    return best


def eq(x, curve):
    """Filter by multiplying the spectrum with curve(frequencies)."""
    n = x.shape[-1]
    size = fft_size(n + 2048)
    spectrum = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1.0 / SR)
    return np.fft.irfft(spectrum * curve(f), size)[..., :n]


def lowpass(x, cutoff, order=2):
    return eq(x, lambda f: 1.0 / np.sqrt(1.0 + (f / cutoff) ** (2 * order)))


def highpass(x, cutoff, order=2):
    return eq(x, lambda f: 1.0 / np.sqrt(1.0 + (cutoff / np.maximum(f, 1e-3)) ** (2 * order)))


def bandpass(x, lo, hi, order=2):
    return highpass(lowpass(x, hi, order), lo, order)


def sweep_lowpass(x, cutoff, q=0.8):
    """State-variable low-pass with a moving cutoff. A plain Python loop: only for short, cached notes."""
    g_list = np.tan(np.pi * np.clip(cutoff, 30.0, SR * 0.45) / SR).tolist()
    k = 1.0 / q
    s1 = s2 = 0.0
    out = []
    push = out.append
    for v0, g in zip(x.tolist(), g_list):
        a1 = 1.0 / (1.0 + g * (g + k))
        v3 = v0 - s2
        v1 = a1 * (s1 + g * v3)
        v2 = s2 + g * v1
        s1 = 2.0 * v1 - s1
        s2 = 2.0 * v2 - s2
        push(v2)
    return np.array(out)


def fade(x, attack=0.002, release=0.01):
    n = x.shape[-1]
    a, r = min(seconds(attack), n), min(seconds(release), n)
    env = np.ones(n)
    if a > 0:
        env[:a] *= np.linspace(0.0, 1.0, a)
    if r > 0:
        env[-r:] *= np.linspace(1.0, 0.0, r)
    return x * env


def fit(x, n, start=0.0):
    """Trim or pad a mono sound to n samples, optionally starting it `start` seconds in."""
    out = np.zeros(n)
    s = seconds(start)
    part = x[: max(n - s, 0)]
    out[s : s + len(part)] = part
    return out


def drive(x, amount):
    return np.tanh(x * amount) / np.tanh(amount)


def place(bus, start, sig, gain=1.0, pan=0.0):
    """Add a mono (n,) or stereo (2, n) signal to a stereo bus at a sample position."""
    start = int(round(start))
    if sig.ndim == 1:
        angle = (pan + 1.0) * np.pi / 4.0
        sig = np.vstack((sig * np.cos(angle), sig * np.sin(angle))) * np.sqrt(2.0)
    end = min(start + sig.shape[1], bus.shape[1])
    if end > start >= 0:
        bus[:, start:end] += sig[:, : end - start] * gain


def convolve(x, ir):
    n = x.shape[1]
    size = fft_size(n + ir.shape[1])
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:, :n]


def hall(length, brightness, predelay=0.018):
    """Stereo reverb impulse: decaying noise that gets darker over time."""
    n = seconds(length)
    t = axis(n)
    out = []
    for _ in range(2):
        bright = lowpass(noise(n), brightness) * np.exp(-t * 6.9 / (length * 0.55))
        dark = lowpass(noise(n), brightness * 0.3) * np.exp(-t * 6.9 / length)
        out.append(np.concatenate((np.zeros(seconds(predelay)), bright * 0.6 + dark)))
    ir = highpass(np.array(out), 180.0)
    return ir / np.sqrt(np.sum(ir ** 2, axis=1, keepdims=True))


# ---------------------------------------------------------------- harmony

CHORDS = {
    "Dm": (2, 5, 9), "C": (0, 4, 7), "Bb": (10, 2, 5), "A": (9, 1, 4), "F": (5, 9, 0), "Gm": (7, 10, 2),
    "Fm": (5, 8, 0), "Eb": (3, 7, 10), "Db": (1, 5, 8), "Ab": (8, 0, 3), "Bbm": (10, 1, 5), "D": (2, 6, 9),
}

# One chord per bar. D minor, up a minor third for the Cascade, home for the finale,
# and the last hit resolves to D major: the machine finally finishes its hymn.
PROGRESSION = (
    "Dm Dm Bb A "
    "Dm C Bb A  Dm C Bb A  Dm C Bb A  Gm Dm Bb A "
    "Dm Bb F C  Dm Bb F C  Gm Dm Bb A  Dm Bb A A "
    "Bb F Gm A "
    "Fm Eb Db C  Fm Eb Db C  Fm Db Ab Eb  Fm Db Bbm C "
    "Dm Bb F C  Dm Bb Gm A "
    "D D D"
).split()


def chord_at(beat):
    return PROGRESSION[min(int(beat // BEATS_PER_BAR), len(PROGRESSION) - 1)]


def tones(chord, low, count):
    """The first `count` chord tones at or above a MIDI note, going up."""
    classes = CHORDS[chord]
    found, m = [], low
    while len(found) < count:
        if m % 12 in classes:
            found.append(m)
        m += 1
    return found


def root(chord, low):
    m = low
    while m % 12 != CHORDS[chord][0]:
        m += 1
    return m


# (length in beats, MIDI note). The hymn itself.
THEME_A = [
    [(1.5, 69), (0.5, 74), (1, 72), (1, 69)],
    [(1.5, 67), (0.5, 72), (1, 70), (1, 67)],
    [(1.5, 65), (0.5, 70), (1, 69), (1, 65)],
    [(1, 64), (0.5, 65), (0.5, 64), (1, 61), (1, 64)],
]
THEME_FINALE = [
    [(1.5, 69), (0.5, 74), (1, 72), (1, 69)],
    [(1.5, 70), (0.5, 74), (1, 72), (1, 70)],
    [(1.5, 69), (0.5, 72), (1, 70), (1, 69)],
    [(1, 67), (0.5, 69), (0.5, 67), (1, 64), (1, 67)],
    [(1.5, 69), (0.5, 74), (1, 72), (1, 69)],
    [(1, 70), (1, 72), (1, 74), (1, 77)],
]
THEME_HYMN = [
    [(2, 74), (1, 72), (1, 70)],
    [(2, 69), (2, 72)],
    [(2, 70), (1, 69), (1, 67)],
    [(2, 69), (1, 73), (1, 76)],
]


# ---------------------------------------------------------------- instruments

@lru_cache(None)
def kick(hard=True):
    n = seconds(0.34)
    t = axis(n)
    body = sine(46 + 150 * np.exp(-t / 0.024), n) * np.exp(-t / (0.15 if hard else 0.11))
    click = highpass(noise(n), 1500) * np.exp(-t / 0.003) * 0.35
    return fade(drive(body * 1.2 + (click if hard else 0), 2.2 if hard else 1.0), 0.0005, 0.04)


@lru_cache(None)
def heartbeat():
    n = seconds(0.4)
    t = axis(n)
    return fade(sine(42 + 40 * np.exp(-t / 0.03), n) * np.exp(-t / 0.13), 0.004, 0.05)


@lru_cache(None)
def snare():
    n = seconds(0.3)
    t = axis(n)
    tone = (sine(185, n) + 0.6 * sine(331, n)) * np.exp(-t / 0.05)
    hiss = bandpass(noise(n), 900, 9000) * np.exp(-t / 0.085)
    clap = np.zeros(n)
    for offset in (0.0, 0.011, 0.023):
        s = seconds(offset)
        clap[s:] += bandpass(noise(n - s), 900, 5000) * np.exp(-axis(n - s) / 0.012)
    return fade(drive(tone * 0.6 + hiss * 0.9 + clap * 0.9, 1.6), 0.0005, 0.03)


@lru_cache(None)
def hat(length):
    n = seconds(length * 4)
    t = axis(n)
    metal = sum(np.sign(sine(f, n)) for f in (3187, 4211, 5333, 6421, 7919)) * 0.12
    return fade(highpass(noise(n) * 0.7 + metal, 7500, 3) * np.exp(-t / length), 0.0005, 0.01)


@lru_cache(None)
def crash():
    n = seconds(2.4)
    t = axis(n)
    out = []
    for _ in range(2):
        metal = sum(sine(f * rng.uniform(0.99, 1.01), n) for f in (3011, 4703, 5987, 7411, 9203)) * 0.05
        out.append(highpass(noise(n) + metal, 3500) * (0.7 * np.exp(-t / 0.5) + 0.3 * np.exp(-t / 0.05)))
    return fade(np.array(out), 0.001, 0.3)


@lru_cache(None)
def anvil(bright=1.0):
    n = seconds(0.5)
    t = axis(n)
    out = np.zeros(n)
    for f, a, d in ((523, 1, 0.09), (1187, 0.8, 0.12), (1931, 0.6, 0.08), (2843, 0.45, 0.06), (4127, 0.35, 0.04)):
        out += a * sine(f * bright, n, rng.uniform()) * np.exp(-t / d)
    out += highpass(noise(n), 2500) * np.exp(-t / 0.006)
    return fade(out * 0.4, 0.0005, 0.05)


@lru_cache(None)
def bass_note(midi, beats, bite):
    n = int(SPB * beats * 0.94)
    t = axis(n)
    f = hz(midi)
    raw = saw(f, n) + 0.7 * saw(f * 1.004, n, 0.37) + 0.5 * np.sign(sine(f, n))
    body = sweep_lowpass(raw * 0.4, 130 + bite * np.exp(-t / 0.075), 1.3)
    sub = sine(f if midi < 38 else f / 2, n) * 0.4
    return fade(drive(body * 1.25 + sub, 2.0), 0.002, 0.02)


@lru_cache(None)
def organ(midi, length_samples):
    n = length_samples
    t = axis(n)
    wobble = 1.0 + 0.0035 * np.sin(2 * np.pi * 5.6 * t + midi)
    out = np.zeros(n)
    for harmonic, level in ((0.5, 0.5), (1, 1.0), (2, 0.7), (3, 0.45), (4, 0.4), (6, 0.18), (8, 0.14)):
        if hz(midi) * harmonic < 12000:
            out += level * sine(hz(midi) * harmonic * wobble, n, rng.uniform())
    return fade(out * 0.3 * (1.0 + 0.12 * np.sin(2 * np.pi * 5.6 * t)), 0.02, 0.08)


@lru_cache(None)
def choir(midi, length_samples, attack=0.25):
    """Detuned saws pushed through 'ah' vowel formants."""
    n = length_samples
    t = axis(n)
    out = []
    for side in range(2):
        voices = np.zeros(n)
        for v in range(4):
            vibrato = 1.0 + 0.004 * np.sin(2 * np.pi * (4.6 + 0.35 * v) * t + v * 1.7 + side)
            voices += saw(hz(midi + rng.uniform(-0.09, 0.09)) * vibrato, n, rng.uniform())
        out.append(voices)

    def vowel(f):
        gain = 0.05 / (1.0 + (f / 900.0) ** 2)
        for centre, width, level in ((680, 110, 1.0), (1150, 130, 0.7), (2700, 220, 0.28), (3400, 300, 0.15)):
            gain = gain + level * np.exp(-0.5 * ((f - centre) / width) ** 2)
        return gain

    return fade(eq(np.array(out), vowel) * 0.42, attack, 0.3)


@lru_cache(None)
def pluck(midi, length=0.2, cutoff=5200.0):
    """Supersaw stab: the Striker's voice."""
    n = seconds(length + 0.16)
    t = axis(n)
    env = np.exp(-t / length)
    out = []
    for side in (-1, 1):
        raw = np.zeros(n)
        for cents, level in ((-13, 0.7), (-6, 0.9), (0, 1.0), (7, 0.9), (12, 0.7)):
            raw += level * saw(hz(midi + cents * side / 100.0), n, rng.uniform())
        raw += 0.6 * saw(hz(midi + 12), n, rng.uniform())
        out.append(sweep_lowpass(raw * 0.2, 500 + cutoff * np.exp(-t / (length * 0.7)), 0.9) * env)
    return fade(drive(np.array(out), 1.5), 0.0015, 0.05)


@lru_cache(None)
def lead(midi, length_samples):
    n = length_samples
    t = axis(n)
    vibrato = 1.0 + 0.004 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.15) * 4, 0, 1)
    out = []
    for side in (-1, 1):
        raw = np.zeros(n)
        for cents in (-9, 0, 9):
            raw += saw(hz(midi + cents * side / 100.0) * vibrato, n, rng.uniform())
        out.append(lowpass(raw, 3800))
    return fade(np.array(out) * 0.22, 0.008, 0.06)


@lru_cache(None)
def brass(midi, length=0.24):
    """Low, angry stab: the machine's attack, and the Warden's voice."""
    n = seconds(length + 0.14)
    t = axis(n)
    f = hz(midi) * (1.0 + 0.05 * np.exp(-t / 0.012))
    raw = saw(f, n) + 0.8 * saw(f * 1.006, n, 0.4) + 0.5 * saw(f * 1.498, n, 0.2)
    body = sweep_lowpass(raw * 0.35, 260 + 2600 * np.exp(-t / 0.07), 1.1)
    return fade(drive(body, 2.4) * np.exp(-t / length), 0.002, 0.05)


@lru_cache(None)
def bell(midi, length=0.55):
    n = seconds(length * 2)
    t = axis(n)
    f = hz(midi)
    wobble = 2.2 * np.exp(-t / 0.12) * np.sin(2 * np.pi * f * 2.76 * t)
    tone = np.sin(2 * np.pi * f * t + wobble) + 0.45 * np.sin(2 * np.pi * f * 2.0 * t + wobble * 0.5)
    return fade(tone * np.exp(-t / length) * 0.5, 0.001, 0.1)


def riser(beats, low=300, high=9000):
    n = int(SPB * beats)
    t = np.linspace(0, 1, n)
    out = []
    pieces = 24
    for _ in range(2):
        source, shaped = noise(n), np.zeros(n)
        step = n // pieces
        window = np.hanning(step * 2)
        for i in range(pieces):
            centre = low * (high / low) ** (i / (pieces - 1))
            a = max(0, i * step - step // 2)
            chunk = source[a : a + step * 2]
            shaped[a : a + len(chunk)] += bandpass(chunk * window[: len(chunk)], centre * 0.6, centre * 1.5)
        out.append(shaped)
    tone = saw(hz(38) * 2 ** (t * 2), n) * 0.12
    return fade((np.array(out) * 1.6 + lowpass(tone, 3000)) * t ** 1.8, 0.01, 0.02)


def sub_drop(beats=3):
    n = int(SPB * beats)
    t = axis(n)
    return fade(drive(sine(28 + 75 * np.exp(-t / 0.22), n) * np.exp(-t / 0.55), 1.6), 0.002, 0.1)


def limiter_gain(mix, loudness, ceiling=0.94, block=64, look=12):
    """One gain curve for all stems, so their sum reaches `loudness` (RMS) and never passes `ceiling`."""
    level = loudness / np.sqrt(np.mean(mix ** 2))
    n = mix.shape[1]
    blocks = int(np.ceil(n / block))
    peaks = np.zeros(blocks * block)
    peaks[:n] = np.max(np.abs(mix), axis=0) * level
    need = np.minimum(1.0, ceiling / np.maximum(peaks.reshape(blocks, block).max(axis=1), 1e-9))
    padded = np.pad(need, look, constant_values=1.0)
    held = np.min(np.lib.stride_tricks.sliding_window_view(padded, 2 * look + 1), axis=1)
    window = np.hanning(2 * look + 1)
    smooth = np.convolve(np.pad(held, look, mode="edge"), window / window.sum(), "valid")
    return level * np.interp(np.arange(n), (np.arange(blocks) + 0.5) * block, smooth)


# ---------------------------------------------------------------- the song

TOKEN = re.compile(r"^([1-4])([a-zA-Z])(?:>([1-4]))?(?::([0-9.]+))?$")


def read_chart():
    """Returns (beat, role, lane 0-3, kind letter, length in beats). Mirrors src/core/chart.gd."""
    data = json.loads(CHART.read_text(encoding="utf-8"))
    assert data["bpm"] == BPM, "BPM in this file and in the chart must match"
    found = []
    for row in data["track"]:
        start = (row["bar"] - 1) * BEATS_PER_BAR
        for role in "SW":
            cells = row[role].split()
            for i, cell in enumerate(cells):
                if cell == ".":
                    continue
                beat = start + i * BEATS_PER_BAR / len(cells)
                for token in cell.split("+"):
                    lane, kind, throw, length = TOKEN.match(token).groups()
                    found.append((beat, role, int(lane) - 1, kind, float(length or 0)))
                    if throw:
                        found.append((beat + 0.5, role, int(throw) - 1, "t", 0.0))
    return data, found


def render_music():
    data, notes = read_chart()
    total = data["bars"] * BEATS_PER_BAR * SPB
    new_bus = lambda: np.zeros((2, total))
    at = lambda bar, beat=1.0: ((bar - 1) * BEATS_PER_BAR + beat - 1.0) * SPB

    drums, bass, keys, tune, fx = (new_bus() for _ in range(5))
    kicks = []

    def hit_kick(pos, gain=1.0):
        place(drums, pos, kick(), 0.95 * gain)
        kicks.append(int(pos))

    # --- drums, bar by bar
    for bar in range(1, data["bars"] + 1):
        for step in range(16):  # sixteenth notes
            pos = at(bar, 1 + step / 4)
            on_beat, beat = step % 4 == 0, step // 4 + 1
            if bar <= 3:
                if step in (0, 2) or (bar > 1 and step in (8, 10)):
                    place(drums, pos, heartbeat(), 0.9 if step % 8 == 0 else 0.55)
            elif bar == 4:
                if on_beat:
                    place(drums, pos, hat(0.03), 0.9)
                    place(drums, pos, anvil(1.4), 0.25)
            elif bar in (17, 18):
                if step in (0, 8) or (bar == 18 and step == 14):
                    hit_kick(pos)
                if bar == 18 and step >= 12:
                    place(drums, pos, snare(), 0.3 + 0.12 * (step - 12))
            elif bar == 19 or 37 <= bar <= 39 or bar == 63:
                if step == 0 and bar in (19, 37, 63):
                    hit_kick(pos)
                    place(fx, pos, crash(), 0.4)
                elif step in (0, 2, 8, 10):
                    place(drums, pos, heartbeat(), 0.85 if step % 8 == 0 else 0.5)
            elif bar in (20, 40):
                if step < 14:
                    if step % 2 == 0 or step >= 8:
                        place(drums, pos, snare(), 0.12 + 0.035 * step)
                    if on_beat and beat < 4:
                        hit_kick(pos, 0.8)
            elif bar == 36:
                if step == 0:
                    hit_kick(pos)
                    place(drums, pos, snare(), 0.7)
                    place(fx, pos, crash(), 0.55)
            elif bar == 64:
                if on_beat:
                    place(drums, pos, heartbeat(), 0.7 + 0.1 * beat)
                    place(drums, pos, hat(0.03), 0.3 + 0.15 * beat)
            elif bar >= 65:
                if bar == 65 and step == 0:
                    hit_kick(pos, 1.1)
            elif 5 <= bar <= 16:
                if on_beat:
                    hit_kick(pos)
                if step % 4 == 2:
                    place(drums, pos, hat(0.07 if bar >= 13 else 0.03), 0.42)
                if bar >= 9 and on_beat and beat in (2, 4):
                    place(drums, pos, snare(), 0.62)
                if bar >= 13 and step % 2 == 1:
                    place(drums, pos, hat(0.018), 0.2, 0.3)
                if bar in (8, 12, 16) and step >= 13:
                    place(drums, pos, snare(), 0.25 + 0.1 * (step - 13))
            elif 21 <= bar <= 35:
                quiet = bar == 34 and step >= 8  # the emergency swap punches a hole in the drums
                if step in (0, 6, 10) and not quiet:
                    hit_kick(pos, 1.0 if step == 0 else 0.85)
                if step in (4, 12) and not quiet:
                    place(drums, pos, snare(), 0.72)
                if step % 2 == 0 and not quiet:
                    place(drums, pos, hat(0.025), 0.34 if step % 4 else 0.22)
                if bar >= 29 and step % 2 == 1 and not quiet:
                    place(drums, pos, hat(0.018), 0.2, -0.3)
                if bar in (24, 28, 32) and step >= 13:
                    place(drums, pos, snare(), 0.25 + 0.1 * (step - 13))
            else:  # 41-62: everything
                swap_bar = bar in (41, 45, 49, 51, 53, 54, 55, 56, 57)
                if on_beat and not (swap_bar and beat == 1 and bar > 41):
                    hit_kick(pos)
                if on_beat and beat in (2, 4):
                    place(drums, pos, snare(), 0.75)
                if step % 4 == 2:
                    place(drums, pos, hat(0.08), 0.45)
                if step % 2 == 1:
                    place(drums, pos, hat(0.018), 0.24, 0.35 if step % 4 == 1 else -0.35)
                if bar in (44, 48, 52, 56, 60) and step >= 12:
                    place(drums, pos, snare(), 0.25 + 0.09 * (step - 12))
                if bar == 62 and step >= 8:
                    place(drums, pos, snare(), 0.2 + 0.05 * (step - 8))

    # --- section markers
    for bar in (5, 13, 21, 29, 41, 45, 49, 51, 53, 54, 55, 56, 57, 61):
        place(fx, at(bar), crash(), 0.5 if bar < 53 else 0.38)
    for bar, beats in ((4, 4), (12, 2), (20, 4), (28, 2), (40, 4), (56, 2), (64, 4)):
        place(fx, at(bar + 1) - beats * SPB, riser(beats), 0.5)
    for bar, beat in ((5, 1), (19, 1), (21, 1), (31, 1), (34, 3), (36, 1), (41, 1), (57, 1), (65, 1)):
        place(fx, at(bar, beat), sub_drop(), 0.6)

    # --- bass
    for bar in range(5, 63):
        chord = chord_at((bar - 1) * 4)
        low = root(chord, 33)
        if 17 <= bar <= 18 or 37 <= bar <= 40 or bar in (19, 20, 36):
            if bar == 20 or bar == 40:
                continue
            place(bass, at(bar), bass_note(low, 3.0 if bar != 36 else 1.0, 350), 0.62)
            continue
        if bar <= 12:
            steps = [(s, 0.5, 0) for s in np.arange(0, 4, 0.5)]
        elif bar <= 16:
            steps = [(s, 0.5, 12 if s % 1 else 0) for s in np.arange(0, 4, 0.5)]
        elif bar <= 35:  # the machine's own rhythm: 3 + 3 + 2
            steps = [(0, 0.75, 0), (0.75, 0.75, 0), (1.5, 0.5, 12), (2, 0.5, 0), (2.5, 0.5, 0), (3, 0.5, 12), (3.5, 0.5, 0)]
            if bar == 34:
                steps = steps[:3]
        else:
            steps = [(s, 0.5 if s % 1 == 0 else 0.25, 12 if s % 1 == 0.75 else 0) for s in np.arange(0, 4, 0.25) if s % 1 != 0.25]
        for s, length, octave in steps:
            bite = 1500 if bar >= 41 else 1100 if bar >= 21 else 700
            place(bass, at(bar, 1 + s), bass_note(low + octave, length, bite), 0.62)
    place(bass, at(65), bass_note(38, 6.0, 500), 0.7)

    # --- organ and choir
    bar_len = 4 * SPB
    for bar in range(1, 65):
        chord = chord_at((bar - 1) * 4)
        voicing = tones(chord, 53, 3)
        if bar <= 4:
            for m in (root(chord, 38), *voicing):
                place(keys, at(bar), organ(m, bar_len), 0.17)
            if bar >= 3:
                for m in tones(chord, 62, 2):
                    place(keys, at(bar), choir(m, bar_len), 0.2)
        elif bar in (19, 20) or 37 <= bar <= 40:
            for m in (root(chord, 38), *tones(chord, 57, 3)):
                place(keys, at(bar), organ(m, bar_len), 0.17)
                place(keys, at(bar), choir(m + 12 if m < 50 else m, bar_len), 0.17)
        elif bar == 63:
            for m in (*tones(chord, 50, 3), *tones(chord, 62, 3)):
                place(keys, at(bar), choir(m, bar_len, 0.1), 0.24)
                place(keys, at(bar), organ(m, bar_len), 0.1)
        elif bar == 64:
            pass
        else:
            level = 0.085 if bar < 41 else 0.075
            for m in voicing:
                place(keys, at(bar), organ(m, bar_len), level)
            if bar >= 41:
                for m in tones(chord, 65, 3):
                    place(keys, at(bar), choir(m, bar_len, 0.06), 0.1)
        # sixteenth-note arpeggio, like a gearbox turning over
        if 13 <= bar <= 16 or 21 <= bar <= 35 or 41 <= bar <= 62:
            ladder = tones(chord, 74, 4)
            shape = (0, 2, 1, 3, 2, 1, 3, 0) if bar < 41 else (0, 1, 2, 3, 2, 3, 1, 2)
            for step in range(16):
                if bar == 34 and step >= 8:
                    break
                m = ladder[shape[step % 8]]
                place(tune, at(bar, 1 + step / 4), pluck(m, 0.07, 2600), 0.13 + 0.04 * (step % 4 == 0), 0.5 * np.sin(step * 0.9))
    for m in (50, 57, 62, 66, 69, 74, 78):  # the D major ending
        place(keys, at(65), choir(m, 9 * SPB, 0.02), 0.2)
        place(keys, at(65), organ(m, 9 * SPB), 0.1)

    def melody(first_bar, bars, voice, gain, shift=0):
        for i, phrase in enumerate(bars):
            beat = 0.0
            for length, midi in phrase:
                pos = at(first_bar + i, 1 + beat)
                place(tune, pos, voice(midi + shift, int(length * SPB * 0.97)), gain)
                beat += length

    melody(1, [[(4, 69)], [(2, 69), (2, 74)], [(2, 70), (2, 74)], [(4, 73)]], organ, 0.2)
    melody(13, THEME_A[:3], lead, 0.16)
    melody(37, THEME_HYMN, organ, 0.34)
    melody(37, THEME_HYMN, lambda m, n: choir(m, n, 0.05), 0.2)
    melody(45, THEME_A, lead, 0.2, 3)
    melody(57, THEME_FINALE, lead, 0.3)
    melody(57, THEME_FINALE, lead, 0.16, 12)

    # --- the two players' stems, straight from the chart
    striker, warden = new_bus(), new_bus()
    for beat, role, lane, kind, length in notes:
        pos = beat * SPB
        chord = chord_at(beat)
        high, low = tones(chord, 60, 4), tones(chord, 45, 4)
        pan = (lane - 1.5) * 0.22
        if kind == "R":
            bus, span = (striker, 65) if role == "S" else (warden, 53), int(length * SPB)
            for m in tones(chord, bus[1], 3):
                place(bus[0], pos, choir(m, span, 0.03), 0.3)
                place(bus[0], pos, lead(m, span), 0.1)
        elif kind == "T":
            for m in (62, 66, 69, 74, 78, 81) if role == "S" else (38, 45, 50, 54, 57):
                place(striker if role == "S" else warden, pos, pluck(m, 1.2) if role == "S" else brass(m, 1.2), 0.3)
        elif role == "S":
            m = high[lane]
            if kind == "s":
                place(striker, pos, pluck(m), 0.55, pan)
            elif kind == "h":
                place(striker, pos, pluck(m, 0.34), 0.55)
                place(striker, pos, pluck(m - 12, 0.34), 0.5)
                place(striker, pos, pluck(m + 7 if (m + 7) % 12 in CHORDS[chord] else m + 12, 0.34), 0.3)
            elif kind == "f":
                for tone in (*high, high[0] + 12):
                    place(striker, pos, pluck(tone, 0.55), 0.32)
                place(striker, pos, crash(), 0.22)
            elif kind == "c":
                place(striker, pos, pluck(m + 12, 0.12, 7000), 0.5, pan)
            elif kind == "d":
                span = int(length * SPB)
                t = np.linspace(0, 1, span)
                gate = 0.55 + 0.45 * np.cos(2 * np.pi * np.arange(span) / (SPB / 4)) ** 3
                body = lead(m, span) + 0.7 * lead(m - 12, span) + 0.5 * lead(m + 12, span)
                place(striker, pos, body * gate * (0.65 + 0.5 * t), 0.75)
        else:
            m = low[lane]
            if kind == "b":
                place(warden, pos, brass(m), 0.55, pan)
                place(warden, pos, anvil(), 0.3, pan)
            elif kind == "p":
                place(warden, pos, brass(m, 0.3), 0.6)
                place(warden, pos, bell(tones(chord, 81, 1)[0]), 0.42)
                place(warden, pos, anvil(1.5), 0.4)
            elif kind == "r":
                place(warden, pos, brass(m, 0.12), 0.6, pan)
                place(warden, pos, anvil(0.7), 0.35, pan)
            elif kind == "t":
                place(warden, pos, brass(m + 12, 0.2), 0.6, pan)
                place(warden, pos, bell(tones(chord, 74, 1)[0], 0.25), 0.35, pan)
            elif kind == "c":
                place(warden, pos, brass(m, 0.16), 0.5, pan)
                place(warden, pos, anvil(1.2), 0.45, pan)
            elif kind == "g":
                span = int(length * SPB)
                growl = 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(span) / (SPB / 3))
                raw = saw(hz(m), span) + saw(hz(m) * 1.008, span, 0.3) + saw(hz(m) * 1.5, span, 0.6)
                place(warden, pos, fade(drive(lowpass(raw * 0.3, 900), 2.5) * growl, 0.004, 0.03), 0.5)

    # --- mix
    duck = np.ones(total)
    dip = 1.0 - 0.62 * np.exp(-axis(seconds(0.4)) / 0.11)
    for k in kicks:
        end = min(k + len(dip), total)
        duck[k:end] = np.minimum(duck[k:end], dip[: end - k])

    def echo(bus, beats=0.75, feedback=0.34, repeats=4):
        out, step = bus.copy(), int(beats * SPB)
        wet = highpass(lowpass(bus, 3200), 350)
        for i in range(1, repeats + 1):
            shift = step * i
            wet = wet[::-1]  # bounce left and right
            out[:, shift:] += wet[:, : total - shift] * feedback ** i * 1.3
        return out

    room, small = hall(2.2, 5200), hall(0.9, 7000)
    pumped = duck[None, :]
    with ThreadPoolExecutor() as pool:
        tune_job, striker_job = pool.submit(echo, tune), pool.submit(echo, striker, 0.75, 0.24, 3)
        tune, striker = tune_job.result(), striker_job.result()
        wet = [
            pool.submit(convolve, dry, ir)
            for dry, ir in (
                (keys * 0.55 + tune * 0.3 + drums * 0.03 + fx * 0.12, room),
                (striker, small), (striker, room), (warden, small), (warden, room),
            )
        ]
        backing_room, striker_small, striker_room, warden_small, warden_room = (job.result() for job in wet)

    # Balance. The two players' stems sit just under the band, loud enough to miss when they drop out.
    backing = (
        drive(drums * 0.72, 1.15)
        + bass * 0.44 * (0.3 + 0.7 * pumped)
        + keys * 1.5 * (0.3 + 0.7 * pumped)
        + tune * 1.7 * (0.4 + 0.6 * pumped)
        + fx * 0.75
        + backing_room * 1.1
    )
    striker = (striker + striker_small * 0.22 + striker_room * 0.1) * (0.6 + 0.4 * pumped) * 2.3
    warden = (warden + warden_small * 0.25 + warden_room * 0.08) * (0.75 + 0.25 * pumped) * 2.0

    def polish(bus, rumble, sparkle, corner=3200.0):
        """Final EQ in one pass: cut rumble below `rumble` Hz, lift the top end by a factor of `sparkle`."""
        def curve(f):
            low = 1.0 / np.sqrt(1.0 + (rumble / np.maximum(f, 1e-3)) ** 4)
            return low * (1.0 + (sparkle - 1.0) * f ** 2 / (f ** 2 + corner ** 2))
        return eq(bus, curve)

    names = ("backing", "striker", "warden")
    with ThreadPoolExecutor() as pool:
        polished = list(pool.map(polish, (backing, striker, warden), (32.0, 170.0, 75.0), (2.3, 1.9, 1.7)))
    gain = limiter_gain(sum(polished), loudness=0.27)
    gain[-seconds(1.5):] *= np.linspace(1, 0, seconds(1.5))
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor() as pool:
        jobs = [pool.submit(save_ogg, MUSIC_DIR / f"iron_cantor_{n}.ogg", x * gain) for n, x in zip(names, polished)]
        for job in jobs:
            job.result()
    print(f"music: {total / SR:.1f} s, {len(notes)} charted notes")


# ---------------------------------------------------------------- sound effects

def sfx_strike():
    n = seconds(0.15)
    t = axis(n)
    zap = sine(170 + 1500 * np.exp(-t / 0.012), n) * np.exp(-t / 0.035)
    return zap * 0.7 + highpass(noise(n), 2800) * np.exp(-t / 0.02) * 0.6


def sfx_strike_perfect():
    n = seconds(0.22)
    t = axis(n)
    return fit(sfx_strike(), n) + fit(bell(86, 0.1), n) * 0.35 + highpass(noise(n), 6000) * np.exp(-t / 0.05) * 0.2


def sfx_heavy():
    n = seconds(0.45)
    t = axis(n)
    thud = drive(sine(52 + 170 * np.exp(-t / 0.03), n) * np.exp(-t / 0.13), 2.5)
    return thud + bandpass(noise(n), 500, 6000) * np.exp(-t / 0.05) * 0.7


def sfx_breaker():
    n = seconds(1.5)
    t = axis(n)
    boom = drive(sine(32 + 160 * np.exp(-t / 0.05), n) * np.exp(-t / 0.4), 3.0)
    debris = bandpass(noise(n), 300, 7000) * (np.exp(-t / 0.09) + 0.25 * np.exp(-t / 0.5))
    shards = sum(sine(f, n, rng.uniform()) * np.exp(-t / 0.25) for f in (1733, 2411, 3307, 4639)) * 0.08
    return boom + debris * 0.8 + shards


def sfx_finisher():
    n = seconds(1.4)
    t = axis(n)
    slash = highpass(noise(n), 1500) * np.exp(-((t - 0.05) / 0.035) ** 2) * 0.9
    boom = drive(sine(41 + 210 * np.exp(-t / 0.035), n) * np.exp(-t / 0.3), 2.6)
    shine = sum(fit(bell(m, 0.5), n) for m in (74, 78, 81, 86)) * 0.2
    return boom + slash + shine


def sfx_block():
    n = seconds(0.22)
    t = axis(n)
    return fit(anvil(0.8), n) * 1.1 + drive(sine(95 + 90 * np.exp(-t / 0.015), n) * np.exp(-t / 0.05), 1.8) * 0.8


def sfx_parry():
    n = seconds(0.9)
    t = axis(n)
    ring = fit(bell(93, 0.32), n) + fit(bell(86, 0.4), n)
    return ring * 0.7 + fit(anvil(1.8), n) + highpass(noise(n), 5000) * np.exp(-t / 0.03) * 0.5


def sfx_window_open():
    n = seconds(1.0)
    out = np.zeros(n)
    for i, m in enumerate((74, 77, 81, 86, 89)):
        s = seconds(i * 0.038)
        note = bell(m, 0.28)[: n - s]
        out[s : s + len(note)] += note * 0.5
    t = axis(n)
    return out + highpass(noise(n), 6000) * np.exp(-((t - 0.15) / 0.12) ** 2) * 0.2


def sfx_window_up():
    n = seconds(0.7)
    out = np.zeros(n)
    for i, m in enumerate((81, 86, 93)):
        s = seconds(i * 0.03)
        note = bell(m, 0.2)[: n - s]
        out[s : s + len(note)] += note * 0.55
    return out


def sfx_collapse():
    n = seconds(0.7)
    t = axis(n)
    fall = saw(420 * np.exp(-t / 0.16) + 45, n) * np.exp(-t / 0.2)
    glass = sum(sine(f, n, rng.uniform()) * np.exp(-t / d) for f, d in ((2203, 0.1), (3121, 0.07), (4409, 0.05), (5903, 0.06)))
    return lowpass(fall, 1800) * 0.8 + glass * 0.2 + highpass(noise(n), 3000) * np.exp(-t / 0.05) * 0.6


def sfx_miss():
    n = seconds(0.16)
    t = axis(n)
    return lowpass(noise(n), 500) * np.exp(-t / 0.03) * 1.5 + sine(105 - 200 * t, n) * np.exp(-t / 0.05) * 0.7


def sfx_hurt():
    n = seconds(0.42)
    t = axis(n)
    return drive(saw(68 - 40 * t, n) * np.exp(-t / 0.12) + lowpass(noise(n), 1800) * np.exp(-t / 0.07), 3.0)


def sfx_jam():
    n = seconds(0.5)
    t = axis(n)
    crackle = noise(n) * (rng.uniform(0, 1, n) > 0.985)
    buzz = np.sign(sine(110, n)) * np.sign(sine(27, n))
    return (highpass(np.convolve(crackle, np.exp(-axis(200) / 0.0008), "same"), 1500) * 2.2 + lowpass(buzz, 2400) * 0.35) * np.exp(-t / 0.22)


def sfx_redirect():
    n = seconds(0.4)
    t = axis(n)
    return saw(180 * 2 ** (t * 7), n) * np.exp(-t / 0.1) * 0.5 + fit(bell(86, 0.15), n) * 0.5


def sfx_cover():
    n = seconds(0.4)
    t = axis(n)
    return sine(210 + 260 * (1 - np.exp(-t / 0.05)), n) * np.exp(-t / 0.1) * 0.8 + bandpass(noise(n), 700, 3000) * np.exp(-t / 0.05) * 0.4


def sfx_twin():
    n = seconds(0.2)
    t = axis(n)
    arc = highpass(noise(n) * (rng.uniform(0, 1, n) > 0.8), 3500) * np.exp(-t / 0.03)
    return arc * 0.9 + sine(2349, n) * np.exp(-t / 0.05) * 0.3


def sfx_count():
    n = seconds(0.12)
    t = axis(n)
    return sine(1174.7, n) * np.exp(-t / 0.025) + sine(587.3, n) * np.exp(-t / 0.03) * 0.6


def sfx_swap():
    n = seconds(0.7)
    t = axis(n)
    whoosh = bandpass(noise(n), 400, 6000) * np.exp(-((t - 0.1) / 0.08) ** 2)
    clamp = np.zeros(n)
    s = seconds(0.12)
    hit = drive(sine(60 + 120 * np.exp(-axis(n - s) / 0.02), n - s) * np.exp(-axis(n - s) / 0.12), 2.2)
    clamp[s:] = hit
    note = anvil(0.9)
    clamp[s : s + len(note)] += note[: n - s] * 0.7
    return whoosh * 1.2 + clamp


def sfx_warning():
    n = seconds(0.55)
    out = np.zeros(n)
    for i, m in enumerate((81, 86)):
        s = seconds(i * 0.12)
        note = bell(m, 0.2)[: n - s]
        out[s : s + len(note)] += note
    return out


def sfx_siren():
    """Two beats long: it runs exactly from the warning to the swap."""
    n = 2 * SPB
    t = axis(n)
    tone = np.where((t * BPM / 60 * 4).astype(int) % 2 == 0, 740.0, 554.4)
    voice = saw(tone, n) + np.sign(sine(tone * 0.5, n)) * 0.5
    return drive(lowpass(voice, 3200) * 0.6, 2.0) * np.linspace(0.6, 1.0, n)


def sfx_resonance():
    n = seconds(1.6)
    t = axis(n)
    chord = sum(fit(bell(m, 0.7), n) for m in (62, 69, 74, 78, 81, 86)) * 0.28
    return chord + highpass(noise(n), 5000) * np.exp(-((t - 0.1) / 0.15) ** 2) * 0.25


def sfx_resonance_break():
    n = seconds(0.6)
    t = axis(n)
    return (saw(293 * (1 - 0.4 * t), n) + saw(311 * (1 - 0.5 * t), n)) * np.exp(-t / 0.16) * 0.5


def sfx_charge_full():
    n = seconds(0.8)
    t = axis(n)
    rise = saw(110 * 2 ** (np.clip(t / 0.4, 0, 1) * 2), n) * np.clip(t / 0.35, 0, 1) * np.exp(-np.clip(t - 0.4, 0, None) / 0.12)
    return lowpass(rise, 3500) * 0.7 + fit(bell(86, 0.15), n, 0.4) * 0.4


def sfx_stagger():
    n = seconds(1.3)
    t = axis(n)
    return drive(lowpass(saw(130 * np.exp(-t / 0.5) + 22, n), 1500) * np.exp(-t / 0.6), 2.2) * 0.8


def sfx_roar():
    n = seconds(1.8)
    t = axis(n)
    f = 58 + 26 * np.sin(np.pi * np.clip(t / 1.5, 0, 1))
    voice = saw(f, n) + saw(f * 1.013, n, 0.4) + saw(f * 1.49, n, 0.2)
    throat = bandpass(voice + noise(n) * 0.5, 160, 1900)
    return drive(throat * (0.7 + 0.3 * np.sin(2 * np.pi * 27 * t)), 2.6) * np.sin(np.pi * np.clip(t / 1.8, 0, 1)) ** 0.6


def sfx_core():
    n = seconds(1.0)
    t = axis(n)
    pulse = sine(880, n) * (np.sin(2 * np.pi * 7 * t) > 0) * np.exp(-t / 0.4)
    return pulse * 0.5 + fit(heartbeat(), n)


def sfx_boss_die():
    n = seconds(4.0)
    t = axis(n)
    out = sine(24 + 120 * np.exp(-t / 0.08), n) * np.exp(-t / 1.0) * 1.2
    out = out + lowpass(noise(n), 2500) * np.exp(-t / 0.8) * 0.9
    for _ in range(14):
        s = seconds(rng.uniform(0.1, 2.4))
        m = n - s
        out[s:] += bandpass(noise(m), 200, 5000) * np.exp(-axis(m) / rng.uniform(0.04, 0.16)) * rng.uniform(0.3, 0.7)
    return drive(out, 2.2)


def sfx_severed():
    n = seconds(1.6)
    t = axis(n)
    return drive(saw(220 * np.exp(-t / 0.45) + 20, n) * np.exp(-t / 0.6), 1.8) * 0.8 + fit(sfx_jam(), n)


def sfx_link_call():
    n = seconds(0.35)
    out = np.zeros(n)
    for i in range(2):
        s = seconds(i * 0.09)
        note = bell(83 + i * 5, 0.1)[: n - s]
        out[s : s + len(note)] += note
    return out


def sfx_wrong():
    n = seconds(0.12)
    t = axis(n)
    return np.sign(sine(147, n)) * np.exp(-t / 0.04) * 0.6


def sfx_ui_move():
    n = seconds(0.06)
    return sine(1320, n) * np.exp(-axis(n) / 0.012)


def sfx_ui_ok():
    n = seconds(0.4)
    return fit(bell(81, 0.12), n) + fit(bell(86, 0.14), n, 0.06)


def render_sfx():
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    makers = {name[4:]: fn for name, fn in globals().items() if name.startswith("sfx_")}
    for name, make in makers.items():
        audio = np.asarray(make(), dtype=np.float64)
        audio = fade(audio, 0.0005, 0.012)
        save_wav(SFX_DIR / f"{name}.wav", audio * (0.9 / np.max(np.abs(audio))))
    print(f"sfx: {len(makers)} files")


# ---------------------------------------------------------------- calibration

def render_calibration(bpm=100, beats=48):
    """The beat for the calibration screen. The hats between the beats matter: people tap early
    to a bare metronome, but much closer to the beat when something fills the gaps."""
    spb = SR * 60 // bpm
    bus = np.zeros((2, spb * beats))
    for beat in range(beats):
        place(bus, beat * spb, kick(), 0.75)
        place(bus, beat * spb, fade(sfx_count(), 0.0005, 0.012), 0.45)
        place(bus, (beat + 0.5) * spb, hat(0.02), 0.22, 0.15)
        for quarter in (0.25, 0.75):
            place(bus, (beat + quarter) * spb, hat(0.012), 0.10, -0.15)
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    save_ogg(MUSIC_DIR / "calibration.ogg", bus * (0.7 / np.max(np.abs(bus))))
    print("calibration: 1 file")


# ---------------------------------------------------------------- files

def save_wav(path, audio):
    channels = 1 if audio.ndim == 1 else audio.shape[0]
    pcm = (np.clip(audio, -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as f:
        f.setnchannels(channels)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes() if channels == 1 else pcm.T.tobytes())


def save_ogg(path, audio):
    with tempfile.TemporaryDirectory() as folder:
        raw = Path(folder) / "stem.wav"
        save_wav(raw, audio)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1", str(path)],
            check=True,
        )


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("all", "music"):
        render_music()
    if what in ("all", "sfx"):
        render_sfx()
    if what in ("all", "calibration"):
        render_calibration()
