"""Muziek v4: anime-stijl (zie "Geluidsontwerp" + de anime-pivot).

Wat er gelijk blijft aan v2 (de Nintendo-regels):
- Alles in C-groot, zodat de noot-ladders en jingles van de effecten er altijd mooi in passen.
- 4/4 op 128,57 BPM: 1 Aura (2,8 s) = precies 6 tellen.
- Drie lagen die samen loopen (Base = drums + bas, Harmony = gitaar + strijkers, Melody = deuntje)
  en een vollere MusicFinal voor de laatste minuut (overtime: de code speelt hem een halve toon hoger).

Wat er nieuw is (anime-gevechtsmuziek / "opening"-gevoel):
- Rockband: vervormde power chords, plectrum-bas, rockdrums, plus strijkers die in 16en jagen.
- Het refrein gebruikt de bekendste J-pop-akkoordreeks (IV-V-iii-vi = F-G-Em-Am in C).
- Een supersaw-synth zingt de melodie, in het refrein verdubbeld door een gitaarsolo-toon.
- Per arena een extra laag (MusicArena<Naam>) die precies meeloopt met de gevechtsmuziek:
  Sakura School = koto + windbelletjes, Neon City = synthwave-arpeggio, Night Market = shamisen,
  festivalfluit en bekkentjes, Volcano Dojo = taiko-trommels, Snow Shrine = celesta en
  windbelletjes, Aura Colosseum = koor en orkestklappen.
- MusicLobby: rustig thema voor het menu (piano, fluit, koto).

Alle melodieën zijn zelf gecomponeerd. Noten zijn MIDI-nummers (60 = middelste C), duur in achtsten.
"""

from __future__ import annotations

import numpy as np

import anime_inst as ai
from synth import SR, fade, highpass, lowpass, midi, place, shaker
from synth import reverb as _reverb

BPM = 60 / (2.8 / 6)  # 128,57
BEAT = 60 / BPM
EIGHTH = BEAT / 2
SIXTEENTH = BEAT / 4
BAR = BEAT * 4

# Grondtoon (gitaar/bas-register) en akkoordvorm.
CHORDS = {
    "C": (48, (0, 4, 7)),
    "Dm": (38, (0, 3, 7)),
    "Em": (40, (0, 3, 7)),
    "F": (41, (0, 4, 7)),
    "G": (43, (0, 4, 7)),
    "Am": (45, (0, 3, 7)),
}


def tones(chord: str, low: int) -> list[int]:
    """Akkoordtonen vanaf noot `low` omhoog (twee octaven), voor arpeggio's."""
    root, shape = CHORDS[chord]
    out = []
    for octave in range(-2, 6):
        for iv in shape:
            n = root + iv + 12 * octave
            if low <= n < low + 24:
                out.append(n)
    return sorted(out)


# ------------------------------------------------------------------ compositie

# A: het haakje (vers), over de J-pop-reeks F-G-Em-Am | F-G-C-C.
MEL_A = [
    [(72, 1), (74, 1), (77, 2), (76, 1), (77, 1), (81, 2)],
    [(79, 3), (74, 1), (79, 2), (83, 2)],
    [(83, 1), (84, 1), (83, 2), (79, 2), (76, 2)],
    [(76, 3), (72, 1), (76, 2), (81, 2)],
    [(81, 2), (84, 2), (81, 1), (79, 1), (77, 2)],
    [(79, 2), (83, 2), (86, 3), (84, 1)],
    [(84, 6), (79, 1), (84, 1)],
    [(88, 4), (None, 2), (79, 1), (81, 1)],
]
CH_A = ["F", "G", "Em", "Am", "F", "G", "C", "C"]

# B: opbouw (spanning), lager en hakkeriger.
MEL_B = [
    [(69, 2), (72, 1), (76, 1), (None, 1), (76, 1), (74, 1), (72, 1)],
    [(72, 2), (69, 1), (72, 1), (77, 4)],
    [(76, 2), (79, 1), (76, 1), (72, 2), (74, 2)],
    [(74, 4), (71, 2), (67, 2)],
    [(69, 1), (72, 1), (76, 1), (81, 1), (79, 2), (76, 2)],
    [(77, 2), (81, 2), (84, 2), (81, 2)],
    [(79, 2), (83, 2), (86, 2), (83, 2)],
    [(86, 1), (84, 1), (83, 1), (81, 1), (79, 1), (81, 1), (83, 1), (86, 1)],
]
CH_B = ["Am", "F", "C", "G", "Am", "F", "G", "G"]

