"""City V3: traffic light and the five placed city buildings, same footprints as the old kit so they
swap in place. Own geometry (no outside models). Run: blender --background --python city_v3.py -- OUT"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: F401,F403
import kit

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])


def window_tone(rng):
    """Glass multiplier: mostly mid, some bright (lit rooms at night), some dark, slight tint."""
    r = rng.random()
    if r < 0.2:
        k = rng.uniform(0.95, 1.0)
        return (k, k * 0.95, k * 0.85)
    if r < 0.62:
        k = rng.uniform(0.6, 0.78)
        return (k * 0.96, k, k)
    k = rng.uniform(0.34, 0.5)
    return (k * 0.95, k, k)


# ------------------------------------------------------------------ traffic light
def traffic_light():
    G = "TrafficLight"
    p = Mesh()
    steel, dark = 1.0, 0.62
    p.box((2.2, 2.2, 0.3), (0, 0, 0.15), dark, skip="z")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl(0.13, 0.28, (sx * 0.85, sy * 0.85, 0.3), 6, c=0.8, smooth=False)
    p.cyl(0.82, 1.1, (0, 0, 0.3), 12, top=0.58, c=0.85)
    p.tube([(0, 0, 1.4), (0, 0, 20)], [0.52, 0.38], 12, steel)
    p.lathe([(0.46, 20), (0.46, 20.15), (0.25, 20.4), (0, 20.5)], (0, 0, 0), seg=12, c=0.85)
    p.box((0.5, 0.1, 1.1), (0, -0.53, 3.2), dark)  # hand hole cover
    # mast arm: curves up out of the pole and runs level over the road (built toward -X)
    path, rad = [], []
    for i in range(7):
        t = i / 6
        path.append((-0.35 - 5.2 * t, 0, 16.6 + 2.6 * math.sin(t * math.pi / 2)))
        rad.append(0.34 - 0.06 * t)
    path += [(-14, 0, 19.35), (-24.3, 0, 19.45)]
    rad += [0.23, 0.15]
    p.tube(path, rad, 10, steel)
    p.lathe([(0, 0), (0.18, 0.02), (0.18, 0.18), (0, 0.22)], (-24.5, 0, 19.45), "X", 10, dark)
    p.lathe([(0.62, 15.95), (0.62, 17.2)], (0, 0, 0), seg=12, c=dark)  # clamp collar
    # luminaire stub on the pole top side and a small camera on the arm
    p.tube([(-15.5, 0, 19.5), (-15.5, 0, 20.3)], 0.07, 6, dark)
    p.box((0.5, 1.1, 0.42), (-15.5, -0.1, 20.5), 0.95)
    p.box((0.36, 0.06, 0.28), (-15.5, -0.69, 20.5), 0.25)
    kit.finish(G, "Pole", p, (0.30, 0.33, 0.31), "metal")

    h = Mesh()
    yellow, black = (0.93, 0.68, 0.07), (0.055, 0.055, 0.06)
    lamps = {"RedLamp": Mesh(), "YellowLamp": Mesh(), "GreenLamp": Mesh()}
    heads = [(-9.6, 16.7, -0.55), (-21.2, 16.7, -0.55), (-0.0, 11.4, -1.15)]
    pitch = 1.62
    for n, (x, zc, y) in enumerate(heads):
        # back plate with a reflective border, then the yellow body with rounded corners
        bw, bh = 1.45, 2.95
        def octo(w, hh, cut):
            return [(x - w + cut, zc - hh), (x + w - cut, zc - hh), (x + w, zc - hh + cut), (x + w, zc + hh - cut),
                    (x + w - cut, zc + hh), (x - w + cut, zc + hh), (x - w, zc + hh - cut), (x - w, zc - hh + cut)]
        h.prism(octo(bw, bh, 0.3), "xz", y + 0.02, y + 0.1, yellow)
        h.prism(octo(bw - 0.14, bh - 0.14, 0.26), "xz", y - 0.04, y + 0.02, black)
        h.prism(octo(0.82, 2.5, 0.2), "xz", y - 0.42, y - 0.04, yellow)
        h.prism(octo(0.74, 2.42, 0.18), "xz", y + 0.1, y + 0.62, yellow)
        for i, name in enumerate(("RedLamp", "YellowLamp", "GreenLamp")):
            zl = zc + (1 - i) * pitch
            # hood: open-bottomed half tube over the lens, both sides
            seg, r0, r1 = 9, 0.69, 0.75
            a0, a1 = math.radians(-28), math.radians(208)
            def arc(r, k):
                a = a0 + (a1 - a0) * k / seg
                return x + r * math.cos(a), zl + r * math.sin(a), 1.25 - 0.45 * abs(math.cos(a)) ** 2
            for k in range(seg):
                (xa, za, da), (xb, zb, db) = arc(r1, k), arc(r1, k + 1)
                (xc, zc_, _), (xd, zd, _) = arc(r0, k), arc(r0, k + 1)
                f0 = y - 0.42
                h.face([(xa, f0, za), (xb, f0, zb), (xb, f0 - db, zb), (xa, f0 - da, za)], black)
                h.face([(xc, f0 - da, zc_), (xd, f0 - db, zd), (xd, f0, zd), (xc, f0, zc_)], (0.03, 0.03, 0.035))
                h.face([(xa, f0 - da, za), (xb, f0 - db, zb), (xd, f0 - db, zd), (xc, f0 - da, zc_)], black)
            prof = [(0.64, 0.0), (0.6, 0.1), (0.4, 0.2), (0.0, 0.26)]
            lamps[name].lathe([(r, -o) for r, o in prof], (x, y - 0.43, zl), "Y", 14, 1.0, True, [0.72, 0.9, 1.0])
        if n < 2:  # hanger from the arm
            h.span((x - 0.12, y + 0.25, zc + 2.42), (x + 0.12, y + 0.5, 19.15), (0.2, 0.21, 0.21))
        else:  # brackets to the pole
            for dz in (-1.9, 1.9):
                h.span((x - 0.12, y + 0.62, zc + dz - 0.12), (x + 0.12, -0.44, zc + dz + 0.12), (0.2, 0.21, 0.21))
    # pedestrian box and push button on the pole
    h.box((1.5, 0.7, 1.5), (0.0, -1.0, 7.4), (0.09, 0.09, 0.1))
    h.box((1.2, 0.05, 1.2), (0.0, -1.38, 7.4), (0.02, 0.02, 0.025))
    h.box((0.24, 0.3, 0.24), (0.0, -0.56, 7.4), (0.2, 0.2, 0.2))
    for dz in (0.72,):
        h.box((1.6, 0.55, 0.08), (0.0, -1.55, 7.4 + dz), (0.05, 0.05, 0.055))
    h.box((0.55, 0.2, 0.95), (0.0, -0.62, 4.6), yellow)
    h.lathe([(0.16, 0), (0.16, -0.08), (0, -0.1)], (0.0, -0.72, 4.45), "Y", 8, (0.75, 0.77, 0.8))
    kit.finish(G, "Housing", h, (1, 1, 1), "matte", recalc=True)
    for name, rgb in (("RedLamp", (1, 0.15, 0.1)), ("YellowLamp", (0.95, 0.65, 0.1)), ("GreenLamp", (0.15, 1, 0.45))):
        kit.finish(G, name, lamps[name], rgb, "neon" if name == "RedLamp" else "glass", recalc=True)


# ------------------------------------------------------------------ shared window: glass + frame parts
def sash(glass, trim, at, u, z0, z1, w, rng, lintel="plain", tone=None, lite=False):
    t = tone or window_tone(rng)
    mid = (z0 + z1) / 2
    pane(glass, at, u - w / 2, u + w / 2, z0, mid, 0.07, t)
    pane(glass, at, u - w / 2, u + w / 2, mid, z1, 0.12, tuple(x * 1.0 for x in t))
    if lite:  # sides and back: sill and lintel only, faces nobody sees left out
        relief(trim, at, u - w / 2 - 0.35, u + w / 2 + 0.35, z0 - 0.45, z0, 0, 0.5, 0.96, ends=False)
        relief(trim, at, u - w / 2 - 0.3, u + w / 2 + 0.3, z1, z1 + 0.7, 0, 0.25, 0.9, ends=False)
        return
    relief(trim, at, u - w / 2 - 0.35, u + w / 2 + 0.35, z0 - 0.45, z0, 0, 0.55, 0.96)  # sill
    if lintel == "plain":
        relief(trim, at, u - w / 2 - 0.3, u + w / 2 + 0.3, z1, z1 + 0.7, 0, 0.3, 0.9)
    elif lintel == "arch":
        relief(trim, at, u - w / 2 - 0.45, u + w / 2 + 0.45, z1, z1 + 0.75, 0, 0.42, 0.93)
        relief(trim, at, u - 0.4, u + 0.4, z1 - 0.12, z1 + 1.1, 0.0, 0.62, 1.0)  # keystone
    # side jambs, thin, so the glass sits in a frame
    for s in (-1, 1):
        uu = u + s * (w / 2 + 0.1)
        relief(trim, at, uu - 0.12, uu + 0.12, z0, z1, 0, 0.22, 0.8, ends=True, bottom=False)


def bracket_cornice(trim, w, d, z, n_front, depth=1.0, sides="SNEW"):
    for s in sides:
        L = w if s in "SN" else d
        at = side(w, d, s)
        front = s == "S"
        n = n_front if front else 0
        relief(trim, at, -L / 2 - 0.4, L / 2 + 0.4, z - 1.6, z - 1.1, 0, 0.4, 0.86)
        for i in range(n):
            u = -L / 2 + L * (i + 0.5) / n
            relief(trim, at, u - 0.3, u + 0.3, z - 1.1, z, 0, depth * 0.7, 0.8)
    # overhanging cap in two steps
    trim.box((w + depth * 1.4, d + depth * 1.4, 0.8), (0, 0, z + 0.4), 0.97)
    trim.box((w + depth * 2, d + depth * 2, 0.8), (0, 0, z + 1.2), 1.0)


# ------------------------------------------------------------------ tenement
def tenement():
    G = "Tenement"
    rng = random.Random(7)
    w, d, h = 60, 60, 96
    b, t, g, shop, x = Mesh(), Mesh(), Mesh(), Mesh(), Mesh()
    # brick shell with corner piers, belt courses and a parapet
    b.box((w, d, h), (0, 0, h / 2), 1.0, skip="z")
    for s in "SNEW":
        at = side(w, d, s)
        for u in (-28.6, 28.6):
            relief(b, at, u - 1.4, u + 1.4, 13.4, h - 1.6, 0, 0.5, 0.93, bottom=False)
        if s in "SE":
            for u in (-15, 0, 15):
                relief(b, at, u - 0.7, u + 0.7, 13.4, h - 1.6, 0, 0.4, 0.94, bottom=False)
        for z in (37.2, 69.2):
            relief(b, at, -27, 27, z, z + 0.7, 0, 0.45, 0.84)
    b.shade(lambda p: 0.72 + 0.28 * min(1, max(0, p.z / 26)) if p.z < 26 else (1.0 if p.z < h - 1 else 0.92))
    bracket_cornice(t, w, d, h, 16)
    for s in "SNEW":  # storefront cornice
        at = side(w, d, s)
        relief(t, at, -30.3, 30.3, 12.0, 12.6, 0, 0.35, 0.86)
        relief(t, at, -30.4, 30.4, 12.6, 13.4, 0, 0.75, 1.0)
    for f in range(10):
        z0 = 15.6 + f * 8
        for s in "SNEW":
            at = side(w, d, s)
            fancy = "arch" if s == "S" else "plain"
            for c in range(8):
                bay = -22.5 + (c // 2) * 15
                u = bay + (-3.4 if c % 2 == 0 else 3.4)
                sash(g, t, at, u, z0, z0 + 5, 3.2, rng, fancy, lite=s != "S")
    # shopfronts, front and right side: recessed door, two display panes, transom, stall riser
    names = [(0.55, 0.1, 0.08), (0.08, 0.3, 0.16), (0.1, 0.16, 0.34), (0.42, 0.3, 0.1)]
    dark = (0.07, 0.07, 0.08)
    for s in "SE":
        at = side(w, d, s)
        for i in range(4):
            u = -22.5 + i * 15
            relief(x, at, u - 6.3, u + 6.3, 0.0, 1.5, 0, 0.35, tuple(k * 0.75 for k in names[i]), bottom=False)
            for a, bb in ((-6.0, -1.7), (1.7, 6.0)):
                pane(shop, at, u + a, u + bb, 1.6, 7.6, 0.18, rng.uniform(0.86, 1.0))
            pane(shop, at, u - 1.35, u + 1.35, 0.4, 7.2, 0.12, 0.6)
            for a, bb in ((-6.0, -1.7), (-1.35, 1.35), (1.7, 6.0)):
                pane(shop, at, u + a, u + bb, 8.0, 9.2, 0.18, 0.92)
            for uu in (-6.2, -1.55, 1.55, 6.2):
                relief(x, at, u + uu - 0.16, u + uu + 0.16, 0.0, 9.4, 0, 0.45, dark, bottom=False)
            relief(x, at, u - 6.3, u + 6.3, 7.6, 7.95, 0, 0.42, dark)
            relief(x, at, u + 0.85, u + 1.0, 3.0, 4.6, 0.2, 0.5, (0.75, 0.7, 0.5))
            relief(x, at, u - 6.3, u + 6.3, 9.5, 11.7, 0, 0.5, names[i])  # sign band
            relief(x, at, u - 4.2, u + 4.2, 10.15, 11.05, 0.5, 0.58, (0.93, 0.88, 0.76))
            if s == "S":  # striped awning with a valance
                n = 8
                for k in range(n):
                    a, bb = u - 6 + 12 * k / n, u - 6 + 12 * (k + 1) / n
                    c = names[i] if k % 2 == 0 else (0.9, 0.88, 0.82)
                    y0, y1 = -d / 2 - 0.62, -d / 2 - 3.9
                    x.face([(a, y1, 7.9), (bb, y1, 7.9), (bb, y0, 9.35), (a, y0, 9.35)], c)
                    x.face([(a, y0, 9.3), (bb, y0, 9.3), (bb, y1, 7.85), (a, y1, 7.85)], tuple(v * 0.55 for v in c))
                    x.face([(a, y1, 7.2), (bb, y1, 7.2), (bb, y1, 7.9), (a, y1, 7.9)], c)
                    x.face([(a, y1 + 0.05, 7.9), (bb, y1 + 0.05, 7.9), (bb, y1 + 0.05, 7.2), (a, y1 + 0.05, 7.2)], tuple(v * 0.55 for v in c))
    # fire escape on the middle bays: grated decks, rails, switchback stairs
    iron = (0.085, 0.085, 0.09)
    fy = -d / 2
    for f in range(1, 10):
        z = 14.6 + f * 8
        x.box((21, 3.6, 0.18), (0, fy - 2.5, z), iron)
        for zz in (1.5, 3.0):
            x.box((21, 0.12, 0.12), (0, fy - 4.25, z + zz), iron)
            for ux in (-10.45, 10.45):
                x.box((0.12, 3.5, 0.12), (ux, fy - 2.5, z + zz), iron)
        for k in range(8):
            x.box((0.1, 0.1, 3.0), (-10.45 + 20.9 * k / 7, fy - 4.25, z + 1.5), iron, skip="zZ")
        if f < 9:
            dirn = 1 if f % 2 else -1
            a = math.atan2(8, 10)
            rot = Matrix.Rotation(-dirn * a, 3, "Y")
            for yy in (-1.9, -3.3):
                x.box((12.6, 0.12, 0.5), (0, fy + yy, z + 4.1), iron, rot)
            for k in range(8):
                u = -4.4 + 8.8 * k / 7
                x.box((0.7, 1.3, 0.1), (u, fy - 2.6, z + 4.1 + dirn * u * 0.8), iron)
    # air conditioners under some windows (outside the fire-escape bays)
    for _ in range(9):
        f = rng.randrange(1, 10)
        u = rng.choice((-25.9, -19.1, 19.1, 25.9))
        z = 15.6 + f * 8
        x.box((2.3, 1.5, 1.5), (u, fy - 0.98, z + 0.8), (0.72, 0.73, 0.72))
        x.box((1.9, 0.06, 1.1), (u, fy - 1.77, z + 0.8), (0.35, 0.36, 0.37))
    # roof: stair head, plant, pipes, water tank on a braced stand
    top = h + 1.6
    x.box((10, 12, 8), (-14, 12, top + 4), (0.44, 0.3, 0.25), skip="z")
    x.box((11, 13, 0.6), (-14, 12, top + 8.3), (0.35, 0.35, 0.36))
    x.box((3, 0.15, 6), (-14, 5.95, top + 3), (0.18, 0.2, 0.22))
    for px, py in ((-20, -14), (-10, -14), (4, -18)):
        x.box((6.5, 5, 3), (px, py, top + 1.9), (0.66, 0.67, 0.68))
        x.lathe([(2.0, 0), (2.0, 0.4), (0, 0.45)], (px, py, top + 3.4), seg=12, c=(0.3, 0.31, 0.32))
        x.box((6.9, 5.4, 0.4), (px, py, top + 0.2), (0.3, 0.3, 0.31))
    for px in (20, 23):
        x.cyl(0.45, 3.4, (px, -10, top), 8, c=(0.5, 0.5, 0.5))
    tx, ty = 12, 10
    for sx in (-3.2, 3.2):
        for sy in (-3.2, 3.2):
            x.box((0.5, 0.5, 4.6), (tx + sx, ty + sy, top + 2.3), iron)
    for sx, sy, lx, ly in ((0, -3.2, 6.4, 0.3), (0, 3.2, 6.4, 0.3), (-3.2, 0, 0.3, 6.4), (3.2, 0, 0.3, 6.4)):
        x.box((lx, ly, 0.4), (tx + sx, ty + sy, top + 4.8), iron)
    x.cyl(4.9, 7.4, (tx, ty, top + 5.0), 18, c=(0.44, 0.3, 0.2))
    for z in (0.8, 2.8, 4.8, 6.6):
        x.lathe([(5.02, 0), (5.02, 0.22)], (tx, ty, top + 5.0 + z), seg=18, c=(0.16, 0.14, 0.13))
    x.lathe([(5.3, 0), (0.25, 3.0), (0, 3.05)], (tx, ty, top + 12.4), seg=18, c=(0.3, 0.27, 0.25))
    finish(G, "Body", b, (0.48, 0.25, 0.19))
    finish(G, "Trim", t, (0.73, 0.69, 0.61))
    finish(G, "Windows", g, (0.22, 0.29, 0.36), "glass")
    finish(G, "Shopfront", shop, (1, 0.88, 0.63), "neon")
    finish(G, "Details", x, (1, 1, 1))


# ------------------------------------------------------------------ brownstone
def brownstone():
    G = "Brownstone"
    rng = random.Random(3)
    w, d, h = 24, 44, 40
    b, st, t, g, x = Mesh(), Mesh(), Mesh(), Mesh(), Mesh()
    b.box((w, d, h), (0, 0, h / 2), 1.0, skip="z")
    S, N = side(w, d, "S"), side(w, d, "N")
    for z in (1.2, 2.6, 4.0, 5.4, 6.8):  # rusticated garden floor
        relief(b, S, -12, 12, z - 0.5, z + 0.5, 0, 0.22, 0.86)
    relief(b, S, -12, 12, 8.2, 9.0, 0, 0.45, 0.95)
    b.shade(lambda p: 0.7 + 0.3 * min(1, max(0, p.z / 12)))
    # three-sided bay on the left, three storeys, its own cap; stoop with side walls on the right
    bx0, bx1, by = -10.4, 1.0, -d / 2
    poly = [(bx0, by), (bx1, by), (bx1 - 2.6, by - 3.0), (bx0 + 2.6, by - 3.0)]
    st.prism([poly[0], poly[3], poly[2], poly[1]], "xy", 0.0, 35.2, 0.97)
    big = [(bx0 - 0.5, by), (bx0 + 2.4, by - 3.5), (bx1 - 2.4, by - 3.5), (bx1 + 0.5, by)]
    for z, th in ((8.4, 0.7), (17.6, 0.6), (26.6, 0.6), (34.7, 1.3)):
        t.prism(big, "xy", z, z + th, 0.95)
    # bay windows: front face pair, one on each angled face
    fl = [(1.6, 6.8), (10.4, 16.4), (19.4, 25.4), (28.2, 33.8)]
    fd = lambda u, o, z: (u, by - 3.0 - o, z)
    nx, ny = 3.0, 2.6
    ln = math.hypot(nx, ny)
    def angled(sgn):
        cx = (bx1 - 1.3) if sgn > 0 else (bx0 + 1.3)
        ox, oy = sgn * nx / ln, -ny / ln
        dx, dy = (-oy, ox) if sgn > 0 else (-oy, ox)
        return lambda u, o, z: (cx + dx * u + ox * o, by - 1.5 + dy * u + oy * o, z)
    mid = (bx0 + bx1) / 2
    for z0, z1 in fl:
        for u in (-1.55, 1.55):
            sash(g, t, lambda uu, o, z, u=u: fd(mid + uu, o, z), u, z0, z1, 2.2, rng)
        for sgn in (-1, 1):
            sash(g, t, angled(sgn), 0, z0, z1, 1.9, rng)
    for z0, z1 in fl[2:]:  # over the door
        sash(g, t, S, 6.2, z0, z1, 3.0, rng, "arch")
    for z0, z1 in fl:
        for u in (-7, 0, 7):
            sash(g, t, N, u, z0, z1, 3.0, rng)
    # door surround: pilasters, entablature, arched transom
    dx = 6.2
    for s in (-1, 1):
        relief(t, S, dx + s * 2.6 - 0.45, dx + s * 2.6 + 0.45, 7.4, 15.6, 0, 0.9, 0.93)
        relief(t, S, dx + s * 2.6 - 0.65, dx + s * 2.6 + 0.65, 14.8, 15.6, 0.9, 1.15, 1.0)
    relief(t, S, dx - 3.4, dx + 3.4, 15.6, 16.6, 0, 1.25, 0.97)
    relief(t, S, dx - 3.7, dx + 3.7, 16.6, 17.1, 0, 1.7, 1.0)
    wood = (0.3, 0.13, 0.09)
    relief(x, S, dx - 2.1, dx + 2.1, 7.4, 13.4, 0, 0.35, wood)
    for s in (-1, 1):
        for z0, z1 in ((8.0, 9.6), (10.2, 12.8)):
            relief(x, S, dx + s * 1.0 - 0.7, dx + s * 1.0 + 0.7, z0, z1, 0.35, 0.45, tuple(v * 1.35 for v in wood))
        relief(x, S, dx + s * 0.18 - 0.07, dx + s * 0.18 + 0.07, 10.0, 10.6, 0.35, 0.6, (0.8, 0.65, 0.3))
    pane(g, S, dx - 2.1, dx + 2.1, 13.6, 15.2, 0.2, (1, 0.92, 0.75))
    n = 9
    for i in range(n):  # steps
        z = 7.4 * (i + 1) / n
        y0 = by - 1.9 - 8.2 * (n - i) / n
        st.span((dx - 2.2, y0, 0), (dx + 2.2, by - 1.9 - 8.2 * (n - i - 1) / n, z), 0.9 + 0.1 * (i % 2), skip="zY")
    st.span((dx - 2.9, by - 1.9, 0), (dx + 2.9, by, 7.4), 0.95, skip="zY")
    for s in (-1, 1):
        a = dx + s * 2.2
        bb = dx + s * 2.9
        lo, hi = min(a, bb), max(a, bb)
        yy = [(by - 10.4, 0), (by - 10.4, 1.7), (by - 1.9, 8.4), (by - 1.9, 0)]
        st.prism(yy, "yz", lo, hi, 0.98)
    # iron: stoop hand rails on the cheek walls, front area fence with a gate gap
    iron = (0.08, 0.08, 0.085)
    slope = math.atan2(6.7, 8.5)
    for s in (-1, 1):
        ux = dx + s * 2.55
        x.box((0.2, math.hypot(6.7, 8.5), 0.2), (ux, by - 6.15, 7.75), iron, Matrix.Rotation(slope, 3, "X"))
        for k in range(6):
            y = by - 10.2 + 8.1 * k / 5
            z = 1.7 + 6.7 * (y - (by - 10.4)) / 8.5
            x.box((0.12, 0.12, 2.7), (ux, y, z + 1.35), iron, skip="zZ")
        x.lathe([(0.3, 0), (0.22, 0.5), (0.34, 0.8), (0, 1.2)], (ux, by - 10.2, 4.3), seg=8, c=iron)
    for a, bb in ((-11.8, 3.0),):
        for z in (0.5, 3.0):
            x.span((a, by - 9.9, z), (bb, by - 9.75, z + 0.18), iron)
        m = 14
        for k in range(m + 1):
            u = a + (bb - a) * k / m
            x.box((0.14, 0.14, 3.6), (u, by - 9.82, 1.8), iron, skip="z")
    for s, u in ((-1, -11.7),):
        for z in (0.5, 3.0):
            x.span((u - 0.08, by - 9.75, z), (u + 0.08, by, z + 0.18), iron)
        for k in range(7):
            x.box((0.14, 0.14, 3.6), (u, by - 9 + 8.6 * k / 6, 1.8), iron, skip="z")
    # cornice with brackets, then roof bits
    relief(t, S, -12.0, 12.0, h - 3.2, h - 2.5, 0, 0.35, 0.9)
    for i in range(9):
        u = -11 + 22 * i / 8
        relief(t, S, u - 0.35, u + 0.35, h - 2.5, h - 0.2, 0, 1.0, 0.85)
    t.span((-12.3, by - 1.7, h - 0.2), (12.3, by + 1.4, h + 0.5), 0.98)
    t.span((-12.4, by - 2.1, h + 0.5), (12.4, by + 1.4, h + 1.2), 1.0)
    for s in "NEW":
        L = w if s == "N" else d - 2
        at = side(w, d, s)
        o = -1 if s == "W" else 1
        relief(t, at, -L / 2 + (1 if s in "E" else 0) - (0 if s in "E" else 0), L / 2, h, h + 0.8, -0.8, 0.2, 0.8)
    x.box((5, 6, 5), (-4, 8, h + 2.5), (0.36, 0.27, 0.22), skip="z")
    x.box((5.6, 6.6, 0.4), (-4, 8, h + 5.2), (0.28, 0.28, 0.29))
    x.box((3, 4, 4.4), (9, 12, h + 2.2), (0.42, 0.26, 0.2), skip="z")
    for k in (-1, 1):
        x.cyl(0.45, 0.8, (9, 12 + k, h + 4.4), 8, c=(0.55, 0.34, 0.24))
    finish(G, "Body", b, (0.46, 0.3, 0.24))
    finish(G, "Stoop", st, (0.46, 0.3, 0.24), recalc=True)
    finish(G, "Trim", t, (0.72, 0.68, 0.6))
    finish(G, "Windows", g, (0.22, 0.29, 0.36), "glass")
    finish(G, "Details", x, (1, 1, 1))


# ------------------------------------------------------------------ art deco tower
def art_deco():
    G = "ArtDecoTower"
    rng = random.Random(11)
    tiers = [(70, 0, 120), (56, 120, 210), (42, 210, 270), (28, 270, 310)]
    b, g, e, cr = Mesh(), Mesh(), Mesh(), Mesh()
    for i, (s, z0, z1) in enumerate(tiers):
        b.box((s, s, z1 - z0), (0, 0, (z0 + z1) / 2), 1.0, skip="z")
        base = 22 if i == 0 else z0 + 3
        cols = int(s // 7)
        fl = int((z1 - 6 - base) // 9)
        step = (z1 - 6 - base) / fl
        for sd in "SNEW":
            at = side(s, s, sd)
            for c in range(cols + 1):  # full-height piers, every other one stronger
                u = -s / 2 + s * c / cols
                strong = c % 2 == 0
                hw = 1.35 if strong else 0.85
                u = max(-s / 2 + hw, min(s / 2 - hw, u))
                relief(b, at, u - hw, u + hw, z0 if i else 20, z1 + (2.2 if strong else 0.6), 0, 0.95 if strong else 0.6, 1.0 if strong else 0.95, bottom=False)
            for c in range(cols):
                uc = -s / 2 + s * (c + 0.5) / cols
                hw = s / cols / 2 - 1.1
                for f in range(fl):
                    z = base + f * step
                    pane(g, at, uc - hw, uc + hw, z + 2.4, z + step, 0.1, window_tone(rng))
                    pane(b, at, uc - hw, uc + hw, z, z + 2.4, 0.16, 0.7 if f % 2 else 0.76)  # spandrel
            # stepped chevrons at each setback
            for c in range(cols):
                uc = -s / 2 + s * (c + 0.5) / cols
                for k in range(3):
                    relief(b, at, uc - 2.1 + k * 0.6, uc + 2.1 - k * 0.6, z1 - 5.6 + k * 1.6, z1 - 4.0 + k * 1.6, 0, 0.35, 0.9 - 0.06 * k)
    at = side(70, 70, "S")
    for sd in "SNEW":  # polished base: plinth, shop bays, band
        a2 = side(70, 70, sd)
        relief(b, a2, -35.2, 35.2, 0, 2.2, 0, 0.8, 0.5, bottom=False)
        relief(b, a2, -35.6, 35.6, 18.6, 20.4, 0, 1.0, 0.92)
        for c in range(6):
            uc = -29 + c * 11.6
            if sd == "S" and abs(uc) < 13:
                continue
            pane(g, a2, uc - 4, uc + 4, 3, 15.5, 0.12, (1, 0.93, 0.8))
            for uu in (-4.3, 4.3, 0):
                relief(b, a2, uc + uu - 0.3, uc + uu + 0.3, 2.2, 16.2, 0, 0.5, 0.45, bottom=False)
            relief(b, a2, uc - 4.6, uc + 4.6, 15.5, 16.4, 0, 0.6, 0.45)
    b.shade(lambda p: 0.78 + 0.22 * min(1, max(0, p.z / 40)))
    # entrance: stepped gold portal with a sunburst, doors, canopy
    gold, brass, dk = 1.0, 0.75, (0.16, 0.14, 0.1)
    for k in range(3):
        o = 1.5 - 0.4 * k
        hw, zt = 12.0 - 1.6 * k, 24.0 - 1.8 * k
        for s in (-1, 1):
            a, bb = sorted((s * hw, s * (hw - 1.3)))
            relief(e, at, a, bb, 0, zt, 0, o, gold - 0.1 * k, bottom=False)
        relief(e, at, -hw + 1.3, hw - 1.3, zt - 1.4, zt, 0, o, gold - 0.1 * k)
    pane(e, at, -7.5, 7.5, 0, 19.0, 0.3, dk)
    for k in range(9):  # rays
        a = math.radians(18 + 18 * k)
        r0, r1 = 1.6, 6.6
        px, pz = math.cos(a), math.sin(a)
        nx, nz = -pz * 0.2, px * 0.2
        e.face([at(px * r0 + nx, 0.45, 11 + pz * r0 + nz), at(px * r0 - nx, 0.45, 11 + pz * r0 - nz),
                at(px * r1 - nx * 2.2, 0.45, 11 + pz * r1 - nz * 2.2), at(px * r1 + nx * 2.2, 0.45, 11 + pz * r1 + nz * 2.2)], gold)
    for u in (-5.4, -1.8, 1.8, 5.4):
        relief(e, at, u - 1.55, u + 1.55, 0.3, 9.2, 0.3, 0.42, (0.3, 0.27, 0.2))
        relief(e, at, u - 1.2, u + 1.2, 1.4, 8.6, 0.42, 0.46, (0.2, 0.25, 0.3))
        relief(e, at, u + 0.9, u + 1.1, 3.6, 5.6, 0.46, 0.75, gold)
    e.span((-9.0, -35 - 6.0, 9.8), (9.0, -35.3, 10.8), brass)
    e.span((-9.2, -35 - 6.2, 10.1), (9.2, -35 - 6.0, 10.5), gold)
    # crown: stepped steel with fins, lantern and mast
    z = 310
    for s, hh, k in ((22, 9, 0.85), (15, 8, 0.95), (9, 7, 1.0)):
        cr.box((s, s, hh), (0, 0, z + hh / 2), k * 0.8, skip="z")
        for sd in "SNEW":
            a3 = side(s, s, sd)
            n = 5 if s > 10 else 3
            for c in range(n):
                u = -s / 2 + s * (c + 0.5) / n
                relief(cr, a3, u - 0.45, u + 0.45, z, z + hh + 1.6, 0, 0.8, k)
        z += hh
    cr.lathe([(3.4, 0), (3.0, 4), (1.4, 8), (0.5, 12), (0.3, 24.5), (0, 25)], (0, 0, z), seg=10, c=1.0)
    finish(G, "Body", b, (0.72, 0.68, 0.6))
    finish(G, "Windows", g, (0.22, 0.29, 0.36), "glass")
    finish(G, "Entrance", e, (0.85, 0.7, 0.4), "metal")
    finish(G, "Crown", cr, (0.8, 0.8, 0.82), "metal")


# ------------------------------------------------------------------ glass tower
def glass_tower():
    G = "GlassTower"
    rng = random.Random(5)
    g, win, m, p = Mesh(), Mesh(), Mesh(), Mesh()
    W = 64
    shafts = [(64, 14, 214, 10, 20), (52, 218, 258, 8, 4)]
    for s, z0, z1, cols, fl in shafts:
        step = (z1 - z0) / fl
        core = s / 2 - 0.6
        g.box((core * 2, core * 2, z1 - z0), (0, 0, (z0 + z1) / 2), 0.35, skip="zZ")
        for sd in "SNEW":
            at = side(s, s, sd)
            for f in range(fl):
                za, zb = z0 + f * step, z0 + (f + 1) * step
                for c in range(cols):
                    # a recessed vertical slot down the middle of each side
                    slot = c in (cols // 2 - 1, cols // 2)
                    o = -0.55 if slot else 0.0
                    ua, ub = -s / 2 + s * c / cols, -s / 2 + s * (c + 1) / cols
                    lit = rng.random() < 0.3
                    sky = 0.62 + 0.38 * (f / fl)
                    k = sky * rng.uniform(0.84, 1.0) * (0.62 if slot else 1)
                    if lit:
                        q = rng.uniform(0.7, 1.0)
                        pane(win, at, ua, ub, za + 2.2, zb, o, (q, q * 0.96, q * 0.88))
                    else:
                        pane(g, at, ua, ub, za + 2.2, zb, o, (k * 0.92, k, k))
                    pane(g, at, ua, ub, za, za + 2.2, o + 0.02, (k * 0.5, k * 0.54, k * 0.58))  # floor edge band
            for c in range(cols + 1):
                if c == cols // 2:
                    continue
                u = -s / 2 + s * c / cols
                strong = c in (0, cols, cols // 2 - 1, cols // 2 + 1)
                hw = 0.42 if strong else 0.16
                u = max(-s / 2 + hw, min(s / 2 - hw, u))
                relief(m, at, u - hw, u + hw, z0, z1, -0.6, 0.5 if strong else 0.3, 1.0 if strong else 0.8, bottom=False)
            for f in range(0, fl + 1, 5):
                za = z0 + f * step
                relief(m, at, -s / 2, s / 2, za - 0.35, za + 0.35, -0.6, 0.55, 0.95)
    # podium: stone base, tall lobby glass, canopy on slim columns, terrace, roof plant and crown screen
    p.box((66, 66, 1), (0, 0, 0.5), 0.6, skip="z")
    p.box((60, 60, 11.4), (0, 0, 6.7), 0.32, skip="zZ")
    p.box((66, 66, 1.6), (0, 0, 13.2), 1.0)
    for sd in "SNEW":
        at = side(60, 60, sd)
        for c in range(6):
            uc = -25 + c * 10
            pane(win, at, uc - 4.5, uc + 4.5, 1.6, 11.6, 0.1, (1, 0.95, 0.86))
            relief(p, at, uc - 5.2, uc - 4.6, 1, 12.4, 0, 2.8, 0.92, bottom=False)
        relief(p, at, 29.4, 30.0, 1, 12.4, 0, 2.8, 0.92, bottom=False)
    p.span((-13, -43.4, 10.6), (13, -33, 11.3), 0.95)
    p.span((-13.2, -43.6, 10.75), (13.2, -43.4, 11.15), 0.45)
    for ux in (-11.8, 11.8):
        p.cyl(0.4, 9.6, (ux, -41.8, 1), 10, c=0.8)
        p.box((1.4, 1.4, 1), (ux, -41.8, 0.5), 0.6, skip="z")
    p.box((62, 62, 1), (0, 0, 214.8), 0.75)
    p.box((58, 58, 2.6), (0, 0, 216.4), 0.5, skip="z")
    p.box((53, 53, 1), (0, 0, 258.4), 0.8)
    for sd in "SNEW":  # crown fins
        at = side(50, 50, sd)
        for c in range(13):
            u = -24.6 + 49.2 * c / 12
            relief(p, at, u - 0.2, u + 0.2, 258.9, 266, -1.4, 0, 0.9, bottom=False)
            pane(p, lambda uu, o, zz, a=at: a(-uu, o, zz), -u - 0.2, -u + 0.2, 258.9, 266, -1.4, 0.7)
        relief(p, at, -25, 25, 266, 266.6, -1.5, 0.1, 1.0)
    p.box((20, 14, 5), (-6, 5, 261.4), 0.62, skip="z")
    p.box((9, 9, 3.4), (12, -9, 260.6), 0.7, skip="z")
    p.cyl(0.35, 8, (-6, 5, 263.9), 8, top=0.12, c=0.9)
    finish(G, "Glass", g, (0.3, 0.45, 0.6), "glass")
    finish(G, "Windows", win, (0.36, 0.48, 0.58), "glass")
    finish(G, "Mullions", m, (0.6, 0.63, 0.66), "metal")
    finish(G, "Podium", p, (0.66, 0.66, 0.66))


# ------------------------------------------------------------------ billboard tower (screens stay)
def billboard_tower():
    G = "BillboardTower"
    rng = random.Random(9)
    b, g = Mesh(), Mesh()
    w, h = 60, 150
    b.box((w, w, h), (0, 0, h / 2), 1.0, skip="z")
    for sd in "SNEW":
        at = side(w, w, sd)
        for c in range(9):
            u = -29.2 + 58.4 * c / 8
            relief(b, at, u - 0.8, u + 0.8, 101, h, 0, 0.75, 1.35, bottom=False)
        for z in (99.4, h - 1.6):
            relief(b, at, -30.3, 30.3, z, z + 1.6, 0, 1.0, 1.5)
        for f in range(5):
            for c in range(8):
                uc = -29.2 + 58.4 * (c + 0.5) / 8
                za = 102.4 + f * 9
                pane(g, at, uc - 2.75, uc + 2.75, za, za + 6.6, 0.12, window_tone(rng))
                pane(b, at, uc - 2.75, uc + 2.75, za + 6.6, za + 9, 0.14, 0.75)
        if sd == "N":  # plain rear: panel joints and ribbon windows
            for f in range(9):
                za = 8 + f * 10
                pane(g, at, -26, 26, za, za + 4.2, 0.1, window_tone(rng))
                relief(b, at, -27, 27, za - 0.8, za, 0, 0.5, 1.3)
    b.shade(lambda p: 0.8 + 0.2 * min(1, max(0, p.z / 30)))
    b.box((58, 58, 0.1), (0, 0, h + 0.05), 0.8, skip="z")
    finish(G, "Body", b, (0.2, 0.2, 0.22))
    finish(G, "Windows", g, (0.22, 0.29, 0.36), "glass")


ALL = {"TrafficLight": traffic_light, "Tenement": tenement, "Brownstone": brownstone, "ArtDecoTower": art_deco, "GlassTower": glass_tower, "BillboardTower": billboard_tower}
VIEWS = {
    "TrafficLight": ((-26, -30, 9), (-11, 0, 11.5), 38),
    "Tenement": ((62, -118, 52), (0, 0, 46), 34),
    "Brownstone": ((22, -72, 21), (0, -8, 19), 40),
    "ArtDecoTower": ((190, -330, 120), (0, 0, 165), 32),
    "GlassTower": ((150, -260, 90), (0, 0, 128), 32),
    "BillboardTower": ((90, -160, 90), (0, 0, 80), 32),
}

if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--") + 2:] or list(ALL)
    for n in only:
        reset()
        ALL[n]()
        total = 0
        for grp, name, ob, _, _ in kit.PARTS:
            k = tris(ob)
            total += k
            lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
            hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
            print(f"PART {grp}.{name} tris={k} lo={[round(a, 2) for a in lo]} hi={[round(a, 2) for a in hi]}")
        print(f"TOTAL {n} {total}")
        eye, look, lens = VIEWS[n]
        render(os.path.join(OUT, f"{n}.png"), eye, look, lens)
