"""Instrumenten voor de anime-stijl (set v4): rockband, strijkers, synths en Japanse instrumenten.

Alles is eigen synthese (sinussen, ruis, filters, getokkelde-snaar-model). Geen samples.
Gebruikt door anime_music.py (muziek) en anime_sfx.py (effecten en stemmen).
"""

from __future__ import annotations

import numpy as np

from synth import (
    SR, additive, bandpass, drive, env_adsr, env_exp, highpass, karplus, lowpass, midi, mix, noise, place, saw,
    sine, sweep, t_axis,
)

RNG = np.random.default_rng(2026)


def _vibrato(n: int, rate: float, depth: float, delay: float) -> np.ndarray:
    t = np.arange(n) / SR
    return 1 + depth * np.sin(2 * np.pi * rate * t) * np.clip((t - delay) / 0.15, 0, 1)


# ---------------------------------------------------------------- rockband


def power_chord(root: int, dur: float, muted: bool = False) -> np.ndarray:
    """Vervormde elektrische gitaar: grondtoon + kwint + octaaf (het anime-opening-geluid)."""
    n = int(dur * SR)
    x = np.zeros(n)
    for iv in (0, 7, 12):
        for det in (0.997, 1.003):
            x += saw(midi(root + iv) * det, dur, 28)[:n]
    if muted:
        # Palm mute: dof en kort ("tsjk").
        x = lowpass(x, 900, 2) * env_exp(dur, 0.07, 0.002)
        y = drive(x * 0.5, 5)
    else:
        x = x * env_adsr(dur, 0.004, 0.3, 0.8, min(0.06, dur * 0.3))
        y = drive(x * 0.5, 7)
    # Versterkerkast: geen diepe rommel, geen scherpe ruis.
    y = lowpass(highpass(y, 110), 4200, 2)
    return y * 0.35


def guitar_lead(freq: float, dur: float) -> np.ndarray:
    """Zingende gitaarsolo-toon met vibrato (verdubbelt de melodie in het refrein)."""
    n = int(dur * SR)
    f = freq * _vibrato(n, 5.8, 0.008, 0.12)
    x = saw(f, dur, 26) * env_adsr(dur, 0.006, 0.2, 0.85, min(0.07, dur * 0.3))
    y = drive(x * 1.2, 4)
    return lowpass(highpass(y, 200), 4800, 2) * 0.4


def rock_bass(freq: float, dur: float) -> np.ndarray:
    """Plectrum-bas: grondtoon met heldere boventonen en een tik bij de aanslag."""
    x = additive(freq, dur, [(1, 1.0), (2, 0.6), (3, 0.4), (4, 0.25), (5, 0.15), (6, 0.08)])
    x = lowpass(x, 1800) * env_adsr(dur, 0.003, 0.15, 0.7, min(0.04, dur * 0.3))
    pick = bandpass(noise(0.012), 1500, 5000) * env_exp(0.012, 0.003) * 0.25
    return drive(mix(x, pick), 1.4)


def rock_kick() -> np.ndarray:
    d = 0.32
    body = sine(sweep(170, 48, d, 0.3), d) * env_exp(d, 0.11)
    beater = highpass(noise(0.012), 2500) * env_exp(0.012, 0.0025) * 0.5
    return drive(mix(body, beater), 1.8)


def rock_snare() -> np.ndarray:
    d = 0.3
    tone = sine(sweep(260, 190, d), d) * env_exp(d, 0.045)
    wires = bandpass(noise(d), 1800, 10000) * env_exp(d, 0.09)
    crack = highpass(noise(0.01), 4000) * env_exp(0.01, 0.002) * 0.6
    return drive(mix(tone * 0.7 + wires, crack), 1.3)


def crash(dur: float = 2.0) -> np.ndarray:
    nz = highpass(noise(dur), 3500, 2)
    metal = additive(470, dur, [(1, 0.2), (1.53, 0.25), (2.17, 0.25), (2.81, 0.2), (3.6, 0.2), (4.7, 0.15)])
    return (nz * 0.85 + metal * 0.12) * env_exp(dur, 0.6, 0.001)


def ride(dur: float = 0.5) -> np.ndarray:
    ping = additive(3100, dur, [(1, 0.5), (1.41, 0.3), (2.2, 0.2)]) * env_exp(dur, 0.25)
    wash = highpass(noise(dur), 6000) * env_exp(dur, 0.12) * 0.35
    return ping * 0.25 + wash


def closed_hat() -> np.ndarray:
    d = 0.05
    return highpass(noise(d), 7500, 2) * env_exp(d, 0.014)


