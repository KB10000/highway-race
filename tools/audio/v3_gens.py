"""Sandbox inputs for a car's generated takes, and the matching pack layout.

<Car>/gens.txt lines: "<clip> <gen> [<gen> ...]" (a clip may appear on several lines). Each take is copied into the ElevenLabs sandbox as
<clip>__<n>__<slot>.mp3, where slot = whole seconds the take occupies in a pack (spec seconds +
0.5, rounded up). PACK_SH (below) turns the sandbox's /workspace/takes into packs of PACK_SIZE
takes (sorted by file name), each a mono 16-bit WAV: 0.5 s silence, a one-sample click, 0.5 s
silence, then every take padded or cut to its slot. unpack_v3.py splits a downloaded pack back.

  python tools/audio/v3_gens.py <Car> <part>    -> JSON inputs (20 per part)
  python tools/audio/v3_gens.py <Car> count     -> number of parts / takes
  python tools/audio/v3_gens.py <Car> packsh    -> the sandbox pack command
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402

PACK_SIZE = 60
PACK_SH = r"""cd /workspace && python3 - <<'PY'
import glob, os, numpy as np, soundfile as sf, subprocess
SR = 44100
files = sorted(os.path.basename(f) for f in glob.glob("takes/*.mp3"))
for p in range(0, len(files), %d):
    out = [np.zeros(SR // 2, np.float32), np.array([0.9], np.float32), np.zeros(SR // 2, np.float32)]
    for name in files[p:p + %d]:
        slot = int(name[:-4].split("__")[2]) * SR
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "takes/" + name, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True).stdout
        a = np.frombuffer(raw, dtype=np.float32)[:slot]
        out.append(np.pad(a, (0, slot - len(a))))
    sf.write(os.environ["OUT"] + "/%s_pack%%d.wav" %% (p // %d + 1), np.concatenate(out), SR, subtype="PCM_16")
    print("pack", p // %d + 1, len(files[p:p + %d]), "takes")
PY"""


def takes(car):
    spec = next(c for c in car_specs.CARS if c["id"] == car)
    secs = {k: s for _, k, _, s, _ in car_specs.car_clips(spec)[0]}
    items, count = [], {}
    for line in open(os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car, "gens.txt"), encoding="utf-8"):
        p = line.split()
        if not p:
            continue
        slot = math.ceil(secs[p[0]] + 0.5)
        for g in p[1:]:  # a clip may span several lines (re-runs); takes keep counting
            count[p[0]] = count.get(p[0], 0) + 1
            items.append({"generation_id": g, "filename": f"{p[0]}__{count[p[0]]}__{slot}.mp3"})
    return items


if __name__ == "__main__":
    car, part = sys.argv[1], sys.argv[2]
    items = takes(car)
    if part == "count":
        print((len(items) + 19) // 20, "parts,", len(items), "takes")
    elif part == "packsh":
        print(PACK_SH % (PACK_SIZE, PACK_SIZE, car, PACK_SIZE, PACK_SIZE, PACK_SIZE))
    else:
        k = int(part)
        print(json.dumps(items[(k - 1) * 20 : k * 20], separators=(",", ":")))
