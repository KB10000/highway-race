"""Version two of the prologue's music: an orchestra built from nothing, around one theme.
THEME = D A Bb G A. It never resolves while the player is running; the title gives it the high D.
  python prologue_score2.py OUT opening | pursuit1..pursuit5 | title | capture | garage"""
import sys, os
import numpy as np
from functools import lru_cache
import prologue_score as v1
from prologue_score import SR, N, t_, midi, filt, sweep, saw, st, verb, HALL, ROOM, ir, Mix, kick, snare, hat, boom, braam, riser, whoosh, heart, pad, bass, pluck, duck, wrap, save, taiko
rng = np.random.default_rng(21)
CATH = ir(6.5, 2600, 9)                       # the long tail
THEME = [(62, 1.5), (69, .5), (70, 1.0), (67, .5), (69, 2.5)]   # note, beats: six beats of tune, two of air
D4 = 62


def noise(n): return rng.standard_normal(n)


def shape(n, a, r, hold=1.0):
    t = np.arange(n) / SR; e = np.minimum(1, t / max(a, 1e-3)) ** 1.4
    return (e * np.minimum(1, np.maximum(0, (n - np.arange(n)) / max(N(r), 1))) ** 1.3)[:, None]


@lru_cache(None)
def strings(m, s, bright=1.0, players=9, a=0.16, r=0.25):
    """A section: every player a little out of tune and time, bow noise, wooden body."""
    n = N(s); t = np.arange(n) / SR; out = np.zeros((n, 2))
    for k in range(players):
        f = midi(m) * 2 ** (rng.normal(0, 0.055) / 12)
        vib = 1 + 0.0032 * np.sin(2 * np.pi * rng.uniform(4.8, 6.1) * t + rng.random() * 6) * np.minimum(1, t / 0.5) + 0.0012 * np.interp(t, np.linspace(0, s, 9), rng.normal(0, 1, 9))
        ph = np.cumsum(f * vib) / SR + rng.random()
        w = 2 * (ph % 1) - 1; p = (k / (players - 1) * 2 - 1) * 0.7
        d = N(rng.uniform(0, 0.02)); w = np.concatenate([np.zeros(d), w[: n - d]])
        out[:, 0] += w * np.sqrt(0.5 - 0.5 * p); out[:, 1] += w * np.sqrt(0.5 + 0.5 * p)
    cut = np.clip(midi(m) * (4.5 + 3.5 * bright), 600, 9000)
    x = filt(out / players ** 0.5, "low", cut)
    x += 0.35 * filt(x, "band", [250, 420]) + 0.30 * filt(x, "band", [900, 1500]) * bright
    x += 0.05 * bright * filt(noise(n), "band", [2200, 6000])[:, None] * np.abs(x).mean()
    return x * shape(n, a, r) * 0.5


@lru_cache(None)
def spic(m, s=0.17, bright=1.0):
    """Short bow: bite, then wood."""
    x = strings(m, s + 0.12, bright, 7, 0.006, 0.09).copy(); n = len(x); t = np.arange(n) / SR
    x *= np.exp(-t / (s * 0.62))[:, None]
    x += st(filt(noise(n), "band", [1200, 5200]) * np.exp(-t / 0.012)) * 0.09 * bright
    return x


