"""Merry Ruin: "Waltz for Two". A fairground organ that winds itself up, a semitone higher whenever the
ride turns faster. 150 BPM in 3/4, from A minor up to D minor. The Warden plays the "oom", the Striker the "pah-pah"."""
import numpy as np

from score import Score, chord, root, tones
from stems import Voices, mix
from synth import *

BARS = 108
KEYS = ((1, 0), (23, 1), (51, 2), (75, 3), (79, 4), (83, 5))   # (first bar, semitones above A minor)
TURNS = (23, 39, 51, 59, 67, 71, 75, 79, 83, 87, 97)           # the bars where roles swap

WALTZ = "Am Am Dm Am E E Am E  Am Am Dm Dm Am E Am E".split()
DRIVE = "Am F C G Dm Am E E".split()
NAMES = ("Am Am Dm Am E E".split() + WALTZ + WALTZ + "F F C C Dm Dm Am Am F G E E".split() + DRIVE * 3
         + "Am F Dm E".split() * 3 + WALTZ[:14] + "F E  Am E  A A A A".split())

# One list per bar: (length in beats, MIDI note), written in A minor.
THEME = [
    [(1, 76), (1, 75), (1, 76)], [(2, 81), (1, 76)], [(1, 77), (1, 76), (1, 77)], [(2, 84), (1, 81)],
    [(1, 83), (1, 81), (1, 80)], [(2, 76), (1, 74)], [(1, 72), (1, 71), (1, 69)], [(2, 68), (1, 71)],
    [(1, 76), (1, 75), (1, 76)], [(2, 81), (1, 84)], [(1, 86), (1, 84), (1, 81)], [(3, 77)],
    [(1, 76), (1, 74), (1, 72)], [(1, 71), (1, 68), (1, 71)], [(3, 69)], [(1, 68), (1, 71), (1, 74)],
]
CHASE = [
    [(1.5, 76), (0.5, 74), (1, 72)], [(2, 69), (1, 72)], [(1.5, 79), (0.5, 77), (1, 76)], [(2, 74), (1, 71)],
    [(1, 77), (1, 74), (1, 69)], [(1.5, 76), (0.5, 72), (1, 69)], [(1, 71), (1, 68), (1, 76)], [(2, 80), (1, 76)],
]
BRAKE = [
    [(3, 72)], [(2, 69), (1, 72)], [(3, 76)], [(2, 74), (1, 72)], [(3, 74)], [(2, 77), (1, 74)],
    [(3, 72)], [(2, 71), (1, 69)], [(3, 69)], [(2, 71), (1, 74)], [(3, 76)], [(1, 74), (1, 71), (1, 68)],
]
CLIMB = [
    [(1, 76), (0.5, 81), (0.5, 76), (1, 72)], [(1, 77), (0.5, 81), (0.5, 77), (1, 72)],
    [(1, 74), (0.5, 77), (0.5, 81), (1, 86)], [(1, 83), (1, 80), (1, 76)],
]


def up_at(bar):
    return [up for first, up in KEYS if first <= bar][-1]


