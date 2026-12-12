"""Alle geluidseffecten. Elke functie geeft één geluid terug (mono, 44.1 kHz)."""

from __future__ import annotations

import numpy as np

from synth import (
    SR, accordion, additive, bandpass, bell, brass, clap, cymbal, drive, env_adsr, env_exp, fade, highpass,
    glock, karplus, kick, lowpass, marimba, midi, mix, noise, place, reverb, saw, silence, sine, snare, square, sweep,
    sweep_filter, t_axis, tom, tri,
)

# ------------------------------------------------------------------ UI


def ui_click():
    d = 0.07
    body = sine(sweep(1400, 700, d, 0.5), d) * env_exp(d, 0.02)
    tick = highpass(noise(0.006), 3000) * env_exp(0.006, 0.0015) * 0.3
    return reverb(mix(body, tick), 0.3, 0.12)


def ui_card_select():
    d = 0.12
    pop = tri(sweep(520, 1050, d, 0.6), d) * env_exp(d, 0.05)
    bubble = sine(sweep(900, 1600, 0.06), 0.06) * env_exp(0.06, 0.02) * 0.4
    return reverb(mix(pop, (bubble, 0.03)), 0.35, 0.15)


def ui_card_deny():
    out = []
    for i, f in enumerate((233, 196)):
        d = 0.11
        out.append((lowpass(square(f, d, 8), 2200) * env_adsr(d, 0.004, 0.05, 0.6, 0.03) * 0.6, i * 0.12))
    return reverb(mix(*out), 0.3, 0.1)


def ui_open():
    d = 0.25
    x = tri(sweep(300, 900, d, 0.4), d) * env_exp(d, 0.1)
    return reverb(x * 0.8, 0.5, 0.2)


# ------------------------------------------------------------------ deploy


def deploy():
    d = 0.22
    thump = sine(sweep(220, 70, d, 0.4), d) * env_exp(d, 0.06)
    puff = lowpass(noise(0.15), 1800) * env_exp(0.15, 0.04) * 0.5
    sparkle = bell(midi(91), 0.3, 0.12) * 0.12
    return reverb(mix(drive(thump, 1.5), puff, (sparkle, 0.02)), 0.5, 0.15)


def deploy_heavy():
    d = 0.5
    thump = sine(sweep(160, 38, d, 0.35), d) * env_exp(d, 0.16)
    rumble = lowpass(noise(0.45), 400) * env_exp(0.45, 0.12) * 1.2
    crunch = bandpass(noise(0.08), 600, 3000) * env_exp(0.08, 0.02) * 0.5
    return reverb(drive(mix(thump, rumble, crunch), 1.8), 0.6, 0.15)


def spell_cast():
    d = 0.55
    whoosh = sweep_filter(noise(d), 350, 2600, 2.0) * env_adsr(d, 0.15, 0.3, 0.6, 0.15) * 2.0
    shimmer = additive(sweep(800, 1600, d), d, [(1, 0.4), (2, 0.2), (3, 0.1)]) * env_adsr(d, 0.2, 0.2, 0.5, 0.2) * 0.15
    return reverb(mix(whoosh, shimmer), 0.6, 0.2)


# ------------------------------------------------------------------ attacks


def hit_light():
    d = 0.12
    smack = bandpass(noise(d), 900, 4000) * env_exp(d, 0.018)
    body = sine(sweep(190, 90, d, 0.5), d) * env_exp(d, 0.035)
    return reverb(drive(mix(smack * 0.9, body), 1.6), 0.25, 0.08)


def hit_heavy():
    d = 0.3
    thud = sine(sweep(130, 45, d, 0.4), d) * env_exp(d, 0.09)
    crunch = drive(bandpass(noise(0.12), 300, 2500) * env_exp(0.12, 0.03), 3) * 0.6
    return reverb(drive(mix(thud * 1.2, crunch), 1.8), 0.35, 0.1)


