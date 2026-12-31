#!/usr/bin/env python3
"""Renders every sound in TwinStrike from code: the music of each level and all sound effects.

    python tools/render_audio.py                everything
    python tools/render_audio.py iron_cantor    one song (the name of its chart)
    python tools/render_audio.py music          every song
    python tools/render_audio.py sfx            just the effects
    python tools/render_audio.py calibration    just the beat of the calibration screen

Needs Python 3.10+, numpy, and ffmpeg on PATH (for Ogg Vorbis).

Each song is one file in tools/songs/. Its striker and warden stems are generated from the chart,
so they always play exactly the notes the players press. Change the chart, run this again, and the
music follows. The game mutes a stem when that role misses, so each player can hear their own part.
"""
import importlib
import sys

import synth
from score import MUSIC_DIR, ROOT
from synth import *

SFX_DIR = ROOT / "audio" / "sfx"
SONGS = ("iron_cantor", "merry_ruin", "janus")
SIREN_BPM = 126   # the alarm of an emergency swap pulses at the speed of Iron Cantor
SPB = SR * 60 // SIREN_BPM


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
    tone = np.where((t * SIREN_BPM / 60 * 4).astype(int) % 2 == 0, 740.0, 554.4)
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


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for name in SONGS:
        if what in ("all", "music", name):
            synth.restart(126)
            importlib.import_module(f"songs.{name}").render()
    if what in ("all", "sfx"):
        synth.restart(126)
        render_sfx()
    if what in ("all", "calibration"):
        synth.restart(126)
        render_calibration()
    if what not in ("all", "music", "sfx", "calibration", *SONGS):
        sys.exit(f"I don't know '{what}'. Try: all, music, sfx, calibration, {', '.join(SONGS)}")