@lru_cache(None)
def brass(m, s, force=1.0, a=0.05, players=5):
    """Horns and trombones: the louder, the brighter; the note blooms after the lip catches."""
    n = N(s); t = np.arange(n) / SR; out = np.zeros((n, 2))
    e = np.minimum(1, t / a) * (0.78 + 0.22 * np.minimum(1, t / (s * 0.7))) * np.minimum(1, (s - t) / min(0.22, s * 0.3))
    for k in range(players):
        f = midi(m) * 2 ** (rng.normal(0, 0.04) / 12) * (1 - 0.02 * np.exp(-t / 0.035))
        f = f * (1 + 0.0022 * np.sin(2 * np.pi * 5.1 * t + k) * np.minimum(1, t / 0.7))
        ph = 2 * np.pi * np.cumsum(f) / SR + k; w = np.zeros(n)
        top = min(int(9000 / midi(m)), 22)
        for h in range(1, top + 1):       # harmonics open with the breath
            w += np.sin(ph * h) / h ** 0.75 * np.exp(-h * (0.42 - 0.27 * force * e))
        p = (k / max(players - 1, 1) * 2 - 1) * 0.45
        out[:, 0] += w * np.sqrt(0.5 - 0.5 * p); out[:, 1] += w * np.sqrt(0.5 + 0.5 * p)
    x = out / players ** 0.5 * e[:, None]
    x = np.tanh(x * (0.9 + 0.9 * force)) + 0.02 * filt(noise(n), "band", [700, 3000])[:, None] * (e * np.exp(-t / 0.06))[:, None]
    return x * 0.42


@lru_cache(None)
def choir(m, s, a=0.35):
    """Ah: a crowd of breaths through a throat."""
    x = strings(m, s, 1.2, 13, a, 0.5); y = 0
    for f, w, g in ((640, 110, 1.0), (1080, 130, 0.55), (2650, 200, 0.22), (3300, 260, 0.12)): y = y + g * filt(x, "band", [f - w, f + w])
    return y * 2.4


@lru_cache(None)
def timp(m=38, s=2.2):
    t = t_(s); f = midi(m); x = sum(g * np.sin(2 * np.pi * f * r * t * (1 + 0.012 * np.exp(-t / 0.05))) * np.exp(-t / d) for r, g, d in ((1, 1, .62), (1.5, .55, .42), (1.99, .35, .3), (2.44, .2, .2)))
    return st(np.tanh(1.3 * x) + 0.4 * filt(noise(len(t)), "band", [120, 900]) * np.exp(-t / 0.02))


@lru_cache(None)
def drums(hz=60, s=1.6, many=5):
    """A row of big drums, not quite together."""
    m = Mix(s + 0.1)
    for k in range(many): m.add(taiko(hz * rng.uniform(0.94, 1.08), s * 0.8), rng.uniform(0, 0.016), 0.55, rng.uniform(-0.6, 0.6))
    return m.x


@lru_cache(None)
def metal(s=3.0, f0=196.0):
    """Struck steel: a rail, an anvil, a car door in a tunnel."""
    t = t_(s); x = 0
    for r, g, d in ((1, .5, .8), (2.76, 1, .7), (5.40, .8, .45), (8.93, .6, .28), (11.34, .35, .2), (13.8, .25, .15)):
        x = x + g * np.stack([np.sin(2 * np.pi * f0 * r * (1 + c * 0.002) * t + c) for c in (0, 1)], 1) * np.exp(-t / d)[:, None]
    return x + 0.8 * st(filt(noise(len(t)), "high", 3000) * np.exp(-t / 0.008))


@lru_cache(None)
def piano(m, s=5.0, soft=1.0):
    t = t_(s); x = 0; B = 0.00035
    for h in range(1, 9):
        g = np.exp(-(h - 1) * (0.62 + 0.35 * soft)); f = midi(m) * h * np.sqrt(1 + B * h * h)
        x = x + g * (np.sin(2 * np.pi * f * 0.9996 * t) + np.sin(2 * np.pi * f * 1.0005 * t + 0.4)) * (0.75 * np.exp(-t * (1.6 + 0.5 * h)) + 0.25 * np.exp(-t * (0.35 + 0.16 * h)))
    felt = filt(noise(len(t)), "band", [200, 1200]) * np.exp(-t / 0.02) * 0.05
    x = (x * 0.35 + felt) * np.minimum(1, t / (0.004 + 0.008 * soft)) * np.minimum(1, (s - t) / 0.3)
    p = np.clip((m - 60) / 60, -0.4, 0.4); return np.stack([x * np.sqrt(0.5 - 0.5 * p), x * np.sqrt(0.5 + 0.5 * p)], 1) * 1.3


