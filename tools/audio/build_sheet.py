"""Pack one engine family's game-ready takes into a single audio sheet (runs in Blender's Python).

Input:  <out>/<FAMILY>_<layer>.wav from tools/audio/build_bank.py
Output: <out>/<FAMILY>_sheet.ogg (mono, all layers back to back with 0.3 s of silence between)
        <out>/<FAMILY>_sheet.txt  ("<layer> <start> <stop>" seconds per layer)
One upload per family instead of ~19; Client/CarSounds plays each layer through
Sound.PlaybackRegion / LoopRegion.

Run: blender --background --factory-startup --python tools/audio/build_sheet.py -- <out> <FAMILY> [<FAMILY> ...]
"""

import os
import sys

import aud
import numpy as np

GAP = 0.3
LAYERS = [
    "idle", "on2000", "on2500", "on3000", "on3500", "on4000", "on4500", "on4800", "on5000",
    "on5500", "on5800", "on6000", "on6200", "on6500", "on7000", "on7500", "on7800", "onRedline",
    "offLow", "offMid", "offHigh", "rasp", "burble", "drone",
    "start", "shutdown", "blip", "limiter", "pops", "backfire", "launch",
]


def load(path):
    snd = aud.Sound(path)
    rate = int(snd.specs[0])
    data = np.asarray(snd.data(), dtype=np.float32)
    return (data.mean(axis=1) if data.ndim == 2 else data), rate


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    out = args[0]
    for fam in args[1:]:
        parts, lines, t, rate = [], [], 0.0, None
        layers = LAYERS
        if fam == "SH":  # shared bank: every take, alphabetical
            layers = sorted(f[3:-4] for f in os.listdir(out) if f.startswith("SH_") and f.endswith(".wav"))
        for layer in layers:
            path = os.path.join(out, f"{fam}_{layer}.wav")
            if not os.path.exists(path):
                continue
            x, r = load(path)
            if rate is None:
                rate = r
            assert r == rate, f"{path}: rate {r} != {rate}"
            gap = np.zeros(int(GAP * rate), dtype=np.float32)
            parts += [x, gap]
            lines.append(f"{layer} {t:.4f} {t + len(x) / rate:.4f}")
            t += (len(x) + len(gap)) / rate
        sheet = np.concatenate(parts).reshape(-1, 1)
        snd = aud.Sound.buffer(sheet, rate)
        ogg = os.path.join(out, f"{fam}_sheet.ogg")
        snd.write(ogg, rate, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
        with open(os.path.join(out, f"{fam}_sheet.txt"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        print(f"SHEET {fam}: {len(lines)} layers, {t:.1f}s, {os.path.getsize(ogg) // 1024} KB")


main()
