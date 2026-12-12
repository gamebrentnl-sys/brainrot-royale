"""Geluiden per personage (set v3): stemmen, materialen, aanloop, voetstappen, spreuken.

Stemmen werken zoals in Animal Crossing / Banjo-Kazooie: een paar korte lettergrepen
("ba", "ti", "ko", "lu", "me") die de code achter elkaar afspeelt, elke kaart op zijn
eigen toonhoogte en met zijn eigen volgorde. Zo heeft elk wezen een eigen "zinnetje"
zonder dat we per kaart een stem hoeven te uploaden.

De stem zelf is een zoemtoon (stembanden) door een paar filters (de klinkers a/e/i/o/u).
Alles is eigen synthese: geen opnames of samples van anderen.
"""

from __future__ import annotations

import numpy as np
from scipy import signal

from synth import (
    SR, additive, bandpass, bell, brass, drive, env_adsr, env_exp, fade, highpass, karplus, lowpass, midi, mix,
    noise, place, reverb, saw, sine, square, sweep, sweep_filter, t_axis, tri,
)

RNG = np.random.default_rng(777)

# Klinkers: (formant-frequentie, breedte, sterkte). Cartoonstem, dus iets hoger dan een volwassene.
VOWELS = {
    "a": [(850, 110, 1.0), (1350, 120, 0.55), (2900, 200, 0.25)],
    "e": [(520, 80, 1.0), (2100, 140, 0.5), (3000, 200, 0.25)],
    "i": [(330, 60, 1.0), (2600, 160, 0.45), (3400, 220, 0.3)],
    "o": [(560, 80, 1.0), (950, 100, 0.6), (2700, 200, 0.15)],
    "u": [(380, 70, 1.0), (850, 90, 0.4), (2500, 200, 0.12)],
}


def _resonator(x: np.ndarray, f: np.ndarray | float, bw: float) -> np.ndarray:
    """Twee-polig filter dat één klinkerfrequentie versterkt (mag in de tijd verschuiven)."""
    n = len(x)
    f = np.full(n, float(f)) if np.isscalar(f) else f
    out = np.zeros(n)
    r = np.exp(-np.pi * bw / SR)
    y1 = y2 = 0.0
    block = 64
    for s in range(0, n, block):
        fc = f[s]
        a1 = -2 * r * np.cos(2 * np.pi * fc / SR)
        a2 = r * r
        g = 1 - r
        seg = x[s : s + block]
        y, zi = signal.lfilter([g], [1, a1, a2], seg, zi=signal.lfiltic([g], [1, a1, a2], [y1, y2]))
        out[s : s + len(seg)] = y
        if len(y) >= 2:
            y1, y2 = y[-1], y[-2]
        elif len(y) == 1:
            y1, y2 = y[-1], y1
    return out


