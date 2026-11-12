"""Score ElevenLabs engine takes and build game-ready stock engine files (runs in Blender's Python).

Input:  a folder of <CarId>_<Clip>_<n>.mp3 (Clip = ColdStart | Rev | Pass | Cruise).
Output: <out>/<CarId>_Idle.wav, _Cruise.wav (seamless loops), _Start.wav (one-shot) and
        picks.txt (which take won each clip, with the scores).

Scoring is measurable proxies for what a listener hears (I can't listen):
  every clip  - clipping, dead silence
  Cruise      - steady loudness + steady brightness (pitch proxy), clean loop seam
  Rev         - brightness rises then falls (one rev up and back)
  ColdStart   - a louder start flare, then a steady idle tail
  Pass        - brightness keeps climbing between shifts (wide range)

Run: blender --background --factory-startup --python tools/audio/pick_engine_takes.py -- <in> <out>
"""

import glob
import os
import sys

import aud
import numpy as np

FRAME = 0.05  # analysis frame, seconds
TARGET_RMS = 0.12  # about -18 dBFS
PEAK_LIMIT = 0.89


def load(path):
    snd = aud.Sound(path)
    rate = int(snd.specs[0])
    data = np.asarray(snd.data(), dtype=np.float32)
    mono = data.mean(axis=1) if data.ndim == 2 else data
    return mono, rate


def frames(x, rate):
    n = int(FRAME * rate)
    count = len(x) // n
    rms, cent = [], []
    freqs = np.fft.rfftfreq(n, 1 / rate)
    win = np.hanning(n)
    for i in range(count):
        seg = x[i * n : (i + 1) * n]
        rms.append(float(np.sqrt(np.mean(seg**2))))
        mag = np.abs(np.fft.rfft(seg * win))
        cent.append(float((freqs * mag).sum() / (mag.sum() + 1e-9)))
    return np.array(rms), np.array(cent)


def base_penalty(x, rms):
    clip = float(np.mean(np.abs(x) > 0.99))
    silent = float(np.mean(rms < 0.01 * (rms.max() + 1e-9)))
    return 20 * clip + 2 * silent


def score(kind, x, rate):
    rms, cent = frames(x, rate)
    pen = base_penalty(x, rms)
    loud = rms > 0.05 * rms.max()
    c = cent[loud] if loud.any() else cent
    if kind == "Cruise":
        steady = np.std(rms) / (np.mean(rms) + 1e-9) + np.std(c) / (np.mean(c) + 1e-9)
        k = max(2, len(rms) // 10)
        seam = abs(rms[:k].mean() - rms[-k:].mean()) / (rms.mean() + 1e-9)
        seam += abs(cent[:k].mean() - cent[-k:].mean()) / (cent.mean() + 1e-9)
        return -(steady + seam) - pen
    if kind == "Rev":
        best = -1.0
        t = np.linspace(0, 1, len(cent))
        z = (cent - cent.mean()) / (cent.std() + 1e-9)
        for peak in np.linspace(0.3, 0.7, 9):
            tri = np.where(t < peak, t / peak, (1 - t) / (1 - peak))
            tri = (tri - tri.mean()) / (tri.std() + 1e-9)
            best = max(best, float(np.mean(z * tri)))
        return best - pen
    if kind == "ColdStart":
        tail = rms[-int(2 / FRAME) :]
        head = rms[: int(2 / FRAME)]
        flare = min(head.max() / (tail.mean() + 1e-9), 4) / 4
        steady = np.std(tail) / (tail.mean() + 1e-9)
        return flare - steady - pen
    if kind == "Pass":
        span = (np.percentile(c, 90) - np.percentile(c, 10)) / (np.mean(c) + 1e-9)
        return span - pen
    return -pen


def level(x):
    r = np.sqrt(np.mean(x**2)) + 1e-9
    y = x * (TARGET_RMS / r)
    peak = np.abs(y).max()
    if peak > PEAK_LIMIT:
        y *= PEAK_LIMIT / peak
    return y.astype(np.float32)


def seamless(x, rate, fade=0.25):
    # Crossfade the tail into the head so the loop point is inaudible.
    n = int(fade * rate)
    if len(x) < 3 * n:
        return x
    body = x[n:].copy()
    ramp = np.linspace(0, 1, n, dtype=np.float32)
    body[-n:] = body[-n:] * (1 - ramp) + x[:n] * ramp
    return body


def write(x, rate, path):
    snd = aud.Sound.buffer(x.reshape(-1, 1), rate)
    snd.write(path, rate, aud.CHANNELS_MONO, aud.FORMAT_S16, aud.CONTAINER_WAV, aud.CODEC_PCM)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    src, out = args[0], args[1]
    # Optional 3rd arg: Nafis's own picks, one "<CarId> <Clip> <take>" per line; they beat the scores.
    forced = {}
    if len(args) > 2 and os.path.exists(args[2]):
        for line in open(args[2], encoding="utf-8"):
            parts = line.split()
            if len(parts) == 3:
                forced[(parts[0], parts[1])] = parts[2]
    os.makedirs(out, exist_ok=True)
    takes = {}
    for path in sorted(glob.glob(os.path.join(src, "*.mp3"))):
        name = os.path.splitext(os.path.basename(path))[0]
        car, clip, n = name.rsplit("_", 2)
        takes.setdefault((car, clip), []).append((n, path))
    lines, best = [], {}
    for (car, clip), items in sorted(takes.items()):
        scored = []
        for n, path in items:
            x, rate = load(path)
            scored.append((score(clip, x, rate), n, path))
        scored.sort(reverse=True)
        chosen = forced.get((car, clip))
        best[(car, clip)] = next((s for s in scored if s[1] == chosen), scored[0])
        if chosen:
            scored.sort(key=lambda s: s[1] != chosen)  # list Nafis's pick first in picks.txt
        lines.append(f"{car} {clip}: take {scored[0][1]}  (" + ", ".join(f"{n}={s:.2f}" for s, n, _ in scored) + ")")
    cars = sorted({car for car, _ in takes})
    for car in cars:
        if (car, "Cruise") in best:
            x, rate = load(best[(car, "Cruise")][2])
            write(level(seamless(x, rate)), rate, os.path.join(out, f"{car}_Cruise.wav"))
        if (car, "ColdStart") in best:
            x, rate = load(best[(car, "ColdStart")][2])
            write(level(x), rate, os.path.join(out, f"{car}_Start.wav"))
            tail = x[-int(2.2 * rate) :]
            write(level(seamless(tail, rate, 0.3)), rate, os.path.join(out, f"{car}_Idle.wav"))
    with open(os.path.join(out, "picks.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("PICKS\n" + "\n".join(lines))


main()