def theme(mix, voice, at, beat, g, up=0, last=None, pan=0.0, notes=None, ring=0.0):
    """Plays the theme with any instrument; `last` adds the resolving note."""
    o = at; seq = list(notes or THEME)
    if last: seq[-1] = (seq[-1][0], 1.0); seq.append((D4 + 12, last))
    for m, b in seq:
        mix.add(voice(m + up, b * beat + ring), o, g, pan); o += b * beat
    return o


def ost(mix, bars, at, g, root_of, bright=1.0, dense=16, up=0, crescendo=0.0):
    """String engine: the theme's own intervals, sixteenth by sixteenth."""
    P = [0, 0, 7, 0, 8, 7, 0, 5, 0, 0, 7, 0, 8, 7, 5, 7]
    for b in range(bars):
        for e in range(dense):
            k = (b * dense + e) / (bars * dense); acc = 1.25 if e % 4 == 0 else 0.8
            m = root_of(b) + 24 + P[e % 16] + up
            mix.add(spic(m, 0.15, bright), at + b * 2 + e * 2 / dense, g * acc * (1 - crescendo + crescendo * k * 1.6), -0.35)
            if e % 2 == 0: mix.add(spic(m - 12, 0.2, bright * 0.8), at + b * 2 + e * 2 / dense, g * 1.1 * acc * (1 - crescendo + crescendo * k * 1.6), 0.35)


R4 = [38, 38, 34, 36]; R8 = [38, 38, 34, 36, 38, 41, 43, 33]
CH = {38: (50, 57, 62, 65), 34: (46, 53, 58, 62), 36: (48, 55, 60, 64), 41: (53, 57, 60, 65), 43: (55, 58, 62, 67), 33: (45, 52, 57, 61)}


def shelf(x, f, db, high=True):
    """Gentle one-pole shelf."""
    from scipy.signal import lfilter
    a = np.exp(-2 * np.pi * f / SR); lo = lfilter([1 - a], [1, -a], x, axis=0); g = 10 ** (db / 20)
    return lo + (x - lo) * g if high else lo * g + (x - lo)


def limit(x, ceiling):
    """Look-ahead limiter: nothing passes the ceiling, nothing is crushed flat."""
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    e = maximum_filter1d(np.abs(x).max(1), N(0.012)); g = np.minimum(1, ceiling / np.maximum(e, 1e-9))
    g = -maximum_filter1d(-g, N(0.03)); return x * uniform_filter1d(g, N(0.012))[:, None]


def master(x, level, ceiling=0.93, low=30, sub=-5.0, bite=8.0, pocket=0.0, loop=False):
    """level = final loudness (rms). sub: weight under 90 Hz; bite: from 900 Hz up, where a phone
    can hear it; pocket: a dip where the engine lives."""
    if loop: n = len(x); return master(np.concatenate([x, x, x[: N(2)]]), level, ceiling, low, sub, bite, pocket)[n: 2 * n]   # no seam
    x = filt(x, "high", low); x = shelf(x, 90, sub, False); x = shelf(x, 900, bite)
    if pocket: b = filt(x, "band", [110, 360]); x = x + b * (10 ** (pocket / 20) - 1)
    # Harmonics of the bass, so small speakers imply the notes they cannot play.
    b = filt(x, "band", [35, 160]); h = np.tanh(6 * b / (np.abs(b).max() + 1e-9)) * np.abs(b).max(); x = x + 0.5 * filt(h, "band", [220, 1200])
    for _ in range(4): x = limit(np.tanh(x * level / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.9) / 0.9, ceiling)
    return x


