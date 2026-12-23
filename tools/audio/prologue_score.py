"""The prologue's music and effects, synthesised from nothing: no samples, no recordings.
120 BPM, D minor. A bar is 2 s, so film cuts land on whole and half seconds.
  python prologue_score.py OUT [opening|pursuit|garage|sfx]"""
import sys, os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
SR = 44100
rng = np.random.default_rng(7)
N = lambda s: int(round(s * SR))
t_ = lambda s: np.arange(N(s)) / SR
midi = lambda m: 440 * 2 ** ((m - 69) / 12)


def filt(x, kind, hz, order=2):
    return sosfilt(butter(order, np.clip(np.asarray(hz) / (SR / 2), 1e-4, 0.99), kind, output="sos"), x, axis=0)


def sweep(x, start, end, q=0.8, curve=1.0):
    """State-variable low-pass whose cutoff glides; in blocks, good enough for risers and basses."""
    out, z, B = np.zeros_like(x), np.zeros((2,) + x.shape[1:]), 256
    for i in range(0, len(x), B):
        k = (i / max(len(x), 1)) ** curve
        w = 2 * np.pi * start * (end / start) ** k / SR
        a = np.sin(w) / (2 * q); c = np.cos(w); a0 = 1 + a
        b = np.array([(1 - c) / 2, 1 - c, (1 - c) / 2]) / a0
        out[i:i + B], z = lfilter(b, [1, -2 * c / a0, (1 - a) / a0], x[i:i + B], axis=0, zi=z)
    return out


def saw(f, s, voices=5, spread=0.10):
    t = t_(s); out = np.zeros((len(t), 2))
    for v in range(voices):
        d = 0 if voices == 1 else (v / (voices - 1) * 2 - 1)
        ph = (f * 2 ** (d * spread / 12) * t + rng.random()) % 1
        w = 2 * ph - 1
        out[:, 0] += w * np.sqrt(0.5 - 0.4 * d); out[:, 1] += w * np.sqrt(0.5 + 0.4 * d)
    return out / voices ** 0.5


def env(n, a, d, s=0.0, r=0.02):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1) * (s + (1 - s) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-4)))
    return (e * np.minimum(1, (n - np.arange(n)) / max(N(r), 1)))[:, None]


def st(x):
    return np.repeat(x[:, None], 2, 1) if x.ndim == 1 else x


def ir(s, dark=3500, seed=3):
    r = np.random.default_rng(seed); n = N(s); x = r.standard_normal((n, 2)) * np.exp(-6.2 * np.arange(n) / n)[:, None]
    x = filt(filt(x, "low", dark), "high", 160); x[: N(0.012)] = 0
    return x / np.sqrt((x ** 2).sum(0))


HALL, ROOM = ir(3.2, 3000), ir(0.9, 5200, 4)


def verb(x, h=HALL, wet=0.3):
    y = np.stack([fftconvolve(x[:, c], h[:, c]) for c in (0, 1)], 1)
    out = y * wet; out[: len(x)] += x
    return out


class Mix:
    def __init__(self, s):
        self.x = np.zeros((N(s), 2))

    def add(self, y, at, g=1.0, pan=0.0):
        y = st(y); i = N(at); k = 0
        if i < 0: k, i = -i, 0
        n = min(len(y) - k, len(self.x) - i)
        if n > 0:
            self.x[i:i + n] += y[k:k + n] * g * np.array([np.sqrt(1 - pan), np.sqrt(1 + pan)])


def kick(p=1.0):
    t = t_(0.5); f = 46 + 130 * np.exp(-t / 0.028)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.17) + 0.25 * filt(rng.standard_normal(len(t)), "high", 2500) * np.exp(-t / 0.004)
    return np.tanh(x * 2.2 * p)


