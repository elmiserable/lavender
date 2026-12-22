"""Makes every sound effect in sfx/ from code (no recordings, nothing
licensed). Run from the project folder:

    python3 tools/audio/build_sfx.py

All sounds are short 16-bit mono WAV files at 22050 Hz. WAV needs no extra
decoder, so it works in the slimmed-down web engine (ogg/mp3 are off)."""

import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sfx")
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(RATE * sec)) / RATE


def env(n, attack=0.005, decay=0.15, curve=3.0):
    """Fast rise, then an exponential-ish fall to silence."""
    x = np.arange(n) / RATE
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    d = np.clip(1 - (x - attack) / max(decay, 1e-4), 0, 1) ** curve
    return a * np.where(x < attack, 1, d)


def lowpass(sig, cutoff):
    """Simple one-pole low-pass; cutoff in Hz (can be an array)."""
    out = np.zeros_like(sig)
    cutoff = np.broadcast_to(cutoff, sig.shape)
    acc = 0.0
    for i, s in enumerate(sig):
        k = 1 - np.exp(-2 * np.pi * cutoff[i] / RATE)
        acc += (s - acc) * k
        out[i] = acc
    return out


def highpass(sig, cutoff):
    return sig - lowpass(sig, cutoff)


def sweep(f0, f1, sec):
    """A sine whose pitch slides from f0 to f1 (exponential)."""
    x = t(sec)
    f = f0 * (f1 / f0) ** (x / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def noise(sec):
    return rng.uniform(-1, 1, int(RATE * sec))


def save(name, sig, gain=0.9):
    sig = sig / max(1e-6, np.max(np.abs(sig))) * gain
    data = (np.clip(sig, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def whoosh():
    """The swing of an arm or a thrown thing cutting the air."""
    sec = 0.16
    n = int(RATE * sec)
    x = np.arange(n) / n
    cut = 600 + 2600 * np.sin(np.pi * x)  # opens then closes
    s = lowpass(noise(sec), cut)
    s *= np.sin(np.pi * x) ** 1.5
    return s


def thump(f0=110, f1=45, sec=0.22):
    return sweep(f0, f1, sec) * env(int(RATE * sec), 0.002, sec, 2.5)


def hit_earth():
    sec = 0.24
    crunch = highpass(noise(sec), 900) * env(int(RATE * sec), 0.001, 0.07, 2)
    grit = lowpass(noise(sec), 1800) * env(int(RATE * sec), 0.002, 0.18, 3) * 0.6
    return thump(120, 48, sec) * 1.2 + crunch * 0.7 + grit


def hit_water():
    sec = 0.3
    n = int(RATE * sec)
    splash = lowpass(highpass(noise(sec), 500), 4500) * env(n, 0.003, 0.25, 2.2)
    blips = np.zeros(n)
    for k in range(4):  # a few bubbly droplets
        start = int(RATE * (0.03 + 0.05 * k))
        d = sweep(700 + 250 * k, 1400 + 300 * k, 0.05) * env(int(RATE * 0.05), 0.002, 0.05, 2)
        blips[start:start + len(d)] += d[: n - start] * 0.35
    return splash + blips + thump(90, 50, sec) * 0.5


def hit_fire():
    sec = 0.32
    n = int(RATE * sec)
    whump = lowpass(noise(sec), 700) * env(n, 0.01, 0.3, 2) * 1.2
    crackle = np.zeros(n)
    for _ in range(26):
        i = int(rng.integers(0, n - 60))
        crackle[i:i + 30] += rng.uniform(-1, 1, 30) * env(30, 0.0005, 0.0013, 1) * rng.uniform(0.3, 1)
    crackle = highpass(crackle, 1500) * np.linspace(1, 0.2, n)
    return whump + crackle * 1.4 + thump(100, 55, sec) * 0.4


def hit_air():
    sec = 0.28
    n = int(RATE * sec)
    x = np.arange(n) / n
    gust = lowpass(highpass(noise(sec), 700), 1500 + 3500 * (1 - x)) * env(n, 0.01, 0.26, 1.6)
    return gust + thump(140, 70, sec) * 0.35


def boom():
    """Finisher and ground slam: deep and heavy."""
    sec = 0.5
    n = int(RATE * sec)
    body = sweep(85, 30, sec) * env(n, 0.002, 0.48, 2.2)
    rumble = lowpass(noise(sec), 300) * env(n, 0.002, 0.4, 2) * 0.8
    crack = highpass(noise(sec), 1200) * env(n, 0.001, 0.05, 2) * 0.5
    return body * 1.3 + rumble + crack


def fizzle():
    """An attack with no element nearby: a weak, dry hiss."""
    sec = 0.18
    n = int(RATE * sec)
    return highpass(noise(sec), 2500) * env(n, 0.01, 0.17, 2) * 0.5


def build():
    os.makedirs(OUT, exist_ok=True)
    save("whoosh", whoosh(), 0.55)
    save("hit_earth", hit_earth())
    save("hit_water", hit_water())
    save("hit_fire", hit_fire())
    save("hit_air", hit_air())
    save("boom", boom(), 0.95)
    save("fizzle", fizzle(), 0.4)
    print("sounds written to", os.path.normpath(OUT))


if __name__ == "__main__":
    build()