class Fairground(Voices):
    STRIKER_LOW = 62

    def strike(self, m, span, role):
        self.add(pluck(m, 0.15), 0.42, self.pan)
        self.add(music_box(m + 12, 0.45), 0.42, self.pan)

    def finisher(self, m, span, role):
        super().finisher(m, span, role)
        for tone in self.ladder:
            self.add(music_box(tone + 12, 1.2), 0.25)

    def drill(self, m, span, role):   # a trill between two steps of the chord, like a barrel organ gone mad
        step = int(self.song.spb / 4)
        above = tones(self.chord, m + 1, 1)[0]
        for i in range(span // step):
            place(self.bus, self.pos + i * step, pluck(above if i % 2 else m, 0.09, 6500), 0.34 + 0.02 * i)
            place(self.bus, self.pos + i * step, calliope(above if i % 2 else m, step), 0.35)

    def block(self, m, span, role):
        self.add(brass(m), 0.66, self.pan)
        self.add(tuba(m, self.song.spb * 0.7), 0.4)
        self.add(anvil(0.85), 0.36, self.pan)


def render():
    song = Score("merry_ruin", 150, [chord(name, up_at(bar)) for bar, name in enumerate(NAMES, 1)])
    assert len(NAMES) == BARS == song.bars, (len(NAMES), song.bars)
    at, SPB, bar_len = song.at, song.spb, 3 * song.spb
    drums, bass, keys, tune, fx = (song.bus() for _ in range(5))
    kicks = []

    def hit_kick(pos, gain=1.0, hard=True):
        place(drums, pos, kick(hard), 0.95 * gain)
        kicks.append(int(pos))

    # --- drums
    for bar in range(1, BARS + 1):
        turn = bar in TURNS and bar > 39
        for step in range(12):  # sixteenth notes
            pos, beat, sub = at(bar, 1 + step / 4), step // 4 + 1, step % 4
            if bar <= 6:   # somebody winds it up
                if step % (4 if bar == 1 else 2 if bar < 4 else 1) == 0 and bar < 6:
                    place(drums, pos, ratchet(0.8 + 0.05 * bar + 0.02 * (step % 3)), 0.30 + 0.05 * bar, 0.4)
                if bar >= 4 and sub == 0:
                    place(drums, pos, heartbeat() if beat == 1 else tambourine(), 0.8 if beat == 1 else 0.35)
                if bar == 6 and step >= 8:
                    place(drums, pos, snare(), 0.15 + 0.08 * (step - 8))
            elif bar <= 22:
                if step == 0:
                    hit_kick(pos, 0.8 if bar < 15 else 1.0, bar >= 15)
                if sub == 0 and beat > 1 and bar != 22:
                    place(drums, pos, tambourine(), 0.5, 0.2)
                    if bar >= 15:
                        place(drums, pos, snare(), 0.22 if beat == 2 else 0.42)
                if sub == 2 and bar != 22:
                    place(drums, pos, hat(0.018), 0.22, -0.2)
                if bar == 14 and step >= 8:
                    place(drums, pos, snare(), 0.2 + 0.08 * (step - 8))
            elif bar <= 38:
                if step == 0 or (bar % 2 == 0 and step == 6 and bar < 36):
                    hit_kick(pos, 1.0 if step == 0 else 0.8)
                if bar in (36, 37) and sub == 0 and beat > 1:
                    hit_kick(pos, 0.85)
                if bar == 37 and step >= 4:
                    place(drums, pos, snare(), 0.18 + 0.06 * (step - 4))
                elif bar < 36 and sub == 0 and beat > 1:
                    place(drums, pos, snare(), 0.35 if beat == 2 else 0.6)
                    place(drums, pos, tambourine(), 0.35, 0.2)
                if sub == 2 and bar < 38:
                    place(drums, pos, hat(0.03), 0.34, -0.2)
            elif bar <= 50:   # the brake is on: only the mechanism is left
                if step in (0, 2):
                    place(drums, pos, heartbeat(), 0.85 if step == 0 else 0.5)
                if step % (4 if bar < 47 else 2 if bar < 50 else 1) == 0:
                    place(drums, pos, ratchet(1.1 if sub == 0 else 0.9), 0.22 + 0.04 * max(0, bar - 46), 0.4)
            elif bar <= 102:
                full = bar >= 87
                if turn and step < 8:   # everything stops while the ride turns
                    continue
                if step == 0 or (bar % 2 == 0 and step == 6) or (full and step == 4):
                    hit_kick(pos, 1.0 if step == 0 else 0.8)
                if sub == 0 and beat > 1:
                    place(drums, pos, snare(), 0.48 if beat == 2 else 0.75)
                if sub == 2:
                    place(drums, pos, hat(0.07), 0.40, 0.15)
                elif sub:
                    place(drums, pos, hat(0.018), 0.20, 0.35 if sub == 1 else -0.35)
                if full and sub == 0:
                    place(drums, pos, tambourine(), 0.35, -0.3)
                if bar + 1 in TURNS + (103,) and step >= 8 or (bar == 70 and step >= 6):
                    place(drums, pos, snare(), 0.22 + 0.08 * (step - 6))
            elif bar <= 104:
                if step in (0, 2):
                    place(drums, pos, heartbeat(), 0.8)
                if bar == 104:
                    place(drums, pos, snare(), 0.08 + 0.05 * step)
            elif bar == 105 and step == 0:
                hit_kick(pos, 1.1)

    # --- section markers
    for bar in (7, 15, 23, 51, 75, 87, 91, 105):
        place(fx, at(bar), crash(), 0.45)
    for bar in TURNS:
        place(fx, at(bar), sub_drop(2 * SPB), 0.55)
        if bar > 51:
            place(fx, at(bar), crash(), 0.4)
    for bar, beats in ((7, 6), (23, 3), (51, 9), (59, 3), (67, 3), (75, 3), (87, 3), (97, 3), (105, 6)):
        place(fx, at(bar) - beats * SPB, riser(beats * SPB), 0.45)
    place(fx, at(105), sub_drop(3 * SPB), 0.6)

    # --- the band: "oom" on 1, "pah" on 2 and 3
    for bar in range(3, 103):
        c = song.chord_at((bar - 1) * 3)
        low = root(c, 33)
        if bar <= 6:
            place(bass, at(bar), tuba(low + 12, SPB * 1.6), 0.4)
        elif bar <= 38:
            fifth = tones(c, low + 5, 1)[0]   # the bass walks between the root and the note above it
            place(bass, at(bar), tuba(low if bar % 2 else fifth, SPB * 1.5), 0.9)
            if bar >= 23:
                for s in (0, 1, 1.5, 2, 2.5):
                    place(bass, at(bar, 1 + s), bass_note(low + (12 if s in (1, 2) else 0), 0.5 * SPB, 700), 0.45)
        elif bar <= 50:
            place(bass, at(bar), tuba(low, SPB * 2.6), 0.42)
        elif not (bar in TURNS):
            for s, octave in ((0, 0), (0.5, 0), (1, 12), (1.5, 0), (2, 12), (2.5, 7 if bar % 4 == 0 else 0)):
                place(bass, at(bar, 1 + s), bass_note(low + octave, 0.5 * SPB, 1500 if bar >= 75 else 1200), 0.62)
        else:
            place(bass, at(bar), bass_note(low, 1.8 * SPB, 500), 0.6)
        if bar <= 38 or bar >= 51:
            if bar in TURNS and bar > 39:
                continue
            for beat in (2, 3):
                for m in tones(c, 57, 3):
                    place(keys, at(bar, beat), accordion(m, SPB * 0.42), 0.17 if bar < 7 else 0.30 if bar < 51 else 0.24, 0.2)
        if 39 <= bar <= 50 or bar >= 51:
            for m in tones(c, 57 if bar < 51 else 64, 3):
                place(keys, at(bar), choir(m, bar_len, 0.12), 0.10 if bar < 51 else 0.10 if bar < 87 else 0.15)
        if bar >= 51:
            for m in tones(c, 53, 3):
                place(keys, at(bar), organ(m, bar_len), 0.07)
        # the mechanism inside, always turning
        ladder = tones(c, 76 if bar < 39 or bar > 50 else 69, 4)
        if 39 <= bar <= 50:
            for i, rung in enumerate((0, 1, 2, 3, 2, 1)):
                place(tune, at(bar, 1 + i / 2), music_box(ladder[rung] + 12, 1.1), 0.17, 0.4 * np.sin(i * 1.3))
        elif bar >= 23 and not (bar in TURNS and bar > 39):
            for i in range(12):
                m = ladder[(0, 2, 1, 3, 2, 1, 0, 2, 3, 1, 2, 3)[i]]
                place(tune, at(bar, 1 + i / 4), pluck(m, 0.06, 2600), 0.09 + 0.04 * (i % 4 == 0), 0.5 * np.sin(i * 0.9))

    # --- the tunes
    def melody(first_bar, phrases, voice, gain, shift=0):
        for i, phrase in enumerate(phrases):
            beat, up = 0.0, up_at(first_bar + i) + shift
            for length, midi in phrase:
                place(tune, at(first_bar + i, 1 + beat), voice(midi + up, int(length * SPB * 0.96)), gain)
                beat += length

    box = lambda m, n: music_box(m, min(1.4, n / SR * 1.6))
    melody(3, THEME[:4], box, 0.34, 12)
    melody(7, THEME, calliope, 0.30)
    melody(7, THEME, box, 0.16, 12)
    melody(23, THEME, calliope, 0.32)
    melody(23, THEME, lead, 0.13)
    melody(31, THEME[8:], calliope, 0.14, 12)
    melody(39, BRAKE, box, 0.36)
    melody(43, BRAKE[4:], calliope, 0.13)
    melody(51, CHASE * 3, lead, 0.24)
    melody(59, CHASE * 2, calliope, 0.20, 12)
    melody(75, CLIMB * 3, lead, 0.24)
    melody(75, CLIMB * 3, calliope, 0.20)
    melody(87, THEME[:14], lead, 0.30, -12)
    melody(87, THEME[:14], calliope, 0.30)
    melody(95, THEME[8:14], lead, 0.16)
    melody(101, [[(2, 77), (1, 81)], [(1, 80), (1, 83), (1, 86)], [(3, 88)], [(3, 86)]], calliope, 0.28)
    melody(101, [[(2, 77), (1, 81)], [(1, 80), (1, 83), (1, 86)]], lead, 0.26, -12)
    for m in tones(song.chord_at(105 * 3), 50, 7):   # it ends in D major: the ride was fun after all
        place(keys, at(105), choir(m, 9 * SPB, 0.02), 0.2)
        place(keys, at(105), organ(m, 9 * SPB), 0.1)
        place(tune, at(105), music_box(m + 24, 2.0), 0.2)

    striker, warden = Fairground(song).perform()
    mix(song, drums, bass, keys, tune, fx, striker, warden, kicks, tune_level=1.55)