def opening():
    m, big = Mix(48), Mix(48)          # big = through the cathedral
    # 0-5.5 a city asleep; the theme half remembered, one horn very far away.
    m.add(pad([26, 38, 45], 7, 260), 0.2, 0.13)
    for k in range(3): big.add(strings(38 + (0, 7, 12)[k], 6, 0.35, 9, 2.2, 1.5), 0.6, 0.16, (k - 1) * 0.5)
    theme(big, lambda n, s: brass(n - 12, s + 0.5, 0.25, 0.22, 2), 1.6, 0.44, 0.17, ring=0.2)
    for e in range(22): m.add(spic(38, 0.14, 0.5), 2.75 + e * 0.125, 0.03 + 0.011 * e)
    big.add(riser(1.5, 250, 7000), 4.0, 0.16)
    # 5.5 the flyby.
    m.add(boom(4.5, 33, 1.1), 5.5, 0.85); big.add(metal(2.5, 174.6), 5.5, 0.10); m.add(drums(54, 2.0, 7), 5.5, 0.9)
    for n in (26, 38, 45, 50): big.add(brass(n, 1.7, 1.2, 0.02), 5.5, 0.34)
    # 7-10 the whole pursuit from above: strings wake, drums walk in.
    ost(m, 2, 6, 0.16, lambda b: 38, 0.7, 16, 0, 0.7)
    for i, at in enumerate((6.5, 7, 7.5, 8, 8.25, 8.5, 8.75, 9, 9.25, 9.5, 9.625, 9.75, 9.875)): m.add(drums(56 + 5 * (i % 3), 1.2, 4), at, 0.20 + 0.03 * i)
    theme(big, lambda n, s: brass(n - 12, s, 0.8, 0.05, 4), 7.0, 0.4, 0.26)
    big.add(riser(1.4, 400, 9000), 8.6, 0.16)
    # 10-17 the beast.
    ost(m, 5, 10, 0.19, lambda b: R4[b % 4], 1.0, 16, 0, 0.25)
    for b in range(5):
        o = 10 + b * 2; r = R4[b % 4]
        for q, h in ((0, 52), (.75, 60), (1.0, 52), (1.5, 66), (1.75, 72)): m.add(drums(h, 1.1, 4), o + q, 0.46 if q in (0, 1.0) else 0.3)
        for e in range(8): m.add(bass(r - 12, 0.23, 900 + 120 * b, 2.6), o + e * 0.25, 0.23)
        m.add(timp(r, 1.4), o, 0.4)
        for n in CH[r][:3]: big.add(brass(n - 12, 0.42, 1.0, 0.02, 4), o, 0.20); big.add(brass(n - 12, 0.25, 0.9, 0.02, 4), o + 1.5, 0.16)
    m.add(boom(3, 38, 0.9), 10, 0.5); theme(big, lambda n, s: brass(n, s, 1.0, 0.035, 5), 12, 0.5, 0.30)
    theme(m, lambda n, s: strings(n + 12, s, 1.1, 9, 0.04, 0.12), 12, 0.5, 0.18)
    # 17-20 the gap: everything climbs a step at a time.
    for k in range(6):
        at = 17 + k * 0.5
        for n in (0, 7, 12): big.add(brass(38 + (0, 1, 2, 3, 5, 7)[k] + n, 0.5, 0.8 + 0.1 * k, 0.03, 4), at, 0.13 + 0.018 * k)
    ost(m, 1, 18, 0.24, lambda b: 45, 1.2, 16, 5, 0.6)
    for i in range(24): m.add(drums(60 + i, 0.6, 2), 18.5 + i * 0.0625, 0.08 + 0.018 * i)
    big.add(riser(2.4, 300, 11000), 17.6, 0.17)
    # 20 time stops.
    for q in (m, big): i0, i1 = N(20.0), N(20.15); q.x[i0:i1] *= np.linspace(1, 0, i1 - i0)[:, None]; q.x[i1:] = 0
    m.x = m.x * 0.5 + verb(big.x, HALL, 0.42)[: len(m.x)] * 0.5; big = Mix(48)
    m.x[N(20.9):N(24)] *= np.linspace(1, 0, N(24) - N(20.9))[:, None] ** 3
    m.add(whoosh(1.4, 0.2, 90, 1400, (0, 0)), 19.85, 0.30)
    for k, at in enumerate((20.35, 21.25, 22.1, 22.85, 23.45)): m.add(heart(), at, 0.50 + 0.05 * k)
    hold = strings(86, 3.9, 0.8, 9, 2.4, 0.03); m.add(hold, 20.05, 0.05)
    for k, (n, at) in enumerate(((74, 20.9), (81, 21.75), (82, 22.45), (79, 23.05), (81, 23.4))): m.add(verb(piano(n, 2.2, 1.0), HALL, 0.7), at, 0.13)   # the theme on one finger
    m.add(riser(0.75, 900, 12000), 23.22, 0.22)
    # 24 the drop: the theme, everyone.
    d = Mix(48)
    d.add(boom(5.5, 31, 1.4), 24, 1.15); d.add(drums(48, 2.4, 9), 24, 1.2); big.add(metal(3.2, 146.8), 24, 0.16)
    ost(d, 8, 24, 0.24, lambda b: R8[b], 1.35, 16, 0, 0.15); ost(d, 8, 24, 0.10, lambda b: R8[b], 1.3, 16, 12, 0.3)
    kicks = []
    for b in range(8):
        o = 24 + b * 2; r = R8[b]
        for q in (0, .5, 1, 1.5): d.add(kick(), o + q, 0.72); kicks.append(o + q)
        for q, h in ((0, 48), (.375, 62), (.75, 56), (1.125, 62), (1.5, 52), (1.625, 66), (1.75, 72), (1.875, 78)): d.add(drums(h, 1.0, 5), o + q, 0.55 if q in (0, .75, 1.5) else 0.34)
        for q in (0.5, 1.5): d.add(snare(), o + q, 0.34)
        for e in range(16): d.add(bass(r - 12, 0.115, 2000 + 90 * b, 3.2), o + e * 0.125, 0.20); d.add(hat(e % 4 == 2), o + e * 0.125, 0.07, 0.3 * (-1) ** e)
        d.add(timp(r, 1.6), o, 0.5)
        for n in CH[r]: big.add(brass(n - 12, 1.75, 1.1, 0.03, 4), o, 0.115); big.add(choir(n + 12, 2.1, 0.12), o, 0.15)
        big.add(brass(r - 12, 1.8, 1.35, 0.02, 5), o, 0.24)
    theme(big, lambda n, s: brass(n + 12, s, 1.2, 0.03, 6), 24, 0.5, 0.36); theme(big, lambda n, s: strings(n + 24, s, 1.3, 11, 0.03, 0.1), 24, 0.5, 0.20)
    theme(big, lambda n, s: brass(n + 12, s, 1.2, 0.03, 6), 28, 0.5, 0.36, notes=[(62, 1.5), (69, .5), (70, 1.0), (72, .5), (74, 2.5)]); theme(big, lambda n, s: strings(n + 24, s, 1.3, 11, 0.03, 0.1), 28, 0.5, 0.20, notes=[(62, 1.5), (69, .5), (70, 1.0), (72, .5), (74, 2.5)])
    theme(big, lambda n, s: brass(n + 12, s, 1.25, 0.03, 6), 32, 0.5, 0.38); d.add(boom(3.5, 36, 1.1), 32, 0.55)
    big.add(riser(1.8, 400, 12000), 34.2, 0.18); d.add(boom(4, 33, 1.3), 36.5, 0.95); d.add(drums(46, 2.4, 9), 36.5, 1.0)
    # 36.5-40.3 the crescendo that ends in the player's hands: rising, never landing.
    for k in range(4):
        for n in (0, 4, 7, 12): big.add(brass(45 + (0, 1, 3, 4)[k] + n, 1.0, 1.2 + 0.05 * k, 0.04, 5), 36.5 + k * 0.94, 0.15 + 0.02 * k); big.add(choir(69 + (0, 1, 3, 4)[k] + (n if n < 12 else 0), 1.05, 0.1), 36.5 + k * 0.94, 0.12)
    ost(d, 2, 36.4, 0.24, lambda b: 45, 1.5, 16, 4, 0.8)
    d.x *= duck(len(d.x), kicks, 0.45, 0.16)
    m.x += d.x * 0.62 + verb(big.x, HALL, 0.42)[: len(m.x)] * 0.62
    f = np.ones(len(m.x)); f[N(40.3):N(41.6)] = np.linspace(1, 0, N(41.6) - N(40.3)) ** 2; f[N(41.6):] = 0
    x = m.x * f[:, None]
    k = np.interp(np.arange(len(x)) / SR, [0, 5.4, 5.5, 7, 10, 19.9, 20.1, 23.9, 24, 48], [0.75, 1.1, 1.25, 1.3, 1.5, 1.45, 1, 1, 1.0, 1.0])
    return master(x * k[:, None], 0.19)[: N(42)]