def hit_blade():
    d = 0.2
    swish = sweep_filter(noise(d), 2500, 7000, 2.5) * env_exp(d, 0.05, 0.01) * 2
    ring = additive(2300, 0.25, [(1, 0.5), (1.6, 0.35), (2.33, 0.2)]) * env_exp(0.25, 0.06) * 0.25
    return reverb(mix(swish, (ring, 0.02)), 0.3, 0.12)


def hit_bonk():
    """Komische 'bonk' (pannen, lampjes, rare spullen)."""
    d = 0.25
    x = additive(sweep(520, 430, d), d, [(1, 1), (2.4, 0.4), (3.9, 0.25), (5.2, 0.1)]) * env_exp(d, 0.06)
    click = highpass(noise(0.01), 2500) * env_exp(0.01, 0.002) * 0.4
    return reverb(mix(x * 0.7, click), 0.3, 0.12)


def hit_bite():
    """Snelle bijt/knip (kleine zwermen)."""
    d = 0.08
    x = bandpass(noise(d), 2500, 8000) * env_exp(d, 0.012)
    y = sine(sweep(1200, 500, d), d) * env_exp(d, 0.015) * 0.4
    return mix(x, y, (x * 0.6, 0.03))


def shot_throw():
    d = 0.16
    whoosh = sweep_filter(noise(d), 700, 2200, 2.0) * env_adsr(d, 0.03, 0.05, 0.5, 0.05) * 2.4
    pluck = sine(sweep(600, 900, 0.05), 0.05) * env_exp(0.05, 0.015) * 0.3
    return mix(pluck, whoosh)


def shot_magic():
    d = 0.3
    t = t_axis(d)
    f = sweep(1600, 420, d, 0.6) * (1 + 0.08 * np.sin(2 * np.pi * 35 * t))
    zap = lowpass(saw(f, d, 14), 4500) * env_exp(d, 0.09) * 0.7
    sparkle = bell(midi(96), 0.3, 0.1) * 0.15
    return reverb(mix(zap, sparkle), 0.4, 0.18)


def shot_cannon():
    d = 0.35
    boom = sine(sweep(110, 42, d, 0.3), d) * env_exp(d, 0.1)
    blast = lowpass(noise(0.2), 1200) * env_exp(0.2, 0.04) * 0.9
    return reverb(drive(mix(boom * 1.2, blast), 2.0), 0.4, 0.12)


def shot_lob():
    """Iets wordt in een boog weggeschoten (pannen, mortier)."""
    d = 0.22
    pop = sine(sweep(320, 140, d, 0.4), d) * env_exp(d, 0.05)
    air = sweep_filter(noise(d), 500, 1500, 2) * env_exp(d, 0.08) * 1.4
    return reverb(drive(mix(pop, air), 1.4), 0.35, 0.1)


def tower_shot():
    """Torens schieten vaak: kort en zacht, zodat het niet gaat irriteren."""
    d = 0.18
    twang = karplus(150, d, 0.3, 0.99) * env_exp(d, 0.06) * 0.8
    thwip = sweep_filter(noise(0.1), 1200, 3500, 2) * env_exp(0.1, 0.02) * 1.6
    return reverb(mix(twang, thwip), 0.3, 0.1)


def impact_small():
    d = 0.1
    x = lowpass(noise(d), 2500) * env_exp(d, 0.015)
    y = sine(sweep(260, 120, d), d) * env_exp(d, 0.025) * 0.6
    return drive(mix(x * 0.7, y), 1.4)


# ------------------------------------------------------------------ spells / explosions


def explosion():
    d = 1.1
    boom = sine(sweep(90, 30, d, 0.3), d) * env_exp(d, 0.25)
    roar = lowpass(noise(d), 900) * env_exp(d, 0.22, 0.004) * 1.3
    crack = drive(bandpass(noise(0.15), 800, 6000) * env_exp(0.15, 0.03), 3) * 0.6
    crackle = np.zeros(int(d * SR))
    rng = np.random.default_rng(7)
    for _ in range(18):
        at = rng.uniform(0.05, 0.7)
        place(crackle, highpass(noise(0.01), 2000) * env_exp(0.01, 0.002), at, rng.uniform(0.1, 0.3) * (1 - at))
    return reverb(drive(mix(boom * 1.4, roar, crack, crackle), 2.2), 1.2, 0.2)


