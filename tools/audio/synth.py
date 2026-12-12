"""Kleine synthesizer om alle geluiden van Brainrot Royale zelf te maken.

Alles wordt hier uit wiskunde opgebouwd (sinussen, ruis, filters), dus er zitten
geen samples of muziek van anderen in. Daardoor zijn de geluiden 100% van ons.
"""

from __future__ import annotations

import numpy as np
from scipy import signal

SR = 44100
RNG = np.random.default_rng(1234)


def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def silence(dur: float) -> np.ndarray:
    return np.zeros(int(dur * SR))


def midi(n: float) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


# ---------------------------------------------------------------- oscillators


def _freq_array(freq, n: int) -> np.ndarray:
    if np.isscalar(freq):
        return np.full(n, float(freq))
    f = np.asarray(freq, dtype=float)
    if len(f) != n:
        f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(f)), f)
    return f


def phase(freq, n: int) -> np.ndarray:
    return 2 * np.pi * np.cumsum(_freq_array(freq, n)) / SR


def sine(freq, dur: float) -> np.ndarray:
    n = int(dur * SR)
    return np.sin(phase(freq, n))


def tri(freq, dur: float) -> np.ndarray:
    n = int(dur * SR)
    p = phase(freq, n) / (2 * np.pi)
    return 2 * np.abs(2 * (p - np.floor(p + 0.5))) - 1


def additive(freq, dur: float, partials: list[tuple[float, float]]) -> np.ndarray:
    """Som van boventonen (ratio, sterkte). Bandbegrensd, dus geen aliasing."""
    n = int(dur * SR)
    f = _freq_array(freq, n)
    ph = phase(f, n)
    out = np.zeros(n)
    for ratio, amp in partials:
        if np.max(f) * ratio < SR / 2 - 500:
            out += amp * np.sin(ph * ratio)
    return out


def saw(freq, dur: float, harmonics: int = 24) -> np.ndarray:
    return additive(freq, dur, [(k, 1 / k) for k in range(1, harmonics + 1)]) * 0.6


def square(freq, dur: float, harmonics: int = 15) -> np.ndarray:
    return additive(freq, dur, [(k, 1 / k) for k in range(1, harmonics * 2, 2)]) * 0.8


def noise(dur: float) -> np.ndarray:
    return RNG.uniform(-1, 1, int(dur * SR))


# ---------------------------------------------------------------- envelopes


def env_exp(dur: float, decay: float, attack: float = 0.002) -> np.ndarray:
    t = t_axis(dur)
    e = np.exp(-t / max(decay, 1e-4))
    if attack > 0:
        e *= np.clip(t / attack, 0, 1)
    return e


def env_adsr(dur: float, a: float, d: float, s: float, r: float) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel_start = max(dur - r, 0)
    e = np.where(t > rel_start, e * np.clip((dur - t) / max(r, 1e-4), 0, 1), e)
    return e


def sweep(f0: float, f1: float, dur: float, curve: float = 1.0) -> np.ndarray:
    x = np.linspace(0, 1, int(dur * SR)) ** curve
    return f0 * (f1 / f0) ** x


# ---------------------------------------------------------------- filters


def lowpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    cutoff = min(cutoff, SR / 2 - 100)
    sos = signal.butter(order, cutoff, "low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, cutoff, "high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    hi = min(hi, SR / 2 - 100)
    sos = signal.butter(order, [lo, hi], "band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def sweep_filter(x: np.ndarray, f0: float, f1: float, q: float = 1.5, block: int = 256) -> np.ndarray:
    """Bandpass waarvan de frequentie verschuift (voor whooshes)."""
    out = np.zeros_like(x)
    n = len(x)
    freqs = f0 * (f1 / f0) ** np.linspace(0, 1, max(1, n // block + 1))
    zi = None
    for i, f in enumerate(freqs):
        seg = x[i * block : (i + 1) * block]
        if len(seg) == 0:
            break
        lo, hi = f / (1 + 1 / q), min(f * (1 + 1 / q), SR / 2 - 200)
        sos = signal.butter(2, [lo, hi], "band", fs=SR, output="sos")
        if zi is None:
            zi = np.zeros((sos.shape[0], 2))
        y, zi = signal.sosfilt(sos, seg, zi=zi)
        out[i * block : i * block + len(seg)] = y
    return out


def drive(x: np.ndarray, amount: float) -> np.ndarray:
    return np.tanh(x * amount) / np.tanh(amount)


# ---------------------------------------------------------------- space


def reverb(x: np.ndarray, size: float = 1.2, mix: float = 0.25, damp: float = 4000) -> np.ndarray:
    ir_t = t_axis(size)
    ir = RNG.normal(0, 1, len(ir_t)) * np.exp(-ir_t / (size / 5))
    ir = lowpass(ir, damp)
    ir[: int(0.012 * SR)] = 0  # korte pre-delay
    ir /= np.sqrt(np.sum(ir**2))
    wet = signal.fftconvolve(x, ir)
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry * (1 - mix * 0.5) + wet * mix


# ---------------------------------------------------------------- helpers


def mix(*parts: tuple[np.ndarray, float] | np.ndarray) -> np.ndarray:
    arrays = []
    for p in parts:
        if isinstance(p, tuple):
            arrays.append((p[0], p[1]))
        else:
            arrays.append((p, 0.0))
    length = max(len(a) + int(o * SR) for a, o in arrays)
    out = np.zeros(length)
    for a, o in arrays:
        s = int(o * SR)
        out[s : s + len(a)] += a
    return out


def place(buf: np.ndarray, x: np.ndarray, at: float, gain: float = 1.0) -> None:
    s = int(at * SR)
    if s >= len(buf):
        return
    e = min(len(buf), s + len(x))
    buf[s:e] += x[: e - s] * gain


def fade(x: np.ndarray, fin: float = 0.002, fout: float = 0.01) -> np.ndarray:
    x = x.copy()
    a, b = int(fin * SR), int(fout * SR)
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def trim_silence(x: np.ndarray, thresh: float = 0.0008) -> np.ndarray:
    idx = np.where(np.abs(x) > thresh * np.max(np.abs(x)))[0]
    if len(idx) == 0:
        return x
    return x[: idx[-1] + int(0.01 * SR)]


def normalize(x: np.ndarray, peak: float = 0.89) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m == 0 else x / m * peak


# ---------------------------------------------------------------- instruments


def karplus(freq: float, dur: float, bright: float = 0.5, decay: float = 0.996) -> np.ndarray:
    """Getokkelde snaar (mandoline/gitaar)."""
    n = int(dur * SR)
    period = max(2, int(round(SR / freq)))
    buf = RNG.uniform(-1, 1, period)
    buf = lowpass(buf, 1500 + bright * 8000, 1) if period > 8 else buf
    out = np.zeros(n)
    # Vectorized per periode: elke periode = gemiddelde van de vorige.
    cur = buf.copy()
    pos = 0
    while pos < n:
        take = min(period, n - pos)
        out[pos : pos + take] = cur[:take]
        nxt = decay * 0.5 * (cur + np.roll(cur, -1))
        cur = nxt
        pos += period
    return out


def bell(freq: float, dur: float, decay: float = 0.6) -> np.ndarray:
    partials = [(1, 1), (2.0, 0.5), (2.76, 0.35), (5.4, 0.2), (8.93, 0.08)]
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for i, (r, a) in enumerate(partials):
        if freq * r < SR / 2 - 500:
            out += a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t / (decay / (1 + i * 0.7)))
    return out * np.clip(t / 0.002, 0, 1)


def accordion(freq: float, dur: float, vib: float = 5.5) -> np.ndarray:
    """Twee licht ontstemde rieten: warm en een beetje Italiaans."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    v = 1 + 0.004 * np.sin(2 * np.pi * vib * t) * np.clip(t / 0.25, 0, 1)
    reed = [(k, (1 / k) * (1.0 if k % 2 else 0.55)) for k in range(1, 18)]
    a = additive(freq * v, dur, reed)
    b = additive(freq * 1.004 * v, dur, reed)
    x = lowpass(a + b, 3200, 2) * 0.5
    return x * env_adsr(dur, 0.025, 0.15, 0.8, min(0.06, dur * 0.3))


def brass(freq: float, dur: float) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = saw(freq, dur, 20) + saw(freq * 1.003, dur, 20)
    # Filter gaat open bij de aanzet: "bwaa".
    bright = lowpass(x, 3500, 2)
    dull = lowpass(x, 900, 2)
    open_ = np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.4)
    y = dull * (1 - open_) + bright * open_
    return y * env_adsr(dur, 0.02, 0.2, 0.75, min(0.08, dur * 0.3)) * 0.5


def kick(dur: float = 0.35, f0: float = 150, f1: float = 45, punch: float = 1.0) -> np.ndarray:
    body = sine(sweep(f0, f1, dur, 0.35), dur) * env_exp(dur, 0.13)
    click = highpass(noise(0.01), 2000) * env_exp(0.01, 0.003) * 0.4 * punch
    return drive(mix(body, click), 1.4)


def snare(dur: float = 0.25) -> np.ndarray:
    tone = sine(sweep(240, 180, dur), dur) * env_exp(dur, 0.05)
    nz = bandpass(noise(dur), 1500, 9000) * env_exp(dur, 0.07)
    return tone * 0.6 + nz


def hat(dur: float = 0.06, open_: bool = False) -> np.ndarray:
    d = 0.25 if open_ else dur
    return highpass(noise(d), 7000, 2) * env_exp(d, 0.08 if open_ else 0.018)


def tambourine(dur: float = 0.12) -> np.ndarray:
    jingles = sum(bandpass(noise(dur), f, f * 1.15) for f in (5200, 7400, 9800, 12000))
    shake = env_exp(dur, 0.035) * (1 + 0.5 * np.sin(2 * np.pi * 60 * t_axis(dur)))
    return jingles * shake * 1.6


def clap(dur: float = 0.2) -> np.ndarray:
    x = np.zeros(int(dur * SR))
    for k, off in enumerate((0, 0.011, 0.022)):
        place(x, bandpass(noise(0.02), 900, 5000) * env_exp(0.02, 0.006), off, 0.7)
    place(x, bandpass(noise(dur), 900, 5000) * env_exp(dur, 0.05), 0.03)
    return x


def tom(freq: float, dur: float = 0.3) -> np.ndarray:
    return sine(sweep(freq * 1.6, freq, dur, 0.3), dur) * env_exp(dur, 0.12)


def cymbal(dur: float = 1.6) -> np.ndarray:
    nz = highpass(noise(dur), 4500, 2)
    metal = additive(430, dur, [(1, 0.3), (1.47, 0.3), (2.09, 0.3), (2.7, 0.2), (3.4, 0.2)])
    return (nz * 0.8 + metal * 0.1) * env_exp(dur, 0.45, 0.001)


# ---------------------------------------------------------------- extra instruments (muziek v2)


def marimba(freq: float, dur: float = 0.9, bright: float = 1.0) -> np.ndarray:
    """Houten marimba: modale synthese (grondtoon + boventonen op 4x en 9.9x) met een zachte klopper."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    modes = [(1.0, 1.0, 0.45), (3.99, 0.35 * bright, 0.09), (9.9, 0.12 * bright, 0.025)]
    out = np.zeros(n)
    for ratio, amp, dec in modes:
        f = freq * ratio
        if f < SR / 2 - 500:
            out += amp * np.sin(2 * np.pi * f * t) * np.exp(-t / dec)
    click = lowpass(RNG.uniform(-1, 1, n), 3000) * np.exp(-t / 0.004) * 0.15
    return (out + click) * np.clip(t / 0.0015, 0, 1)


def glock(freq: float, dur: float = 1.2) -> np.ndarray:
    """Klokkenspel: helder, kort belletje voor beloningen."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, dec in ((1.0, 1.0, 0.5), (2.76, 0.4, 0.18), (5.4, 0.25, 0.07), (8.9, 0.1, 0.03)):
        f = freq * ratio
        if f < SR / 2 - 500:
            out += amp * np.sin(2 * np.pi * f * t) * np.exp(-t / dec)
    return out * np.clip(t / 0.001, 0, 1)


def pizz(freq: float, dur: float = 0.35) -> np.ndarray:
    """Pizzicato-strijker: korte getokkelde noot."""
    x = karplus(freq, dur, 0.35, 0.985)
    return lowpass(x, 3500) * env_exp(dur, 0.12, 0.002)


def bass_note(freq: float, dur: float) -> np.ndarray:
    """Bas met boventonen, zodat je hem ook op een telefoonspeaker hoort."""
    x = additive(freq, dur, [(1, 1.0), (2, 0.55), (3, 0.35), (4, 0.18), (5, 0.1)])
    x = lowpass(x, 1400)
    return x * env_adsr(dur, 0.004, 0.12, 0.65, min(0.05, dur * 0.3))


def pad(freqs: list[float], dur: float) -> np.ndarray:
    """Zachte strijkers-achtige laag (ontstemde zaagtanden, langzaam aan)."""
    out = np.zeros(int(dur * SR))
    for f in freqs:
        for d in (0.997, 1.0, 1.003):
            out[: int(dur * SR)] += saw(f * d, dur, 12)[: len(out)]
    out = lowpass(out, 1800, 2) / (3 * max(1, len(freqs)))
    return out * env_adsr(dur, 0.25, 0.4, 0.85, 0.25)


def shaker(dur: float = 0.06) -> np.ndarray:
    return bandpass(noise(dur), 5000, 12000) * env_adsr(dur, 0.01, 0.02, 0.3, 0.02)
