"""Gevechtsmuziek: een vrolijke Italiaanse 'tarantella' in 6/8 en een snellere spanningsversie.

Alle melodieën zijn zelf gecomponeerd voor Brainrot Royale.
Noten zijn MIDI-nummers (60 = middelste C). None = rust. Elke maat = 6 achtsten.
"""

from __future__ import annotations

import numpy as np

from synth import (
    SR, accordion, bell, clap, cymbal, hat, highpass, karplus, kick, lowpass, midi, place, reverb, snare,
    tambourine, tom, sine, env_exp, sweep,
)

# Akkoorden als (grondtoon, soort)
CHORDS = {
    "Am": (57, (0, 3, 7)),
    "Dm": (50, (0, 3, 7)),
    "E": (52, (0, 4, 7)),
    "E7": (52, (0, 4, 7, 10)),
    "C": (48, (0, 4, 7)),
    "F": (53, (0, 4, 7)),
    "G": (55, (0, 4, 7)),
    "G7": (55, (0, 4, 7, 10)),
}

_ = None
# Melodie A (A-mineur), 8 maten x 6 achtsten.  "-" = vorige noot aanhouden.
MEL_A = [
    [69, 72, 76, 81, 76, 72],
    [71, 72, 74, 76, "-", "-"],
    [68, 71, 76, 80, 76, 71],
    [74, 72, 71, 71, "-", _],
    [76, 77, 76, 74, 76, 77],
    [76, 74, 72, 71, 72, 74],
    [72, 71, 69, 76, 72, 69],
    [69, "-", "-", _, 64, 68],
]
CH_A = ["Am", "Am", "E", "E", "E7", "E7", "Am", "Am"]

# Melodie B (C-majeur), lichter en vrolijker.
MEL_B = [
    [76, "-", 79, 84, "-", 79],
    [77, 76, 74, 74, "-", _],
    [74, "-", 77, 83, "-", 77],
    [76, 74, 72, 72, "-", _],
    [77, 81, 84, 81, 77, 72],
    [76, 79, 84, 79, 76, 72],
    [74, 76, 77, 79, 77, 74],
    [72, "-", "-", 67, 71, 74],
]
CH_B = ["C", "C", "G7", "C", "F", "C", "G7", "C"]

# Antwoord-melodie A' (variatie van A met hoger slot).
MEL_A2 = [
    [81, 79, 77, 76, 77, 79],
    [81, "-", 76, 72, "-", 69],
    [80, 81, 83, 84, 83, 80],
    [83, "-", "-", 76, "-", _],
    [77, 76, 74, 76, 74, 72],
    [74, 72, 71, 72, 71, 68],
    [69, 71, 72, 76, 74, 71],
    [69, "-", "-", _, _, _],
]


