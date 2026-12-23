"""Engine sounds built from how the engine works, not from recordings.

Every cylinder fires at its own crank angle into its own exhaust bank; each bank is a pipe with a
reflection from its open end, a muffler and flow noise. Loops are a whole number of engine cycles
and filtered in the round, so they loop without a click and are exactly in tune with their rpm.

  python synth_engine.py V6TT out_dir      -> idle, on_<rpm>, off_<rpm>, pop_<n>, bang_<n> .wav
A new engine = one entry in ENGINES. Nothing here comes from another game or a recording.
"""
import sys, os, wave
import numpy as np

SR = 44100
# fire: (crank degree, bank) over one 720 degree cycle. pipe: metres of exhaust per bank (unequal
# lengths = more growl). muffler: Hz where it starts to close. bass / rasp / noise: character.
def even(n, banks):
    return [(720 / n * i, banks[i % len(banks)]) for i in range(n)]
ENGINES = {
    "I4T": dict(fire=even(4, [0]), pipe=[3.1], muffler=700, bass=1.0, rasp=0.35, noise=0.30, idle=800, red=6800, turbo=1),
    "I5T": dict(fire=even(5, [0]), pipe=[3.0], muffler=950, bass=0.9, rasp=0.55, noise=0.28, idle=750, red=7000, turbo=1),
    "I6T": dict(fire=even(6, [0]), pipe=[3.0], muffler=900, bass=0.9, rasp=0.40, noise=0.25, idle=700, red=7200, turbo=1),
    "V6TT": dict(fire=even(6, [0, 1]), pipe=[2.9, 3.35], muffler=780, bass=1.1, rasp=0.45, noise=0.28, idle=700, red=7000, turbo=1),
    # Cross-plane V8: even firing overall, uneven in each bank. That is the burble.
    "V8": dict(fire=[(90 * i, b) for i, b in enumerate([0, 1, 1, 0, 1, 0, 0, 1])], pipe=[3.0, 3.2], muffler=800, bass=1.25, rasp=0.40, noise=0.22, idle=650, red=7500, turbo=0),
    "V10": dict(fire=even(10, [0, 1]), pipe=[2.2, 2.3], muffler=1500, bass=0.7, rasp=0.7, noise=0.2, idle=900, red=8700, turbo=0),
    "V12": dict(fire=even(12, [0, 1]), pipe=[2.3, 2.35], muffler=1700, bass=0.7, rasp=0.6, noise=0.18, idle=900, red=8900, turbo=0),
}
SOUND = 480.0  # m/s in hot exhaust gas


def ring(x, h):
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def pipe(f, metres, back, damp):
    """Open pipe: what comes back from the end is upside down and duller."""
    tau = 2 * metres / SOUND
    r = back / (1 + (f / damp) ** 2) ** 0.5
    return (1 - 0.35 * back) / (1 + r * np.exp(-2j * np.pi * f * tau))


def low(f, hz, order=2):
    return 1 / (1 + (f / hz) ** (2 * order)) ** 0.5


def high(f, hz, order=2):
    return 1 / (1 + (hz / np.maximum(f, 1e-6)) ** (2 * order)) ** 0.5


def bell(f, hz, width, gain):
    return 1 + gain * np.exp(-0.5 * (np.log2(np.maximum(f, 1) / hz) / width) ** 2)


