"""Effecten en stemmen v4: anime-stijl, maar nog steeds "Nintendo-schoon".

Regels:
- Kort, met een duidelijke aanzet, en tonaal in C-groot (pentatonisch) waar er een toon in zit.
- UI-geluiden: zacht en glazig ("kira"), nooit schel.
- Stemmen: Japanse lettergrepen (ha, ki, yo, shi, ra) die de code per held tot een eigen
  "kreetje" rijgt, op noten uit C-groot pentatonisch. Plus anime-kreten: kiai ("hyaaah!"),
  "ngh!" bij een klap, "gwaah..." bij verslagen worden en een "fufufu"-lachje.

De stemmen zijn synthese: een zoemtoon (stembanden) door klinkerfilters. Geen opnames.
"""

from __future__ import annotations

import numpy as np

import anime_inst as ai
from creatures import _glottal, _resonator
from synth import (
    SR, additive, bandpass, bell, drive, env_adsr, env_exp, fade, glock, highpass, lowpass, midi, mix, noise, place,
    reverb, sine, sweep, sweep_filter, t_axis, tri,
)

C4 = midi(60)

# Japanse klinkers (a i u e o): helder en jong, de 'u' zonder getuite lippen.
VOWELS = {
    "a": [(900, 100, 1.0), (1400, 110, 0.6), (3000, 200, 0.3)],
    "i": [(320, 60, 1.0), (2700, 150, 0.5), (3500, 220, 0.35)],
    "u": [(360, 70, 1.0), (1350, 120, 0.4), (2700, 220, 0.2)],
    "e": [(500, 80, 1.0), (2200, 140, 0.55), (3100, 200, 0.3)],
    "o": [(560, 80, 1.0), (1000, 100, 0.6), (2800, 200, 0.2)],
}


def _vowel(v: str, f0, dur: float, to: str | None = None, breath: float = 0.08) -> np.ndarray:
    src = _glottal(f0, dur, 0.01) + highpass(noise(dur), 1200) * breath
    n = len(src)
    out = np.zeros(n)
    for i, (f, bw, g) in enumerate(VOWELS[v]):
        fc = f * (VOWELS[to][i][0] / f) ** np.linspace(0, 1, n) if to else f
        out += _resonator(src, fc, bw) * g
    return out / (np.max(np.abs(out)) + 1e-9)


def _cons(kind: str) -> np.ndarray:
    if kind == "h":
        d = 0.045
        return bandpass(noise(d), 900, 4000) * env_adsr(d, 0.008, 0.02, 0.6, 0.01) * 0.45
    if kind == "k":
        d = 0.028
        return bandpass(noise(d), 1500, 4000) * env_exp(d, 0.006) * 1.0
    if kind == "sh":
        d = 0.075
        return bandpass(noise(d), 2400, 7000) * env_adsr(d, 0.015, 0.03, 0.7, 0.015) * 0.55
    if kind == "f":
        d = 0.05
        return bandpass(noise(d), 1200, 6000) * env_adsr(d, 0.01, 0.02, 0.5, 0.01) * 0.3
    return np.zeros(1)


def _syl(cons: str, v: str, f0a: float, f0b: float, dur: float, glide: str | None = None) -> np.ndarray:
    """Lettergreep. glide='y' = begint als 'i' (yo), glide='r' = Japanse tik-r (ra)."""
    if glide == "y":
        head = _vowel("i", sweep(f0a, f0a, 0.04), 0.04, v) * env_adsr(0.04, 0.008, 0.02, 0.8, 0.005) * 0.6
        body = _vowel(v, sweep(f0a, f0b, dur), dur)
        body = body * env_adsr(dur, 0.006, 0.04, 0.8, 0.045)
        x = mix(head, (body, 0.035))
    elif glide == "r":
        tap = _vowel("e", f0a * 0.95, 0.025) * env_adsr(0.025, 0.004, 0.01, 0.5, 0.008) * 0.5
        body = _vowel(v, sweep(f0a, f0b, dur), dur) * env_adsr(dur, 0.004, 0.04, 0.8, 0.045)
        x = mix(tap, (body, 0.03))
    else:
        c = _cons(cons)
        body = _vowel(v, sweep(f0a, f0b, dur), dur) * env_adsr(dur, 0.006, 0.04, 0.8, 0.045)
        x = mix(c, (body, max(0.0, len(c) / SR - 0.01)))
    return reverb(fade(x, 0.001, 0.01) * 0.9, 0.25, 0.08, 4500)