def open_hat() -> np.ndarray:
    d = 0.3
    return highpass(noise(d), 7000, 2) * env_exp(d, 0.1)


def floor_tom(freq: float) -> np.ndarray:
    d = 0.35
    return drive(sine(sweep(freq * 1.5, freq, d, 0.3), d) * env_exp(d, 0.14), 1.3)


# ---------------------------------------------------------------- orkest en synths


def string_stab(freq: float, dur: float) -> np.ndarray:
    """Staccato strijkers (snelle 16e-motor uit anime-gevechtsmuziek)."""
    n = int(dur * SR)
    x = np.zeros(n)
    for det in (0.996, 1.0, 1.004):
        x += saw(freq * det, dur, 18)[:n]
    x = lowpass(x, 3200, 2) * env_adsr(dur, 0.006, 0.06, 0.35, min(0.04, dur * 0.4))
    return x / 3


def string_pad(freqs: list[float], dur: float) -> np.ndarray:
    n = int(dur * SR)
    out = np.zeros(n)
    for f in freqs:
        v = _vibrato(n, 5.0, 0.003, 0.2)
        for det in (0.995, 1.0, 1.005):
            out += saw(f * det * v, dur, 16)[:n]
    out = lowpass(out, 2600, 2) / (3 * max(1, len(freqs)))
    return out * env_adsr(dur, 0.18, 0.4, 0.85, 0.2)


def supersaw_lead(freq: float, dur: float) -> np.ndarray:
    """Heldere hoofdmelodie: vijf licht ontstemde zaagtanden met vibrato (anime-opening-synth)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    v = _vibrato(n, 6.0, 0.006, 0.18)
    x = np.zeros(n)
    for det, amp in ((0.99, 0.6), (0.995, 0.8), (1.0, 1.0), (1.005, 0.8), (1.01, 0.6)):
        x += saw(freq * det * v, dur, 20)[:n] * amp
    bright = lowpass(x, 5500, 2)
    dull = lowpass(x, 1600, 2)
    open_ = np.clip(t / 0.03, 0, 1) * (0.55 + 0.45 * np.exp(-t / 0.3))
    y = dull * (1 - open_) + bright * open_
    return y * env_adsr(dur, 0.008, 0.25, 0.8, min(0.07, dur * 0.3)) * 0.25


def synth_pluck(freq: float, dur: float = 0.25) -> np.ndarray:
    """Synthwave-arpeggio: zaagtand met een filter dat snel dichtgaat."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = saw(freq, dur, 22) + saw(freq * 1.006, dur, 22)
    bright = lowpass(x, 6000, 2)
    dull = lowpass(x, 700, 2)
    k = np.exp(-t / 0.05)
    return (bright * k + dull * (1 - k)) * env_exp(dur, 0.12, 0.002) * 0.4


def synth_bass(freq: float, dur: float) -> np.ndarray:
    x = saw(freq, dur, 16)
    return lowpass(x, 900, 2) * env_adsr(dur, 0.004, 0.1, 0.7, 0.03) * 0.8


