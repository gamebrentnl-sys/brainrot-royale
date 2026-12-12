"""Gevechtsmuziek v2 (zie het document "Geluidsontwerp Brainrot Royale").

Regels uit het onderzoek:
- C-majeur, zodat alle effecten (noot-ladders, jingles) altijd mooi meeklinken.
- 4/4 op 128,57 BPM: 1 Aura (2,8 s) = precies 6 tellen, bij x2 Aura 3 tellen.
- Drie lagen die precies even lang zijn en samen loopen: Base (drums + bas),
  Harmony (akkoorden) en Melody (het deuntje). De code zet lagen aan als het drukker wordt.
- Een aparte, vollere versie voor de laatste minuut (MusicFinal). In overtime speelt
  de code die een halve toon hoger en sneller af.
- Het deuntje is in de eerste vier noten herkenbaar (G-C-E-G omhoog, "power-up").

Alle melodieën zijn zelf gecomponeerd. Noten zijn MIDI-nummers (60 = middelste C).
Duur in achtsten. None = rust.
"""

from __future__ import annotations

import numpy as np

from synth import (
    SR, bass_note, fade, brass, clap, cymbal, glock, hat, highpass, kick, lowpass, marimba, midi, pad, pizz, place,
    reverb, shaker, snare, tom,
)

BPM = 60 / (2.8 / 6)  # 128,57
BEAT = 60 / BPM
EIGHTH = BEAT / 2
BAR = BEAT * 4

CHORDS = {
    "C": (48, (0, 4, 7)),
    "G": (43, (0, 4, 7)),
    "Am": (45, (0, 3, 7)),
    "F": (41, (0, 4, 7)),
    "Em": (40, (0, 3, 7)),
    "Dm": (38, (0, 3, 7)),
}

# Elke maat: lijst van (noot, duur in achtsten); samen 8 achtsten.
HOOK_A = [
    [(67, 1), (72, 1), (76, 2), (79, 3), (76, 1)],
    [(74, 2), (71, 1), (74, 1), (79, 4)],
    [(69, 1), (72, 1), (76, 2), (81, 3), (79, 1)],
    [(77, 2), (76, 1), (74, 1), (72, 4)],
    [(67, 1), (72, 1), (76, 2), (79, 2), (81, 1), (79, 1)],
    [(79, 2), (77, 1), (76, 1), (74, 4)],
    [(72, 1), (74, 1), (76, 1), (77, 1), (79, 1), (81, 1), (83, 1), (86, 1)],
    [(84, 6), (None, 2)],
]
HOOK_A2 = HOOK_A[:7] + [[(84, 2), (79, 1), (76, 1), (79, 2), (83, 2)]]
CH_A = [["C"], ["G"], ["Am"], ["F"], ["C"], ["G"], ["F", "G"], ["C"]]

MEL_B = [
    [(81, 4), (79, 2), (77, 2)],
    [(79, 4), (74, 4)],
    [(76, 2), (79, 2), (83, 4)],
    [(81, 6), (76, 2)],
    [(77, 2), (76, 2), (74, 2), (77, 2)],
    [(79, 2), (77, 2), (74, 2), (71, 2)],
    [(72, 2), (76, 2), (79, 2), (84, 2)],
    [(83, 4), (86, 2), (None, 2)],
]
CH_B = [["F"], ["G"], ["Em"], ["Am"], ["Dm"], ["G"], ["C"], ["G"]]

# Laatste minuut: zelfde haakje, maar over Am-F-C-G (spannender), met een opjagende ritmiek.
MEL_FINAL = [
    [(69, 1), (72, 1), (76, 2), (81, 3), (79, 1)],
    [(77, 2), (76, 1), (77, 1), (81, 4)],
    [(67, 1), (72, 1), (76, 2), (79, 3), (76, 1)],
    [(74, 2), (71, 1), (74, 1), (79, 4)],
    [(69, 1), (72, 1), (76, 2), (81, 2), (83, 1), (84, 1)],
    [(84, 2), (81, 1), (77, 1), (81, 4)],
    [(79, 1), (81, 1), (79, 1), (76, 1), (72, 1), (76, 1), (79, 1), (84, 1)],
    [(83, 2), (79, 2), (83, 2), (86, 2)],
]
CH_FINAL = [["Am"], ["F"], ["C"], ["G"], ["Am"], ["F"], ["C"], ["G"]]


