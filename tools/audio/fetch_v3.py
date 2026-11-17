"""Download v3 takes (spec v3, Nafis 2026-11-16) into audio-raw/elevenlabs/v3/<Car>/<clip>__<n>.mp3.

Input: a text file of lines "<clip> <generation_id> <session_id> <signature> [expires]" (the
signature from creative_get_flow_run_status; the download URL is rebuilt from them). Takes of the same clip are numbered in the order they appear.
Already-downloaded generations (listed in fetched.txt) are skipped.

    python tools/audio/fetch_v3.py <Car> <urls.txt>
"""

import os
import sys
import urllib.request

BASE = "https://elevenlabsusercontent.com/database/workspace/fb529630de1e4c749f9bda78c3942924/content_generation"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
car, listing = sys.argv[1], sys.argv[2]
base = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car)
os.makedirs(base, exist_ok=True)
done_path = os.path.join(base, "fetched.txt")
done = {}
if os.path.exists(done_path):
    for line in open(done_path, encoding="utf-8"):
        gen, name = line.split()
        done[gen] = name
counts = {}
for name in done.values():
    clip = name.split("__")[0]
    counts[clip] = counts.get(clip, 0) + 1
got = 0
with open(done_path, "a", encoding="utf-8") as log:
    for line in open(listing, encoding="utf-8"):
        parts = line.split()
        if len(parts) < 4 or parts[0].startswith("#"):
            continue
        clip, gen, session, sig = parts[:4]
        expires = parts[4] if len(parts) > 4 else "1794830400"
        url = (f"{BASE}/{session}/{gen}/content.mp3?Expires={expires}"
               f"&KeyName=assets-cdn-key-1&Signature={sig}")
        if gen in done:
            continue
        counts[clip] = counts.get(clip, 0) + 1
        name = f"{clip}__{counts[clip]}.mp3"
        try:
            urllib.request.urlretrieve(url, os.path.join(base, name))
        except Exception as e:  # noqa: BLE001 - report and carry on
            print("FAIL", clip, gen, e)
            counts[clip] -= 1
            continue
        log.write(f"{gen} {name}\n")
        done[gen] = name
        got += 1
print(f"downloaded {got}, total {len(done)} takes for {car}")