# Basistoon C4: de code stemt elke lettergreep naar een noot in C-groot pentatonisch.
def voice_ha():
    return _syl("h", "a", C4 * 1.02, C4 * 1.01, 0.12)


def voice_ki():
    return _syl("k", "i", C4 * 1.01, C4 * 1.03, 0.09)


def voice_yo():
    return _syl("", "o", C4 * 1.0, C4 * 1.02, 0.12, glide="y")


def voice_shi():
    return _syl("sh", "i", C4, C4 * 1.02, 0.09)


def voice_ra():
    return _syl("", "a", C4 * 1.01, C4, 0.11, glide="r")


def voice_hurt():
    """'Ngh!': kort, ingehouden, met de stem die even breekt."""
    d = 0.14
    v = _vowel("u", sweep(C4 * 1.3, C4 * 0.95, d, 0.5), d, "a", 0.15)
    v = drive(v * env_adsr(d, 0.004, 0.04, 0.5, 0.05), 2.0)
    return reverb(v, 0.25, 0.08)


def voice_die():
    """'Gwaaah...': valt weg zoals een held die verslagen wordt (dramatisch, niet zielig)."""
    d = 0.6
    k = _cons("k") * 0.6
    v = _vowel("o", sweep(C4 * 1.45, C4 * 0.6, d, 0.9), d, "a", 0.12)
    v = v * env_adsr(d, 0.02, 0.2, 0.7, 0.25)
    return reverb(mix(k, (v, 0.02)), 0.6, 0.18)


def voice_yell():
    """Kiai: 'Hyaaah!' bij zware klappen en opladen."""
    d = 0.32
    h = _cons("h") * 1.2
    f0 = np.concatenate([sweep(C4 * 1.2, C4 * 1.6, d * 0.35, 0.4), sweep(C4 * 1.6, C4 * 1.45, d * 0.65)])
    v = _vowel("i", f0, d, "a", 0.18) * env_adsr(d, 0.01, 0.08, 0.85, 0.09)
    return reverb(drive(mix(h, (v, 0.03)), 2.2), 0.4, 0.12)


def voice_laugh():
    """'Fufufu!': het lachje van een sluwe tegenstander."""
    out = []
    for i, k in enumerate((1.12, 1.06, 1.0)):
        d = 0.08
        v = _vowel("u", C4 * 1.35 * k, d, None, 0.15) * env_adsr(d, 0.006, 0.02, 0.6, 0.03)
        out.append((mix(_cons("f"), (v, 0.03)), i * 0.12))
    return reverb(mix(*out), 0.3, 0.1)


# ------------------------------------------------------------------ menu en kaarten


def ui_click():
    """Glazig 'tok' op C6: kort, zacht, zonder schelle randen."""
    d = 0.09
    body = additive(midi(84), d, [(1, 1.0), (2, 0.25), (3.0, 0.08)]) * env_exp(d, 0.025, 0.001)
    tick = bandpass(noise(0.004), 3000, 9000) * env_exp(0.004, 0.001) * 0.25
    return reverb(mix(body * 0.8, tick), 0.3, 0.1, 7000)


def ui_open():
    """Paneel open: kort koto-glissando omhoog (C D E G A C) met een zuchtje lucht."""
    x = np.zeros(int(0.9 * SR))
    for i, n in enumerate((72, 74, 76, 79, 81, 84)):
        place(x, ai.koto(midi(n), 0.6), i * 0.028, 0.45 + i * 0.05)
    place(x, sweep_filter(noise(0.25), 800, 5000, 2.0) * env_adsr(0.25, 0.12, 0.05, 0.6, 0.1) * 0.35, 0.0)
    place(x, glock(midi(96), 0.5), 0.17, 0.12)
    return reverb(x, 0.8, 0.22, 7000)


def ui_card_select():
    """Kaart oppakken: zachte 'pop' + glinstertje. De toonhoogte komt van de marimba-ladder."""
    d = 0.1
    pop = sine(sweep(500, 1000, d, 0.5), d) * env_exp(d, 0.035)
    spark = glock(midi(100), 0.25) * 0.12
    return reverb(mix(pop * 0.8, (spark, 0.015)), 0.3, 0.12, 8000)