def _chord_at(chords: list[str], half: int) -> tuple[int, tuple[int, ...]]:
    name = chords[min(half, len(chords) - 1)]
    return CHORDS[name]


class Song:
    def __init__(self, bars: int):
        self.bars = bars
        self.length = bars * BAR
        n = int((self.length + 3.0) * SR)
        self.tracks = {k: np.zeros(n) for k in ("drums", "bass", "chords", "pad", "lead", "brass")}

    def add(self, track: str, x: np.ndarray, at: float, gain: float = 1.0) -> None:
        # Korte fade aan het eind van elke noot: geen klikjes als een noot wordt afgekapt.
        place(self.tracks[track], fade(x, 0.0005, 0.03), at, gain)


def _drums(song: Song, bar: int, t0: float, intense: bool, fill: bool) -> None:
    # Kick op 1 en 3, plus een huppel net voor 3 (springerig, cartoon). Intens: elke tel.
    kicks = [0, 1.5, 2] if not intense else [0, 1, 2, 3, 3.5]
    for b in kicks:
        song.add("drums", kick(0.35, 160, 48), t0 + b * BEAT, 0.95)
    for b in (1, 3):
        song.add("drums", clap(0.2), t0 + b * BEAT, 0.5)
        song.add("drums", snare(0.2), t0 + b * BEAT, 0.35 if not intense else 0.5)
    steps = 8 if not intense else 16
    for s in range(steps):
        at = t0 + s * BAR / steps
        offbeat = (s * 8 // steps) % 2 == 1
        song.add("drums", hat(0.04), at, 0.16 if offbeat else 0.09)
    for s in range(16):
        song.add("drums", shaker(0.05), t0 + s * BAR / 16, 0.07)
    if fill:
        for k, f in enumerate((220, 180, 150, 120)):
            song.add("drums", tom(f, 0.3), t0 + (2 + k * 0.5) * BEAT, 0.55)
        song.add("drums", snare(0.15), t0 + 3.5 * BEAT, 0.35)
        song.add("drums", snare(0.15), t0 + 3.75 * BEAT, 0.45)
    if bar % 8 == 0:
        song.add("drums", cymbal(1.8), t0, 0.18)


def _bass(song: Song, chords: list[str], t0: float, intense: bool) -> None:
    # Springende bas: grondtoon, octaaf, kwint (in achtsten); elke halve maat het eigen akkoord.
    pattern = [0, None, 12, 0, 7, None, 12, 7] if not intense else [0, 0, 12, 0, 7, 0, 12, 7]
    for e, iv in enumerate(pattern):
        if iv is None:
            continue
        root, _ = _chord_at(chords, e // 4)
        song.add("bass", bass_note(midi(root + iv), EIGHTH * 0.9), t0 + e * EIGHTH, 0.8)


def _harmony(song: Song, chords: list[str], t0: float, brass_stabs: bool) -> None:
    for half in range(2):
        root, shape = _chord_at(chords, half)
        voicing = [root + 12 + iv for iv in shape]
        song.add("pad", pad([midi(v) for v in voicing], BAR / 2), t0 + half * BAR / 2, 0.55)
        # Pizzicato-akkoorden op de tegentijd ("oom-PA").
        for e in (1, 3):
            for k, v in enumerate(voicing):
                song.add("chords", pizz(midi(v + 12), 0.3), t0 + half * BAR / 2 + e * EIGHTH + k * 0.004, 0.32)
    if brass_stabs:
        root, shape = _chord_at(chords, 0)
        for iv in shape:
            song.add("brass", brass(midi(root + 24 + iv), EIGHTH * 1.6), t0, 0.28)


def _melody(song: Song, notes: list[tuple[int | None, int]], t0: float, voice: str) -> None:
    pos = 0
    for n, length in notes:
        if n is not None:
            d = length * EIGHTH
            at = t0 + pos * EIGHTH
            if voice == "marimba":
                # Lange noten krijgen een zachte roffel, zoals een echte marimbaspeler doet.
                hits = max(1, length // 2) if length >= 4 else 1
                for h in range(hits):
                    song.add("lead", marimba(midi(n), max(0.5, d)), at + h * d / hits, 0.75 if h == 0 else 0.4)
                song.add("lead", glock(midi(n + 12), 0.7), at, 0.16)
            else:
                song.add("lead", brass(midi(n), d * 0.95), at, 0.5)
                song.add("lead", marimba(midi(n), 0.6), at, 0.35)
        pos += length


def _render(song: Song, sections: list[tuple[list, list, str, bool]], intense: bool) -> None:
    bar = 0
    for melody, chords, voice, stabs in sections:
        for i in range(len(melody)):
            t0 = bar * BAR
            _drums(song, bar, t0, intense, fill=(i == len(melody) - 1))
            _bass(song, chords[i], t0, intense)
            _harmony(song, chords[i], t0, stabs)
            _melody(song, melody[i], t0, voice)
            bar += 1


def _loop(x: np.ndarray, length: float) -> np.ndarray:
    """De galm na het einde komt terug over het begin: naadloze loop."""
    n = int(length * SR)
    out = x[:n].copy()
    rest = x[n:]
    out[: len(rest)] += rest[:n]
    return out


def _sidechain(x: np.ndarray, depth: float) -> np.ndarray:
    """Pomp-effect: bas en akkoorden duiken even weg op elke tel, zodat de kick erdoor komt."""
    t = np.arange(len(x)) / SR
    phase = (t % BEAT) / BEAT
    return x * (1 - depth * np.exp(-phase * 9))


def _mix_layers(song: Song) -> dict[str, np.ndarray]:
    tr = song.tracks
    parts = {
        "drums": reverb(tr["drums"], 0.6, 0.08),
        "bass": _sidechain(lowpass(tr["bass"], 2000), 0.3),
        "chords": reverb(_sidechain(tr["chords"], 0.2), 1.0, 0.18),
        "pad": reverb(_sidechain(tr["pad"], 0.4), 1.6, 0.3),
        "brass": reverb(tr["brass"], 1.2, 0.2),
        "lead": reverb(tr["lead"], 1.3, 0.2),
    }
    n = min(len(v) for v in parts.values())
    p = {k: v[:n] for k, v in parts.items()}
    layers = {
        "Base": p["drums"] * 0.9 + p["bass"] * 0.85,
        "Harmony": p["chords"] * 0.9 + p["pad"] * 0.6 + p["brass"] * 0.8,
        "Melody": p["lead"] * 0.9,
    }
    return {k: highpass(_loop(v, song.length), 35) for k, v in layers.items()}


def battle_layers() -> dict[str, np.ndarray]:
    sections = [
        (HOOK_A, CH_A, "marimba", True),
        (HOOK_A2, CH_A, "marimba", False),
        (MEL_B, CH_B, "brass", False),
        (HOOK_A, CH_A, "marimba", True),
    ]
    song = Song(32)
    _render(song, sections, intense=False)
    return _mix_layers(song)


def final_track() -> np.ndarray:
    sections = [
        (MEL_FINAL, CH_FINAL, "marimba", True),
        (HOOK_A2, CH_A, "brass", True),
    ]
    song = Song(16)
    _render(song, sections, intense=True)
    layers = _mix_layers(song)
    return layers["Base"] + layers["Harmony"] + layers["Melody"]


def build() -> dict[str, np.ndarray]:
    layers = battle_layers()
    # Gedeelde normalisatie: de drie lagen samen mogen niet clippen.
    full = layers["Base"] + layers["Harmony"] + layers["Melody"]
    scale = 0.85 / np.max(np.abs(full))
    out = {f"Music{k}": v * scale for k, v in layers.items()}
    final = final_track()
    out["MusicFinal"] = final * (0.85 / np.max(np.abs(final)))
    return out
