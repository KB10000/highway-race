# tracesilhouette.py -- blender --background --python tracesilhouette.py -- <img> <outprefix> x0 y0 x1 y1 L_m H_m [flip] [thr]
# (crop fractions top-down; L_m, H_m = real length and height). Writes <outprefix>.json (top silhouette, metres),
# <outprefix>_side.png (clean crop) and <outprefix>.png (debug grid: 0.25 m columns, 0.1 m rows; renamed _grid.png in the repo).
import json
import os
import sys
import tempfile
import traceback

LOG = os.path.join(tempfile.gettempdir(), "tracesilhouette-log.txt")


def _log(*m):
    with open(LOG, "a") as f:
        f.write(" ".join(map(str, m)) + "\n")


try:
    import bpy
    import numpy as np

    a = sys.argv[sys.argv.index("--") + 1:]
    img = bpy.data.images.load(a[0])
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]  # top-down
    x0, y0, x1, y1 = [float(v) for v in a[2:6]]
    Lm = float(a[6])
    Hm = float(a[7])
    flip = len(a) > 8 and a[8] == "flip"
    thr = float(a[9]) if len(a) > 9 else 0.10
    crop = px[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)].copy()
    if flip:
        crop = crop[:, ::-1]
    ch, cw = crop.shape[:2]
    bg = np.median(np.concatenate([crop[:3].reshape(-1, 3), crop[:, :3].reshape(-1, 3), crop[:, -3:].reshape(-1, 3)]), axis=0)
    diff = np.abs(crop - bg).max(axis=2)
    sat = crop.max(axis=2) - crop.min(axis=2)
    mask = (diff > thr) | (sat > 0.12)
    # drop thin horizontal lines (dimension arrows): rows where the mask spans > 60% of the width
    # and the column count is low; we simply find the tyre ground row and cut below it.
    dark = crop.max(axis=2) < 0.28
    col_dark = dark.sum(axis=0)
    # ground: the lowest row that has a run of dark (tyre) pixels
    rows_dark = np.where(dark.sum(axis=1) > 6)[0]
    ground = int(rows_dark.max()) if len(rows_dark) else ch - 1
    # the car occupies rows above ground; find column extents with enough mask pixels above ground
    m2 = mask[:ground + 1]
    colcount = m2.sum(axis=0)
    cols = np.where(colcount > 3)[0]
    # largest contiguous run of columns
    runs, start = [], cols[0]
    for i in range(1, len(cols)):
        if cols[i] != cols[i - 1] + 1:
            runs.append((start, cols[i - 1]))
            start = cols[i]
    runs.append((start, cols[-1]))
    c0, c1 = max(runs, key=lambda r: r[1] - r[0])
    Lpx = c1 - c0
    k = Lm / Lpx
    tops, bots = [], []
    for c in range(c0, c1 + 1):
        rr = np.where(m2[:, c])[0]
        tops.append((c, int(rr.min())))
        bots.append((c, int(rr.max())))
    rtop = min(r for c, r in tops)
    ground = int(round(rtop + Hm / k))
    prof = [((c - c0) * k, (ground - r) * k) for c, r in tops]
    botp = [((c - c0) * k, (ground - r) * k) for c, r in bots]
    H = max(p[1] for p in prof)
    # clean crop of the car (for side-by-side previews)
    pad = 6
    cc = crop[max(0, rtop - pad):min(ch, ground + pad), max(0, c0 - pad):min(cw, c1 + pad)]
    ci = bpy.data.images.new("c", cc.shape[1], cc.shape[0], alpha=False)
    ci.pixels = np.concatenate([cc[::-1], np.ones(cc.shape[:2] + (1,), np.float32)], axis=2).ravel()
    ci.filepath_raw = a[1] + "_side.png"
    ci.file_format = "PNG"
    ci.save()
    # debug overlay
    dbg = crop.copy()
    for c, r in tops:
        dbg[r, c] = (1, 0, 0)
    for c, r in bots:
        dbg[r, c] = (0, 0.8, 0)
    for i in range(0, 60):
        cc = int(round(c0 + i * 0.25 / k))
        if cc < cw:
            dbg[:, cc] = (0.2, 0.2, 1) if i % 4 == 0 else (0.7, 0.7, 1)
    for i in range(0, 20):
        rr_ = int(round(ground - i * 0.1 / k))
        if 0 <= rr_ < ch:
            dbg[rr_, :] = (0.2, 0.2, 1) if i % 5 == 0 else (0.75, 0.75, 1)
    dbg[:, c0] = (1, 0, 1)
    dbg[:, c1] = (1, 0, 1)
    # dark (tyre) column density -> wheel centres
    s = 3
    dbg = np.repeat(np.repeat(dbg, s, 0), s, 1)
    hh, ww = dbg.shape[:2]
    out = bpy.data.images.new("o", ww, hh, alpha=False)
    rgba = np.concatenate([dbg[::-1], np.ones((hh, ww, 1), np.float32)], axis=2)
    out.pixels = rgba.ravel()
    out.filepath_raw = a[1] + ".png"
    out.file_format = "PNG"
    out.save()
    json.dump(dict(L=Lm, H=H, top=prof[::2], bottom=botp[::2], px=dict(c0=int(c0), c1=int(c1), ground=ground, k=k)), open(a[1] + ".json", "w"))
    _log("TRACE", os.path.basename(a[1]), "Lpx", Lpx, "H", round(H, 3), "ground", ground, "bg", bg)
except Exception:
    _log(traceback.format_exc())