def pursuit(level):
    """Five stems, sixteen bars (32 s), same bars, same key: any of them can come or go at any time.
    Bars 8 and 16 thin out, so there is always air for the engine and the radio."""
    m, big, kicks = Mix(36), Mix(36), []; roots = [38, 38, 34, 36, 38, 41, 43, 33, 38, 38, 34, 41, 43, 36, 33, 33]
    for b, r in enumerate(roots):
        o, air = b * 2.0, b % 8 == 7; second = b >= 8
        if level == 1:      # suspense: pulse, muted pluck, a far horn asking the question
            for e in range(8): m.add(bass(r - 12, 0.2, 420 + 60 * (e % 4 == 0), 1.6), o + e * 0.25, 0.42 if e % 4 == 0 else 0.26)
            if not air:
                for e in range(16):
                    if (e * 5 + b) % 7 < 4: m.add(pluck(r + 24 + [0, 7, 12, 8][(e + b) % 4], 0.2, 1500), o + e * 0.125, 0.15, 0.5 * np.sin(e * 1.7))
            for q in (0, 1.25) if not air else (0,): m.add(kick(0.7), o + q, 0.55)
            if b in (4, 12): theme(big, lambda n, s: brass(n - 12, s + 0.2, 0.3, 0.12, 3), o, 0.5, 0.24)
        if level == 2:      # body: drums and a bigger bass
            for q in ((0, .5, 1, 1.5) if not air else (0,)): m.add(kick(), o + q, 0.8); kicks.append(o + q)
            for q in (0.5, 1.5) if not air else (): m.add(snare(), o + q, 0.42)
            for e in range(16 if not air else 4): m.add(hat(e % 8 == 6), o + e * 0.125, 0.12 if e % 2 == 0 else 0.07, 0.35 * (-1) ** e)
            for q, h in ((.75, 66), (1.75, 74)) if second and not air else ((1.75, 70),): m.add(drums(h, 0.9, 3), o + q, 0.36)
            for e in range(8): m.add(bass(r - 12 + (12 if e == 7 else 0), 0.22, 1300, 2.6), o + e * 0.25, 0.34)
        if level == 3:      # teeth: strings that never stop, a torn synth under them
            if not air: ost(m, 1, o, 0.34, lambda _b, r=r: r, 1.2, 16, 12 if second and b % 4 == 3 else 0, 0)
            else: ost(m, 1, o, 0.22, lambda _b, r=r: r, 0.8, 8, 0, 0)
            m.add(np.tanh(3.5 * sweep(saw(midi(r), 1.9, 5, 0.22), 1800, 300, 1.8, 0.7)) * shape(N(1.9), 0.02, 0.2), o, 0.09)
        if level == 4:      # brass, fast drums, the theme at a run
            for n in CH[r][:3]: big.add(brass(n - 12, 0.4, 1.1, 0.02, 4), o, 0.22); (None if air else big.add(brass(n - 12, 0.24, 1.0, 0.02, 4), o + 1.25, 0.18))
            if not air:
                for e in range(16): m.add(drums(58 + 4 * (e % 4), 0.6, 2), o + e * 0.125, 0.30 if e % 4 == 0 else (0.18 if e % 2 == 0 else 0.11))
            m.add(timp(r, 1.5), o, 0.55)
            if b in (0, 4, 8, 12): theme(big, lambda n, s: brass(n, s, 1.15, 0.03, 5), o, 0.5, 0.36, notes=THEME if b != 12 else [(62, 1.5), (69, .5), (70, 1), (72, .5), (73, 2.5)])
        if level == 5:      # everyone: choir, high strings, the theme in octaves, metal
            for n in CH[r]: big.add(choir(n + 12, 2.05, 0.1), o, 0.22); big.add(strings(n + 12, 2.05, 1.2, 9, 0.06, 0.12), o, 0.10)
            big.add(brass(r - 12, 1.8, 1.4, 0.02, 5), o, 0.32)
            if b % 4 == 0: m.add(boom(3, 36, 1.0), o, 0.55); big.add(metal(2.2, 146.8), o, 0.07)
            if b % 4 == 0 and b < 14: theme(big, lambda n, s: brass(n + 12, s, 1.25, 0.03, 6), o, 0.5, 0.34); theme(big, lambda n, s: strings(n + 24, s, 1.35, 11, 0.03, 0.1), o, 0.5, 0.24)
            if not air: ost(m, 1, o, 0.12, lambda _b, r=r: r, 1.4, 16, 12, 0)
    if kicks: m.x *= duck(len(m.x), kicks, 0.35, 0.14)
    x = m.x + (verb(big.x, HALL, 0.36)[: len(m.x)] if abs(big.x).max() > 0 else 0)
    return master(wrap(x, 32), {1: .085, 2: .10, 3: .075, 4: .095, 5: .09}[level], 0.8, sub={1: -4, 2: -4, 3: -8, 4: -8, 5: -8}[level], bite={1: 12, 2: 7, 3: 6, 4: 11, 5: 4}[level], pocket=-4, loop=True)


