"""Split a downloaded sandbox pack (see v3_gens.py) back into takes.
  python tools/audio/unpack_v3.py <Car> <pack number> <pack url>
Writes audio-raw/elevenlabs/v3/<Car>/<clip>__<n>.wav, each cut to the clip's spec length."""
import os
import sys
import urllib.request

import numpy as np
import soundfile as sf
from pedalboard.io import AudioFile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402
from v3_gens import PACK_SIZE, ROOT, takes  # noqa: E402

car, num, url = sys.argv[1], int(sys.argv[2]), sys.argv[3]
base = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car)
tmp = os.path.join(base, f"pack{num}.mp3")
urllib.request.urlretrieve(url, tmp)
with AudioFile(tmp) as f:
    a = f.read(f.frames).mean(axis=0)
    sr = int(f.samplerate)
os.remove(tmp)
click = int(np.argmax(np.abs(a[: int(sr * 0.9)])))  # the click sits alone in the first second
pos = click + sr // 2  # first slot starts 0.5 s after the click
spec = next(c for c in car_specs.CARS if c["id"] == car)
secs = {k: s for _, k, _, s, _ in car_specs.car_clips(spec)[0]}
names = sorted(i["filename"] for i in takes(car))[(num - 1) * PACK_SIZE : num * PACK_SIZE]
for name in names:
    clip, n, slot = name[:-4].split("__")
    seg = a[pos : pos + int(secs[clip] * sr)]
    sf.write(os.path.join(base, f"{clip}__{n}.wav"), seg, sr, subtype="FLOAT")
    pos += int(slot) * sr
print(f"pack {num}: {len(names)} takes, click at {click / sr:.3f} s, end {pos / sr:.1f} s of {len(a) / sr:.1f} s")