def _render(
    sections, eighth: float, intensity: float, length_bars: int, tension: bool = False
) -> np.ndarray:
    bar = eighth * 6
    total = length_bars * bar
    tail = 2.5
    n = int((total + tail) * SR)
    lead = np.zeros(n)
    mando = np.zeros(n)
    bass = np.zeros(n)
    drums = np.zeros(n)
    pad = np.zeros(n)

    bar_index = 0
    rng = np.random.default_rng(42)
    for melody, chords, lead_on in sections:
        for b in range(len(melody)):
            t0 = bar_index * bar
            root, shape = CHORDS[chords[b]]

            # --- bas: oom-pah (grondtoon op tel 1, kwint op tel 4)
            bass_notes = [root - 12, root - 12 + 7] if not tension else [root - 12, root - 12, root - 12 + 7, root - 12]
            step = 3 if not tension else 1.5
            for i, bn in enumerate(bass_notes):
                note = karplus(midi(bn), eighth * step * 0.95, 0.25, 0.997)
                note += sine(midi(bn), len(note) / SR) * env_exp(len(note) / SR, 0.25) * 0.6
                place(bass, note, t0 + i * step * eighth, 0.9)

            # --- mandoline-akkoorden op de achterkant (tel 2-3 en 5-6)
            for e in (1, 2, 4, 5):
                for k, iv in enumerate(shape[:3]):
                    f = midi(root + 12 + iv)
                    place(mando, karplus(f, eighth * 1.2, 0.7, 0.994), t0 + e * eighth + k * 0.006, 0.22)
            if tension:
                # tremolo: snelle herhaalde noten bovenop
                for s in range(12):
                    f = midi(root + 24 + shape[s % 3])
                    place(mando, karplus(f, eighth * 0.6, 0.8, 0.99), t0 + s * eighth / 2, 0.08)

            # --- accordeon-pad (zachte akkoordbedding)
            for iv in shape[:3]:
                place(pad, accordion(midi(root + iv), bar * 0.98), t0, 0.07)

            # --- melodie
            if lead_on:
                notes = melody[b]
                i = 0
                while i < 6:
                    nn = notes[i]
                    if nn is None or nn == "-":
                        i += 1
                        continue
                    length = 1
                    while i + length < 6 and notes[i + length] == "-":
                        length += 1
                    d = eighth * length * 0.95
                    place(lead, accordion(midi(nn), d), t0 + i * eighth, 0.5)
                    place(lead, karplus(midi(nn + 12), d, 0.9, 0.993), t0 + i * eighth, 0.07)
                    i += length

            # --- drums: tamboerijn op elke achtste, kick op 1 en 4, klap/snare op 4
            for e in range(6):
                acc = 1.0 if e in (0, 3) else 0.55
                place(drums, tambourine(0.12), t0 + e * eighth + rng.uniform(0, 0.004), 0.11 * acc * intensity)
            place(drums, kick(0.35, 140, 45), t0, 0.9)
            place(drums, kick(0.35, 140, 45), t0 + 3 * eighth, 0.7 if not tension else 0.9)
            if tension:
                place(drums, snare(0.2), t0 + 3 * eighth, 0.45)
                for e in (1, 2, 4, 5):
                    place(drums, hat(0.05), t0 + e * eighth, 0.18)
                if b % 4 == 3:
                    for k, f in enumerate((180, 150, 120)):
                        place(drums, tom(f, 0.25), t0 + (3 + k) * eighth, 0.5)
            else:
                place(drums, clap(0.2), t0 + 3 * eighth, 0.25)
            if b == 0:
                place(drums, cymbal(1.6), t0, 0.12 * intensity)
            bar_index += 1

    out = (
        reverb(lead, 1.4, 0.22)[:n] * 1.0
        + reverb(mando, 1.0, 0.18)[:n] * 0.9
        + lowpass(bass, 1200)[:n] * 0.9
        + reverb(drums, 0.7, 0.08)[:n] * 1.0
        + reverb(pad, 1.8, 0.35)[:n] * 0.9
    )

    # Hoge tonen iets temperen: achtergrondmuziek mag niet schel klinken.
    out = lowpass(out, 9000, 2)

    # Naadloze loop: de galm na het einde komt terug over het begin heen.
    loop_n = int(total * SR)
    looped = out[:loop_n].copy()
    rest = out[loop_n:]
    looped[: len(rest)] += rest
    return looped


def battle_music() -> np.ndarray:
    eighth = 60 / 100 / 2 * 1.0 / 1.0 * 0.8  # 6/8, ~0.24 s per achtste (rustig huppelend)
    sections = [
        (MEL_A, CH_A, False),  # intro: alleen begeleiding
        (MEL_A, CH_A, True),
        (MEL_A2, CH_A, True),
        (MEL_B, CH_B, True),
        (MEL_B, CH_B, False),
        (MEL_A, CH_A, True),
    ]
    bars = sum(len(s[0]) for s in sections)
    return _render(sections, eighth, 1.0, bars)


def tension_music() -> np.ndarray:
    eighth = 0.17
    sections = [
        (MEL_A, CH_A, True),
        (MEL_A2, CH_A, True),
        (MEL_B, CH_B, True),
        (MEL_A, CH_A, True),
    ]
    bars = sum(len(s[0]) for s in sections)
    return _render(sections, eighth, 1.3, bars, tension=True)


ALL = {
    "MusicBattle": battle_music,
    "MusicTension": tension_music,
}
