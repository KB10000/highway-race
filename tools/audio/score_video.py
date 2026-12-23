"""Lays the prologue's score and effects over Studio recordings made before the tracks are uploaded,
from the cue log Cinema/Score writes in Studio (player attribute ScoreLog).
  python score_video.py JOB.json   -> { out, pieces: [ { video, start_ms, a, b, log } ], music, sheet }"""
import sys, json, re, subprocess, os, tempfile
import numpy as np, scipy.io.wavfile as wf, scipy.signal as sg
SR = 44100
LAYERS = [[1, 0, 0, 0, 0], [.9, .9, 0, 0, 0], [.8, 1, 1.05, 0, 0], [.65, 1, 1, 1.15, 0], [.5, 1, .9, 1.1, 1.35]]
SHEET = {k: (float(a), float(b)) for k, a, b in re.findall(r"(\w+) = \{ ([\d.]+), ([\d.]+) \}", open(os.path.join(os.path.dirname(__file__), "../../src/Nafis/Client/Cinema/Score.luau"), encoding="utf-8").read())}


def load(p):
    r, x = wf.read(p); assert r == SR; x = x.astype(np.float32) / 32768; return x if x.ndim == 2 else np.stack([x, x], 1)


def curve(n, points, start=0.0):
    """points: (time, goal, seconds), each fade beginning where the last one had got to."""
    e = np.full(n, start, np.float32); v = start
    for t, goal, s in sorted(points, key=lambda p: p[0]):
        i = int(max(t, 0) * SR)
        if i >= n: break
        v = float(e[i]); k = min(max(int(s * SR), 1), n - i)
        ramp = np.sin(np.linspace(0, 1, max(int(s * SR), 1), dtype=np.float32)[:k] * np.pi / 2); e[i:i + k] = v + (goal - v) * ramp; e[i + k:] = goal
    return e[:, None]