def ui_card_deny():
    """'Nee': twee zachte lage tonen (B3 -> G3), rond en niet boos."""
    out = []
    for i, n in enumerate((59, 55)):
        d = 0.1
        tone = tri(midi(n), d) * env_adsr(d, 0.004, 0.04, 0.6, 0.03)
        out.append((lowpass(tone, 1800) * 0.7, i * 0.1))
    return reverb(mix(*out), 0.25, 0.08)


# ------------------------------------------------------------------ gevecht


def deploy():
    """Held verschijnt: 'shunshin'-flits (lucht die wegschiet) + kira-glinster + zachte landing."""
    whoosh = sweep_filter(noise(0.16), 5000, 900, 2.0) * env_adsr(0.16, 0.01, 0.05, 0.6, 0.06) * 0.8
    thump = sine(sweep(200, 70, 0.2, 0.4), 0.2) * env_exp(0.2, 0.05)
    x = np.zeros(int(0.6 * SR))
    place(x, whoosh, 0)
    place(x, drive(thump, 1.4), 0.1, 0.9)
    for i, n in enumerate((91, 96)):
        place(x, glock(midi(n), 0.35), 0.1 + i * 0.04, 0.12)
    return reverb(x, 0.5, 0.15, 8000)


def hit_blade():
    """Zwaardhaal: scherpe 'shhk' + korte metalen nagalm (katana-gevoel)."""
    d = 0.22
    slash = sweep_filter(noise(0.09), 7000, 2000, 2.5) * env_adsr(0.09, 0.005, 0.03, 0.5, 0.03)
    t = t_axis(d)
    ring = np.zeros(len(t))
    for r, a in ((1, 1.0), (2.41, 0.5), (3.9, 0.3)):
        ring += a * np.sin(2 * np.pi * 2093 * r * t) * np.exp(-t / (0.09 / r))
    hit = lowpass(noise(0.02), 2500) * env_exp(0.02, 0.005) * 0.6
    return reverb(mix(slash, (hit, 0.03), (ring * 0.12, 0.03)), 0.35, 0.12, 8000)


def spell_cast():
    """Magische cirkel: glinsterende pentatonische loop omhoog + zachte 'hyuuin'."""
    x = np.zeros(int(1.0 * SR))
    for i, n in enumerate((79, 81, 84, 86, 88, 91)):
        place(x, ai.celesta(midi(n), 0.5), i * 0.035, 0.35)
    rise = sweep_filter(noise(0.35), 600, 6000, 3.0) * env_adsr(0.35, 0.2, 0.05, 0.6, 0.1) * 0.6
    place(x, rise, 0)
    place(x, sine(sweep(midi(72), midi(84), 0.3, 0.5), 0.3) * env_adsr(0.3, 0.05, 0.1, 0.5, 0.1) * 0.2, 0.02)
    return reverb(x, 0.9, 0.25, 8000)


def countdown_go():
    """START: taiko-dreun + koper-akkoord in C + bekken. Het 'iku zo!'-moment."""
    x = np.zeros(int(1.8 * SR))
    place(x, ai.taiko(True), 0, 1.0)
    place(x, ai.taiko(False), 0, 0.5)
    for n in (60, 64, 67, 72, 76):
        place(x, ai.supersaw_lead(midi(n), 1.0) * 1.6, 0.0, 0.5)
    place(x, ai.crash(1.6), 0, 0.5)
    place(x, ai.rock_snare(), 0, 0.5)
    return reverb(x, 1.2, 0.25)


V4 = {
    "VoiceHa": voice_ha,
    "VoiceKi": voice_ki,
    "VoiceYo": voice_yo,
    "VoiceShi": voice_shi,
    "VoiceRa": voice_ra,
    "VoiceHurt": voice_hurt,
    "VoiceDie": voice_die,
    "VoiceYell": voice_yell,
    "VoiceLaugh": voice_laugh,
    "UiClick": ui_click,
    "UiOpen": ui_open,
    "CardSelect": ui_card_select,
    "CardDeny": ui_card_deny,
    "Deploy": deploy,
    "HitBlade": hit_blade,
    "SpellCast": spell_cast,
    "CountdownGo": countdown_go,
}
