"""Writes the game's sound effects as 16-bit mono WAV files in sounds/.

Every sound is synthesised from physics, with the standard library only, so
the set can be remade at any time: python tools/make_sounds.py

Struck solids use modal synthesis: a hit excites the body's resonant modes,
each a sine that decays exponentially. A material sets the base frequency
(from its speed of sound, sqrt(stiffness / density), over the piece's size),
the mode ratios (bar-like for metal and glass, inharmonic and close for stone
and concrete, few and low for wood), and the damping (how fast each mode
dies: metal rings, wood and concrete thud). A break is the strike plus a
crack of noise, then debris: many small pieces of the same material landing
at random times, each a short, higher strike. Water, steam and fire are
shaped noise. Each sound comes in several variants with randomised sizes,
so repeats never sound the same.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "sounds")
VARIANTS = 3

# Material: speed of sound (m/s, sets pitch), mode ratios, decay (1/s of the
# lowest mode; higher modes die faster), and how much noise is in a crack.
MATERIALS = {
    "paper": dict(c=900, modes=[1.0], decay=60, crack=1.0, size=0.2),
    "card": dict(c=1200, modes=[1.0, 2.3], decay=45, crack=0.8, size=0.25),
    "glass": dict(c=5300, modes=[1.0, 2.76, 5.40, 8.93], decay=9, crack=0.6, size=0.35),
    "wood": dict(c=3800, modes=[1.0, 2.1, 3.3], decay=28, crack=0.7, size=0.45),
    "brick": dict(c=3600, modes=[1.0, 1.57, 2.21, 2.98], decay=40, crack=0.9, size=0.5),
    "steel": dict(c=5900, modes=[1.0, 2.76, 5.40, 8.93, 13.34], decay=3.5, crack=0.3, size=0.6),
    "concrete": dict(c=3400, modes=[1.0, 1.43, 1.97, 2.61], decay=45, crack=1.0, size=0.6),
    "stone": dict(c=4500, modes=[1.0, 1.51, 2.14, 2.83], decay=30, crack=0.9, size=0.6),
    "titanium": dict(c=6100, modes=[1.0, 2.76, 5.40, 8.93], decay=4.5, crack=0.35, size=0.6),
    "obsidian": dict(c=5600, modes=[1.0, 2.31, 4.52, 7.1], decay=7, crack=0.5, size=0.6),
    "diamond": dict(c=12000, modes=[1.0, 2.76, 5.40, 8.93, 13.34], decay=5, crack=0.25, size=0.5),
}


def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(30000 * s / peak)) for s in samples))


def lowpass(samples, k):
    out, y = [], 0.0
    for s in samples:
        y += k * (s - y)
        out.append(y)
    return out


def highpass(samples, k):
    low = lowpass(samples, k)
    return [a - b for a, b in zip(samples, low)]


def mix_into(buf, start, samples, gain=1.0):
    for i, s in enumerate(samples):
        j = start + i
        if 0 <= j < len(buf):
            buf[j] += s * gain


def strike(mat, size, seconds, rnd, brightness=1.0):
    """A struck piece: its modes, each a decaying sine with random phase."""
    m = MATERIALS[mat]
    f0 = m["c"] / (2 * size) * 0.05  # half-wavelength over the piece, scaled into the audible band
    f0 = max(40.0, min(4000.0, f0))
    n = int(RATE * seconds)
    out = [0.0] * n
    for k, ratio in enumerate(m["modes"]):
        f = f0 * ratio * (1 + rnd.uniform(-0.02, 0.02))
        if f > RATE / 2.2:
            break
        d = m["decay"] * (1 + 0.6 * k) * rnd.uniform(0.85, 1.15)
        a = (1 / (1 + k)) * (brightness ** k)
        ph = rnd.uniform(0, 6.283)
        w = 2 * math.pi * f / RATE
        for i in range(n):
            out[i] += a * math.exp(-d * i / RATE) * math.sin(w * i + ph)
    # A short click of contact at the start.
    for i in range(min(n, int(RATE * 0.004))):
        out[i] += rnd.uniform(-1, 1) * (1 - i / (RATE * 0.004)) * 0.6
    return out


def crack(seconds, rnd, roughness):
    """Fracture: a burst of noise whose grains thin out as the crack runs."""
    n = int(RATE * seconds)
    out = [0.0] * n
    t = 0
    while t < n:
        grain = int(RATE * rnd.uniform(0.0005, 0.003))
        amp = math.exp(-5 * t / n) * rnd.uniform(0.3, 1)
        for i in range(grain):
            if t + i < n:
                out[t + i] += rnd.uniform(-1, 1) * amp
        t += int(grain * rnd.uniform(0.5, 1 + 6 * (1 - roughness)) + 1)
    return highpass(out, 0.05)


def break_sound(mat, rnd):
    m = MATERIALS[mat]
    seconds = 1.4 if m["decay"] < 10 else 0.9
    n = int(RATE * seconds)
    buf = [0.0] * n
    size = m["size"] * rnd.uniform(0.8, 1.25)
    mix_into(buf, 0, strike(mat, size, seconds, rnd), 1.0)
    mix_into(buf, 0, crack(0.25, rnd, m["crack"]), 0.9 * m["crack"])
    # Debris: smaller pieces landing over the next half second.
    pieces = 6 if mat in ("paper", "card") else 14
    for _ in range(pieces):
        start = int(RATE * (0.05 + rnd.expovariate(6)))
        if start < n - 2000:
            piece = strike(mat, size * rnd.uniform(0.15, 0.4), 0.25, rnd, brightness=1.2)
            mix_into(buf, start, piece, rnd.uniform(0.1, 0.35))
    fade = int(RATE * 0.05)
    for i in range(fade):
        buf[n - 1 - i] *= i / fade
    return buf


def bounce_sound(mat, rnd):
    """The ball hitting a wall it cannot break: a strike of the wall, no crack."""
    m = MATERIALS[mat]
    seconds = 1.0 if m["decay"] < 10 else 0.5
    return strike(mat, m["size"] * rnd.uniform(1.1, 1.5), seconds, rnd, brightness=0.8)


def floor_sound(rnd):
    """The ball on the floor: a low, damped thump of a big plate."""
    n = int(RATE * 0.35)
    out = []
    f = rnd.uniform(70, 95)
    for i in range(n):
        t = i / RATE
        out.append(math.exp(-14 * t) * math.sin(2 * math.pi * f * t * (1 - 0.3 * t)))
    for i in range(int(RATE * 0.006)):
        out[i] += rnd.uniform(-1, 1) * 0.5
    return lowpass(out, 0.3)


def rip_sound(rnd):
    """Paper tearing: dense, rough noise, bright, short."""
    n = int(RATE * rnd.uniform(0.08, 0.14))
    out = crack(n / RATE, rnd, 1.0)
    return highpass(out, 0.15)


def splash_sound(rnd):
    """Entering water: a slap, then bubbles (rising chirps) in fizzing noise."""
    n = int(RATE * 0.7)
    buf = [0.0] * n
    slap = lowpass([rnd.uniform(-1, 1) * math.exp(-30 * i / RATE) for i in range(int(RATE * 0.12))], 0.25)
    mix_into(buf, 0, slap)
    for _ in range(18):
        start = int(RATE * rnd.uniform(0.02, 0.45))
        f = rnd.uniform(300, 1100)  # Minnaert resonance of a few-millimetre bubble
        m = int(RATE * 0.05)
        chirp = [math.exp(-60 * i / RATE) * math.sin(2 * math.pi * f * (i / RATE) * (1 + 3 * i / RATE)) for i in range(m)]
        mix_into(buf, start, chirp, rnd.uniform(0.2, 0.5))
    return buf


def steam_sound(rnd):
    """A hot ball quenched: a hiss that swells and fades."""
    n = int(RATE * 0.9)
    noise = highpass([rnd.uniform(-1, 1) for _ in range(n)], 0.3)
    return [noise[i] * math.sin(math.pi * i / n) ** 0.5 for i in range(n)]


def fire_sound(rnd):
    """Burning: a low roar with crackles."""
    n = int(RATE * 0.8)
    roar = lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.04)
    buf = [r * 2.5 for r in roar]
    for _ in range(25):
        start = int(rnd.uniform(0, n - 400))
        for i in range(200):
            buf[start + i] += rnd.uniform(-1, 1) * (1 - i / 200) * 0.6
    return buf


def whoosh_sound(rnd, seconds=0.75):
    """Something very fast coming: rising rumble and air noise."""
    n = int(RATE * seconds)
    noise = lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.08)
    out, phase = [], 0.0
    for i in range(n):
        k = i / n
        phase += 2 * math.pi * (40 + 260 * k ** 3) / RATE
        out.append((k ** 2.2) * (0.6 * noise[i] * (0.5 + 1.5 * k) + 0.5 * math.sin(phase)))
    return out


def boom_sound(rnd, seconds=1.4):
    """An explosion: a low thump under a burst of noise, decaying."""
    n = int(RATE * seconds)
    noise = lowpass([rnd.uniform(-1, 1) for _ in range(n)], 0.25)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * (90 * math.exp(-t * 6) + 35) / RATE
        out.append(math.exp(-t * 4) * (0.8 * math.sin(phase) + 0.7 * noise[i] * math.exp(-t * 3)))
    return out


def launch_sound(rnd):
    """The elastic floor throwing the ball: a springy, rising sweep."""
    n = int(RATE * 0.6)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * (160 + 1000 * t + 50 * math.sin(t * 55)) / RATE
        out.append(math.exp(-t * 5) * math.sin(phase))
    return out


def pickup_sound(rnd, rarity):
    """Taking an item: a chime, brighter and longer for rarer ones."""
    notes = {"common": [880, 1320], "rare": [880, 1108, 1320, 1760], "epic": [660, 880, 1108, 1320, 1760, 2217]}[rarity]
    n = int(RATE * (0.35 + 0.15 * len(notes)))
    buf = [0.0] * n
    for k, f in enumerate(notes):
        start = int(RATE * 0.06 * k)
        m = n - start
        tone = [math.exp(-5 * i / RATE) * (math.sin(2 * math.pi * f * i / RATE) + 0.3 * math.sin(4 * math.pi * f * i / RATE)) for i in range(m)]
        mix_into(buf, start, tone, 0.6)
    return buf


def shift_sound(rnd, up):
    """A gravity shift: a short, low glide of one octave (110 to 220 Hz) up or
    down, with a soft second harmonic so small speakers still carry it."""
    n = int(RATE * 0.14)
    out, phase = [], 0.0
    for i in range(n):
        k = i / n
        f = 110 * 2 ** (k if up else 1 - k)
        phase += 2 * math.pi * f / RATE
        out.append((math.sin(phase) + 0.3 * math.sin(2 * phase)) * math.sin(math.pi * k))
    return out


def thud_sound(rnd):
    n = int(RATE * 0.4)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * (70 * math.exp(-t * 8) + 40) / RATE
        out.append(math.exp(-t * 12) * math.sin(phase))
    return out


# Every sound: (file name, maker). Variants get _1, _2, _3.
def all_sounds():
    rnd = random.Random(7)
    out = []
    for mat in MATERIALS:
        for v in range(1, VARIANTS + 1):
            out.append(("break_%s_%d.wav" % (mat, v), lambda m=mat: break_sound(m, rnd)))
            if mat != "paper":
                out.append(("hit_%s_%d.wav" % (mat, v), lambda m=mat: bounce_sound(m, rnd)))
    for v in range(1, VARIANTS + 1):
        out.append(("floor_%d.wav" % v, lambda: floor_sound(rnd)))
        out.append(("rip_%d.wav" % v, lambda: rip_sound(rnd)))
        out.append(("splash_%d.wav" % v, lambda: splash_sound(rnd)))
    for rarity in ("common", "rare", "epic"):
        out.append(("pickup_%s.wav" % rarity, lambda r=rarity: pickup_sound(rnd, r)))
    out += [
        ("steam.wav", lambda: steam_sound(rnd)),
        ("fire.wav", lambda: fire_sound(rnd)),
        ("incoming.wav", lambda: whoosh_sound(rnd)),
        ("boom.wav", lambda: boom_sound(rnd)),
        ("launch.wav", lambda: launch_sound(rnd)),
        ("thud.wav", lambda: thud_sound(rnd)),
        ("shift_up.wav", lambda: shift_sound(rnd, True)),
        ("shift_down.wav", lambda: shift_sound(rnd, False)),
        ("crack.wav", lambda: break_sound("stone", rnd)),
    ]
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, make in all_sounds():
        write(name, make())
    print("wrote", len(all_sounds()), "sounds")
