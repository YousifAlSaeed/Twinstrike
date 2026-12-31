"""Iron Cantor: "Overclocked Hymn". Cathedral organ over a machine's drums. 126 BPM, D minor."""
from concurrent.futures import ThreadPoolExecutor

import numpy as np

from score import Score, root, tones
from synth import *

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


def render():
    song = Score("iron_cantor", 126, PROGRESSION)
    new_bus, at, chord_at, SPB, notes = song.bus, song.at, song.chord_at, song.spb, song.notes

    drums, bass, keys, tune, fx = (new_bus() for _ in range(5))
    kicks = []

    def hit_kick(pos, gain=1.0):
        place(drums, pos, kick(), 0.95 * gain)
        kicks.append(int(pos))

    # --- drums, bar by bar
    for bar in range(1, song.bars + 1):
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
        place(fx, at(bar + 1) - beats * SPB, riser(beats * SPB), 0.5)
    for bar, beat in ((5, 1), (19, 1), (21, 1), (31, 1), (34, 3), (36, 1), (41, 1), (57, 1), (65, 1)):
        place(fx, at(bar, beat), sub_drop(3 * SPB), 0.6)

    # --- bass
    for bar in range(5, 63):
        chord = chord_at((bar - 1) * 4)
        low = root(chord, 33)
        if 17 <= bar <= 18 or 37 <= bar <= 40 or bar in (19, 20, 36):
            if bar == 20 or bar == 40:
                continue
            place(bass, at(bar), bass_note(low, (3.0 if bar != 36 else 1.0) * SPB, 350), 0.62)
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
            place(bass, at(bar, 1 + s), bass_note(low + octave, length * SPB, bite), 0.62)
    place(bass, at(65), bass_note(38, 6.0 * SPB, 500), 0.7)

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
                place(striker, pos, pluck(m + 7 if (m + 7) % 12 in chord else m + 12, 0.34), 0.3)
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
    duck = song.ducking(kicks)
    room, small = hall(2.2, 5200), hall(0.9, 7000)
    pumped = duck[None, :]
    with ThreadPoolExecutor() as pool:
        tune_job, striker_job = pool.submit(song.echo, tune), pool.submit(song.echo, striker, 0.75, 0.24, 3)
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
    song.save(backing, striker, warden)