def piano(freq: float, dur: float = 1.6) -> np.ndarray:
    """Zachte piano: boventonen die sneller wegsterven dan de grondtoon, plus een hamertje."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, 9):
        f = freq * k * (1 + 0.0004 * k * k)  # snaren zijn een tikje "stijf"
        if f < SR / 2 - 500:
            out += (0.9 / k**1.3) * np.sin(2 * np.pi * f * t) * np.exp(-t / (1.4 / (1 + 0.6 * k)))
    hammer = lowpass(noise(0.01), 2500) * env_exp(0.01, 0.003) * 0.2
    out[: len(hammer)] += hammer
    return out * np.clip(t / 0.003, 0, 1) * 0.6


def choir(freqs: list[float], dur: float) -> np.ndarray:
    """Koor op 'aah' (episch): stembandtonen door vaste klinkerfilters."""
    from scipy import signal as _sig

    n = int(dur * SR)
    src = np.zeros(n)
    for f in freqs:
        for det in (0.994, 1.0, 1.006):
            src += saw(f * det * _vibrato(n, 5.2 + RNG.uniform(-0.4, 0.4), 0.006, 0.1), dur, 30)[:n]
    out = np.zeros(n)
    for fc, bw, g in ((800, 120, 1.0), (1150, 130, 0.6), (2900, 220, 0.25)):
        r = np.exp(-np.pi * bw / SR)
        a1, a2 = -2 * r * np.cos(2 * np.pi * fc / SR), r * r
        out += _sig.lfilter([1 - r], [1, a1, a2], src) * g
    out = out / (np.max(np.abs(out)) + 1e-9)
    return out * env_adsr(dur, 0.3, 0.5, 0.85, 0.3)


def orch_hit(freqs: list[float]) -> np.ndarray:
    """Orkestklap: koper + strijkers + pauk tegelijk."""
    d = 0.9
    x = np.zeros(int(d * SR))
    for f in freqs:
        x += string_stab(f, d) * 0.8
        x += saw(f, d, 20)[: len(x)] * env_exp(d, 0.2) * 0.25
    x = lowpass(x, 4000)
    timp = sine(sweep(110, 70, d, 0.4), d) * env_exp(d, 0.3) * 0.8
    return (x / max(1, len(freqs)) + timp) * env_exp(d, 0.35, 0.002)


# ---------------------------------------------------------------- Japanse instrumenten


def koto(freq: float, dur: float = 1.4) -> np.ndarray:
    """Koto (Japanse citer): heldere tokkel die net iets te hoog begint en dan op toon valt."""
    x = karplus(freq * 1.004, dur, 0.85, 0.997)
    n = len(x)
    t = np.arange(n) / SR
    pluck = bandpass(noise(0.015), 2000, 7000) * env_exp(0.015, 0.003) * 0.3
    x[: len(pluck)] += pluck
    body = lowpass(x, 5000) * np.exp(-t / 0.9)
    return body * 0.8


def shamisen(freq: float, dur: float = 0.5) -> np.ndarray:
    """Shamisen: droge, zoemende tokkel (de 'sawari'-buzz)."""
    x = karplus(freq, dur, 1.0, 0.99)
    x = drive(x * 1.5, 2.2)
    buzz = bandpass(x, 2500, 7000) * 0.5
    return (x * 0.7 + buzz) * env_exp(dur, 0.18, 0.001) * 0.7


def flute(freq: float, dur: float, breath: float = 0.25) -> np.ndarray:
    """Bamboefluit (shinobue/shakuhachi-achtig): zachte toon, adem en vibrato."""
    n = int(dur * SR)
    f = freq * _vibrato(n, 5.0, 0.01, 0.25)
    tone = additive(f, dur, [(1, 1.0), (2, 0.25), (3, 0.12), (4, 0.04)])
    air = bandpass(noise(dur), freq * 1.5, min(freq * 6, 15000)) * breath
    chiff = bandpass(noise(0.04), 2000, 8000) * env_exp(0.04, 0.012) * 0.4
    x = (tone + air) * env_adsr(dur, 0.05, 0.2, 0.8, min(0.12, dur * 0.3))
    x[: len(chiff)] += chiff
    return x * 0.5


def taiko(big: bool = True) -> np.ndarray:
    """Taiko-trom: diepe dreun met een vel-klap."""
    d = 0.9 if big else 0.4
    f0, f1 = (95, 52) if big else (180, 120)
    body = sine(sweep(f0, f1, d, 0.25), d) * env_exp(d, 0.28 if big else 0.12)
    skin = lowpass(noise(0.05), 1800) * env_exp(0.05, 0.015) * 0.7
    return drive(mix(body, skin), 1.6)


def taiko_rim() -> np.ndarray:
    """'Ka': stokje op de rand van de taiko."""
    d = 0.08
    return additive(1250, d, [(1, 1), (2.3, 0.5), (3.9, 0.3)]) * env_exp(d, 0.015) * 0.6


def chappa() -> np.ndarray:
    """Kleine handbekkentjes van een Japans zomerfestival."""
    d = 0.25
    m = additive(2350, d, [(1, 0.5), (1.37, 0.4), (2.05, 0.3), (2.9, 0.2)])
    return (m + highpass(noise(d), 6000) * 0.4) * env_exp(d, 0.07) * 0.5


def wind_chime(freq: float) -> np.ndarray:
    """Furin (glazen windbelletje)."""
    d = 1.8
    t = t_axis(d)
    out = np.zeros(len(t))
    for r, a, dec in ((1, 1, 0.9), (2.32, 0.4, 0.4), (4.25, 0.2, 0.2), (6.8, 0.1, 0.1)):
        if freq * r < SR / 2 - 500:
            out += a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / dec)
    return out * np.clip(t / 0.001, 0, 1) * 0.4


def celesta(freq: float, dur: float = 1.2) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for r, a, dec in ((1, 1, 0.7), (2, 0.3, 0.3), (3.0, 0.12, 0.12), (4.1, 0.06, 0.06)):
        if freq * r < SR / 2 - 500:
            out += a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / dec)
    return out * np.clip(t / 0.0015, 0, 1) * 0.5


def place_all(buf: np.ndarray, items: list[tuple[np.ndarray, float, float]]) -> None:
    for x, at, g in items:
        place(buf, x, at, g)
