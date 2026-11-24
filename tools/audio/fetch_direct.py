"""Download a car's takes straight from their ElevenLabs generation URLs (no sandbox credits).

Input lines on stdin or in a file: "<generation_id> <full_res_url>" (from creative_get_generations).
Each take is saved as audio-raw/elevenlabs/v3/<Car>/<clip>__<n>.wav, cut to the clip's spec length,
the same as unpack_v3.py would write, so mix_v3.py runs unchanged.
Run: python tools/audio/fetch_direct.py <Car> <urls.txt>
"""

import os
import sys
import tempfile
import urllib.request

import soundfile as sf
from pedalboard.io import AudioFile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402
from v3_gens import ROOT, takes  # noqa: E402

car, src = sys.argv[1], sys.argv[2]
base = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car)
names = {t["generation_id"]: t["filename"] for t in takes(car)}
spec = next(c for c in car_specs.CARS if c["id"] == car)
secs = {k: s for _, k, _, s, _ in car_specs.car_clips(spec)[0]}
done = 0
for line in open(src, encoding="utf-8"):
    parts = line.split()
    if len(parts) != 2 or parts[0] not in names:
        continue
    gid, url = parts
    clip, n, _ = names[gid][:-4].split("__")
    dest = os.path.join(base, f"{clip}__{n}.wav")
    if os.path.exists(dest):
        done += 1
        continue
    tmp = os.path.join(tempfile.gettempdir(), f"{gid}.mp3")
    try:
        urllib.request.urlretrieve(url, tmp)
    except OSError as e:  # bad or expired signature: skip, fetch a fresh url later
        print(f"skip {gid} ({clip}__{n}): {e}")
        continue
    with AudioFile(tmp) as f:
        a = f.read(f.frames).mean(axis=0)
        sr = int(f.samplerate)
    os.remove(tmp)
    sf.write(dest, a[: int(secs[clip] * sr)], sr, subtype="FLOAT")
    done += 1
print(f"{car}: {done} of {len(names)} takes on disk")