# C: refrein, lange zwevende noten.
MEL_C = [
    [(84, 3), (81, 1), (84, 2), (86, 2)],
    [(86, 3), (83, 1), (79, 4)],
    [(79, 2), (83, 2), (88, 3), (86, 1)],
    [(84, 4), (81, 2), (84, 2)],
    [(86, 3), (84, 1), (81, 2), (77, 2)],
    [(79, 1), (81, 1), (83, 1), (84, 1), (86, 2), (83, 2)],
    [(84, 8)],
    [(None, 4), (79, 1), (81, 1), (83, 1), (84, 1)],
]
CH_C = ["F", "G", "Em", "Am", "Dm", "G", "C", "C"]

# D: het haakje nog een keer, maar eindigt op G zodat de loop terugvalt op het begin.
MEL_D = MEL_A[:6] + [
    [(84, 4), (79, 2), (76, 2)],
    [(79, 2), (74, 2), (71, 2), (74, 1), (71, 1)],
]
CH_D = ["F", "G", "Em", "Am", "F", "G", "C", "G"]

# Refrein met een eind op G (voor MusicFinal, die ook moet loopen).
MEL_C_LOOP = MEL_C[:6] + [[(84, 4), (86, 2), (88, 2)], [(86, 4), (83, 2), (79, 2)]]
CH_C_LOOP = ["F", "G", "Em", "Am", "Dm", "G", "C", "G"]

BATTLE = [(MEL_A, CH_A, "verse"), (MEL_B, CH_B, "build"), (MEL_C, CH_C, "chorus"), (MEL_D, CH_D, "verse")]
FINAL = [(MEL_C_LOOP, CH_C_LOOP, "final"), (MEL_D, CH_D, "final")]


class Bar:
    def __init__(self, index: int, t0: float, chord: str, melody, energy: str, first: bool, last: bool):
        self.index, self.t0, self.chord, self.melody = index, t0, chord, melody
        self.energy, self.first, self.last = energy, first, last


def timeline(sections) -> list[Bar]:
    bars = []
    for melody, chords, energy in sections:
        for i in range(len(melody)):
            bars.append(Bar(len(bars), len(bars) * BAR, chords[i], melody[i], energy, i == 0, i == len(melody) - 1))
    return bars


class Track:
    def __init__(self, bars: int):
        self.length = bars * BAR
        self.buf = np.zeros(int((self.length + 4.0) * SR))

    def add(self, x: np.ndarray, at: float, gain: float = 1.0) -> None:
        place(self.buf, fade(x, 0.0005, 0.02), at, gain)


def reverb(x: np.ndarray, size: float, amount: float) -> np.ndarray:
    """Galm, maar even lang als de invoer (de buffers hebben 4 s ruimte voor de staart)."""
    return _reverb(x, size, amount)[: len(x)]


def _loop(x: np.ndarray, length: float) -> np.ndarray:
    """De galm na het einde komt terug over het begin: naadloze loop."""
    n = int(length * SR)
    out = x[:n].copy()
    rest = x[n:]
    out[: len(rest)] += rest[:n]
    return out


def _sidechain(x: np.ndarray, depth: float) -> np.ndarray:
    t = np.arange(len(x)) / SR
    ph = (t % BEAT) / BEAT
    return x * (1 - depth * np.exp(-ph * 9))


# ------------------------------------------------------------------ de band