def explosion_small():
    d = 0.5
    boom = sine(sweep(140, 50, d, 0.3), d) * env_exp(d, 0.12)
    roar = lowpass(noise(d), 1500) * env_exp(d, 0.09) * 1.1
    return reverb(drive(mix(boom, roar), 2.0), 0.6, 0.15)


def freeze():
    d = 0.9
    crack = sweep_filter(noise(0.25), 6000, 2500, 3) * env_exp(0.25, 0.06) * 2
    chimes = np.zeros(int(d * SR))
    for i, n in enumerate((96, 100, 103, 108)):
        place(chimes, bell(midi(n), 0.6, 0.25), i * 0.05, 0.25)
    return reverb(mix(crack, chimes), 1.2, 0.35, 7000)


def zap_stun():
    d = 0.45
    t = t_axis(d)
    buzz = square(180 + 40 * np.sin(2 * np.pi * 23 * t), d, 10) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 31 * t)))
    buzz = bandpass(buzz, 300, 5000) * env_exp(d, 0.15) * 0.5
    crack = highpass(noise(0.05), 3000) * env_exp(0.05, 0.01)
    return reverb(mix(crack, buzz), 0.4, 0.15)


def zone_bubble():
    d = 0.6
    x = np.zeros(int(d * SR))
    rng = np.random.default_rng(3)
    for _ in range(9):
        at = rng.uniform(0, 0.45)
        f = rng.uniform(500, 1200)
        bub = sine(sweep(f, f * 1.8, 0.05), 0.05) * env_exp(0.05, 0.015)
        place(x, bub, at, rng.uniform(0.3, 0.6))
    hiss = bandpass(noise(d), 2000, 6000) * env_adsr(d, 0.05, 0.2, 0.3, 0.2) * 0.12
    return reverb(mix(x, hiss), 0.5, 0.2)


def knockback_whoomp():
    d = 0.35
    w = sweep_filter(noise(d), 1800, 300, 2) * env_exp(d, 0.1) * 2.2
    thud = sine(sweep(120, 60, 0.2), 0.2) * env_exp(0.2, 0.06)
    return reverb(mix(w, thud), 0.4, 0.15)


# ------------------------------------------------------------------ death


def death_poof():
    d = 0.35
    puff = bandpass(noise(d), 700, 3500) * env_exp(d, 0.06, 0.005) * 0.9
    squeak = tri(sweep(1100, 280, 0.25, 0.7), 0.25) * env_exp(0.25, 0.08) * 0.45
    return reverb(mix(puff, (squeak, 0.01)), 0.4, 0.15)


def death_big():
    d = 0.7
    puff = lowpass(noise(d), 1400) * env_exp(d, 0.14, 0.006)
    groan = brass(sweep(midi(48), midi(36), d, 0.6), d) * 0.6
    thud = sine(sweep(100, 40, 0.4), 0.4) * env_exp(0.4, 0.12)
    return reverb(drive(mix(puff, groan, thud), 1.5), 0.6, 0.18)


# ------------------------------------------------------------------ towers / crowns


def tower_destroyed():
    d = 2.0
    base = explosion()
    rumble = lowpass(noise(d), 250) * env_adsr(d, 0.05, 0.6, 0.4, 1.0) * 1.5
    debris = np.zeros(int(d * SR))
    rng = np.random.default_rng(11)
    for _ in range(26):
        at = rng.uniform(0.15, 1.4)
        f = rng.uniform(300, 1500)
        knock = bandpass(noise(0.04), f, f * 2) * env_exp(0.04, 0.01)
        place(debris, knock, at, rng.uniform(0.2, 0.6) * (1.5 - at))
    return reverb(mix(base, rumble, debris), 1.5, 0.22)


