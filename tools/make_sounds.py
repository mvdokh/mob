"""Makes every sound in the game from scratch and writes them to sounds/.

Run it from the project folder: python3 tools/make_sounds.py   (needs numpy)
Loops are built to wrap around exactly, so they repeat without a click.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "sounds"
rng = np.random.default_rng(4)


def seconds(n):
    return np.arange(int(n * RATE)) / RATE


def save(name, sound, peak):
    sound = sound - sound.mean()
    sound = sound / np.abs(sound).max() * peak
    OUT.mkdir(exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * 32767).astype("<i2").tobytes())


def noise(length, shape):
    """Noise that wraps around, with loudness `shape(frequency)`."""
    n = int(length * RATE)
    freq = np.fft.rfftfreq(n, 1 / RATE)
    level = np.zeros_like(freq)
    level[1:] = shape(freq[1:])
    return np.fft.irfft(level * np.exp(2j * np.pi * rng.random(len(freq))), n) * np.sqrt(n)


def band(low, high, slope=2.0):
    return lambda f: 1 / (1 + (low / f) ** (2 * slope)) / (1 + (f / high) ** (2 * slope))


def swell(length, parts):
    """A slow curve from 0 to 1 that wraps around."""
    t = seconds(length) / length * 2 * np.pi
    curve = sum(np.sin(t * k + rng.random() * 6.28) / k ** 0.5 for k in parts)
    return (curve - curve.min()) / (curve.max() - curve.min())


def fade(sound, attack, release):
    n = len(sound)
    t = np.arange(n) / RATE
    return sound * np.minimum(1, t / attack) * np.exp(-np.maximum(0, t - attack) / release) * np.minimum(1, (n / RATE - t) / 0.01)


def add_wrapped(track, sound, at):
    where = (np.arange(len(sound)) + int(at * RATE)) % len(track)
    np.add.at(track, where, sound)


def room(sound, tail, amount):
    """A soft echo, as from hills."""
    t = seconds(tail)
    echo = rng.standard_normal(len(t)) * np.exp(-t / (tail / 5)) * np.minimum(1, t / 0.02)
    size = len(sound) + len(echo)
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(echo, size), size)
    dry = np.concatenate([sound, np.zeros(len(echo))])
    return dry + wet / np.abs(wet).max() * np.abs(sound).max() * amount


def ring(length, modes):
    """A struck object: a few notes that die away. modes = (frequency, level, decay)."""
    t = seconds(length)
    return sum(level * np.sin(2 * np.pi * f * t) * np.exp(-t / decay) for f, level, decay in modes)


# --- Places ---

L = 14
low = noise(L, lambda f: band(150, 480)(f) / f ** 0.3)
high = noise(L, band(500, 1500))
gust = swell(L, [1, 2, 3, 5])
save("wind", low / low.std() * (0.5 + 0.5 * gust) + high / high.std() * 0.22 * gust ** 2, 0.5)

L = 12
body = noise(L, band(90, 700))
hiss = noise(L, band(900, 5000))
wash = np.zeros(int(L * RATE))
for at in (0.5, 4.3, 8.4):
    t = seconds(4.4)
    add_wrapped(wash, np.minimum(1, t / 1.3) ** 2 * np.exp(-np.maximum(0, t - 1.3) / 1.0), at)
save("sea", body / body.std() * (0.30 + 0.7 * wash) + hiss / hiss.std() * 0.42 * wash ** 1.5, 0.6)

L = 6
rumble = noise(L, band(50, 240))
breath = noise(L, band(400, 1800))
fire = rumble / rumble.std() * 0.35 * (0.7 + 0.3 * swell(L, [2, 5, 9])) + breath / breath.std() * 0.10 * swell(L, [3, 7, 11, 13])
for _ in range(95):
    n = int(rng.uniform(0.002, 0.014) * RATE)
    crack = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 5))
    add_wrapped(fire, crack * rng.uniform(0.15, 1.0) ** 2 * 2.2, rng.uniform(0, L))
save("fire", fire, 0.6)

L = 22
birds = np.zeros(int(L * RATE))
for at in (0.8, 3.9, 6.1, 9.7, 12.2, 15.8, 18.9):
    kind = rng.integers(3)
    base = rng.uniform(2300, 4200)
    level = rng.uniform(0.25, 1.0)
    for k in range(rng.integers(2, 6)):
        t = seconds([0.10, 0.07, 0.17][kind])
        s = t / t[-1]
        bend = [1 + 0.35 * s, 1.25 - 0.4 * s, 1 + 0.12 * np.sin(s * 25)][kind]
        chirp = np.sin(2 * np.pi * np.cumsum(base * bend) / RATE) * np.sin(np.pi * s) ** 1.5
        add_wrapped(birds, chirp * level, at + k * [0.16, 0.12, 0.27][kind])
echo = room(birds, 0.6, 0.35)
birds = echo[: len(birds)]
birds[: len(echo) - len(birds)] += echo[len(birds):]
save("birds", birds, 0.4)

# --- People and things ---

for i in range(4):
    t = seconds(0.16)
    crunch = noise(0.16, band(300, 2600)) * (np.exp(-t / 0.018) + 0.5 * np.exp(-((t - 0.055) / 0.02) ** 2))
    save(f"step{i + 1}", fade(crunch / crunch.std() + 1.2 * np.sin(2 * np.pi * 75 * t) * np.exp(-t / 0.025), 0.004, 0.06), 0.45)

t = seconds(0.30)
s = t / t[-1]
air = noise(0.30, band(350, 1400)) * (1 - s) + noise(0.30, band(900, 3200)) * s
save("swing", air * np.sin(np.pi * s ** 0.8) ** 2, 0.5)

for i in range(3):
    t = seconds(0.32)
    thud = np.sin(2 * np.pi * np.cumsum(58 + 90 * np.exp(-t / 0.02)) / RATE) * np.exp(-t / 0.07)
    slap = noise(0.32, band(400, 2400)) * np.exp(-t / 0.016)
    save(f"hit{i + 1}", fade(thud * 1.3 + slap / np.abs(slap).max() * (0.5 + 0.15 * i), 0.001, 0.2), 0.8)

for i in range(2):
    f = 210 * (1 + 0.13 * i)
    t = seconds(0.35)
    knock = ring(0.35, [(f, 1, 0.05), (f * 2.3, 0.6, 0.03), (f * 3.9, 0.35, 0.018), (f * 6.1, 0.2, 0.01)])
    click = noise(0.35, band(1500, 6000)) * np.exp(-t / 0.004)
    save(f"chop{i + 1}", room(knock + click / np.abs(click).max() * 0.6, 0.5, 0.10), 0.7)
    f = 480 * (1 + 0.1 * i)
    tap = ring(0.22, [(f, 1, 0.03), (f * 1.9, 0.5, 0.02), (f * 3.3, 0.3, 0.012)])
    save(f"hammer{i + 1}", room(tap, 0.4, 0.08), 0.6)
    t = seconds(0.28)
    earth = noise(0.28, band(180, 1300)) * (np.exp(-t / 0.03) + 0.35 * np.exp(-((t - 0.09) / 0.03) ** 2))
    save(f"dig{i + 1}", fade(earth, 0.003, 0.12), 0.5)

t = seconds(1.1)
rush = noise(1.1, band(120, 900)) * np.minimum(1, t / 0.12) * np.exp(-t / 0.35)
save("ignite", fade(rush / np.abs(rush).max() + 0.7 * np.sin(2 * np.pi * 62 * t) * np.exp(-t / 0.2), 0.01, 0.6), 0.75)

# --- News ---


def brass(freq, length):
    t = seconds(length)
    pitch = freq * (1 - 0.05 * np.exp(-t / 0.07)) * (1 + 0.004 * np.sin(2 * np.pi * 5 * t) * np.minimum(1, t))
    turn = 2 * np.pi * np.cumsum(pitch) / RATE
    bright = np.minimum(1, t / 0.25) * (0.75 + 0.25 * np.exp(-t))
    tone = sum(np.sin(turn * k) / k * np.exp(-k * (1.35 - bright) * 0.28) for k in range(1, 15))
    return tone * np.minimum(1, t / 0.09) * np.minimum(1, (length - t) / 0.18)


low, high = brass(98, 0.75), brass(147, 1.7)
horn = np.concatenate([low, np.zeros(int(0.05 * RATE)), high])
save("horn", room(horn, 2.0, 0.35), 0.85)


def pluck(freq, length, decay):
    return ring(length, [(freq, 1, decay), (freq * 2, 0.45, decay * 0.6), (freq * 3, 0.2, decay * 0.4), (freq * 4.1, 0.08, decay * 0.2)])


def tune(notes, step, length, decay):
    track = np.zeros(int((step * len(notes) + length) * RATE))
    for i, freq in enumerate(notes):
        note = pluck(freq, length, decay)
        track[int(i * step * RATE):][: len(note)] += note
    return track


save("good", room(tune([392, 494, 587], 0.11, 0.9, 0.28), 1.0, 0.2), 0.55)
save("win", room(tune([294, 392, 494, 587, 784], 0.17, 1.8, 0.55), 1.8, 0.3), 0.65)
save("bad", room(tune([233, 196, 147], 0.20, 1.1, 0.35), 1.2, 0.3), 0.6)
save("yes", fade(pluck(523, 0.22, 0.06), 0.002, 0.08), 0.35)
save("no", fade(pluck(165, 0.20, 0.05), 0.002, 0.07), 0.45)
save("join", tune([440, 660], 0.07, 0.35, 0.09), 0.4)

# --- Weather and night ---

L = 10
patter = noise(L, band(900, 6000, 1.2))
drum = noise(L, band(180, 700))
rain = patter / patter.std() * 0.30 * (0.85 + 0.15 * swell(L, [2, 3, 5])) + drum / drum.std() * 0.16
for _ in range(900):  # Single drops, on leaves and in puddles.
    n = int(rng.uniform(0.004, 0.018) * RATE)
    t = np.arange(n) / RATE
    drop = np.sin(2 * np.pi * rng.uniform(900, 4200) * t) * np.exp(-t / (n / RATE / 4))
    add_wrapped(rain, drop * rng.uniform(0.1, 1.0) ** 2 * 1.3, rng.uniform(0, L))
save("rain", rain, 0.5)

L = 24
night = np.zeros(int(L * RATE))
for pitch, every, pulses, level in ((4350, 0.80, 3, 0.55), (3900, 1.20, 4, 0.35), (4800, 0.60, 2, 0.22)):
    t = seconds(0.022)
    pulse = np.sin(2 * np.pi * pitch * t) * np.sin(np.pi * t / t[-1]) ** 2
    start = rng.uniform(0, every)
    for i in range(round(L / every)):  # A whole number of chirps, so the loop has no gap.
        loud = level * (0.7 + 0.3 * np.sin(2 * np.pi * i * every / L * 3))
        for k in range(pulses):
            add_wrapped(night, pulse * loud, start + i * every + k * 0.042)
for at, level in ((6.5, 0.5), (17.0, 0.3)):  # An owl, far off.
    for offset, length in ((0.0, 0.22), (0.55, 0.14), (0.75, 0.14), (1.05, 0.55)):
        t = seconds(length)
        s = t / t[-1]
        hoot = np.sin(2 * np.pi * np.cumsum(395 - 35 * s) / RATE) + 0.15 * np.sin(2 * np.pi * np.cumsum(790 - 70 * s) / RATE)
        hoot = room(hoot * np.sin(np.pi * s) ** 0.7, 0.7, 0.35)
        add_wrapped(night, hoot * level, at + offset)
save("night", night, 0.35)

# --- Tools and guns ---


def bang(length, body, crack, rumble):
    """A shot: a sharp crack, a thump, and an echo off the hills."""
    t = seconds(length)
    air = rng.standard_normal(len(t))
    sharp = air * np.exp(-t / crack)
    low = np.convolve(air, np.ones(24) / 24, "same") * np.exp(-t / body) * 5
    thump = np.sin(2 * np.pi * np.cumsum(150 * np.exp(-t * 18) + 45) / RATE) * np.exp(-t / (body * 1.2)) * 1.4
    far = np.convolve(air, np.ones(60) / 60, "same") * np.exp(-t / rumble) * np.clip(t / 0.09, 0, 1) * 2.2
    return fade(np.tanh((sharp + low + thump + far) * 1.3), 0.0005, 0.08)


save("pistol", bang(0.9, 0.045, 0.012, 0.20), 0.75)
save("rifle", bang(1.6, 0.075, 0.018, 0.42), 0.9)
save("shotgun", bang(1.3, 0.110, 0.030, 0.30), 0.9)
t = seconds(0.35)
save("bow", fade(np.sin(2 * np.pi * np.cumsum(210 - 90 * t / t[-1]) / RATE) * np.exp(-t / 0.05) + 0.35 * rng.standard_normal(len(t)) * np.exp(-t / 0.03), 0.001, 0.05), 0.5)
t = seconds(0.12)
click = np.sin(2 * np.pi * 2300 * t) * np.exp(-t / 0.006) + 0.5 * np.sin(2 * np.pi * 1200 * t) * np.exp(-t / 0.012)
save("empty", fade(click, 0.0005, 0.03), 0.4)
two = np.zeros(int(0.22 * RATE))
two[:len(click)] += click
two[int(0.09 * RATE):int(0.09 * RATE) + len(click)] += click * 0.8
save("load", two, 0.35)
save("take", tune([392, 587], 0.06, 0.28, 0.07), 0.45)
t = seconds(0.30)
ping = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, d in ((2150, 0.05), (3420, 0.03), (980, 0.02)))
save("mine", fade(ping + 0.8 * rng.standard_normal(len(t)) * np.exp(-t / 0.012), 0.0005, 0.05), 0.5)
L = 5.0
t = seconds(L)
roll = np.convolve(rng.standard_normal(len(t)), np.ones(90) / 90, "same") * 6
shape = np.clip(t / 0.25, 0, 1) * np.exp(-t / 1.5) * (0.65 + 0.35 * np.sin(2 * np.pi * 1.7 * t + 1.0) * np.sin(2 * np.pi * 0.6 * t))
save("thunder", fade(np.convolve(roll, np.ones(12) / 12, "same") * shape, 0.02, 0.8), 0.8)

# --- Bombs and the jetpack ---

L = 2.2
t = seconds(L)
crack = rng.standard_normal(len(t)) * np.exp(-t / 0.05)
thump = np.sin(2 * np.pi * (34 * t + 26 * (1 - np.exp(-t / 0.10)))) * np.exp(-t / 0.42)
debris = np.convolve(rng.standard_normal(len(t)), np.ones(24) / 24, "same") * 4 * np.exp(-t / 0.5)
save("boom", fade(room(0.8 * crack + 2.0 * thump + 0.9 * debris, 1.4, 0.35)[:len(t)], 0.001, 0.9), 0.9)
L = 3
roar = noise(L, band(110, 900))
whine = noise(L, band(1500, 5200))
save("jet", roar / roar.std() * (0.85 + 0.15 * swell(L, [5, 9, 14])) + whine / whine.std() * 0.35, 0.5)
