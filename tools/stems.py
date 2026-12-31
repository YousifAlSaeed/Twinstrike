"""The two players' stems, straight from the chart, and the mix around them.

A song makes its own voices by overriding the methods of Voices. Whatever it leaves alone sounds
like the rest of the game: the Striker bright and high, the Warden low and heavy.
"""
from concurrent.futures import ThreadPoolExecutor

import numpy as np

from score import tones
from synth import *

KINDS = {"s": "strike", "h": "heavy", "f": "finisher", "d": "drill", "b": "block", "p": "parry", "r": "catch", "t": "throw", "g": "brace",
         "c": "cover", "R": "resonance", "T": "last_hit"}


class Voices:
    STRIKER_LOW = 60   # the lowest MIDI note each role's four lanes start from
    WARDEN_LOW = 45

    def __init__(self, song):
        self.song = song
        self.striker, self.warden = song.bus(), song.bus()

    def perform(self):
        for beat, role, lane, kind, length in self.song.notes:
            self.chord = self.song.chord_at(beat)
            self.bus, low = (self.striker, self.STRIKER_LOW) if role == "S" else (self.warden, self.WARDEN_LOW)
            self.ladder = tones(self.chord, low, 4)
            self.pos, self.pan = beat * self.song.spb, (lane - 1.5) * 0.22
            getattr(self, KINDS[kind])(self.ladder[lane], int(length * self.song.spb), role)
        return self.striker, self.warden

    def add(self, sound, gain, pan=0.0):
        place(self.bus, self.pos, sound, gain, pan)

    # --- Striker
    def strike(self, m, span, role):
        self.add(pluck(m), 0.55, self.pan)

    def heavy(self, m, span, role):
        self.add(pluck(m, 0.34), 0.55)
        self.add(pluck(m - 12, 0.34), 0.5)
        self.add(pluck(m + 7 if (m + 7) % 12 in self.chord else m + 12, 0.34), 0.3)

    def finisher(self, m, span, role):
        for tone in (*self.ladder, self.ladder[0] + 12):
            self.add(pluck(tone, 0.55), 0.32)
        self.add(crash(), 0.22)

    def drill(self, m, span, role):
        t = np.linspace(0, 1, span)
        gate = 0.55 + 0.45 * np.cos(2 * np.pi * np.arange(span) / (self.song.spb / 4)) ** 3
        body = lead(m, span) + 0.7 * lead(m - 12, span) + 0.5 * lead(m + 12, span)
        self.add(body * gate * (0.65 + 0.5 * t), 0.75)

    # --- Warden
    def block(self, m, span, role):
        self.add(brass(m), 0.55, self.pan)
        self.add(anvil(), 0.3, self.pan)

    def parry(self, m, span, role):
        self.add(brass(m, 0.3), 0.6)
        self.add(bell(tones(self.chord, 81, 1)[0]), 0.42)
        self.add(anvil(1.5), 0.4)

    def catch(self, m, span, role):
        self.add(brass(m, 0.12), 0.6, self.pan)
        self.add(anvil(0.7), 0.35, self.pan)

    def throw(self, m, span, role):
        self.add(brass(m + 12, 0.2), 0.6, self.pan)
        self.add(bell(tones(self.chord, 74, 1)[0], 0.25), 0.35, self.pan)

    def brace(self, m, span, role):
        growl = 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(span) / (self.song.spb / 3))
        raw = saw(hz(m), span) + saw(hz(m) * 1.008, span, 0.3) + saw(hz(m) * 1.5, span, 0.6)
        self.add(fade(drive(lowpass(raw * 0.3, 900), 2.5) * growl, 0.004, 0.03), 0.5)

    # --- both
    def cover(self, m, span, role):
        if role == "S":
            self.add(pluck(m + 12, 0.12, 7000), 0.5, self.pan)
        else:
            self.add(brass(m, 0.16), 0.5, self.pan)
            self.add(anvil(1.2), 0.45, self.pan)

    def resonance(self, m, span, role):
        for tone in tones(self.chord, 65 if role == "S" else 53, 3):
            self.add(choir(tone, span, 0.03), 0.3)
            self.add(lead(tone, span), 0.1)

    def last_hit(self, m, span, role):
        for tone in tones(self.chord, 62, 6) if role == "S" else tones(self.chord, 38, 5):
            self.add(pluck(tone, 1.2) if role == "S" else brass(tone, 1.2), 0.3)


def mix(song, drums, bass, keys, tune, fx, striker, warden, kicks, loudness=0.27, bass_level=0.44, keys_level=1.5, tune_level=1.7):
    """Rooms, echoes, the pumping of the kick drum and the balance. Then it saves all three files."""
    pumped = song.ducking(kicks)[None, :]
    room, small = hall(2.2, 5200), hall(0.9, 7000)
    with ThreadPoolExecutor() as pool:
        tune_job, striker_job = pool.submit(song.echo, tune), pool.submit(song.echo, striker, 0.75, 0.24, 3)
        tune, striker = tune_job.result(), striker_job.result()
        wet = [pool.submit(convolve, dry, ir) for dry, ir in (
            (keys * 0.55 + tune * 0.3 + drums * 0.03 + fx * 0.12, room),
            (striker, small), (striker, room), (warden, small), (warden, room))]
        backing_room, striker_small, striker_room, warden_small, warden_room = (job.result() for job in wet)
    backing = (drive(drums * 0.72, 1.15) + bass * bass_level * (0.3 + 0.7 * pumped) + keys * keys_level * (0.3 + 0.7 * pumped)
               + tune * tune_level * (0.4 + 0.6 * pumped) + fx * 0.75 + backing_room * 1.1)
    striker = (striker + striker_small * 0.22 + striker_room * 0.1) * (0.6 + 0.4 * pumped) * 2.3
    warden = (warden + warden_small * 0.25 + warden_room * 0.08) * (0.75 + 0.25 * pumped) * 2.0
    song.save(backing, striker, warden, loudness)