def drums(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    kick, snare, hat, ohat = ai.rock_kick(), ai.rock_snare(), ai.closed_hat(), ai.open_hat()
    for b in bars:
        t0, e = b.t0, b.energy
        if e == "verse":
            kicks = [0, 1.5, 2]
        elif e == "build":
            kicks = [0, 1, 2, 3]
        else:
            kicks = [0, 1.5, 2, 2.75, 3.5] if e == "final" else [0, 1.5, 2, 3.5]
        for k in kicks:
            tr.add(kick, t0 + k * BEAT, 1.0)
        for s in (1, 3):
            tr.add(snare, t0 + s * BEAT, 0.8)
        if e in ("chorus", "final"):
            for s in range(4):
                tr.add(hat, t0 + s * BEAT, 0.2)
                tr.add(ohat, t0 + (s + 0.5) * BEAT, 0.22)
        else:
            steps = 16 if e == "build" and b.index % 8 >= 4 else 8
            for s in range(steps):
                tr.add(hat, t0 + s * BAR / steps, 0.26 if (s * 8 // steps) % 2 else 0.15)
        if b.first or (e in ("chorus", "final") and b.index % 2 == 0):
            tr.add(ai.crash(2.2), t0, 0.35 if b.first else 0.22)
        if b.last:
            if e == "build":
                # Roffel die aanzwelt naar het refrein.
                for s in range(8):
                    tr.add(snare, t0 + (2 + s * 0.25) * BEAT, 0.3 + s * 0.07)
            else:
                for k, f in enumerate((210, 170, 140, 110)):
                    tr.add(ai.floor_tom(f), t0 + (2 + k * 0.5) * BEAT, 0.7)
                tr.add(snare, t0 + 3.75 * BEAT, 0.6)
    return tr


def bass(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, _ = CHORDS[b.chord]
        pattern = [0] * 8
        if b.energy in ("chorus", "final"):
            pattern = [0, 0, 12, 0, 0, 12, 7, 12]
        elif b.energy == "build":
            pattern = [0, 0, 0, 0, 0, 0, 12, 7]
        for e, iv in enumerate(pattern):
            tr.add(ai.rock_bass(midi(root + iv), EIGHTH * 0.92), b.t0 + e * EIGHTH, 0.85)
    return tr


def guitar(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, _ = CHORDS[b.chord]
        if b.energy == "verse" or (b.energy == "build" and b.index % 8 < 6):
            # Palm mute in achtsten, met een open akkoord op de eerste tel.
            tr.add(ai.power_chord(root, BEAT * 1.4), b.t0, 0.55)
            for e in range(2, 8):
                tr.add(ai.power_chord(root, EIGHTH * 0.9, muted=True), b.t0 + e * EIGHTH, 0.7)
        elif b.energy == "build":
            for e in range(8):
                tr.add(ai.power_chord(root, EIGHTH * 0.95), b.t0 + e * EIGHTH, 0.5)
        else:
            for at, d in ((0, 1.45), (1.5, 0.95), (2.5, 1.45)):
                tr.add(ai.power_chord(root, BEAT * d), b.t0 + at * BEAT, 0.6)
    return tr


def strings(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, shape = CHORDS[b.chord]
        voicing = [midi(root + 24 + iv) for iv in shape]
        if b.energy == "verse":
            tr.add(ai.string_pad(voicing, BAR), b.t0, 0.5)
        else:
            # De anime-"motor": strijkers in 16en over de akkoordtonen.
            arp = tones(b.chord, root + 24)
            order = [0, 2, 1, 2, 0, 2, 1, 3] * 2
            for s, k in enumerate(order):
                n = arp[k % len(arp)]
                tr.add(ai.string_stab(midi(n), SIXTEENTH * 1.1), b.t0 + s * SIXTEENTH, 0.55 if s % 4 == 0 else 0.38)
            if b.energy in ("chorus", "final"):
                tr.add(ai.string_pad([midi(root + 36 + iv) for iv in shape], BAR), b.t0, 0.3)
    return tr


def melody(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        pos = 0
        for n, length in b.melody:
            if n is not None:
                d = length * EIGHTH
                at = b.t0 + pos * EIGHTH
                tr.add(ai.supersaw_lead(midi(n), d * 0.96), at, 0.9)
                if b.energy in ("chorus", "final"):
                    tr.add(ai.guitar_lead(midi(n - 12), d * 0.96), at, 0.55)
                    if length <= 2:
                        tr.add(ai.celesta(midi(n + 12), 0.6), at, 0.12)
            pos += length
    return tr


# ------------------------------------------------------------------ arena-lagen


def arena_sakura(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, _ = CHORDS[b.chord]
        arp = tones(b.chord, 60)
        if b.energy == "verse":
            steps, order = 4, [0, 2, 3, 2]
        else:
            steps, order = 8, [0, 1, 2, 3, 4, 3, 2, 1]
        for s in range(steps):
            n = arp[order[s] % len(arp)]
            tr.add(ai.koto(midi(n), 1.2), b.t0 + s * BAR / steps, 0.5 if s == 0 else 0.36)
        if b.first or b.index % 4 == 0:
            for k, n in enumerate(tones(b.chord, 96)[:3]):
                tr.add(ai.wind_chime(midi(n)), b.t0 + k * 0.09, 0.22)
        if b.energy == "verse" and b.index % 2 == 1:
            third = tones(b.chord, 74)[1]
            tr.add(ai.flute(midi(third), BAR * 0.9, 0.3), b.t0, 0.3)
    return tr


def arena_neon(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        arp = tones(b.chord, 60)
        order = [0, 1, 2, 3, 2, 1, 0, 1] * 2
        for s in range(16):
            n = arp[order[s] % len(arp)] + (12 if s % 8 == 3 else 0)
            at = b.t0 + s * SIXTEENTH
            x = ai.synth_pluck(midi(n), 0.3)
            tr.add(x, at, 0.45)
            tr.add(lowpass(x, 2500), at + 3 * SIXTEENTH, 0.18)  # echo (stippel-delay)
        if b.energy in ("chorus", "final", "build"):
            root, shape = CHORDS[b.chord]
            for e in range(8):
                tr.add(ai.synth_bass(midi(root + 12), EIGHTH * 0.6), b.t0 + e * EIGHTH, 0.35)
    tr.buf = _sidechain(tr.buf, 0.45)
    return tr


def arena_market(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    ch = ai.chappa()
    for b in bars:
        arp = tones(b.chord, 64)
        for e in range(8):
            if e % 2 == 1 or b.energy in ("chorus", "final"):
                n = arp[(e // 2 + (1 if e % 2 else 0)) % len(arp)]
                tr.add(ai.shamisen(midi(n), 0.45), b.t0 + e * EIGHTH, 0.45 if e % 2 else 0.3)
        for s in (1, 3):
            tr.add(ch, b.t0 + s * BEAT, 0.5)
        if b.energy in ("verse", "build"):
            # Festivalfluit: een tegenmelodie op de terts en kwint van het akkoord.
            hi = tones(b.chord, 79)
            tr.add(ai.flute(midi(hi[0]), BEAT * 1.9, 0.2), b.t0 + 0.5 * BEAT, 0.32)
            tr.add(ai.flute(midi(hi[1]), BEAT * 1.4, 0.2), b.t0 + 2.5 * BEAT, 0.28)
    return tr


def arena_volcano(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    big, small, rim = ai.taiko(True), ai.taiko(False), ai.taiko_rim()
    for b in bars:
        hits = [(0, big, 0.9), (1.5, big, 0.6), (2, small, 0.5), (3, small, 0.5), (3.5, rim, 0.5)]
        if b.energy in ("chorus", "final"):
            hits += [(2.5, big, 0.55), (1, rim, 0.4)]
        for at, x, g in hits:
            tr.add(x, b.t0 + at * BEAT, g)
        if b.last:
            for s in range(8):
                tr.add(small, b.t0 + (2 + s * 0.25) * BEAT, 0.3 + s * 0.06)
        if b.first or (b.energy in ("chorus", "final") and b.index % 2 == 0):
            root, shape = CHORDS[b.chord]
            tr.add(ai.orch_hit([midi(root + 12 + iv) for iv in shape]), b.t0, 0.5)
    return tr


def arena_snow(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, shape = CHORDS[b.chord]
        arp = tones(b.chord, 84)
        for s in range(4):
            tr.add(ai.celesta(midi(arp[(s * 2) % len(arp)]), 1.2), b.t0 + s * BEAT, 0.4 if s == 0 else 0.28)
        tr.add(ai.string_pad([midi(root + 36 + iv) for iv in shape], BAR), b.t0, 0.25)
        if b.index % 2 == 0:
            for k, n in enumerate(tones(b.chord, 91)[:3]):
                tr.add(ai.wind_chime(midi(n)), b.t0 + 1.5 * BEAT + k * 0.12, 0.18)
        if b.energy == "verse" and b.index % 4 == 1:
            tr.add(ai.flute(midi(tones(b.chord, 67)[0]), BAR * 1.8, 0.45), b.t0, 0.3)
    return tr


def arena_colosseum(bars: list[Bar]) -> Track:
    tr = Track(len(bars))
    for b in bars:
        root, shape = CHORDS[b.chord]
        tr.add(ai.choir([midi(root + 24 + iv) for iv in shape], BAR * 1.02), b.t0, 0.4)
        if b.first or (b.energy in ("chorus", "final") and b.index % 2 == 0):
            tr.add(ai.orch_hit([midi(root + 24 + iv) for iv in shape]), b.t0, 0.55)
        if b.last:
            # Paukenroffel naar de volgende sectie.
            for s in range(16):
                tr.add(ai.floor_tom(70), b.t0 + 2 * BEAT + s * SIXTEENTH * 0.5, 0.12 + s * 0.02)
    return tr


ARENAS = {
    "Sakura": arena_sakura,
    "Neon": arena_neon,
    "Market": arena_market,
    "Volcano": arena_volcano,
    "Snow": arena_snow,
    "Colosseum": arena_colosseum,
}


# ------------------------------------------------------------------ lobby

MEL_LOBBY = [
    [(76, 4), (74, 2), (72, 2)],
    [(74, 4), (71, 2), (67, 2)],
    [(72, 3), (74, 1), (76, 2), (79, 2)],
    [(79, 6), (None, 2)],
    [(81, 3), (79, 1), (77, 2), (76, 2)],
    [(76, 2), (79, 2), (84, 4)],
    [(81, 2), (79, 2), (77, 2), (74, 2)],
    [(74, 4), (76, 2), (79, 2)],
]
CH_LOBBY = ["C", "G", "Am", "Em", "F", "C", "F", "G"]


def lobby() -> np.ndarray:
    bars = timeline([(MEL_LOBBY, CH_LOBBY, "verse"), (MEL_LOBBY[:7] + [[(74, 6), (None, 2)]], CH_LOBBY, "chorus")])
    keys, lead, beat, low = Track(16), Track(16), Track(16), Track(16)
    kick, rim = ai.rock_kick(), ai.taiko_rim()
    for b in bars:
        root, shape = CHORDS[b.chord]
        # Piano: gebroken akkoord in achtsten (rustig, "slice of life").
        arp = tones(b.chord, 55)
        for e, k in enumerate([0, 2, 4, 2, 1, 3, 4, 3]):
            keys.add(ai.piano(midi(arp[k % len(arp)]), 1.2), b.t0 + e * EIGHTH, 0.45 if e % 4 == 0 else 0.3)
        keys.add(ai.string_pad([midi(root + 24 + iv) for iv in shape], BAR), b.t0, 0.25)
        low.add(ai.rock_bass(midi(root), BEAT * 1.9), b.t0, 0.6)
        low.add(ai.rock_bass(midi(root + 7), BEAT * 1.9), b.t0 + 2 * BEAT, 0.5)
        beat.add(kick, b.t0, 0.55)
        beat.add(kick, b.t0 + 2.5 * BEAT, 0.4)
        for s in (1, 3):
            beat.add(rim, b.t0 + s * BEAT, 0.5)
        for s in range(8):
            beat.add(shaker(0.06), b.t0 + s * EIGHTH, 0.12 if s % 2 else 0.06)
        pos = 0
        for n, length in b.melody:
            if n is not None:
                at, d = b.t0 + pos * EIGHTH, length * EIGHTH
                if b.energy == "verse":
                    lead.add(ai.flute(midi(n), d * 0.95, 0.18), at, 0.6)
                else:
                    lead.add(ai.koto(midi(n), max(0.8, d)), at, 0.55)
                    lead.add(ai.piano(midi(n + 12), 1.0), at, 0.2)
            pos += length
        if b.first:
            for k, n in enumerate((84, 88, 91, 96)):
                lead.add(ai.wind_chime(midi(n)), b.t0 + k * 0.08, 0.2)
    length = 16 * BAR
    mixed = (
        reverb(keys.buf, 1.6, 0.3) * 0.9
        + reverb(lead.buf, 1.8, 0.32) * 0.9
        + reverb(beat.buf, 0.6, 0.1) * 0.7
        + lowpass(low.buf, 1500) * 0.8
    )
    out = highpass(_loop(mixed, length), 35)
    return out * (0.8 / np.max(np.abs(out)))


# ------------------------------------------------------------------ mixen


def _layers(sections) -> tuple[dict[str, np.ndarray], list[Bar], float]:
    bars = timeline(sections)
    length = len(bars) * BAR
    d, ba, g, s, m = drums(bars), bass(bars), guitar(bars), strings(bars), melody(bars)
    parts = {
        "Base": reverb(d.buf, 0.7, 0.1) * 0.85 + _sidechain(lowpass(ba.buf, 2200), 0.25) * 0.8,
        "Harmony": reverb(g.buf, 0.8, 0.12) * 0.7 + reverb(_sidechain(s.buf, 0.25), 1.4, 0.25) * 0.75,
        "Melody": reverb(m.buf, 1.4, 0.25) * 0.8,
    }
    return {k: highpass(_loop(v, length), 35) for k, v in parts.items()}, bars, length


def _rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(x**2))) + 1e-12


# Luidheid per laag t.o.v. de drums+bas (in dB). De melodie moet er altijd bovenuit komen,
# de arena-laag is "kleur" en zit er net onder.
LEVELS = {"Base": 0.0, "Harmony": -2.5, "Melody": -1.0}
ARENA_LEVEL = {"Volcano": -5.0, "Colosseum": -5.0}
ARENA_DEFAULT = -4.0


def _balance(layers: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    ref = _rms(layers["Base"])
    return {k: v * (ref * 10 ** (LEVELS[k] / 20) / _rms(v)) for k, v in layers.items()}


def build() -> dict[str, np.ndarray]:
    layers, bars, length = _layers(BATTLE)
    layers = _balance(layers)
    ref = _rms(layers["Base"])
    arenas = {}
    for name, fn in ARENAS.items():
        a = highpass(_loop(reverb(fn(bars).buf, 1.3, 0.25), length), 60)
        arenas[name] = a * (ref * 10 ** (ARENA_LEVEL.get(name, ARENA_DEFAULT) / 20) / _rms(a))
    full = layers["Base"] + layers["Harmony"] + layers["Melody"]
    # Gedeelde normalisatie: de drie lagen + de luidste arena-laag samen mogen niet clippen.
    peak = max(np.max(np.abs(full + a)) for a in arenas.values())
    scale = 0.9 / peak
    out = {f"Music{k}": v * scale for k, v in layers.items()}
    for name, a in arenas.items():
        out[f"MusicArena{name}"] = a * scale

    final_layers, _, _ = _layers(FINAL)
    final_layers = _balance(final_layers)
    final = final_layers["Base"] + final_layers["Harmony"] + final_layers["Melody"]
    out["MusicFinal"] = final * (0.9 / np.max(np.abs(final)))
    out["MusicLobby"] = lobby()
    return out


if __name__ == "__main__":
    import time

    t = time.time()
    res = build()
    import generate

    for k, v in res.items():
        generate.write_ogg(k, v, 6)
    for k, v in res.items():
        rms = 20 * np.log10(np.sqrt(np.mean(v**2)) + 1e-9)
        print(f"{k:20s} {len(v) / SR:6.2f}s  rms {rms:6.1f} dB  peak {np.max(np.abs(v)):.2f}")
    print("tijd", round(time.time() - t, 1))