def taiko(hz=62, s=1.4):
    t = t_(s); f = hz * (1 + 0.9 * np.exp(-t / 0.03))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.36) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 1.59) / SR) * np.exp(-t / 0.13)
    x += 0.7 * filt(rng.standard_normal(len(t)), "band", [180, 1400]) * np.exp(-t / 0.035)
    return verb(st(np.tanh(1.6 * x)), ROOM, 0.35)


def snare():
    t = t_(0.45)
    x = 0.6 * np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.07) + filt(rng.standard_normal(len(t)), "high", 1400) * np.exp(-t / 0.11)
    return verb(st(np.tanh(1.5 * x)), ROOM, 0.3)


def hat(open_=False):
    t = t_(0.22 if open_ else 0.06)
    return filt(rng.standard_normal(len(t)), "high", 7500, 4) * np.exp(-t / (0.07 if open_ else 0.016)) * 0.5


def boom(s=5.0, hz=34, dirt=1.0):
    """The big one: sub drop, body, torn air, a long tail."""
    t = t_(s); f = hz * (1 + 2.6 * np.exp(-t / 0.055))
    sub = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (s * 0.24))
    body = np.tanh(3 * dirt * np.sin(2 * np.pi * np.cumsum(f * 2) / SR)) * np.exp(-t / 0.28) * 0.35
    air = filt(rng.standard_normal((len(t), 2)), "band", [120, 3200]) * (np.exp(-t / 0.05) + 0.16 * np.exp(-t / 0.7))[:, None]
    return verb(np.tanh(st(sub + body) * 1.3 + 0.8 * air), HALL, 0.5)


def braam(m=26, s=2.6, bright=1500):
    x = saw(midi(m), s, 7, 0.16) + 0.7 * saw(midi(m + 12), s, 5, 0.2) + 0.35 * saw(midi(m + 7), s, 5, 0.2)
    x = np.tanh(2.2 * sweep(x, bright, 180, 1.1, 0.5)) * env(len(x), 0.025, s * 0.5, 0.15, 0.4)
    return verb(x, HALL, 0.4)


def riser(s, lo=300, hi=9000):
    n = N(s); k = np.arange(n) / n
    x = sweep(rng.standard_normal((n, 2)), lo, hi, 2.2, 1.3) * (k ** 2.2)[:, None]
    f = midi(50) * 2 ** (k * 1.5); tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * k ** 3 * 0.35
    return x + st(tone)


def whoosh(s=0.9, peak=0.45, lo=250, hi=3800, pan=(-0.7, 0.7)):
    n = N(s); k = np.arange(n) / n; e = np.where(k < peak, (k / peak) ** 2.4, np.exp(-(k - peak) / 0.16))
    mid = lo * (hi / lo) ** np.exp(-((k - peak) / 0.22) ** 2)
    x = rng.standard_normal(n); a = sweep(x[: N(s * peak)], lo, hi, 1.4); b = sweep(x[N(s * peak):], hi, lo * 1.3, 1.4)
    x = np.concatenate([a, b])[:n] * e; p = np.interp(k, [0, peak - 0.08, peak + 0.08, 1], [pan[0], pan[0] * 0.5, pan[1] * 0.5, pan[1]])
    return np.stack([x * np.sqrt(1 - p), x * np.sqrt(1 + p)], 1)


def heart(g=1.0):
    m = Mix(1.0)
    for at, a in ((0, 1.0), (0.27, 0.7)):
        t = t_(0.4); f = 44 + 34 * np.exp(-t / 0.03)
        m.add(np.tanh(2.4 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.10)), at, a * g)
    return verb(m.x, ROOM, 0.2)


def pad(notes, s, bright=700):
    x = sum(saw(midi(n), s, 5, 0.14) for n in notes)
    return verb(sweep(x, bright * 0.5, bright, 0.7) * env(len(x), s * 0.3, s, 0.8, s * 0.3), HALL, 0.6)


