"""The instruments: everything that turns numbers into sound. Used by the songs and by the sound effects."""
import subprocess
import tempfile
import wave
from functools import lru_cache
from pathlib import Path

import numpy as np

SR = 44100

rng = np.random.default_rng(0)


def restart(seed):
    """Call this before each song. The same seed always gives exactly the same files."""
    global rng
    rng = np.random.default_rng(seed)
    for thing in list(globals().values()):
        if hasattr(thing, "cache_clear"):
            thing.cache_clear()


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
def bass_note(midi, length_samples, bite):
    n = int(length_samples * 0.94)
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


def riser(length_samples, low=300, high=9000):
    n = int(length_samples)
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


def sub_drop(length_samples):
    n = int(length_samples)
    t = axis(n)
    return fade(drive(sine(28 + 75 * np.exp(-t / 0.22), n) * np.exp(-t / 0.55), 1.6), 0.002, 0.1)


# --- the fairground

@lru_cache(None)
def calliope(midi, length_samples):
    """A steam whistle organ: nearly a sine, full of breath, and never quite in tune."""
    n = int(length_samples)
    t = axis(n)
    out = []
    for side in (-1, 1):
        drift = 1.0 + 0.005 * np.sin(2 * np.pi * (6.1 + 0.5 * side) * t + midi) + 0.003 * side - 0.025 * np.exp(-t / 0.025)
        tone = sum(level * sine(hz(midi) * h * drift, n, rng.uniform()) for h, level in ((1, 1.0), (2, 0.42), (3, 0.24), (5, 0.07)))
        breath = bandpass(noise(n), hz(midi) * 0.8, min(hz(midi) * 3.0, 9000)) * (0.10 + 0.6 * np.exp(-t / 0.025))
        out.append(tone * 0.6 + breath)
    return fade(np.array(out) * 0.4, 0.012, 0.05)


@lru_cache(None)
def music_box(midi, length=0.9):
    """A plucked steel tooth: one clear tone and a few high ones that die at once."""
    n = seconds(length * 1.6)
    t = axis(n)
    out = highpass(noise(n), 4000) * np.exp(-t / 0.002) * 0.2
    for ratio, level, decay in ((1, 1.0, length * 0.45), (2, 0.25, length * 0.25), (5.4, 0.3, 0.05), (8.9, 0.14, 0.02)):
        if hz(midi) * ratio < 16000:
            out += level * sine(hz(midi) * ratio, n) * np.exp(-t / decay)
    return fade(out * 0.5, 0.0005, 0.1)


@lru_cache(None)
def tuba(midi, length_samples):
    """The "oom"."""
    n = int(length_samples)
    t = axis(n)
    raw = saw(hz(midi) * (1.0 - 0.03 * np.exp(-t / 0.02)), n) + 0.6 * saw(hz(midi) * 1.004, n, 0.3)
    body = lowpass(raw * 0.4, 620) + 0.5 * sine(hz(midi), n)
    return fade(drive(body * np.exp(-t / (n / SR * 0.6)), 1.6), 0.010, 0.05)


@lru_cache(None)
def accordion(midi, length_samples):
    """The "pah": two reeds a hair apart, so the note trembles."""
    n = int(length_samples)
    out = []
    for side in (-1, 1):
        raw = saw(hz(midi) * (1.0 + 0.0035 * side), n, rng.uniform()) + 0.8 * saw(hz(midi) * 0.9955, n, rng.uniform()) + 0.4 * saw(hz(midi + 12), n, rng.uniform())
        out.append(bandpass(raw, 250, 3400))
    return fade(np.array(out) * 0.25, 0.008, 0.04)


@lru_cache(None)
def tambourine(length=0.07):
    n = seconds(length * 5)
    t = axis(n)
    jingles = sum(sine(f, n, rng.uniform()) for f in (5210, 6890, 8340, 9770, 11200)) * 0.09
    second = 0.6 * np.exp(-((t - 0.03) / 0.007) ** 2)
    return fade((highpass(noise(n), 6000) * 0.5 + jingles) * (np.exp(-t / length) + second), 0.001, 0.02)


@lru_cache(None)
def ratchet(bright=1.0):
    """One tooth of a winding mechanism."""
    n = seconds(0.06)
    t = axis(n)
    click = bandpass(noise(n), 1400 * bright, 5200 * bright) * np.exp(-t / 0.006)
    return fade(click + 0.5 * sine(2100 * bright, n) * np.exp(-t / 0.008), 0.0003, 0.01)


# --- drum and bass

@lru_cache(None)
def crack():
    """A short, bright snare that cuts through a fast beat."""
    n = seconds(0.2)
    t = axis(n)
    tone = sine(205 + 90 * np.exp(-t / 0.008), n) * np.exp(-t / 0.045)
    hiss = bandpass(noise(n), 1800, 11000) * (np.exp(-t / 0.05) + 0.5 * np.exp(-t / 0.008))
    return fade(drive(tone * 0.9 + hiss * 0.8, 2.0), 0.0004, 0.03)


@lru_cache(None)
def reese(midi, length_samples, wobble, bite):
    """Three saws that drift against each other. The filter opens and closes `wobble` times."""
    n = int(length_samples)
    raw = sum(saw(hz(midi) * drift, n, phase) for drift, phase in ((0.991, 0.0), (1.0, 0.31), (1.0095, 0.62))) * 0.4
    move = (0.5 - 0.5 * np.cos(2 * np.pi * wobble * np.arange(n) / n)) ** 1.5
    dark, open_ = lowpass(raw, 170), lowpass(raw, bite)
    growl = drive((dark * (1.0 - move) + open_ * move) * 1.6, 2.6)
    return fade(growl * 0.7 + 0.8 * sine(hz(midi) if midi < 41 else hz(midi) / 2, n), 0.004, 0.03)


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
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1",
             "-fflags", "+bitexact", "-flags:a", "+bitexact", str(path)],
            check=True,
        )
