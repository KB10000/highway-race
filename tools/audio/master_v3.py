"""Measure, master and rank every v3 take of one car (runs in Blender's Python: aud + numpy).

Input:  audio-raw/elevenlabs/v3/<Car>/<clip>__<n>.mp3 (from fetch_v3.py)
Output: audio-raw/elevenlabs/v3/<Car>/out/<clip>__<n>.mp3  mastered takes
        audio-raw/elevenlabs/v3/<Car>/out/report.json       measurements, score and the pick per clip

Mastering (mix-engineer rules, measured not guessed):
  - mono sum (3D emitters are points), DC removed, 25 Hz high-pass (rumble the speakers can't play)
  - loops: equal-power crossfade at the seam, levelled to -18 dBFS RMS; off-load -4 dB and
    cruise -2 dB under on-load so lifting off reads as a drop
  - one-shots: trimmed to the first transient (4 ms pre-roll), faded, peak-normalised to -1 dBFS
  - nothing louder than -1 dBFS peak
Ranking (I can't listen, so these are the proxies):
  - clipping in the source, steadiness (loudness + brightness wobble) and seam jump for loops
  - for rpm loops, the measured pitch against the engine's firing frequency (or its octaves)

Run: blender --background --factory-startup --python tools/audio/master_v3.py -- <Car>
"""

import glob
import json
import os
import sys

import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402

TARGET_RMS = 0.126  # -18 dBFS
PEAK = 0.891  # -1 dBFS
TRIM = {"off": 10 ** (-4 / 20), "cruise": 10 ** (-2 / 20)}


def load(path):
    snd = aud.Sound(path)
    rate = int(snd.specs[0])
    data = np.asarray(snd.data(), dtype=np.float32)
    mono = data.mean(axis=1) if data.ndim == 2 else data
    return mono, rate


def highpass(x, rate, fc=25.0):
    # 12 dB/oct high-pass response applied in the frequency domain (also removes DC)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    ratio = (f / fc) ** 2
    spec *= ratio / np.sqrt(1 + ratio**2)
    return np.fft.irfft(spec, len(x)).astype(np.float32)