def bass(m, s, bright=900, drive=2.4):
    x = saw(midi(m), s, 3, 0.09); sub = np.sin(2 * np.pi * midi(m) * t_(s))
    x = np.tanh(drive * sweep(x, bright, 170, 1.3, 0.6)) * 0.7 + st(sub) * 0.7
    return x * env(len(x), 0.004, s * 0.8, 0.35, 0.02)


def pluck(m, s=0.24, bright=3600):
    x = sweep(saw(midi(m), s, 5, 0.13), bright, 350, 1.6, 0.5)
    return x * env(len(x), 0.002, 0.09, 0, 0.03)


def duck(n, kicks, depth=0.72, back=0.22):
    g = np.ones(n)
    for k in kicks:
        i = N(k); m = min(N(back), n - i)
        if m > 0: g[i:i + m] = np.minimum(g[i:i + m], 1 - depth * (1 - np.arange(m) / N(back)) ** 1.5)
    return g[:, None]


ROOTS = [26, 26, 22, 24]            # D D Bb C
ARP = [62, 65, 69, 74, 69, 65, 72, 69]


def groove(bars, power, roots=ROOTS, start=0):
    """The chase: kick, broken snares, sixteenth hats, driving bass, arpeggio. power 0..1"""
    s = bars * 2.0; drums, tone = Mix(s + 2), Mix(s + 2); K, S = kick(), snare(); kicks = []
    for b in range(bars):
        o = b * 2.0; root = roots[(b + start) % len(roots)]
        for q in ((0, .5, 1, 1.5) if power > 0.5 else (0, .75, 1.25)):
            drums.add(K, o + q, 0.95); kicks.append(o + q)
        for q in (0.5, 1.5): drums.add(S, o + q, 0.42 + 0.25 * power)
        if b % 2: drums.add(S, o + 1.875, 0.25)
        for h in range(16): drums.add(hat(h % 8 == 6), o + h * 0.125, (0.10 + 0.16 * power) * (1 if h % 2 == 0 else 0.55), 0.3 * (-1) ** h)
        for e in range(8 if power < 0.5 else 16):
            d = 2.0 / (8 if power < 0.5 else 16); up = 12 if e % 8 == 7 else 0
            tone.add(bass(root + up, d * 0.92, 500 + 1500 * power, 1.8 + 1.4 * power), o + e * d, 0.36)
        if power > 0.35:
            for e in range(16): tone.add(pluck(ARP[(e + b) % 8] + (root - 26) % 12 * 0 + (12 if power > 0.8 and e % 4 == 3 else 0), 0.24, 1500 + 3500 * power), o + e * 0.125, 0.11 * power, 0.5 * np.sin(e))
        if b % 4 == 0: tone.add(braam(root + 12 if root < 24 else root, 2.4, 900 + 1300 * power), o, 0.22 * power)
        if b % 4 == 3:
            for q in range(4): drums.add(taiko(70 + 8 * q, 0.9), o + 1.5 + q * 0.125, 0.35 * power)
    tone.x *= duck(len(tone.x), kicks)
    return drums.x, tone.x


def wrap(x, s):
    """Fold the tail back on the start: a perfect loop."""
    n = N(s); y = x[:n].copy(); tail = x[n:]; y[: len(tail)] += tail[:n]
    return y


def master(x, level=0.17, ceiling=0.92):
    x = filt(x, "high", 24); r = np.sqrt((x ** 2).mean()) + 1e-9
    x = np.tanh(x * level / r * 1.05) / 1.0
    return x * min(1, ceiling / abs(x).max())