def king_awake():
    d = 1.3
    horn = brass(midi(48), 0.9) + brass(midi(55), 0.9) * 0.7
    rumble = lowpass(noise(d), 200) * env_adsr(d, 0.2, 0.4, 0.6, 0.4) * 1.3
    hit = kick(0.4, 120, 35)
    return reverb(mix(hit, rumble, (horn, 0.15)), 1.2, 0.25)


def crown_get():
    notes = (72, 76, 79, 84)
    x = np.zeros(int(1.4 * SR))
    for i, n in enumerate(notes):
        place(x, bell(midi(n), 1.0, 0.45), i * 0.07, 0.55)
        place(x, bell(midi(n + 12), 0.8, 0.3), i * 0.07, 0.18)
    place(x, sine(midi(48), 0.6) * env_exp(0.6, 0.2), 0.0, 0.3)
    return reverb(x, 1.4, 0.3, 8000)


def crown_lost():
    notes = (79, 76, 72, 67)
    x = np.zeros(int(1.4 * SR))
    for i, n in enumerate(notes):
        place(x, bell(midi(n), 0.9, 0.35), i * 0.1, 0.5)
    place(x, brass(midi(36), 0.7) * 0.6, 0.3, 0.7)
    return reverb(x, 1.3, 0.28)


def aura_full():
    x = np.zeros(int(0.8 * SR))
    place(x, bell(midi(88), 0.6, 0.25), 0.0, 0.5)
    place(x, bell(midi(95), 0.7, 0.3), 0.08, 0.5)
    return reverb(x, 1.0, 0.3, 8000)


# ------------------------------------------------------------------ match flow


def countdown_tick():
    d = 0.18
    wood = additive(820, d, [(1, 1), (2.6, 0.3), (4.1, 0.15)]) * env_exp(d, 0.03)
    return reverb(wood * 0.9, 0.5, 0.15)


def countdown_go():
    d = 1.6
    x = np.zeros(int(d * SR))
    for n in (60, 64, 67, 72):
        place(x, brass(midi(n), 1.0), 0.0, 0.45)
    place(x, kick(0.5, 140, 40), 0, 1.0)
    place(x, cymbal(1.4), 0, 0.5)
    place(x, snare(0.3), 0, 0.6)
    return reverb(x, 1.4, 0.25)


def clock_tick():
    d = 0.12
    tick = additive(1650, d, [(1, 1), (2.3, 0.4), (3.7, 0.2)]) * env_exp(d, 0.02)
    return reverb(tick * 0.8, 0.4, 0.12)


def double_aura():
    d = 1.4
    rise = sweep_filter(noise(0.9), 300, 4000, 2.5) * env_adsr(0.9, 0.6, 0.2, 0.7, 0.2) * 1.6
    x = np.zeros(int(d * SR))
    place(x, rise, 0, 1.0)
    for i, n in enumerate((79, 84, 88, 91)):
        place(x, bell(midi(n), 0.6, 0.3), 0.7 + i * 0.06, 0.4)
    place(x, brass(midi(55), 0.5) + brass(midi(67), 0.5), 0.75, 0.4)
    return reverb(x, 1.3, 0.3)


def overtime():
    d = 2.6
    t = t_axis(d)
    gong = np.zeros(len(t))
    for r, a, dec in ((1, 1, 1.4), (1.52, 0.6, 1.0), (2.11, 0.5, 0.8), (2.74, 0.4, 0.6), (3.9, 0.25, 0.4)):
        gong += a * np.sin(2 * np.pi * 98 * r * t + 0.6 * np.sin(2 * np.pi * 3 * t)) * np.exp(-t / dec)
    gong *= np.clip(t / 0.01, 0, 1) * 0.5
    x = mix(gong, kick(0.6, 110, 32), (tom(110, 0.4) * 0.6, 0.0))
    return reverb(drive(x, 1.3), 1.8, 0.3)


def match_end_horn():
    x = np.zeros(int(1.3 * SR))
    place(x, brass(midi(60), 1.0) + brass(midi(67), 1.0), 0, 0.6)
    place(x, cymbal(1.2), 0, 0.4)
    return reverb(x, 1.2, 0.25)


