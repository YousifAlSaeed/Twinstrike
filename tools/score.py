"""What every arrangement needs: the notes of its chart, where the bars are, its chords, and the final mix."""
import hashlib
import json
import re
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np

from synth import SR, axis, eq, highpass, lowpass, save_ogg, seconds

ROOT = Path(__file__).resolve().parent.parent
MUSIC_DIR = ROOT / "audio" / "music"

TOKEN = re.compile(r"^([1-4])([a-zA-Z])(?:>([1-4]))?(?::([0-9.]+))?$")
NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
SHAPES = {"": (0, 4, 7), "m": (0, 3, 7), "dim": (0, 3, 6), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "sus": (0, 5, 7)}


@lru_cache(None)
def chord(name, up=0):
    """"F#m" becomes its pitch classes, root first. `up` moves it by semitones."""
    accidental = (name[1:2] == "#") - (name[1:2] == "b")
    return tuple((NOTE_NAMES[name[0]] + accidental + up + step) % 12 for step in SHAPES[name[1:].lstrip("#b")])


def tones(chord, low, count):
    """The first `count` chord tones at or above a MIDI note, going up."""
    found, m = [], low
    while len(found) < count:
        if m % 12 in chord:
            found.append(m)
        m += 1
    return found


def root(chord, low):
    m = low
    while m % 12 != chord[0]:
        m += 1
    return m


class Score:
    """One song. Positions are in samples. Bars and beats count from 1, like in the chart."""

    def __init__(self, song, bpm, progression):
        """`progression` has one chord per bar: names, or the pitch classes chord() returns."""
        self.id = song
        self.data = json.loads((ROOT / "songs" / f"{song}.json").read_text(encoding="utf-8"))
        assert self.data["bpm"] == bpm, "BPM in the arrangement and in the chart must match"
        assert SR * 60 % bpm == 0, "a beat must be a whole number of samples, or the music drifts"
        self.spb = SR * 60 // bpm
        self.beats_per_bar = self.data.get("beats_per_bar", 4)
        self.bars = self.data["bars"]
        self.total = self.bars * self.beats_per_bar * self.spb
        self.progression = [chord(c) if isinstance(c, str) else c for c in progression]
        self.notes = self._read_notes()

    def at(self, bar, beat=1.0):
        return ((bar - 1) * self.beats_per_bar + beat - 1.0) * self.spb

    def bus(self):
        return np.zeros((2, self.total))

    def chord_at(self, beat):
        return self.progression[min(int(beat // self.beats_per_bar), len(self.progression) - 1)]

    def _read_notes(self):
        """(beat, role, lane 0-3, kind letter, length in beats). Mirrors src/core/chart.gd."""
        found = []
        for row in self.data["track"]:
            start = (row["bar"] - 1) * self.beats_per_bar
            for role in "SW":
                cells = row.get(role, "").split()
                for i, cell in enumerate(cells):
                    if cell == ".":
                        continue
                    beat = start + i * self.beats_per_bar / len(cells)
                    for token in cell.split("+"):
                        lane, kind, throw, length = TOKEN.match(token).groups()
                        found.append((beat, role, int(lane) - 1, kind, float(length or 0)))
                        if throw:
                            found.append((beat + 0.5, role, int(throw) - 1, "t", 0.0))
        return found

    # --- mixing

    def ducking(self, kicks, depth=0.62, recovery=0.11):
        """A volume curve that dips on every kick drum, so the whole band breathes with it."""
        duck = np.ones(self.total)
        dip = 1.0 - depth * np.exp(-axis(seconds(0.4)) / recovery)
        for k in kicks:
            end = min(k + len(dip), self.total)
            duck[k:end] = np.minimum(duck[k:end], dip[: end - k])
        return duck

    def echo(self, bus, beats=0.75, feedback=0.34, repeats=4):
        out, step = bus.copy(), int(beats * self.spb)
        wet = highpass(lowpass(bus, 3200), 350)
        for i in range(1, repeats + 1):
            shift = step * i
            wet = wet[::-1]  # bounce left and right
            out[:, shift:] += wet[:, : self.total - shift] * feedback ** i * 1.3
        return out

    def save(self, backing, striker, warden, loudness=0.27):
        """Final EQ and limiting, then the three files the game plays together."""
        names = ("backing", "striker", "warden")
        with ThreadPoolExecutor() as pool:
            polished = list(pool.map(polish, (backing, striker, warden), (32.0, 170.0, 75.0), (2.3, 1.9, 1.7)))
        gain = limiter_gain(sum(polished), loudness)
        gain[-seconds(1.5):] *= np.linspace(1, 0, seconds(1.5))
        MUSIC_DIR.mkdir(parents=True, exist_ok=True)
        with ThreadPoolExecutor() as pool:
            jobs = [pool.submit(save_ogg, MUSIC_DIR / f"{self.id}_{n}.ogg", x * gain) for n, x in zip(names, polished)]
            for job in jobs:
                job.result()
        self._sign()
        print(f"{self.id}: {self.total / SR:.1f} s, {len(self.notes)} charted notes")

    def _sign(self):
        """Remembers which notes this music was made from. The chart tests compare it, so nobody forgets to render again."""
        d, path = self.data, MUSIC_DIR / "rendered_from.json"
        text = f"{round(d['bpm'] * 1000)}|{self.beats_per_bar}|{self.bars}\n" + "".join(f"{row['bar']}|{row.get('S', '')}|{row.get('W', '')}\n" for row in d["track"])
        signs = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        signs[self.id] = hashlib.md5(text.encode()).hexdigest()
        path.write_text(json.dumps(signs, indent="\t", sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def polish(bus, rumble, sparkle, corner=3200.0):
    """Final EQ in one pass: cut rumble below `rumble` Hz, lift the top end by a factor of `sparkle`."""
    def curve(f):
        low = 1.0 / np.sqrt(1.0 + (rumble / np.maximum(f, 1e-3)) ** 4)
        return low * (1.0 + (sparkle - 1.0) * f ** 2 / (f ** 2 + corner ** 2))
    return eq(bus, curve)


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
