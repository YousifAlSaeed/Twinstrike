"""Metronome: "Count Me In". The lesson. 105 BPM, C major, then D major once the roles have been traded.
Every beat ticks, and there is little else at first, so new players can hear the beat and their own notes."""
from score import Score, chord, root, tones
from stems import Voices, mix
from synth import *

BARS = 47
SWAP = 25          # everything moves up a whole tone when the players trade places
HOLDS = (17, 18, 34, 41)
NAMES = ("C C  C Am F G C G  C Am F G C Am F G  F G C Am F G Am G  C C Am G  C Am F G C  F  C Am F G  "
         "Am F C G  F G  C C C").split()

# One list per bar: (length in beats, MIDI note), written in C major.
THEME = [
    [(1, 76), (1, 79), (2, 84)], [(1, 81), (1, 79), (2, 76)], [(1, 77), (1, 81), (2, 84)], [(1, 83), (1, 81), (2, 79)],
    [(1, 76), (1, 79), (1, 84), (1, 88)], [(2, 86), (2, 84)], [(1, 81), (1, 84), (1, 81), (1, 77)], [(2, 79), (2, 83)],
]
TOGETHER = [
    [(2, 81), (2, 84)], [(2, 81), (2, 77)], [(4, 79)], [(2, 83), (2, 86)], [(1, 81), (1, 84), (1, 81), (1, 84)], [(1, 83), (1, 86), (2, 91)],
]


def up_at(bar):
    return 2 if bar >= SWAP else 0


def render():
    song = Score("metronome", 105, [chord(name, up_at(bar)) for bar, name in enumerate(NAMES, 1)])
    assert len(NAMES) == BARS == song.bars, (len(NAMES), song.bars)
    at, SPB, bar_len = song.at, song.spb, 4 * song.spb
    drums, bass, keys, tune, fx = (song.bus() for _ in range(5))
    kicks = []

    def hit_kick(pos, gain=1.0, hard=True):
        place(drums, pos, kick(hard), 0.95 * gain)
        kicks.append(int(pos))

    # --- drums: the metronome never stops, the band joins it bit by bit
    for bar in range(1, BARS):
        is_quiet = bar < 3 or bar in HOLDS or bar in (24, SWAP) or bar > 44
        for step in range(8):   # eighth notes
            pos, on_beat = at(bar, 1 + step / 2), step % 2 == 0
            if on_beat:
                place(drums, pos, ratchet(1.35 if step == 0 else 0.95), 0.62 if is_quiet else 0.40, -0.25 if step % 4 else 0.25)
                place(drums, pos, music_box(96 if step == 0 else 91, 0.07), 0.16)
            if is_quiet:
                if step == 0 and bar in HOLDS:
                    hit_kick(pos, 0.9, False)
                continue
            if step in (0, 4):
                hit_kick(pos, 0.8 if bar < 9 else 1.0, bar >= 9)
            if step == 3 and bar >= 19 and bar % 2 == 0:
                hit_kick(pos, 0.7)
            if step in (2, 6):
                place(drums, pos, tambourine() if bar < 9 else snare(), 0.45 if bar < 9 else 0.55)
            if not on_beat and bar >= 9:
                place(drums, pos, hat(0.03 if step != 7 else 0.08), 0.30, 0.2)
        if bar in (8, 18, 24, 38, 44):   # a drum roll into the next part
            for i in range(8):
                place(drums, at(bar, 3 + i / 4), snare(), 0.12 + 0.05 * i)

    # --- section markers
    for bar in (3, 9, 19, SWAP, 35, 45):
        place(fx, at(bar), crash(), 0.4)
    for bar, beats in ((9, 4), (SWAP, 8), (35, 3), (45, 6)):
        place(fx, at(bar) - beats * SPB, riser(beats * SPB), 0.4)
    for bar in (SWAP, 45):
        place(fx, at(bar), sub_drop(2 * SPB), 0.55)

    # --- the band
    for bar in range(1, BARS - 1):
        c = song.chord_at((bar - 1) * 4)
        low = root(c, 33)
        if bar >= 45:
            break
        if bar in HOLDS or bar == SWAP:
            place(bass, at(bar), bass_note(low, 3.6 * SPB, 600), 0.55)
        elif bar >= 9:
            for i in range(8):
                place(bass, at(bar, 1 + i / 2), bass_note(low + (12 if i in (3, 6) else 0), 0.5 * SPB, 1100 if bar >= 26 else 850), 0.55)
        elif bar >= 3:
            for beat in (1, 3):
                place(bass, at(bar, beat), bass_note(low, 1.6 * SPB, 700), 0.55)
        for m in tones(c, 55, 3):
            place(keys, at(bar), organ(m, bar_len), 0.05 if bar < 9 else 0.08)
            if bar in HOLDS or bar == SWAP or bar >= 39:
                place(keys, at(bar), choir(m + 12, bar_len, 0.1), 0.12)
        ladder = tones(c, 72, 4)     # clockwork: always turning, a little louder when nobody has to play
        for i in range(8):
            place(tune, at(bar, 1 + i / 2), music_box(ladder[(0, 2, 1, 3, 2, 3, 1, 2)[i]] + 12, 0.8), 0.24 if bar < 3 or bar == SWAP else 0.13, 0.35 * np.sin(i * 1.7))

    # --- the tune
    def melody(first_bar, phrases, voice, gain, shift=0):
        for i, phrase in enumerate(phrases):
            beat = 0.0
            for length, midi in phrase:
                place(tune, at(first_bar + i, 1 + beat), voice(midi + up_at(first_bar) + shift, int(length * SPB * 0.94)), gain)
                beat += length

    melody(9, THEME, calliope, 0.24)
    melody(19, [THEME[0], THEME[1], THEME[2], THEME[3]], calliope, 0.20)
    melody(29, THEME[:4] + [[(4, 84)]], calliope, 0.26)
    melody(29, THEME[:4], lead, 0.08)
    melody(35, THEME[4:], calliope, 0.26)
    melody(35, THEME[4:], lead, 0.10)
    melody(39, TOGETHER, lead, 0.20)
    melody(39, TOGETHER, calliope, 0.20)
    for m in tones(song.chord_at(44 * 4), 50, 7):
        place(keys, at(45), choir(m, 9 * SPB, 0.02), 0.18)
        place(keys, at(45), organ(m, 9 * SPB), 0.09)
        place(tune, at(45), music_box(m + 24, 2.0), 0.2)

    striker, warden = Voices(song).perform()
    mix(song, drums, bass, keys, tune, fx, striker, warden, kicks, tune_level=1.6)