def title():
    """The signature. Hit at 0.000 exactly: sub, steel, chord; then the theme, and at last its answer."""
    m, big = Mix(16), Mix(16)
    m.add(boom(7, 29, 1.5), 0, 1.25); m.add(drums(44, 3.0, 11), 0, 1.3); big.add(metal(5, 146.8), 0, 0.42); big.add(metal(4, 98), 0.004, 0.22)
    t = t_(6); sub = np.sin(2 * np.pi * np.cumsum(30 + 34 * np.exp(-t / 0.18)) / SR) * np.exp(-t / 1.5); m.add(st(np.tanh(1.8 * sub)), 0, 0.75)
    for n in (26, 38, 45, 50, 57, 62): big.add(brass(n, 2.6, 1.35, 0.012, 6), 0, 0.26)
    for n in (62, 65, 69, 74): big.add(choir(n, 3.4, 0.05), 0, 0.22)
    seq = [(62, .62), (69, .24), (70, .44), (67, .24), (69, .62)]; o = 1.55
    for k, (n, s) in enumerate(seq):
        for u, g in ((0, .30), (12, .26)): big.add(brass(n + u, s + 0.12, 1.1, 0.025, 6), o, g)
        big.add(strings(n + 12, s + 0.15, 1.2, 11, 0.02, 0.12), o, 0.22); m.add(drums(60, 1.2, 4), o, 0.30 + 0.06 * k); o += s
    m.add(boom(5, 33, 1.0), o, 0.85); m.add(drums(48, 2.4, 9), o, 0.8); big.add(metal(4, 146.8), o, 0.16); m.add(timp(38, 3), o, 0.7)
    for n in (26, 38, 50, 57, 62, 66, 69, 74): big.add(brass(n, 3.6, 1.2, 0.03, 6), o, 0.17)      # D MAJOR: home, for one breath
    for n in (62, 66, 69, 74, 78, 81): big.add(choir(n, 4.6, 0.15), o, 0.17); big.add(strings(n, 4.8, 1.2, 11, 0.08, 1.6), o, 0.12)
    x = m.x * 0.75 + verb(big.x, CATH, 0.7)[: len(m.x)] * 0.75
    x[N(9):] *= np.linspace(1, 0, len(x) - N(9))[:, None] ** 2
    return master(x, 0.17, 0.95, sub=-2, bite=9)[: N(15)], o