def loop(e, rpm, load, seconds=3.0, seed=1):
    """One steady loop at `rpm`; load 1 = full throttle, 0 = coasting."""
    rng = np.random.default_rng(seed + int(rpm))
    cycles = max(int(round(seconds * rpm / 120)), 8)
    per = SR * 120.0 / rpm
    n = int(round(cycles * per))
    per = n / cycles
    t = np.arange(n)
    share = rpm / e["red"]
    banks = len(e["pipe"])
    press = np.zeros((banks, n))
    flow = np.zeros((banks, n))
    own = {d: 1 + 0.10 * rng.standard_normal() for d, _ in e["fire"]}  # no two cylinders are alike
    span = int(min(per * 0.42, SR * 0.05))
    s = np.arange(span) / SR
    deg = 120.0 / rpm / 720.0  # seconds per crank degree
    for c in range(cycles):
        for d, b in e["fire"]:
            rough = (0.06 if load > 0.5 else 0.20) * (1.6 if share < 0.16 else 1)
            a = own[d] * (1 + rough * rng.standard_normal())
            if load < 0.5 and rng.random() < 0.07:
                a *= 0.25  # a weak fire on the overrun: the gurgle
            rise = 9 * deg * (1.0 if load > 0.5 else 1.7) + 0.00012
            fall = 38 * deg + 0.0011
            p = (1 - np.exp(-s / rise)) * np.exp(-s / fall)
            p -= 0.32 * np.exp(-((s - 118 * deg) / (34 * deg)) ** 2)  # the piston pushes the rest out
            at = (c + d / 720.0) * per + rng.normal(0, 0.0012) * per * (1 if load > 0.5 else 2)
            i0 = int(np.floor(at))
            frac = at - i0
            p = np.interp(np.arange(span) - frac, np.arange(span), p, left=0)
            idx = (i0 + np.arange(span)) % n
            press[b, idx] += a * p
            flow[b, idx] += abs(a) * np.exp(-s / (55 * deg + 0.001))
    f = np.fft.rfftfreq(n, 1 / SR)
    out = np.zeros(n)
    for b in range(banks):
        x = press[b] - press[b].mean()
        x = np.tanh(x * (0.9 + 1.5 * load * share)) # loud pulses steepen on their way down the pipe
        hiss = ring(rng.standard_normal(n), high(f, 180) * low(f, 2600)) * flow[b]
        hiss /= hiss.std() + 1e-9
        x = x / (x.std() + 1e-9) + e["noise"] * (0.35 + 0.65 * load) * (0.5 + 0.7 * share) * hiss
        h = pipe(f, e["pipe"][b], 0.55, 900) * pipe(f, 0.75, 0.30, 2200)
        shut = e["muffler"] * (0.55 + 0.45 * load) * (0.75 + 0.9 * share)
        body = low(f, shut, 1) + e["rasp"] * load * share * high(f, 900, 1) * low(f, 4200, 2) * 0.55
        out += ring(x, h * body)
    # Bass that stays: a wide lift around the firing note and the car's own boom at 60-110 Hz.
    note = rpm / 120 * len(e["fire"])
    out = ring(out, high(f, 28, 2) * bell(f, 85, 0.75, 0.9 * e["bass"]) * bell(f, min(note, 260), 0.5, 0.7 * e["bass"]))
    out /= out.std() + 1e-9
    out = np.tanh(out * 0.55) / 0.55
    level = (0.13 + 0.05 * share) * (1.0 if load > 0.5 else 0.60 + 0.15 * share)
    return out / out.std() * level


def pop(e, seed, big=False):
    """One exhaust crack: a pressure thump, a sharp tear of gas, the pipe ringing after it."""
    rng = np.random.default_rng(900 + seed)
    n = int(SR * (0.42 if big else 0.26))
    s = np.arange(n) / SR
    boom = rng.uniform(70, 95) if big else rng.uniform(110, 170)
    thump = np.sin(2 * np.pi * boom * (s + 0.004 * (1 - np.exp(-s / 0.02)))) * np.exp(-s / (0.055 if big else 0.024))
    tear = rng.standard_normal(n) * (np.exp(-s / rng.uniform(0.004, 0.008)) + 0.30 * np.exp(-s / (0.045 if big else 0.018)))
    f = np.fft.rfftfreq(2 * n, 1 / SR)
    x = np.zeros(2 * n)
    x[:n] = (1.15 if big else 0.75) * thump + 0.62 * tear
    x = np.tanh(1.8 * x)
    m = e["pipe"][seed % len(e["pipe"])]
    x = ring(x, pipe(f, m, 0.5, 1100) * high(f, 45, 1) * low(f, 5200 if not big else 3800, 1))[:n]
    x *= np.minimum(1, (n - np.arange(n)) / (0.05 * SR))
    return x / abs(x).max() * (0.95 if big else 0.8)


def points(e):
    lo, hi = e["idle"] * 1.75, e["red"]
    k = 7
    return [int(round(lo * (hi / lo) ** (i / (k - 1)) / 50) * 50) for i in range(k)]


def save(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def pack(name):
    e = ENGINES[name]
    out = {"idle": loop(e, e["idle"], 0.55, 4.0)}
    for r in points(e):
        out["on_%d" % r] = loop(e, r, 1.0)
        out["off_%d" % r] = loop(e, r, 0.0)
    for i in range(6):
        out["pop_%d" % i] = pop(e, i)
    for i in range(3):
        out["bang_%d" % i] = pop(e, 20 + i, True)
    return out


if __name__ == "__main__":
    name, where = sys.argv[1], sys.argv[2]
    os.makedirs(where, exist_ok=True)
    for k, x in pack(name).items():
        save(os.path.join(where, k + ".wav"), x)
    print(name, points(ENGINES[name]))
