"""Janus: "Two-Faced". Drum and bass at 175 BPM. The Warden is the kick drum, the Striker is the snare.

The machine has two faces, and so has the song. The second one is the first in a mirror: every note is
turned upside down around the middle of D and A, chords and melody alike. That makes D minor into D major
and Bb into F# minor. The last chord is D and A alone, because that is its own reflection.
"""
import numpy as np

from score import Score, chord, root, tones
from stems import Voices, mix
from synth import *

BARS = 98
MIRROR = 155                                  # MIDI note + reflected note. D5 becomes A5, and A5 becomes D5
SWAPS = (45, 51, 65, 69, 73, 77, 83, 89)       # bars where the beat stumbles, because roles swap
OPEN = (2, 9)                                 # D and A: neither minor nor major

FACE = "Dm Dm Bb Bb Gm Gm A A".split()
OTHER = "D D F#m F#m A A Gm Gm".split()
CHORDS = [chord(name) for name in (
    "Dm Dm Bb A Dm Bb Gm A".split() + FACE * 2 + "Dm Dm Eb Eb Dm Dm Eb A".split() + "Dm D Bb F#m Gm A A A".split()
    + OTHER * 2 + FACE + "Dm Dm D D Gm Gm A A".split() + FACE + OTHER + "Dm D Gm A".split())] + [OPEN] * 6

# One list per bar: (length in beats, MIDI note).
THEME = [
    [(1.5, 74), (1.5, 77), (1, 81)], [(2, 81), (1, 79), (1, 77)], [(1.5, 77), (1.5, 74), (1, 70)], [(3, 74), (1, 76)],
    [(1.5, 74), (1.5, 79), (1, 82)], [(2, 81), (2, 79)], [(1.5, 76), (1.5, 73), (1, 76)], [(3, 81), (1, 73)],
]
REFLECTION = [[(length, MIRROR - midi) for length, midi in bar] for bar in THEME]


class DrumKit(Voices):
    """Only together are the players the beat: the backing track has quieter drums of its own."""
    STRIKER_LOW = 62
    WARDEN_LOW = 43

    def strike(self, m, span, role):
        self.add(crack(), 0.36, self.pan * 0.5)
        self.add(pluck(m, 0.13, 6000), 0.50, self.pan)

    def heavy(self, m, span, role):
        super().heavy(m, span, role)
        self.add(crack(), 0.5)

    def finisher(self, m, span, role):
        super().finisher(m, span, role)
        self.add(crack(), 0.45)

    def block(self, m, span, role):
        self.add(kick(), 0.42)
        self.add(brass(m, 0.16), 0.56, self.pan)
        self.add(anvil(0.8), 0.24, self.pan)

    def brace(self, m, span, role):
        self.add(reese(m - 12, span, 2 * round(span / self.song.spb), 2600), 0.42)
        self.add(brass(m, 0.3), 0.4)