def _fanfare(melody, chords, tempo=0.14, tail=2.4):
    total = len(melody) * tempo + tail
    x = np.zeros(int(total * SR))
    for i, n in enumerate(melody):
        if n is None:
            continue
        place(x, brass(midi(n), tempo * 1.3), i * tempo, 0.5)
        place(x, karplus(midi(n), 0.4, 0.8), i * tempo, 0.25)
    end = len(melody) * tempo
    for n in chords:
        place(x, brass(midi(n), tail * 0.8), end, 0.35)
        place(x, accordion(midi(n), tail * 0.8), end, 0.2)
    for i in range(len(melody)):
        place(x, snare(0.1) * 0.3, i * tempo, 0.4 if i % 2 else 0.2)
    place(x, kick(0.6, 130, 38), end, 1.0)
    place(x, cymbal(2.0), end, 0.25)
    return reverb(x, 1.6, 0.25)


def note_marimba():
    """Eén marimbanoot op C5. De code speelt hem op andere toonhoogtes voor toonladders."""
    return reverb(fade(marimba(midi(72), 1.6), 0.001, 0.3), 0.6, 0.12)


def note_bell():
    """Eén klokkenspelnoot op C6, voor beloningen (Aura vol, kills op rij)."""
    return reverb(fade(glock(midi(84), 1.8), 0.001, 0.3), 0.9, 0.2, 8000)


def win_jingle():
    return _fanfare([67, 72, 76, 79, None, 76, 79, 84], [60, 64, 67, 72, 76], 0.13, 2.4)


def lose_jingle():
    x = np.zeros(int(3.2 * SR))
    seq = ((67, 0.3), (65, 0.3), (63, 0.3), (60, 1.3))
    for i, (n, d) in enumerate(seq):
        at = sum(dd for _, dd in seq[:i])
        tone = brass(midi(n - 12), d + 0.1)
        if i == 3:
            tt = t_axis(d + 0.1)
            tone = brass(midi(n - 12) * (1 + 0.012 * np.sin(2 * np.pi * 5 * tt)) * sweep(1, 0.94, d + 0.1), d + 0.1)
        place(x, tone, at, 0.8)
        place(x, accordion(midi(n), d + 0.1) * 0.4, at, 0.4)
    place(x, tom(70, 0.5), 1.05, 0.6)
    return reverb(x, 1.4, 0.22)


def draw_jingle():
    return _fanfare([67, 69, 67, 64], [60, 67], 0.16, 1.4)


ALL = {
    "NoteMarimba": note_marimba,
    "NoteBell": note_bell,
    "UiClick": ui_click,
    "UiOpen": ui_open,
    "CardSelect": ui_card_select,
    "CardDeny": ui_card_deny,
    "Deploy": deploy,
    "DeployHeavy": deploy_heavy,
    "SpellCast": spell_cast,
    "HitLight": hit_light,
    "HitHeavy": hit_heavy,
    "HitBlade": hit_blade,
    "HitBonk": hit_bonk,
    "HitBite": hit_bite,
    "ShotThrow": shot_throw,
    "ShotMagic": shot_magic,
    "ShotCannon": shot_cannon,
    "ShotLob": shot_lob,
    "TowerShot": tower_shot,
    "ImpactSmall": impact_small,
    "Explosion": explosion,
    "ExplosionSmall": explosion_small,
    "Freeze": freeze,
    "Zap": zap_stun,
    "Zone": zone_bubble,
    "Knockback": knockback_whoomp,
    "DeathPoof": death_poof,
    "DeathBig": death_big,
    "TowerDestroyed": tower_destroyed,
    "KingAwake": king_awake,
    "CrownGet": crown_get,
    "CrownLost": crown_lost,
    "AuraFull": aura_full,
    "CountdownTick": countdown_tick,
    "CountdownGo": countdown_go,
    "ClockTick": clock_tick,
    "DoubleAura": double_aura,
    "Overtime": overtime,
    "MatchEnd": match_end_horn,
    "Win": win_jingle,
    "Lose": lose_jingle,
    "Draw": draw_jingle,
}