def score(log, t0, t1, music, sheet):
    n = int((t1 - t0) / 1000 * SR); M = np.zeros((n, 2), np.float32); F = np.zeros((n, 2), np.float32)
    ev = [e.split(",") for e in log.split(";") if e]; T = lambda e: (int(e[0]) - t0) / 1000
    def put(buf, x, t, g=1.0):
        i = int(t * SR); j = max(-i, 0); i = max(i, 0); m = min(len(x) - j, n - i)
        if m > 0: buf[i:i + m] += x[j:j + m] * g
    wakes = [T(e) for e in ev if e[1] == "wake"]; quiet = [T(e) for e in ev if e[1] == "silence"]
    for name in ("opening", "capture", "title", "garage"):
        starts = [e for e in ev if e[1] == "play" and e[2] == name]
        for e in starts:
            x = load(f"{music}/{name}.wav"); x = np.tile(x, (3, 1)) if name == "garage" else x; b = np.zeros((n, 2), np.float32); put(b, x, T(e))
            pts = [(T(e), float(e[3]), float(e[4]))] + [(T(s), 0, float(s[3])) for s in ev if s[1] == "stop" and s[2] == name and T(s) > T(e)] + [(w - .001, 0, .01) for w in wakes if w > T(e) + .5]
            M += b * curve(n, pts)
    lv = [(T(e), float(e[2]), float(e[3])) for e in ev if e[1] == "intensity"]
    if lv:
        first = lv[0][0]
        for i in range(5):
            x = load(f"{music}/pursuit{i + 1}.wav"); b = np.zeros((n, 2), np.float32); put(b, np.tile(x, (int((n / SR - first) / 32) + 2, 1)), first)
            def g(l):
                if l <= 0: return 0
                l = min(max(l, 1), 5); a = int(l); return LAYERS[a - 1][i] + (LAYERS[min(a, 4)][i] - LAYERS[a - 1][i]) * (l - a)
            M += b * curve(n, [(t, g(l), s) for t, l, s in lv])
    talk = [(T(e), .45 if float(e[3]) > 0 else 1, .25 if float(e[3]) > 0 else .9) for e in ev if e[1] == "loop" and e[2] == "radio_bed"]
    M *= .8 * curve(n, talk, 1.0)
    mu = [(T(e), float(e[2]), float(e[3])) for e in ev if e[1] == "muffle"]
    if mu:
        k = curve(n, mu); dull = sg.sosfilt(sg.butter(2, 420, "low", fs=SR, output="sos"), M, axis=0).astype(np.float32); M = M * (1 - k) + dull * k * 1.1
    for e in ev:
        if e[1] == "hit" and e[2] in SHEET and e[2] != "title":
            a, b = SHEET[e[2]]; x = sheet[int(a * SR):int(b * SR)]; sp = float(e[4])
            if abs(sp - 1) > .01: q = np.arange(0, len(x) - 1, sp); x = np.stack([np.interp(q, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1).astype(np.float32)
            put(F, x, T(e), float(e[3]))
    for name in {e[2] for e in ev if e[1] == "loop"} & set(SHEET):
        a, b = SHEET[name]; x = sheet[int(a * SR):int(b * SR)]; f = int(.05 * SR); x = x.copy(); x[:f] *= np.linspace(0, 1, f)[:, None]; x[-f:] *= np.linspace(1, 0, f)[:, None]
        F += np.tile(x, (n // len(x) + 1, 1))[:n] * curve(n, [(T(e), float(e[3]), float(e[4])) for e in ev if e[1] == "loop" and e[2] == name] + [(w, 0, .01) for w in wakes])
    out = M + F
    for q in quiet:
        w = min([w for w in wakes if w > q] + [n / SR]); out[int(max(q, 0) * SR):int(w * SR)] = 0
    return out


job = json.load(open(sys.argv[1])); sheet = load(job["sheet"]); tmp = tempfile.mkdtemp(); parts = []; audio = []
cache = {}
for i, p in enumerate(job["pieces"]):
    key = id(p["log"]) if False else p["log"][:40]
    if key not in cache:
        same = [q for q in job["pieces"] if q["log"][:40] == key]; t0 = min(q["start_ms"] + q["a"] * 1000 for q in same); t1 = max(q["start_ms"] + q["b"] * 1000 for q in same) + 200
        cache[key] = (t0, score(p["log"], t0, t1, job["music"], sheet))
    t0, S = cache[key]; dur = p["b"] - p["a"]
    v = f"{tmp}/{i}.mp4"; w = f"{tmp}/{i}.wav"
    parts.append((v, subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-ss", str(p["a"]), "-t", str(dur), "-i", p["video"], "-an", "-vf", "fps=30,scale=1920:-2,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast", "-crf", "21", v])))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(p["a"]), "-t", str(dur), "-i", p["video"], "-vn", "-ar", str(SR), "-ac", "2", w], check=True)
    g = load(w); m = int(dur * SR); g = np.pad(g, ((0, max(m - len(g), 0)), (0, 0)))[:m]
    o = int((p["start_ms"] + p["a"] * 1000 - t0) / 1000 * SR); s = S[o:o + m]; s = np.pad(s, ((0, m - len(s)), (0, 0)))
    x = g * job.get("game", .42) + s * job.get("score", 1.0); f = int(.012 * SR); x[:f] *= np.linspace(0, 1, f)[:, None]; x[-f:] *= np.linspace(1, 0, f)[:, None]; audio.append(x)
    print(i, os.path.basename(p["video"]), "game %.1f dB  score %.1f dB" % tuple(20 * np.log10(np.sqrt((q ** 2).mean()) + 1e-9) for q in (g * job.get("game", .42), s)))
for _, q in parts: q.wait()
x = np.concatenate(audio); x = np.tanh(x * .95); wf.write(f"{tmp}/a.wav", SR, (x * 32000).astype(np.int16))
open(f"{tmp}/l.txt", "w").write("".join(f"file '{v}'\n" for v, _ in parts))
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", f"{tmp}/l.txt", "-i", f"{tmp}/a.wav", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", job["out"]], check=True)
print("wrote", job["out"], "%.1f s" % (len(x) / SR))