def frames(x, rate, frame=0.05):
    n = int(frame * rate)
    freqs = np.fft.rfftfreq(n, 1 / rate)
    win = np.hanning(n)
    rms, cent = [], []
    for i in range(len(x) // n):
        seg = x[i * n : (i + 1) * n]
        rms.append(float(np.sqrt(np.mean(seg**2))))
        mag = np.abs(np.fft.rfft(seg * win))
        cent.append(float((freqs * mag).sum() / (mag.sum() + 1e-9)))
    return np.array(rms), np.array(cent)


def pitch(x, rate):
    n = 1 << 16
    seg = x[: min(len(x), n)]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
    freqs = np.fft.rfftfreq(n, 1 / rate)
    hps = spec.copy()
    for h in (2, 3, 4):
        dec = spec[::h]
        hps[: len(dec)] *= dec
    band = (freqs >= 25) & (freqs <= 900)
    return float(freqs[band][np.argmax(hps[band])])


def octave_error(measured, expected):
    # distance in semitones to the nearest octave of the expected firing frequency
    st = 12 * np.log2(measured / expected)
    return float(abs(st - 12 * round(st / 12))), int(round(st / 12))


def seamless(x, rate, fade=0.3):
    n = int(fade * rate)
    if len(x) < 3 * n:
        return x
    body = x[n:].copy()
    t = np.linspace(0, 1, n, dtype=np.float32)
    body[-n:] = body[-n:] * np.cos(t * np.pi / 2) + x[:n] * np.sin(t * np.pi / 2)
    return body


def oneshot(x, rate):
    env = np.abs(x)
    idx = np.nonzero(env > 0.02 * env.max())[0]
    if len(idx) == 0:
        return x, 0.0
    start = max(0, idx[0] - int(0.004 * rate))
    end = min(len(x), idx[-1] + int(0.05 * rate))
    y = x[start:end].copy()
    fi, fo = int(0.002 * rate), min(int(0.04 * rate), len(y) // 4)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    onset = (int(np.argmax(np.abs(y))) / rate)
    return y, onset


def write_mp3(x, rate, path):
    snd = aud.Sound.buffer(x.reshape(-1, 1).astype(np.float32), rate)
    snd.write(path, rate, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_MP3, aud.CODEC_MP3, 192000)


def main():
    car = sys.argv[sys.argv.index("--") + 1]
    spec = next(c for c in car_specs.CARS if c["id"] == car)
    clips = {key: (cat, prompt, secs, loop) for cat, key, prompt, secs, loop in car_specs.car_clips(spec)[0]}
    src = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car)
    out = os.path.join(src, "out")
    os.makedirs(out, exist_ok=True)
    report = {"car": car, "name": spec["name"], "real": spec["real"], "clips": {}}
    for path in sorted(glob.glob(os.path.join(src, "*.mp3"))):
        name = os.path.splitext(os.path.basename(path))[0]
        clip = name.split("__")[0]
        cat, prompt, secs, loop = clips[clip]
        x, rate = load(path)
        clip_frac = float(np.mean(np.abs(x) > 0.99))
        x = highpass(x - x.mean(), rate)
        m = {"take": name, "secs": round(len(x) / rate, 2), "clip": round(clip_frac, 4),
             "srcPeak": round(float(np.abs(x).max()), 3)}
        bad = clip_frac * 200
        if loop:
            rms, cent = frames(x, rate)
            loud = rms > 0.05 * (rms.max() + 1e-9)
            c = cent[loud] if loud.any() else cent
            steady = float(np.std(rms) / (np.mean(rms) + 1e-9) + np.std(c) / (np.mean(c) + 1e-9))
            k = max(2, len(rms) // 10)
            seam = float(abs(rms[:k].mean() - rms[-k:].mean()) / (rms.mean() + 1e-9))
            f0 = pitch(x, rate)
            m.update(steady=round(steady, 3), seam=round(seam, 3), pitch=round(f0, 1), bright=round(float(np.mean(c))))
            bad += steady + seam
            head = clip.split("_")[0]
            if head in ("on", "off", "cruise"):
                rpm = int(clip.split("_")[1])
                exp = car_specs.firing_hz(rpm, spec["cyl"])
                err, octv = octave_error(f0, exp)
                m.update(expected=round(exp, 1), semis=round(err, 2), octave=octv)
                bad += err / 3  # 3 semitones off costs as much as a wobbly loop
            y = seamless(x, rate)
            r = np.sqrt(np.mean(y**2)) + 1e-9
            y = y * (TARGET_RMS / r) * TRIM.get(head, 1.0)
        else:
            y, onset = oneshot(x, rate)
            y = y * (PEAK / (np.abs(y).max() + 1e-9))
            m.update(onset=round(onset, 3), bright=round(float(np.mean(frames(y, rate)[1]))) if len(y) > rate * 0.05 else 0)
        pk = np.abs(y).max()
        if pk > PEAK:
            y *= PEAK / pk
        m["score"] = round(float(bad), 3)
        write_mp3(y, rate, os.path.join(out, name + ".mp3"))
        entry = report["clips"].setdefault(clip, {"cat": cat, "loop": loop, "prompt": prompt, "takes": []})
        entry["takes"].append(m)
    for entry in report["clips"].values():
        entry["takes"].sort(key=lambda t: t["take"])
        entry["pick"] = min(entry["takes"], key=lambda t: t["score"])["take"]
    with open(os.path.join(out, "report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    for key, e in report["clips"].items():
        t = next(t for t in e["takes"] if t["take"] == e["pick"])
        extra = f" pitch {t['pitch']} exp {t['expected']} ({t['semis']} st, oct {t['octave']})" if "expected" in t else ""
        print(f"{key:<18} pick {e['pick']:<22} score {t['score']}{extra}")


main()
