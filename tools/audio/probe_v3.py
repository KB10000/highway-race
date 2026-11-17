"""Measure what rpm an ElevenLabs engine take really sounds like.

For each file: the pulse rate over time (autocorrelation in 0.25 s windows, octave-checked),
its median and spread, the rpm that median means for this car (firing order and half order),
brightness (spectral centroid) and the share of energy above 1 kHz.

  python tools/audio/probe_v3.py <Car> <file> [<file> ...]
"""
import os
import sys

import numpy as np
from pedalboard.io import AudioFile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402


def load(path):
    with AudioFile(path) as f:
        return f.read(f.frames).mean(axis=0), int(f.samplerate)


def pulse_track(x, rate, lo=35.0, hi=700.0, win=0.25):
    n = int(win * rate)
    out = []
    for i in range(0, len(x) - n, n // 2):
        s = x[i : i + n] - x[i : i + n].mean()
        spec = np.fft.rfft(s, 2 * n)
        ac = np.fft.irfft(spec * np.conj(spec))[:n]
        ac /= ac[0] + 1e-9
        a, b = int(rate / hi), int(rate / lo)
        lag = a + int(np.argmax(ac[a:b]))
        while lag // 2 - 2 >= a and ac[lag // 2 - 2 : lag // 2 + 3].max() > 0.85 * ac[lag]:
            lag = lag // 2 - 2 + int(np.argmax(ac[lag // 2 - 2 : lag // 2 + 3]))
        if ac[lag] > 0.3:
            out.append(rate / lag)
    return np.array(out)


def main():
    car = sys.argv[1]
    spec = next(c for c in car_specs.CARS if c["id"] == car)
    per_rpm = spec["cyl"] / 2 / 60  # firing Hz per rpm
    for path in sys.argv[2:]:
        x, rate = load(path)
        p = pulse_track(x, rate)
        f = np.fft.rfftfreq(len(x), 1 / rate)
        mag = np.abs(np.fft.rfft(x))
        cent = float((f * mag).sum() / mag.sum())
        hi = 10 * np.log10(np.sum(mag[f > 1000] ** 2) / np.sum(mag**2))
        med = float(np.median(p)) if len(p) else 0.0
        spread = float(np.std(1200 * np.log2(p / med))) if len(p) else 0.0
        print(f"{os.path.basename(path):<34} pulse {med:6.1f} Hz (spread {spread:4.0f} cents) "
              f"= {med / per_rpm:5.0f} rpm firing / {2 * med / per_rpm:5.0f} rpm half-order | "
              f"centroid {cent:5.0f} Hz | above 1 kHz {hi:5.1f} dB")


main()