def capture():
    """The theme losing: detuned, slowing, sinking under water."""
    m = Mix(24); o = 0.4
    for rep, (sl, g) in enumerate(((0.62, .34), (0.95, .26))):
        for n, b in THEME:
            s = b * sl; x = brass(n - 12, s + 0.5, 0.7 - 0.25 * rep, 0.08, 4)
            k = np.linspace(0, 1, len(x)); bend = np.cumsum(1 - (0.03 + 0.05 * rep) * k); idx = np.clip(bend, 0, len(x) - 1)
            x = np.stack([np.interp(idx, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1); m.add(np.tanh(2.2 * x), o, g); o += s
        o += 0.6
    for k in range(9): m.add(heart(), 0.2 + k * (0.95 + 0.09 * k), 0.42 - 0.03 * k)
    m.add(pad([26, 33, 38, 41], 18, 380), 0, 0.17); m.add(strings(50, 15, 0.3, 9, 2, 4), 1, 0.10); m.add(strings(51, 15, 0.25, 7, 5, 4), 1, 0.05)
    x = verb(m.x, CATH, 0.5)[: N(20)]; x = np.concatenate([x[: N(4)], sweep(x[N(4):], 5000, 260, 0.7)]); x[N(17):] *= np.linspace(1, 0, len(x) - N(17))[:, None]
    return master(x, 0.10, sub=-4, bite=5)


def garage():
    """Defeat, then a hand on a cold wrench. The theme, slowly, on felt; the strings only believe it late."""
    m, big = Mix(56), Mix(56); ch = [(38, 45, 53, 57), (34, 41, 53, 58), (41, 48, 53, 57), (36, 43, 52, 55), (38, 45, 53, 57), (34, 46, 53, 58), (31, 43, 50, 58), (33, 45, 52, 57), (34, 41, 53, 62), (36, 43, 55, 64), (41, 48, 57, 65), (41, 48, 57, 65)]
    for b, c in enumerate(ch):
        o = b * 4.0; swell = min(1, max(0, (b - 2) / 7))
        m.add(piano(c[0], 6, 1.4), o, 0.34)
        for i, n in enumerate((c[1], c[2], c[3], c[2])): m.add(piano(n, 4.5, 1.5), o + 1 + i * 0.75, 0.13 + 0.02 * swell)
        for n in c[1:]: big.add(strings(n, 5.0, 0.35 + 0.4 * swell, 11, 1.5, 1.4), o - 0.2, 0.05 + 0.075 * swell, (n % 3 - 1) * 0.4)
    slow = [(62, 1.5), (69, .5), (70, 1), (67, .5), (69, 3)]
    theme(m, lambda n, s: piano(n + 12, max(s, 1) + 3.5, 0.9), 8.0, 1.12, 0.30, notes=slow)
    theme(m, lambda n, s: piano(n + 12, max(s, 1) + 3.5, 0.8), 24.0, 1.12, 0.32, notes=slow); theme(big, lambda n, s: strings(n, s + 0.5, 0.7, 11, 0.25, 0.5), 24.0, 1.12, 0.13, notes=slow)
    up = [(62, 1.5), (69, .5), (70, 1), (72, .5), (74, 1.5), (72, .5), (69, 3)]                    # hope: the line goes up instead
    theme(big, lambda n, s: strings(n + 12, s + 0.6, 0.9, 13, 0.22, 0.6), 32.0, 1.0, 0.16, notes=up); theme(m, lambda n, s: piano(n + 12, max(s, 1) + 3.5, 0.6), 32.0, 1.0, 0.30, notes=up)
    x = m.x * 0.85 + verb(big.x + m.x * 0.35, CATH, 0.5)[: len(m.x)] * 0.8
    air = filt(noise(len(x)), "band", [180, 900])[:, None] * 0.0022; return master(wrap(x + air, 48), 0.09, sub=-3, bite=2, loop=True)


if __name__ == "__main__":
    out, what = sys.argv[1], sys.argv[2]; os.makedirs(out, exist_ok=True)
    if what.startswith("pursuit"): save(out, what, pursuit(int(what[-1])))
    elif what == "title": x, at = title(); save(out, "title", x); print("answer lands at %.3f" % at)
    else: save(out, what, globals()[what]())