def _glottal(f0, dur: float, vib: float = 0.012) -> np.ndarray:
    """Stembanden: zaagtand met een beetje vibrato en ruis (klinkt minder robot)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.full(n, float(f0)) if np.isscalar(f0) else np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(f0)), f0)
    f = f * (1 + vib * np.sin(2 * np.pi * 6.2 * t)) * (1 + 0.004 * RNG.normal(0, 1, n).cumsum() / np.sqrt(n))
    src = saw(f, dur, 30)
    breath = highpass(noise(dur), 1500) * 0.06
    return src + breath


def _vowel(vowel: str, f0, dur: float, to: str | None = None) -> np.ndarray:
    """Een klinker, eventueel glijdend naar een andere (bijv. 'a' -> 'u' = 'au')."""
    src = _glottal(f0, dur)
    n = len(src)
    out = np.zeros(n)
    for i, (f, bw, g) in enumerate(VOWELS[vowel]):
        if to:
            f2 = VOWELS[to][i][0]
            fc = f * (f2 / f) ** np.linspace(0, 1, n)
        else:
            fc = f
        out += _resonator(src, fc, bw) * g
    return out / (np.max(np.abs(out)) + 1e-9)


def _consonant(kind: str) -> np.ndarray:
    if kind == "b":
        d = 0.025
        return lowpass(noise(d), 600) * env_exp(d, 0.008) * 0.8 + sine(sweep(160, 120, d), d) * env_exp(d, 0.01) * 0.5
    if kind == "t":
        d = 0.02
        return bandpass(noise(d), 3000, 7500) * env_exp(d, 0.005) * 0.5
    if kind == "k":
        d = 0.03
        return bandpass(noise(d), 1400, 3200) * env_exp(d, 0.008) * 0.9
    if kind == "m":
        d = 0.05
        return lowpass(_glottal(260, d), 450) * env_adsr(d, 0.005, 0.02, 0.8, 0.01) * 0.6
    if kind == "l":
        d = 0.03
        return lowpass(_glottal(260, d), 900) * env_adsr(d, 0.004, 0.01, 0.7, 0.01) * 0.4
    if kind == "h":
        d = 0.05
        return bandpass(noise(d), 800, 3000) * env_adsr(d, 0.01, 0.02, 0.6, 0.01) * 0.35
    return np.zeros(1)


def _syllable(cons: str, vowel: str, f0a: float, f0b: float, dur: float = 0.12, to: str | None = None):
    c = _consonant(cons)
    v = _vowel(vowel, sweep(f0a, f0b, dur), dur, to)
    v = v * env_adsr(dur, 0.012, 0.04, 0.75, 0.045)
    x = mix((c, 0.0), (v, max(0.0, len(c) / SR - 0.008)))
    return reverb(fade(x, 0.001, 0.01) * 0.9, 0.25, 0.08, 3500)


# Basistoon 262 Hz = C4. De code verschuift dat per kaart (PlaybackSpeed) binnen C-groot.
C4 = midi(60)


def voice_ba():
    return _syllable("b", "a", C4 * 1.03, C4, 0.13)


def voice_ti():
    return _syllable("t", "i", C4 * 1.02, C4 * 1.04, 0.1)


def voice_ko():
    return _syllable("k", "o", C4 * 1.04, C4 * 0.98, 0.12)


def voice_lu():
    return _syllable("l", "u", C4, C4 * 1.03, 0.13)


def voice_me():
    return _syllable("m", "e", C4 * 0.99, C4 * 1.02, 0.12)


def voice_hurt():
    """Korte 'oef!' (geraakt)."""
    d = 0.16
    v = _vowel("u", sweep(C4 * 1.25, C4 * 0.9, d, 0.6), d, "o") * env_adsr(d, 0.006, 0.05, 0.5, 0.06)
    return reverb(mix(_consonant("h") * 0.8, (v, 0.02)), 0.25, 0.08)


def voice_die():
    """Lang wegzakkend 'waaaa...' als een wezen verslagen wordt (komisch, niet zielig)."""
    d = 0.55
    v = _vowel("u", sweep(C4 * 1.5, C4 * 0.62, d, 0.8), d, "a") * env_adsr(d, 0.02, 0.15, 0.7, 0.2)
    return reverb(v, 0.5, 0.15)


def voice_yell():
    """Strijdkreet 'hya!' (bij zware klappen en opladen)."""
    d = 0.2
    v = _vowel("a", sweep(C4 * 1.3, C4 * 1.55, d, 0.3), d) * env_adsr(d, 0.008, 0.05, 0.8, 0.06)
    return reverb(drive(mix(_consonant("h"), (v, 0.03)), 1.6), 0.3, 0.1)


def voice_laugh():
    """'He-he-he!' (gekke en gemene kaarten)."""
    out = []
    for i, k in enumerate((1.12, 1.06, 1.0)):
        d = 0.075
        v = _vowel("e", C4 * 1.4 * k, d) * env_adsr(d, 0.005, 0.02, 0.6, 0.03)
        out.append((mix(_consonant("h") * 0.6, (v, 0.015)), i * 0.11))
    return reverb(mix(*out), 0.3, 0.1)


# ------------------------------------------------------------------ materialen


def hit_metal():
    """Klang van metaal (paperclips, harnas, pannendeksels)."""
    d = 0.5
    ring = additive(sweep(1180, 1150, d), d, [(1, 1), (2.76, 0.6), (5.4, 0.35), (8.9, 0.2)]) * env_exp(d, 0.12)
    clack = highpass(noise(0.015), 2500) * env_exp(0.015, 0.003) * 0.8
    thud = sine(sweep(300, 150, 0.08), 0.08) * env_exp(0.08, 0.02) * 0.5
    return reverb(mix(clack, thud, ring * 0.35), 0.35, 0.12, 6000)


def hit_squish():
    """Natte klets (eten: pizza, tomaat, muffin)."""
    d = 0.22
    t = t_axis(d)
    wet = bandpass(noise(d), 300, 2200) * env_exp(d, 0.05) * (1 + 0.5 * np.sin(2 * np.pi * 45 * t))
    blob = sine(sweep(260, 90, d, 0.5), d) * env_exp(d, 0.06) * 0.7
    drops = np.zeros(int(0.3 * SR))
    for _ in range(4):
        f = RNG.uniform(700, 1400)
        place(drops, sine(sweep(f, f * 1.6, 0.03), 0.03) * env_exp(0.03, 0.01), RNG.uniform(0.04, 0.2), 0.25)
    return reverb(mix(drive(wet, 1.5), blob, drops), 0.3, 0.1)


def hit_wood():
    """Houten tok (kast, katapult, stokbrood)."""
    d = 0.2
    knock = additive(sweep(420, 380, d), d, [(1, 1), (2.1, 0.5), (3.7, 0.2)]) * env_exp(d, 0.035)
    click = bandpass(noise(0.02), 1500, 5000) * env_exp(0.02, 0.004) * 0.6
    return reverb(mix(knock, click), 0.3, 0.12)


# ------------------------------------------------------------------ aanloop (wind-up)


def windup_whoosh():
    """Uithalen voor een klap (kort)."""
    d = 0.22
    w = sweep_filter(noise(d), 400, 2400, 2.2) * env_adsr(d, 0.15, 0.02, 0.8, 0.05) * 2.2
    return reverb(w, 0.25, 0.08)


def windup_big():
    """Zware aanloop: krakend opspannen + stijgende bromtoon (reuzen, opladen)."""
    d = 0.45
    groan = lowpass(saw(sweep(midi(36), midi(43), d, 0.7), d, 20), 900) * env_adsr(d, 0.2, 0.05, 0.9, 0.05) * 0.5
    creak = np.zeros(int(d * SR))
    for i in range(7):
        place(creak, bandpass(noise(0.012), 900, 2500) * env_exp(0.012, 0.004), 0.03 + i * 0.05, 0.25 + i * 0.05)
    air = sweep_filter(noise(d), 300, 1500, 2) * env_adsr(d, 0.35, 0.02, 0.8, 0.04) * 1.4
    return reverb(drive(mix(groan, creak, air), 1.4), 0.35, 0.1)


def windup_magic():
    """Tover-aanloop: snel stijgend glinsterloopje in C-groot (C E G C)."""
    d = 0.4
    x = np.zeros(int(d * SR))
    for i, n in enumerate((84, 88, 91, 96)):
        place(x, bell(midi(n), 0.25, 0.08), i * 0.065, 0.22 + i * 0.05)
    shimmer = sweep_filter(noise(d), 2500, 8000, 3) * env_adsr(d, 0.25, 0.05, 0.6, 0.08) * 0.6
    return reverb(mix(x, shimmer), 0.6, 0.25, 8000)


# ------------------------------------------------------------------ bewegen


def step_light():
    """Klein pootje: zacht tikje (de code speelt er elke paar stappen één)."""
    d = 0.06
    tap = bandpass(noise(d), 900, 4000) * env_exp(d, 0.01)
    body = sine(sweep(260, 160, d), d) * env_exp(d, 0.015) * 0.6
    return mix(tap, body)


def step_heavy():
    """Zware stap: doffe dreun (reuzen)."""
    d = 0.3
    thud = sine(sweep(95, 42, d, 0.4), d) * env_exp(d, 0.08)
    dust = lowpass(noise(0.15), 700) * env_exp(0.15, 0.04) * 0.6
    return reverb(drive(mix(thud * 1.3, dust), 1.6), 0.3, 0.08)


def step_wheel():
    """Wieltjes: kort geratel (e-step, winkelkar)."""
    d = 0.32
    x = np.zeros(int(d * SR))
    for i in range(10):
        place(x, bandpass(noise(0.01), 1500, 5000) * env_exp(0.01, 0.003), i * 0.03 + RNG.uniform(0, 0.006), 0.5)
    hum = lowpass(saw(sweep(95, 110, d), d, 10), 600) * env_adsr(d, 0.04, 0.05, 0.7, 0.08) * 0.35
    return mix(x, hum)


def step_buzz():
    """Vleugeltjes/propeller: kort zoempje (vliegers)."""
    d = 0.28
    t = t_axis(d)
    f = 210 * (1 + 0.03 * np.sin(2 * np.pi * 9 * t))
    b = bandpass(saw(f, d, 25), 400, 4000) * (0.7 + 0.3 * np.sin(2 * np.pi * 34 * t))
    return b * env_adsr(d, 0.05, 0.05, 0.8, 0.1) * 0.6


# ------------------------------------------------------------------ spreuken en gebouwen


def build_place():
    """Gebouw neerzetten: klonk + ratel van schroeven."""
    d = 0.45
    clunk = mix(sine(sweep(140, 60, 0.25, 0.4), 0.25) * env_exp(0.25, 0.07), hit_wood() * 0.5)
    ratchet = np.zeros(int(d * SR))
    for i in range(6):
        place(ratchet, hit_metal()[: int(0.05 * SR)] * env_exp(0.05, 0.012), 0.15 + i * 0.04, 0.35)
    return reverb(drive(mix(clunk, ratchet), 1.4), 0.4, 0.12)


def spell_fall():
    """Fluitend iets dat uit de lucht valt (gehaktbal, raket): de code laat hem eindigen op de inslag."""
    d = 0.8
    t = t_axis(d)
    f = sweep(midi(96), midi(79), d, 1.2) * (1 + 0.004 * np.sin(2 * np.pi * 7 * t))
    whistle = sine(f, d) * env_adsr(d, 0.15, 0.1, 0.8, 0.05) * 0.45
    air = sweep_filter(noise(d), 1200, 400, 2) * env_adsr(d, 0.4, 0.1, 0.9, 0.05) * 1.2
    return reverb(mix(whistle, air), 0.4, 0.15)


def spell_rocket():
    """Raketmotor die ontsteekt (Missilasagna)."""
    d = 0.7
    ign = drive(lowpass(noise(d), 1800) * env_adsr(d, 0.01, 0.15, 0.6, 0.3), 2.5) * 0.8
    whoosh = sweep_filter(noise(d), 500, 3000, 2) * env_adsr(d, 0.2, 0.1, 0.7, 0.2) * 1.5
    pop = sine(sweep(200, 80, 0.12), 0.12) * env_exp(0.12, 0.04)
    return reverb(mix(pop, ign, whoosh), 0.4, 0.12)


def spell_pop():
    """Boing! Koffer klapt open / iets springt eruit (C naar G)."""
    d = 0.35
    t = t_axis(d)
    f = sweep(midi(55), midi(67), d, 0.4) * (1 + 0.06 * np.sin(2 * np.pi * 18 * t) * np.exp(-t * 6))
    boing = tri(f, d) * env_exp(d, 0.12)
    latch = hit_metal()[: int(0.06 * SR)] * env_exp(0.06, 0.015) * 0.6
    return reverb(mix(latch, (boing, 0.02)), 0.3, 0.12)


def steam_hiss():
    """Stoomstraal (strijkijzer, donut-suiker)."""
    d = 0.45
    hiss = bandpass(noise(d), 2500, 9000) * env_adsr(d, 0.02, 0.08, 0.6, 0.2) * 0.8
    burble = lowpass(noise(d), 400) * env_exp(d, 0.1) * 0.4
    return reverb(mix(hiss, burble), 0.25, 0.08)


def shot_star():
    """Vallende ster die wordt afgeschoten (Telescopino): glinster in G-groot akkoord."""
    d = 0.5
    zoom = sweep_filter(noise(d), 6000, 1500, 3) * env_exp(d, 0.12) * 1.2
    x = np.zeros(int(d * SR))
    for i, n in enumerate((91, 86, 83, 79)):
        place(x, bell(midi(n), 0.3, 0.1), i * 0.04, 0.25)
    return reverb(mix(zoom, x), 0.5, 0.2, 8000)


def legendary_arrive():
    """Handtekening van een legendarische kaart: glitter + koperen C-groot akkoord (op de tel)."""
    d = 1.4
    x = np.zeros(int(d * SR))
    for i, n in enumerate((72, 76, 79, 84, 88, 91, 96)):
        place(x, bell(midi(n), 0.5, 0.2), i * 0.035, 0.18)
    chord = mix(*[(brass(midi(n), 0.9) * env_adsr(0.9, 0.02, 0.2, 0.6, 0.5) * 0.25, 0.22) for n in (48, 55, 60, 64, 67)])
    boom = sine(sweep(90, 40, 0.5), 0.5) * env_exp(0.5, 0.15) * 0.8
    shimmer = highpass(noise(d), 6000) * env_adsr(d, 0.3, 0.3, 0.3, 0.7) * 0.15
    return reverb(mix(x, (chord, 0.0), (boom, 0.22), shimmer), 1.6, 0.35, 7000)


V3 = {
    "VoiceBa": voice_ba,
    "VoiceTi": voice_ti,
    "VoiceKo": voice_ko,
    "VoiceLu": voice_lu,
    "VoiceMe": voice_me,
    "VoiceHurt": voice_hurt,
    "VoiceDie": voice_die,
    "VoiceYell": voice_yell,
    "VoiceLaugh": voice_laugh,
    "HitMetal": hit_metal,
    "HitSquish": hit_squish,
    "HitWood": hit_wood,
    "WindupWhoosh": windup_whoosh,
    "WindupBig": windup_big,
    "WindupMagic": windup_magic,
    "StepLight": step_light,
    "StepHeavy": step_heavy,
    "StepWheel": step_wheel,
    "StepBuzz": step_buzz,
    "BuildPlace": build_place,
    "SpellFall": spell_fall,
    "SpellRocket": spell_rocket,
    "SpellPop": spell_pop,
    "SteamHiss": steam_hiss,
    "ShotStar": shot_star,
    "LegendaryArrive": legendary_arrive,
}
