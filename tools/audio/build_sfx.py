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


def steam():
    """Water meeting fire."""
    sec = 0.7
    n = int(RATE * sec)
    x = np.arange(n) / n
    return highpass(lowpass(noise(sec), 7000 - 4500 * x), 1800) * env(n, 0.02, 0.66, 1.8)


def ignite():
    """Something catches fire: a soft whump that opens into a crackle."""
    sec = 0.45
    n = int(RATE * sec)
    x = np.arange(n) / n
    whump = lowpass(noise(sec), 250 + 1400 * np.sin(np.pi * np.minimum(1, x * 1.6))) * env(n, 0.05, 0.38, 1.6)
    return whump * 1.6 + thump(75, 45, sec) * 0.4 + crackles(n, 14) * 0.5


def crackles(n, count, low=1200):
    out = np.zeros(n)
    for _ in range(count):
        ln = int(rng.integers(20, 90))
        i = int(rng.integers(0, n - ln))
        out[i:i + ln] += rng.uniform(-1, 1, ln) * np.linspace(1, 0, ln) ** 3 * rng.uniform(0.2, 1)
    return highpass(out, low)


def splash():
    sec = 0.45
    n = int(RATE * sec)
    s = lowpass(highpass(noise(sec), 700), 5200) * env(n, 0.004, 0.32, 2.4) * 0.8
    for k in range(6):
        start = int(RATE * (0.04 + 0.05 * k + rng.uniform(0, 0.02)))
        ln = int(RATE * 0.05)
        f = rng.uniform(600, 1300)
        s[start:start + ln] += sweep(f, f * 1.9, 0.05)[:ln] * env(ln, 0.002, 0.048, 2) * 0.35
    return s


def knock():
    """Wood against something."""
    sec = 0.14
    n = int(RATE * sec)
    x = t(sec)
    tone = np.sin(2 * np.pi * 210 * x) + 0.6 * np.sin(2 * np.pi * 487 * x) + 0.3 * np.sin(2 * np.pi * 910 * x)
    return tone * env(n, 0.001, 0.12, 4) + highpass(noise(sec), 1500) * env(n, 0.0005, 0.02, 2) * 0.6


def break_():
    """A crate coming apart: a crack, then pieces falling."""
    sec = 0.6
    n = int(RATE * sec)
    out = highpass(noise(sec), 500) * env(n, 0.001, 0.09, 2) + thump(150, 60, sec) * 0.8
    for k in range(6):
        bit = knock() * rng.uniform(0.25, 0.6)
        start = int(RATE * (0.03 + 0.07 * k + rng.uniform(0, 0.03)))
        out[start:start + len(bit)] += bit[: n - start]
    return out


def rustle():
    """Leaves shaken once."""
    sec = 0.4
    n = int(RATE * sec)
    x = np.arange(n) / n
    grain = np.repeat(rng.uniform(0.2, 1, n // 180 + 1), 180)[:n]
    return highpass(lowpass(noise(sec), 6000), 2000) * lowpass(grain, 60) * np.sin(np.pi * np.sqrt(x)) ** 1.4


def step(low, high, sec, body):
    n = int(RATE * sec)
    return highpass(lowpass(noise(sec), high), low) * env(n, 0.006, sec * 0.9, 2.2) + thump(95, 60, sec) * body


def seamless(sig, fade):
    """Blends the end into the start, so it can repeat forever."""
    k = int(RATE * fade)
    w = np.linspace(0, 1, k)
    head = sig[:k] * np.sqrt(w) + sig[-k:] * np.sqrt(1 - w)
    return np.concatenate([head, sig[k:-k]])


def wind_loop():
    sec = 6.0
    n = int(RATE * sec)
    x = np.arange(n) / RATE
    cut = 420 + 240 * np.sin(2 * np.pi * x / 2.9) + 120 * np.sin(2 * np.pi * x / 1.3 + 1)
    return seamless(highpass(lowpass(lowpass(noise(sec), cut), 1400), 90), 0.8)


def water_loop():
    sec = 4.5
    n = int(RATE * sec)
    x = np.arange(n) / RATE
    s = lowpass(highpass(noise(sec), 350), 1500) * (0.45 + 0.35 * np.sin(2 * np.pi * x / 1.5) ** 2)
    for _ in range(16):
        ln = int(RATE * 0.07)
        i = int(rng.integers(0, n - ln))
        f = rng.uniform(380, 800)
        s[i:i + ln] += sweep(f, f * 1.6, 0.07)[:ln] * env(ln, 0.004, 0.065, 2) * 0.16
    return seamless(s, 0.6)


def fire_loop():
    sec = 3.5
    n = int(RATE * sec)
    return seamless(lowpass(noise(sec), 260) * 0.9 + crackles(n, 60) * 0.9, 0.4)


def plip(f0, f1, sec, attack=0.003):
    """A small wet bubble: a tone that slides up."""
    n = int(RATE * sec)
    return sweep(f0, f1, sec) * env(n, attack, sec * 0.95, 2.4)


def blob_pop():
    """A handful of blobs bursting out."""
    sec = 0.3
    n = int(RATE * sec)
    out = thump(190, 80, sec) * 0.8 + lowpass(noise(sec), 1500) * env(n, 0.002, 0.06, 2) * 0.5
    for k in range(4):
        b = plip(260 + 90 * k, 620 + 150 * k, 0.07)
        start = int(RATE * (0.015 + 0.04 * k))
        out[start:start + len(b)] += b * (0.7 - 0.1 * k)
    return out


def blob_land():
    """One blob plopping onto the ground."""
    sec = 0.09
    return sweep(330, 130, sec) * env(int(RATE * sec), 0.002, 0.085, 2.5) \
        + lowpass(noise(sec), 900) * env(int(RATE * sec), 0.001, 0.03, 2) * 0.4


def blob_catch():
    """A blob reaching you: a bright bubble with a little ring. The game plays
    it higher for every blob in a row."""
    sec = 0.2
    x = t(sec)
    n = len(x)
    ring = (np.sin(2 * np.pi * 660 * x) + 0.35 * np.sin(2 * np.pi * 1320 * x)) * env(n, 0.012, 0.18, 3.2)
    out = ring * 0.6
    b = plip(330, 690, 0.06)
    out[:len(b)] += b
    return out


def build():
    os.makedirs(OUT, exist_ok=True)
    save("whoosh", whoosh(), 0.55)
    save("hit_earth", hit_earth())
    save("hit_water", hit_water())
    save("hit_fire", hit_fire())
    save("hit_air", hit_air())
    save("boom", boom(), 0.95)
    save("fizzle", fizzle(), 0.4)
    save("steam", steam(), 0.6)
    save("ignite", ignite(), 0.75)
    save("splash", splash(), 0.7)
    save("knock", knock(), 0.7)
    save("break", break_(), 0.85)
    save("rustle", rustle(), 0.5)
    save("step_grass", step(700, 3200, 0.11, 0.25), 0.7)
    save("step_stone", step(1300, 5200, 0.07, 0.5), 0.7)
    save("step_wet", step(500, 2600, 0.15, 0.2), 0.7)
    # These repeat: set to loop in their .import files.
    save("wind_loop", wind_loop(), 0.8)
    save("water_loop", water_loop(), 0.8)
    save("fire_loop", fire_loop(), 0.8)
    save("blob_pop", blob_pop(), 0.75)
    save("blob_land", blob_land(), 0.6)
    save("blob_catch", blob_catch(), 0.6)
    print("sounds written to", os.path.normpath(OUT))


if __name__ == "__main__":
    build()