def render():
    song = Score("janus", 175, CHORDS)
    assert len(CHORDS) == BARS == song.bars, (len(CHORDS), song.bars)
    at, SPB, bar_len = song.at, song.spb, 4 * song.spb
    drums, bass, keys, tune, fx = (song.bus() for _ in range(5))
    kicks = []

    def hit_kick(pos, gain=1.0):
        place(drums, pos, kick(), 0.8 * gain)
        kicks.append(int(pos))

    # --- drums, in sixteenth notes
    for bar in range(1, BARS + 1):
        for step in range(16):
            pos = at(bar, 1 + step / 4)
            fast = 9 <= bar <= 24 or 41 <= bar <= 56 or 65 <= bar <= 92
            if bar <= 8:
                if bar >= 3 and step % 4 == 0:
                    place(drums, pos, hat(0.018), 0.10 + 0.03 * bar, 0.3)
                if bar >= 5 and step == 0:
                    hit_kick(pos, 0.9)
                if bar >= 5 and step == 8:
                    place(drums, pos, snare(), 0.5)
                if bar == 8 and step >= 8:
                    place(drums, pos, snare(), 0.14 + 0.05 * (step - 8))
            elif fast:
                late = bar >= 73
                if bar in SWAPS and 1 <= step <= 5:   # it loses its footing for a moment
                    continue
                if step in (0, 10) or (bar % 4 == 0 and step == 14) or (late and step == 6 and bar % 2 == 0):
                    hit_kick(pos, 1.0 if step == 0 else 0.85)
                if step in (4, 12):
                    place(drums, pos, crack(), 0.55)
                    place(drums, pos, snare(), 0.30)
                if step in (7, 9, 15):
                    place(drums, pos, crack(), 0.13 if step != 15 else 0.18, -0.2)
                if step % 2 == 0:
                    place(drums, pos, hat(0.05 if step % 4 == 2 else 0.02), 0.34 if step % 4 == 2 else 0.22, 0.25)
                elif late or bar >= 49:
                    place(drums, pos, hat(0.014), 0.14, -0.3)
                if late and step % 4 == 0:
                    place(drums, pos, tambourine(), 0.26, -0.35)
                if bar in (16, 24, 44, 50, 56, 68, 72, 76, 82, 88) and step >= 12:
                    place(drums, pos, snare(), 0.18 + 0.07 * (step - 12))
            elif bar <= 32:   # half time: the same speed, half the beat
                if step in (0, 6):
                    hit_kick(pos, 1.05 if step == 0 else 0.7)
                if step == 8:
                    place(drums, pos, snare(), 0.85)
                    place(drums, pos, crack(), 0.45)
                if step % 4 == 2 or (bar % 2 == 0 and step >= 13):
                    place(drums, pos, hat(0.03), 0.28, 0.3)
                if bar == 32 and step >= 8:
                    place(drums, pos, snare(), 0.12 + 0.05 * (step - 8))
            elif bar <= 40:   # it won't say which beat it is
                if step in (0, 6, 12) if bar % 2 else step in (0, 10):
                    hit_kick(pos, 0.9)
                if step in (4, 12):
                    place(drums, pos, crack(), 0.42)
                if step % 2 == 0 or bar >= 37:
                    place(drums, pos, hat(0.018), 0.20 + 0.015 * (bar - 32), 0.35 if step % 4 else -0.35)
                if bar == 40:
                    place(drums, pos, snare(), 0.10 + 0.035 * step)
            elif bar <= 64:   # hardly breathing
                if step in (0, 2):
                    place(drums, pos, heartbeat(), 0.85 if step == 0 else 0.5)
                if step % 4 == 0:
                    place(drums, pos, hat(0.018), 0.16 if bar < 61 else 0.24, 0.3)
                if bar == 64 and step % 2 == 0:
                    place(drums, pos, snare(), 0.10 + 0.03 * step)
            elif bar <= 94:
                if step in (0, 2):
                    place(drums, pos, heartbeat(), 0.8)
            elif bar == 95 and step == 0:
                hit_kick(pos, 1.1)

    # --- section markers
    for bar in (9, 17, 25, 41, 49, 65, 73, 81, 89, 95):
        place(fx, at(bar), crash(), 0.42)
    for bar in (25, 36, 39, 57) + SWAPS:
        place(fx, at(bar), sub_drop(3 * SPB), 0.5)
        place(fx, at(bar), crash(), 0.25)
    for bar, beats in ((9, 12), (17, 4), (25, 4), (41, 12), (57, 4), (65, 12), (73, 6), (81, 4), (89, 4), (95, 8)):
        place(fx, at(bar) - beats * SPB, riser(beats * SPB), 0.42)
    place(fx, at(95), sub_drop(4 * SPB), 0.6)

    # --- bass, pads and the machine's thoughts
    for bar in range(1, 95):
        c = CHORDS[bar - 1]
        low = root(c, 31)
        if bar <= 8:
            place(bass, at(bar), reese(low, bar_len, 1, 500 + 60 * bar), 0.34)
        elif 25 <= bar <= 32:
            for start, length, wobble, octave in ((0, 1.5, 3, 0), (1.5, 1.5, 3, 0), (3, 1, 4, 12 if bar % 2 == 0 else 0)):
                place(bass, at(bar, 1 + start), reese(low + octave, length * SPB, wobble, 2400), 0.66)
        elif 33 <= bar <= 40:
            for start in (0, 1.5, 3):
                place(bass, at(bar, 1 + start), bass_note(low, 0.5 * SPB, 700 + 60 * (bar - 33)), 0.55)
        elif 57 <= bar <= 64 or bar >= 93:
            place(bass, at(bar), heartbeat(), 0.2)
        elif bar in SWAPS:
            place(bass, at(bar), reese(low, 0.9 * SPB, 1, 900), 0.6)
            place(bass, at(bar, 2.5), reese(low, 2.4 * SPB, 5, 1900), 0.6)
        elif bar % 2:
            for start, length, wobble in ((0, 1.4, 2), (1.5, 0.9, 1), (2.5, 1.4, 3)):
                place(bass, at(bar, 1 + start), reese(low, length * SPB, wobble, 1700 if bar < 73 else 2300), 0.6)
        else:
            up = tones(c, low + 5, 1)[0]
            for note, start, length, wobble in ((low, 0, 2.4, 5), (low + 12, 2.5, 0.45, 1), (low, 3, 0.45, 1), (up, 3.5, 0.45, 1)):
                place(bass, at(bar, 1 + start), reese(note, length * SPB, wobble, 1700 if bar < 73 else 2300), 0.6)
        quiet = 57 <= bar <= 64
        for m in tones(c, 57, 3):
            place(keys, at(bar), choir(m, bar_len, 0.12), 0.17 if quiet or bar <= 8 else 0.09 if bar < 73 else 0.12)
            if not quiet and 9 <= bar <= 92:
                place(keys, at(bar), organ(m, bar_len), 0.05)
        if 33 <= bar <= 40:
            for m in tones(c, 62, 3):
                for start in (0, 1.5, 3):
                    place(keys, at(bar, 1 + start), pluck(m, 0.12, 1800 + 350 * (bar - 33)), 0.12)
        if 9 <= bar <= 24 or 41 <= bar <= 56 or 65 <= bar <= 92 or quiet:
            ladder = tones(c, 74, 5)
            climb = (0, 2, 1, 3, 2, 4, 3, 1) if CHORDS[bar - 1][0] not in (6, 9) and bar % 16 < 9 else (4, 2, 3, 1, 2, 0, 1, 3)
            for i in range(8 if quiet else 16):
                if quiet:
                    place(tune, at(bar, 1 + i / 2), music_box(ladder[climb[i]], 0.9), 0.20, 0.4 * np.sin(i * 1.3))
                elif not (bar in SWAPS and 1 <= i <= 5):
                    place(tune, at(bar, 1 + i / 4), pluck(ladder[climb[i % 8]], 0.05, 3000), 0.075 + 0.035 * (i % 4 == 0), 0.5 * np.sin(i * 0.9))

    # --- the tune and its reflection
    def melody(first_bar, phrases, voice, gain, shift=0):
        for i, phrase in enumerate(phrases):
            beat = 0.0
            for length, midi in phrase:
                place(tune, at(first_bar + i, 1 + beat), voice(midi + shift, int(length * SPB * 0.95)), gain)
                beat += length

    box = lambda m, n: music_box(m, min(1.4, n / SR * 1.6))
    soft = lambda m, n: choir(m, n, 0.03)
    melody(5, THEME[:2] + THEME[4:5] + THEME[6:7], lead, 0.10, -12)
    melody(9, THEME, lead, 0.24)
    melody(17, THEME, lead, 0.24)
    melody(17, THEME, lead, 0.13, -12)
    melody(27, [THEME[0], THEME[1]], lead, 0.16, -12)
    melody(41, REFLECTION * 2, calliope, 0.30)     # the other face sings softly, and it is happy
    melody(49, REFLECTION, lead, 0.15)
    melody(57, THEME, box, 0.36)
    melody(57, THEME, soft, 0.14)
    melody(65, THEME[:2], lead, 0.26)
    melody(67, REFLECTION[:2], calliope, 0.34)
    melody(69, THEME[4:6], lead, 0.26)
    melody(71, REFLECTION[4:6], calliope, 0.34)
    melody(73, THEME, lead, 0.26)
    melody(73, THEME, calliope, 0.16, 12)
    melody(81, REFLECTION, calliope, 0.30)
    melody(81, REFLECTION, lead, 0.20)
    for bar, phrase in zip((89, 90, 91, 92), (THEME[0], REFLECTION[0], THEME[4], REFLECTION[4])):
        melody(bar, [phrase], lead, 0.26)
        melody(bar, [phrase], calliope, 0.22)
    for m in tones(OPEN, 38, 8):
        place(keys, at(95), choir(m, 12 * SPB, 0.02), 0.2)
        place(keys, at(95), organ(m, 12 * SPB), 0.1)
        place(tune, at(95), music_box(m + 24, 2.2), 0.16)

    striker, warden = DrumKit(song).perform()
    mix(song, drums, bass, keys, tune, fx, striker, warden, kicks, bass_level=0.42, tune_level=1.6)