def save(out, name, x):
    p = os.path.join(out, name + ".wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("%-18s %6.2f s  rms %.3f peak %.2f" % (name, len(x) / SR, np.sqrt((x ** 2).mean()), abs(x).max()))


def opening():
    """0 dark, 5.5 flyby, 10 the beast, 17 the gap, 20 time stops, 24 DROP, 36 nitro, 40 handed over."""
    m = Mix(46)
    m.add(pad([38, 45, 50], 11, 420), 0.4, 0.10)                         # night air
    for k, at in enumerate((1.6, 3.6)): m.add(boom(3, 30, 0.4), at, 0.10 + 0.05 * k)
    m.add(riser(2.6, 200, 5200), 2.9, 0.20); m.add(boom(4, 36), 5.5, 0.62); m.add(braam(26, 3), 5.5, 0.36)
    for i in range(18): m.add(taiko(58 + (i % 3) * 7, 1.0), 6 + i * 0.25 if i < 6 else 7.5 + (i - 6) * 0.25, 0.10 + 0.016 * i)
    m.add(pad([38, 41, 45, 50], 5, 900), 6.5, 0.12); m.add(riser(1.8), 8.2, 0.22)
    d, t = groove(3, 0.42); m.add(d, 10, 0.62); m.add(t, 10, 0.62)       # the beast
    m.add(boom(3, 40, 0.8), 10, 0.40)
    for at in (12, 14, 15.5): m.add(braam(26 if at < 14 else 22, 1.6, 2200), at, 0.24)
    d, t = groove(2, 0.62, start=2); m.add(d, 16, 0.66); m.add(t, 16, 0.66)
    m.add(riser(3.4, 300, 11000), 16.6, 0.34)
    for i in range(12): m.add(snare(), 18.5 + i * 0.125, 0.10 + 0.03 * i)
    # Time stops at 20: everything goes but a heart and a held note.
    cut = Mix(46); cut.x[:] = 1; i0, i1 = N(20.0), N(20.18); m.x[i1:N(24)] = 0; m.x[i0:i1] *= np.linspace(1, 0, i1 - i0)[:, None]
    m.add(whoosh(1.4, 0.2, 90, 1500, (0, 0)), 19.85, 0.5)
    hold = saw(midi(74), 4.0, 7, 0.3) * 0.5 + saw(midi(81), 4.0, 5, 0.3) * 0.25
    m.add(verb(filt(hold, "band", [900, 3600]) * env(len(hold), 2.6, 9, 1, 0.05), HALL, 0.8)[: N(4)], 20, 0.05)
    for k, at in enumerate((20.35, 21.25, 22.1, 22.9, 23.5)): m.add(heart(), at, 0.62 + 0.05 * k)
    m.add(riser(1.2, 500, 12000), 22.8, 0.30)
    m.add(boom(5, 33, 1.3), 24, 1.0); m.add(braam(26, 3.2, 3200), 24, 0.55)
    d, t = groove(6, 1.0); m.add(d, 24, 0.86); m.add(t, 24, 0.92)
    for b in (26, 28, 30, 32, 34): m.add(braam(ROOTS[int((b - 24) / 2) % 4] + 12, 1.7, 2600), b, 0.22)
    m.add(riser(1.9, 400, 12000), 34.1, 0.36); m.add(boom(4, 38, 1.1), 36, 0.8)
    d, t = groove(2, 1.0, start=2); m.add(d, 36, 0.8); m.add(t, 36, 0.86)
    n = N(40); f = np.ones(len(m.x)); f[n:n + N(1.2)] = np.linspace(1, 0, N(1.2)) ** 2; f[n + N(1.2):] = 0
    return master(m.x * f[:, None], 0.19)[: N(41.5)]


def pursuit():
    out = {}
    for name, p in (("pursuit_low", 0.4), ("pursuit_high", 1.0)):
        d, t = groove(8, p); out[name] = master(wrap(d * 0.8 + t * 0.9, 16), 0.15 + 0.03 * p)
    x = Mix(18)
    for b in range(8): x.add(pad([38, 45, 50, 53] if b % 4 < 2 else [34, 41, 46, 50], 2.6, 520), b * 2, 0.16)
    for b in range(16): x.add(heart(), b * 1.0, 0.34)
    out["pursuit_tension"] = master(wrap(x.x, 16), 0.09)
    return out


def garage():
    """After the loss: a slow piano-like figure over warm air, hope arriving late."""
    def key(m, s=4.5):
        t = t_(s); x = sum(a * np.sin(2 * np.pi * midi(m) * h * (1 + 0.0004 * h * h) * t) * np.exp(-t * (0.6 + 0.55 * h)) for h, a in ((1, 1), (2, .42), (3, .2), (4, .1), (5, .05)))
        return st(x * np.minimum(t / 0.006, 1))
    m = Mix(36); ch = [([38, 50, 57, 62], [65, 69]), ([34, 46, 53, 58], [62, 65]), ([41, 48, 57, 60], [65, 72]), ([36, 48, 55, 60], [64, 67])]
    for b in range(8):
        lo, hi = ch[b % 4]; o = b * 4.0
        m.add(pad(lo[1:], 5.2, 480 + 50 * b), o, 0.10)
        m.add(key(lo[0] + 12, 5), o, 0.30, -0.2)
        for i, n in enumerate([lo[1] + 12, lo[2] + 12, hi[0], hi[1]] if b % 2 == 0 else [lo[2] + 12, hi[0], hi[1] + (12 if b == 7 else 0), hi[0]]):
            m.add(key(n), o + 0.5 + i * 0.75, 0.20 + 0.012 * b, 0.25 * (i / 3 - 0.3))
    return master(wrap(verb(m.x, HALL, 0.35), 32), 0.085)


def sfx():
    n = {}
    n["whoosh_fast"] = whoosh(0.8); n["whoosh_big"] = whoosh(1.5, 0.5, 120, 2600, (-0.8, 0.8)); n["whoosh_soft"] = whoosh(1.0, 0.4, 160, 1400, (0.3, -0.3)) * 0.6
    n["title"] = np.concatenate([boom(6, 31, 1.4) + 0, np.zeros((1, 2))]); b = braam(26, 4.5, 2600); n["title"][: len(b)] += 0.6 * b[: len(n["title"])]
    n["impact"] = boom(2.6, 40, 1.0); n["tag"] = boom(3, 48, 0.4) * 0.6
    x = riser(0.55, 4000, 300)[::-1]; n["freeze"] = verb(np.concatenate([x * 0.6, np.zeros((N(0.6), 2))]) + np.concatenate([boom(1.1, 52, 0.5)[: N(1.15)]]), ROOM, 0.2)
    n["resume"] = np.concatenate([riser(0.22, 800, 9000), boom(1.0, 60, 0.7)[: N(1.0)]])
    x = whoosh(0.7, 0.75, 300, 6000, (0.6, -0.6)); w = 1 + 0.5 * np.sin(2 * np.pi * 21 * t_(0.7)); n["rewind"] = x * w[: len(x), None]
    t = t_(0.5); n["good"] = verb(sum(st(np.sin(2 * np.pi * midi(m) * t) * np.exp(-t / 0.12)) * g for m, g in ((74, .4), (81, .4), (86, .3))), ROOM, 0.4)
    n["heart"] = heart()
    # Radio: key-up chirp, bed of static, key-off tail.
    t = t_(0.13); n["radio_on"] = st(filt(rng.standard_normal(len(t)), "band", [700, 3200]) * 0.6 + 0.3 * np.sign(np.sin(2 * np.pi * 1180 * t)) * (t < 0.045))
    s = filt(rng.standard_normal(N(4)), "band", [500, 2900]); n["radio_bed"] = st(s * (0.55 + 0.45 * np.abs(filt(rng.standard_normal(N(4)), "low", 7)) / 0.02).clip(0, 1.4)) * 0.4
    t = t_(0.22); n["radio_off"] = st(filt(rng.standard_normal(len(t)), "band", [500, 3400]) * np.exp(-t / 0.07) + 0.25 * np.sin(2 * np.pi * 900 * t) * (t < 0.05))
    # Helicopter: blade slaps over a turbine.
    s = 4.0; t = t_(s); r = 11.0; ph = (t * r) % 1; slap = np.exp(-ph / 0.10) * np.sin(2 * np.pi * 58 * t) + 0.5 * np.exp(-ph / 0.05) * filt(rng.standard_normal(len(t)), "band", [90, 900])
    n["heli"] = st(np.tanh(1.8 * slap) + 0.08 * np.sin(2 * np.pi * 1210 * t)) * 0.8
    # Wind past the lens, and a city far below.
    x = filt(rng.standard_normal((N(6), 2)), "band", [140, 1500]); a = 1 + 0.35 * np.sin(2 * np.pi * t_(6) / 3)[:, None]; n["wind"] = x * a
    x = filt(rng.standard_normal((N(8), 2)), "band", [60, 420]) * 1.2; hum = st(0.06 * np.sin(2 * np.pi * 110 * t_(8))); n["city"] = x + hum
    # Garage: the door, a breaker, tubes catching.
    s = 3.4; t = t_(s); rattle = filt(rng.standard_normal(len(t)), "band", [300, 3400]) * (0.4 + 0.6 * (((t * 13) % 1) < 0.25)); motor = 0.4 * np.sign(np.sin(2 * np.pi * 57 * t)) ; e = np.minimum(1, np.minimum(t / 0.15, (s - t) / 0.2))
    n["door"] = verb(st((0.5 * rattle + filt(motor, "low", 500)) * e), HALL, 0.35); i = N(s - 0.1); k = taiko(48, 1.0); n["door"][i:i + len(k)] += 0.8 * k[: len(n["door"]) - i]
    t = t_(0.5); n["switch"] = verb(st(np.tanh(4 * np.sin(2 * np.pi * 74 * t) * np.exp(-t / 0.04)) + filt(rng.standard_normal(len(t)), "high", 1800) * np.exp(-t / 0.006) + 0.12 * np.sign(np.sin(2 * np.pi * 120 * t)) * np.exp(-t / 0.2)), HALL, 0.45)
    t = t_(2.4); f = 38 * np.exp(-t / 1.0) + 3; ph = np.cumsum(f) / SR; n["die"] = verb(st(np.tanh(3 * np.exp(-((ph * 3) % 1) / 0.25) * np.sin(2 * np.pi * 70 * t)) * np.exp(-np.maximum(t - 1.2, 0) / 0.35) + 0.2 * filt(rng.standard_normal(len(t)), "band", [200, 1800]) * np.exp(-t / 0.7)), ROOM, 0.3)
    LOOPS = {"radio_bed", "heli", "wind", "city"}; gap = N(0.25); parts, table, at = [], {}, 0
    for k, x in n.items():
        if k in LOOPS:
            c = N(0.35); y = x[:-c].copy(); r = np.linspace(0, 1, c)[:, None]; y[:c] = x[:c] * np.sqrt(r) + x[-c:] * np.sqrt(1 - r); x = y
        else:
            q = min(N(0.03), len(x)); x = x.copy(); x[-q:] *= np.linspace(1, 0, q)[:, None]
        x = x / abs(x).max() * (0.5 if k in LOOPS else 0.92); table[k] = (at / SR, (at + len(x)) / SR); parts += [x, np.zeros((gap, 2))]; at += len(x) + gap
    return np.concatenate(parts), table


if __name__ == "__main__":
    out = sys.argv[1]; what = sys.argv[2] if len(sys.argv) > 2 else "all"; os.makedirs(out, exist_ok=True)
    if what in ("all", "opening"): save(out, "opening", opening())
    if what in ("all", "pursuit"):
        for k, x in pursuit().items(): save(out, k, x)
    if what in ("all", "garage"): save(out, "garage", garage())
    if what in ("all", "sfx"):
        x, table = sfx(); save(out, "sfx", x)
        open(os.path.join(out, "sfx_regions.txt"), "w").write("\n".join("%s = { %.3f, %.3f }," % (k, a, b) for k, (a, b) in table.items()))
