"""Builds the v3 listening page for one car from report.json + ladder/ladder.json (from mix_v3.py).
Writes audio-raw/elevenlabs/v3/<Car>/out/review.html (audio files sit beside it) and prints the
file list to publish with it.
Usage: python tools/audio/review_v3.py <Car>"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
car = sys.argv[1]
out = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car, "out")
report = json.load(open(os.path.join(out, "report.json"), encoding="utf-8"))
ladder = json.load(open(os.path.join(out, "ladder", "ladder.json"), encoding="utf-8"))
tpl = open(os.path.join(HERE, "review_v3.template.html"), encoding="utf-8").read()
html = tpl.replace("/*REPORT*/null", json.dumps(report)).replace("/*LADDER*/null", json.dumps(ladder))
html = html.replace("<title>Exhaust Sound Review</title>", f"<title>{report['name']} Exhaust</title>")
open(os.path.join(out, "review.html"), "w", encoding="utf-8", newline="\n").write(html)
files = sorted(f for f in os.listdir(out) if f.endswith(".mp3")) + sorted(
    "ladder/" + f for f in os.listdir(os.path.join(out, "ladder")) if f.endswith(".mp3"))
json.dump(files, open(os.path.join(out, "files.json"), "w"))
print("wrote review.html,", len(files), "audio files")
