"""Check and prepare one engine-family bank of ElevenLabs takes (runs in Blender's Python).

Input:  <in>/<layer>.mp3 for one family (idle, on2000.., offLow.., drone, rasp, burble, start, ...).
Output: <out>/<FAMILY>_<layer>.wav, game-ready (mono, levelled; loops made seamless, one-shots
        trimmed and faded) plus <out>/<FAMILY>_report.txt with the measurements.

I can't listen, so the report holds measurable proxies:
  rms / peak / clip      - level and clipping
  pitch                  - dominant low frequency (harmonic product spectrum, 25-700 Hz); for
                           on-load loops it should rise with the rpm in the file name
  steady                 - loudness + brightness wobble (loops should be low)
  seam                   - mismatch between the loop's head and tail before the crossfade

Run: blender --background --factory-startup --python tools/audio/build_bank.py -- <in> <out> <FAMILY>
"""

import glob
import os
import sys

import aud
import numpy as np

TARGET_RMS = 0.12  # about -18 dBFS
PEAK_LIMIT = 0.89
LOOPS = ("idle", "on", "off", "drone", "rasp", "burble", "loop")
# Shared bank (SH) loops; everything else in SH is a one-shot.
SHARED_LOOPS = {"spool", "spoolTwin", "scWhine", "boostHiss", "gearWhine", "reverseWhine", "diffHum",
                "intakeRoar", "valveTick", "rattle", "coolingFan", "intakeHowl"}


def load(path):
    snd = aud.Sound(path)
    rate = int(snd.specs[0])
    data = np.asarray(snd.data(), dtype=np.float32)
    mono = data.mean(axis=1) if data.ndim == 2 else data
    return mono, rate


def frames(x, rate, frame=0.05):
    n = int(frame * rate)
    count = max(1, len(x) // n)
    freqs = np.fft.rfftfreq(n, 1 / rate)
    win = np.hanning(n)
    rms, cent = [], []
    for i in range(count):
        seg = x[i * n : (i + 1) * n]
        if len(seg) < n:
            break
        rms.append(float(np.sqrt(np.mean(seg**2))))
        mag = np.abs(np.fft.rfft(seg * win))
        cent.append(float((freqs * mag).sum() / (mag.sum() + 1e-9)))
    return np.array(rms), np.array(cent)


def pitch(x, rate):
    # Harmonic product spectrum over the whole file: robust for buzzy engine tones.
    n = 1 << 16
    seg = x[: min(len(x), n)]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
    freqs = np.fft.rfftfreq(n, 1 / rate)
    hps = spec.copy()
    for h in (2, 3, 4):
        dec = spec[::h]
        hps[: len(dec)] *= dec
    band = (freqs >= 25) & (freqs <= 700)
    return float(freqs[band][np.argmax(hps[band])])


def level(x):
    r = np.sqrt(np.mean(x**2)) + 1e-9
    y = x * (TARGET_RMS / r)
    peak = np.abs(y).max()
    if peak > PEAK_LIMIT:
        y *= PEAK_LIMIT / peak
    return y.astype(np.float32)


def seamless(x, rate, fade=0.3):
    n = int(fade * rate)
    if len(x) < 3 * n:
        return x
    body = x[n:].copy()
    ramp = np.sqrt(np.linspace(0, 1, n, dtype=np.float32))  # equal-power
    body[-n:] = body[-n:] * np.sqrt(1 - ramp**2) + x[:n] * ramp
    return body


def oneshot(x, rate):
    env = np.abs(x)
    thr = 0.02 * env.max()
    idx = np.nonzero(env > thr)[0]
    if len(idx) == 0:
        return x
    start = max(0, idx[0] - int(0.004 * rate))
    end = min(len(x), idx[-1] + int(0.05 * rate))
    y = x[start:end].copy()
    fi, fo = int(0.002 * rate), min(int(0.04 * rate), len(y) // 4)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    return y


def write(x, rate, path):
    snd = aud.Sound.buffer(x.reshape(-1, 1), rate)
    snd.write(path, rate, aud.CHANNELS_MONO, aud.FORMAT_S16, aud.CONTAINER_WAV, aud.CODEC_PCM)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    src, out, family = args[0], args[1], args[2]
    os.makedirs(out, exist_ok=True)
    lines = []
    for path in sorted(glob.glob(os.path.join(src, "*.mp3"))):
        layer = os.path.splitext(os.path.basename(path))[0]
        x, rate = load(path)
        rms, cent = frames(x, rate)
        peak = float(np.abs(x).max())
        clip = float(np.mean(np.abs(x) > 0.99))
        is_loop = layer in SHARED_LOOPS if family == "SH" else layer.startswith(LOOPS)
        info = f"{family}_{layer:<10} {len(x)/rate:4.1f}s rms={rms.mean():.3f} peak={peak:.2f} clip={clip:.4f}"
        if is_loop:
            loud = rms > 0.05 * (rms.max() + 1e-9)
            c = cent[loud] if loud.any() else cent
            steady = np.std(rms) / (np.mean(rms) + 1e-9) + np.std(c) / (np.mean(c) + 1e-9)
            k = max(2, len(rms) // 10)
            seam = abs(rms[:k].mean() - rms[-k:].mean()) / (rms.mean() + 1e-9)
            info += f" pitch={pitch(x, rate):5.0f}Hz bright={np.mean(c):5.0f} steady={steady:.2f} seam={seam:.2f}"
            y = level(seamless(x, rate))
        else:
            info += f" bright={np.mean(cent):5.0f}"
            y = level(oneshot(x, rate))
        write(y, rate, os.path.join(out, f"{family}_{layer}.wav"))
        lines.append(info)
    report = os.path.join(out, f"{family}_report.txt")
    with open(report, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("REPORT\n" + "\n".join(lines))


main()
