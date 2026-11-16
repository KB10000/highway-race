"""Build the rpm ladder for one car from its mastered v3 loops (runs in Blender's Python).

Why: ElevenLabs makes a convincing engine texture but ignores the rpm in the prompt - every
Stallion on/off/cruise take pulses at ~110-125 Hz (about 1,700 rpm on a V8) whatever was asked.
So each rpm point is built by resampling: firing rate and pitch rise together exactly as a real
engine's do. Each point chains the three steadiest takes of its family (on / off / cruise /
idle), each resampled to the car's firing frequency at that rpm, crossfaded and made seamless.

Input:  audio-raw/elevenlabs/v3/<Car>/out/*.mp3 + report.json (master_v3.py)
Output: audio-raw/elevenlabs/v3/<Car>/out/ladder/<point>.mp3 and ladder.json (source pulse rate,
        ratio and takes per point)

Run: blender --background --factory-startup --python tools/audio/ladder_v3.py -- <Car>
"""

import json
import os
import sys

import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402

TARGET_RMS = 0.126
PEAK = 0.891
MAX_SECS = 12
TRIM = {"off": 10 ** (-4 / 20), "cruise": 10 ** (-2 / 20), "idle": 10 ** (-3 / 20)}


def load(path):
    snd = aud.Sound(path)
    rate = int(snd.specs[0])
    d = np.asarray(snd.data(), dtype=np.float32)
    return (d.mean(axis=1) if d.ndim == 2 else d), rate


def pulse_hz(x, rate):
    """Firing (pulse) rate: autocorrelation peak in 80-170 Hz, else the strongest spectral peak there."""
    seg = x[: rate * 3] - x[: rate * 3].mean()
    spec = np.fft.rfft(seg, 2 * len(seg))
    ac = np.fft.irfft(spec * np.conj(spec))[: len(seg)]
    ac /= ac[0] + 1e-9
    lo, hi = int(rate / 170), int(rate / 80)
    lag = lo + int(np.argmax(ac[lo:hi]))
    if ac[lag] > 0.45:
        return rate / lag
    sp = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    f = np.fft.rfftfreq(len(seg), 1 / rate)
    band = (f >= 80) & (f <= 170)
    return float(f[band][np.argmax(sp[band])])


def resample(x, ratio):
    """Speed up (ratio > 1) or slow down a signal; band-limited first so nothing aliases."""
    if ratio > 1:
        spec = np.fft.rfft(x)
        cut = int(len(spec) / ratio * 0.95)
        spec[cut:] = 0
        x = np.fft.irfft(spec, len(x)).astype(np.float32)
    n = int(len(x) / ratio)
    return np.interp(np.arange(n) * ratio, np.arange(len(x)), x).astype(np.float32)


def xfade_chain(parts, rate, fade=0.12):
    n = int(fade * rate)
    t = np.linspace(0, 1, n, dtype=np.float32)
    out = parts[0]
    for p in parts[1:]:
        m = min(n, len(out) // 3, len(p) // 3)
        tt = t[:m] if m == n else np.linspace(0, 1, m, dtype=np.float32)
        out = np.concatenate([out[:-m], out[-m:] * np.cos(tt * np.pi / 2) + p[:m] * np.sin(tt * np.pi / 2), p[m:]])
    return out


def seamless(x, rate, fade=0.12):
    n = min(int(fade * rate), len(x) // 4)
    t = np.linspace(0, 1, n, dtype=np.float32)
    body = x[n:].copy()
    body[-n:] = body[-n:] * np.cos(t * np.pi / 2) + x[:n] * np.sin(t * np.pi / 2)
    return body


def write_mp3(x, rate, path):
    snd = aud.Sound.buffer(x.reshape(-1, 1).astype(np.float32), rate)
    snd.write(path, rate, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_MP3, aud.CODEC_MP3, 192000)


def main():
    car = sys.argv[sys.argv.index("--") + 1]
    spec = next(c for c in car_specs.CARS if c["id"] == car)
    _, on, off, cruise = car_specs.car_clips(spec)
    out = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car, "out")
    report = json.load(open(os.path.join(out, "report.json"), encoding="utf-8"))
    lad = os.path.join(out, "ladder")
    os.makedirs(lad, exist_ok=True)

    def family_takes(prefixes):
        takes = []
        for key, e in report["clips"].items():
            if key.split("_")[0] in prefixes and e["loop"]:
                takes += e["takes"]
        return sorted(takes, key=lambda t: t["steady"] + t["seam"])

    points = [("idle", spec["idle"], ("idle",))]
    points += [(f"on_{r}", r, ("on",)) for r in on]
    points += [(f"off_{r}", r, ("off",)) for r in off]
    points += [(f"cruise_{r}", r, ("cruise",)) for r in cruise]
    info = {}
    cache = {}
    for name, rpm, fam in points:
        target = car_specs.firing_hz(rpm, spec["cyl"])
        pool = family_takes(fam)
        # rotate through the pool so neighbouring points don't share the same first take
        k = len(info) % max(1, len(pool))
        chosen = (pool[k:] + pool[:k])[:3] if len(pool) > 3 else pool
        parts, used = [], []
        for t in chosen:
            if t["take"] not in cache:
                x, rate = load(os.path.join(out, t["take"] + ".mp3"))
                cache[t["take"]] = (x, rate, pulse_hz(x, rate))
            x, rate, hz = cache[t["take"]]
            ratio = target / hz
            parts.append(resample(x, ratio))
            used.append({"take": t["take"], "pulseHz": round(hz, 1), "ratio": round(ratio, 2)})
        y = xfade_chain(parts, rate)[: int(MAX_SECS * rate)]  # keeps uploads small
        y = seamless(y, rate)
        y = y * (TARGET_RMS / (np.sqrt(np.mean(y**2)) + 1e-9)) * TRIM.get(fam[0], 1.0)
        pk = np.abs(y).max()
        if pk > PEAK:
            y *= PEAK / pk
        write_mp3(y, rate, os.path.join(lad, name + ".mp3"))
        info[name] = {"rpm": rpm, "firingHz": round(target, 1), "secs": round(len(y) / rate, 2), "from": used}
        print(f"{name:<12} {rpm:>5} rpm -> {target:6.1f} Hz  {len(y)/rate:4.1f}s  " + ", ".join(f"{u['take']} x{u['ratio']}" for u in used))
    with open(os.path.join(lad, "ladder.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=1)


main()
