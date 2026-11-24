"""Hand-shaped bodies for the 21 player cars (2026-11-24), on top of detailcars.py.

detailcars.py gave every car the same superellipse shell, tuned by a few numbers, so they all
looked alike. Here every car gets its own body, made from its own profile curves (metres):

  * side view: the centre-line silhouette `top` (traced from the reference sheet's orthographic
    side view for the 7 starters, art/reference/cars/traces/<Id>.json; hand-placed points from the
    real car for the rest), the beltline / fender line `belt`, the underside `bottom`;
  * plan view: the body half-width `plan` (wheel-arch flares, nose and tail taper) and the roof width;
  * cross-sections: rocker tuck, shoulder height, side tumblehome, hood crown or fender valley,
    glass tumblehome and roof crown;
  * glass: windscreen / backlight rake comes from the silhouette, the side window outline (DLO)
    follows the roof edge with per-car A/C-pillar positions and B-pillar.

Every station's cross-section is a Catmull-Rom curve through the same control points, so the body
is one clean loft; the greenhouse is lofted from the same curves above the beltline, so Body and
Roof meet exactly. The detail pass from detailcars.py (lights, grilles, intakes, rims, interior,
mirrors, wings, shut lines, pockets) runs unchanged on the new body.

Part contract, file names and Body footprint (= Hitbox, CarBuilder.attachSkin) are the same as
detailcars.py: art/export/Nafis/<Id>Car.fbx, Body length L x width W-0.2 studs.

Run headless:
  blender-launcher.exe --background --factory-startup --python tools/blender/shapecars.py -- [Id ...] [--noexport]
Previews: art/blender/Abdur/previews/shape/<Id>.png (+ <Id>_ref.png next to the reference side view).
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
_dc = {"__name__": "detailcars", "__file__": os.path.join(HERE, "detailcars.py")}
exec(compile(open(_dc["__file__"], encoding="utf-8").read(), _dc["__file__"], "exec"), _dc)
D = _dc
CARS, FOOT, V2 = D["CARS"], D["FOOT"], D["V2"]
sample, link_mesh, smooth, select_only = D["sample"], D["link_mesh"], D["smooth"], D["select_only"]
axis_prism, obj_from_bm, boolean, remove, shell_of = D["axis_prism"], D["obj_from_bm"], D["boolean"], D["remove"], D["shell_of"]
prism, clip = D["prism"], D["clip"]
HEIGHT_K = D["g"]["HEIGHT_K"]

TRACE_DIR = os.path.join(REPO, "art", "reference", "cars", "traces")
PREVIEW_DIR = os.path.join(REPO, "art", "blender", "Abdur", "previews", "shape")


# ------------------------------------------------------------------ curve helpers


def lin(pts, x):
    """Linear lookup on a list of (x, v) sorted by x (clamped at the ends)."""
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    lo, hi = 0, len(pts) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if pts[mid][0] <= x:
            lo = mid
        else:
            hi = mid
    (x0, v0), (x1, v1) = pts[lo], pts[hi]
    return v0 + (v1 - v0) * (x - x0) / (x1 - x0) if x1 > x0 else v0


def cr_point(p0, p1, p2, p3, t):
    """Centripetal-ish Catmull-Rom (uniform, tension .5) between p1 and p2."""
    t2, t3 = t * t, t * t * t
    return tuple(
        0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
        for a, b, c, d in zip(p0, p1, p2, p3)
    )


def spline(ctrl, counts):
    """Sample a Catmull-Rom curve through ctrl; segment i gets counts[i] samples (fixed topology)."""
    n = len(ctrl)
    out = []
    for i in range(n - 1):
        p0 = ctrl[max(i - 1, 0)]
        p1, p2 = ctrl[i], ctrl[i + 1]
        p3 = ctrl[min(i + 2, n - 1)]
        if i == 0:  # mirror the end tangent: the curve meets the centre line square
            p0 = (-p2[0], p2[1]) if abs(p1[0]) < 1e-9 else p0
        if i == n - 2 and abs(p2[0]) < 1e-9:
            p3 = (-p1[0], p1[1])
        for k in range(counts[i]):
            out.append(cr_point(p0, p1, p2, p3, k / counts[i]))
    out.append(tuple(ctrl[-1]))
    return out


def dense(points, step=0.02):
    """Catmull-Rom through hand-placed (x, z) points, resampled every `step` along x."""
    pts = sorted(points)
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2 = pts[max(i - 1, 0)], pts[i], pts[i + 1]
        p3 = pts[min(i + 2, len(pts) - 1)]
        n = max(2, int((p2[0] - p1[0]) / step))
        for k in range(n):
            out.append(cr_point(p0, p1, p2, p3, k / n))
    out.append(tuple(pts[-1]))
    # keep x monotonic
    mono = [out[0]]
    for p in out[1:]:
        if p[0] > mono[-1][0] + 1e-6:
            mono.append(p)
    return mono


def smooth_curve(pts, win=2):
    out = []
    for i in range(len(pts)):
        a, b = max(0, i - win), min(len(pts), i + win + 1)
        out.append((pts[i][0], sum(p[1] for p in pts[a:b]) / (b - a)))
    return out


def load_trace(car_id, fills=(), scale_to=None):
    """Traced top silhouette (metres). scale_to=(L, H) stretches another car's trace to this car."""
    with open(os.path.join(TRACE_DIR, f"{car_id}.json"), encoding="utf-8") as fh:
        tr = json.load(fh)
    sx = scale_to[0] / tr["L"] if scale_to else 1.0
    sz = scale_to[1] / tr["H"] if scale_to else 1.0
    pts = sorted((x * sx, z * sz) for x, z in tr["top"])
    for x0, x1 in fills:  # bridge over wings etc. with a smooth curve
        z0, z1 = lin(pts, x0), lin(pts, x1)
        pts = [p for p in pts if not (x0 < p[0] < x1)]
        for i in range(1, 20):
            t = i / 20
            pts.append((x0 + (x1 - x0) * t, z0 + (z1 - z0) * t))
        pts.sort()
    return smooth_curve(pts, 2)


# ------------------------------------------------------------------ the shaped shell

# Cross-section control points per station (right half, metres), bottom centre -> top centre:
#   lower: centre bottom, floor edge, rocker, lower side, shoulder (max width), belt edge
#   upper: shelf / glass base, mid glass, roof edge, crown, centre top
LOW_COUNTS = [2, 3, 3, 3, 1, 4]
UP_COUNTS = [3, 3, 3, 3, 3]   # belt edge -> glass base -> mid glass -> roof edge -> crown -> centre


class Shell3:
    """Per-car body. Same query interface as startercars.Shell (half_at, top_z, front_y, rear_y, top)."""

    def __init__(self, c):
        s = c["shape"]
        self.c, self.s = c, s
        Lg, Wg = FOOT[c["foot"]]
        self.L, self.W = Lg, Wg
        self.k = Lg / c["L"]
        self.kx = (Wg - 0.2) / c["W"]
        self.kz = self.k * HEIGHT_K
        self.y0, self.y1 = -Lg / 2, Lg / 2
        Lm, Wm = c["L"], c["W"]
        self.Lm, self.Wm = Lm, Wm
        # --- profiles (metres)
        if s.get("trace"):
            src = s.get("trace_from", c["id"])
            top = load_trace(src, s.get("fills", ()), (c["L"], c["H"]) if src != c["id"] else None)
            if s.get("top_fix"):  # hand corrections on top of the trace (x, z) replace the trace there
                fx = dense(s["top_fix"])
                a, b = fx[0][0], fx[-1][0]
                top = sorted([p for p in top if not (a <= p[0] <= b)] + fx)
        else:
            top = dense(s["top"])
        # the hood leading edge sits above the headlights, so they sit in the fascia, not on the hood
        # (the front graphics are moved under the traced hood edge by fit_front, the nose stays as traced)
        self.top_m = top
        self.belt_m = dense(s["belt"])
        self.bot_m = dense(s.get("bottom", c["bottom"]))
        nose_w = s.get("nose_w", 0.74)  # the nose is at least this wide (fraction), so the lamps sit on its face
        self.plan_m = [(x, max(f, min(1.0, nose_w + (1 - nose_w) * x / 0.3))) if x < 0.3 else (x, f) for x, f in dense(s.get("plan", c["plan"]))]
        self.valley_m = dense(s["valley"]) if s.get("valley") else [(0, 0.0), (Lm, 0.0)]
        self.cowl, self.deck = s["cowl"], s["deck"]
        self.roofmax = max(z for x, z in top if self.cowl <= x <= self.deck)
        # --- stations: dense along x, exact rings at the cowl and the deck
        n = s.get("stations", 100)
        xs = [Lm * (0.5 - 0.5 * math.cos(math.pi * i / (n - 1))) for i in range(n)]
        xs = sorted(set([x for x in xs if abs(x - self.cowl) > 0.01 and abs(x - self.deck) > 0.01] + [self.cowl, self.deck]))
        self.xs = xs
        self.rings = [self.section_m(x) for x in xs]  # (body_pts, green_pts) in metres
        self.ys = [self.Y(x) for x in xs]
        self.top = [(self.Y(x), self.Z(b[-1][1])) for x, (b, g_) in zip(xs, self.rings)]

    # unit conversions (metres -> studs)
    def Y(self, x):
        return -self.L / 2 + x * self.k

    def Z(self, z):
        return z * self.kz

    def X(self, x):
        return x * self.kx

    # --- profile lookups (metres)
    def zt(self, x):
        return lin(self.top_m, x)

    def zsh(self, x):
        return min(lin(self.belt_m, x), self.zt(x) - 0.015)

    def zb(self, x):
        return min(lin(self.bot_m, x), self.zsh(x) - 0.05)

    def hw(self, x):
        return self.Wm / 2 * lin(self.plan_m, x)

    def in_cabin(self, x):
        return self.cowl - 1e-6 <= x <= self.deck + 1e-6

    def roof_edge(self, x):
        """Height of the roof edge (top of the side glass / A,C pillars): the centre line lagged by
        the windscreen and backlight curvature, minus the roof crown."""
        s = self.s
        lf, lr, crown = s.get("ws_lag", 0.12), s.get("bl_lag", 0.10), s.get("crown", 0.05)
        z = min(self.zt(x - lf), self.zt(x + lr), self.zt(x)) - crown
        return z

    def section_m(self, x):
        s = self.s
        sec = s.get("section", {})
        tuck, ts, topk = sec.get("tuck", 0.90), sec.get("ts", 0.55), sec.get("topk", 0.95)
        shelf, tumble, hood_n = sec.get("shelf", 0.05), sec.get("tumble", 0.42), sec.get("hood_n", 2.4)
        zb, zsh, zt = self.zb(x), self.zsh(x), self.zt(x)
        w = self.hw(x)
        hs = zsh - zb
        wt = w * tuck
        low = [
            (0.0, zb),
            (wt * 0.80, zb),
            (wt, zb + min(0.05, hs * 0.2)),
            (w * 0.99, zb + hs * ts * 0.55),
            (w, zb + hs * ts - sec.get("crease", 0.012)),
            (w * 0.997, zb + hs * ts + sec.get("crease", 0.012)),
            (w * topk, zsh),
        ]
        xe = w * topk
        ws = max(0.05, xe - shelf)
        if self.in_cabin(x):
            zre = max(zsh + 0.012, self.roof_edge(x))
            gh = zre - zsh
            wr = ws - tumble * gh
            rp = s.get("roof_plan")
            if rp:
                wr = min(wr, self.Wm / 2 * lin(rp, x))
            wr = max(0.12, min(wr, ws))
            ztc = max(zt, zre + 0.004)
            mid = (ws + (wr - ws) * 0.5 + sec.get("glass_bulge", 0.012) * min(1.0, gh / 0.2), zsh + gh * 0.5 + 0.004)
            green = [
                (ws, zsh + 0.01),
                mid,
                (wr, zre + 0.002),
                (wr * 0.55, ztc - (ztc - zre) * 0.30),
                (0.0, ztc),
            ]
            lid = zsh + 0.012
            body_up = [(ws, zsh + 0.01), (ws * 0.75, lid), (ws * 0.5, lid), (ws * 0.25, lid), (0.0, lid)]
        else:
            zc = zt - lin(self.valley_m, x)

            def hood(u):
                return zc + (zsh - zc) * u ** hood_n

            body_up = [(xe * f, hood(f)) for f in (0.86, 0.66, 0.44, 0.22)] + [(0.0, zc)]
            green = None
        body = spline(low + body_up, LOW_COUNTS + UP_COUNTS)
        gpts = spline([low[-1]] + green, UP_COUNTS) if green else None
        if gpts:
            gpts = gpts[1:]  # starts at the glass base
        return body, gpts

    # --- queries in studs (used by the detail pass)
    def _ring(self, y, which=0):
        ys = self.ys
        if y <= ys[0] or y >= ys[-1]:
            return None
        lo, hi = 0, len(ys) - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if ys[mid] <= y:
                lo = mid
            else:
                hi = mid
        a, b = self.rings[lo][which], self.rings[hi][which]
        if a is None or b is None:
            return None
        t = (y - ys[lo]) / (ys[hi] - ys[lo])
        return [(self.X(p[0] + (q[0] - p[0]) * t), self.Z(p[1] + (q[1] - p[1]) * t)) for p, q in zip(a, b)]

    def _half(self, pts, z):
        best = 0.0
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            if (z0 - z) * (z1 - z) <= 0 and z0 != z1:
                xx = x0 + (x1 - x0) * (z - z0) / (z1 - z0)
                best = max(best, xx)
        return best

    def half_at(self, y, z):
        pts = self._ring(y)
        return self._half(pts, z) if pts else 0.0

    def green_half(self, y, z):
        pts = self._ring(y, 1)
        return self._half(pts, z) if pts else 0.0

    def top_z(self, x, y):
        pts = self._ring(y)
        if not pts:
            return None
        x = abs(x)
        best = None
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            if (x0 - x) * (x1 - x) <= 0 and x0 != x1:
                zz = z0 + (z1 - z0) * (x - x0) / (x1 - x0)
                best = zz if best is None else max(best, zz)
        return best

    def _scan(self, x, z, start, step):
        y, best, best_y = start, -1.0, start
        for _ in range(400):
            h = self.half_at(y, z)
            if h >= abs(x):
                lo, hi = y - step, y
                for _ in range(14):
                    mid = (lo + hi) / 2
                    if self.half_at(mid, z) >= abs(x):
                        hi = mid
                    else:
                        lo = mid
                return hi
            if h > best:
                best, best_y = h, y
            y += step
        return best_y

    def front_y(self, x, z):
        return self._scan(x, z, self.y0 + 1e-4, 0.015)

    def rear_y(self, x, z):
        return self._scan(x, z, self.y1 - 1e-4, -0.015)

    # --- meshes
    def _loft(self, name, which, closed, mat, x_range=None):
        bm = bmesh.new()
        rings = []
        for x, y, r in zip(self.xs, self.ys, self.rings):
            pts = r[which]
            if pts is None or (x_range and not (x_range[0] - 1e-6 <= x <= x_range[1] + 1e-6)):
                continue
            right = [(self.X(px), self.Z(pz)) for px, pz in pts]
            if closed:  # right half bottom->top, then the left half top->bottom
                loop = right + [(-px, pz) for px, pz in reversed(right[1:-1])]
            else:  # open strip: left glass base -> centre -> right glass base
                loop = [(-px, pz) for px, pz in reversed(right)] + right[1:]
            rings.append([bm.verts.new((px, y, pz)) for px, pz in loop])
        n = len(rings[0])
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
        if closed:
            bm.faces.new(list(reversed(rings[0])))
            bm.faces.new(rings[-1])
        return link_mesh(name, bm, mat)

    def build(self, mat):
        return self._loft("Body", 0, True, mat)

    def build_green(self, mat):
        return self._loft("Greenhouse", 1, False, mat, (self.cowl, self.deck))


def offset_poly(poly, d):
    """Grow a simple polygon outward by d (mitred vertex offsets, clamped on sharp corners)."""
    if abs(d) < 1e-9:
        return list(poly)
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    sgn = 1.0 if area > 0 else -1.0  # ccw: outward normal is (dy, -dx)
    out = []
    for i in range(n):
        p0, p1, p2 = poly[i - 1], poly[i], poly[(i + 1) % n]
        normals = []
        for a, b in ((p0, p1), (p1, p2)):
            dx, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dy) or 1.0
            normals.append((sgn * dy / ln, -sgn * dx / ln))
        nx, ny = normals[0][0] + normals[1][0], normals[0][1] + normals[1][1]
        ln = math.hypot(nx, ny)
        if ln < 1e-6:
            nx, ny = normals[1]
            ln = 1.0
        nx, ny = nx / ln, ny / ln
        cosh = max(0.35, nx * normals[1][0] + ny * normals[1][1])
        out.append((p1[0] + nx * d / cosh, p1[1] + ny * d / cosh))
    return out


# ------------------------------------------------------------------ greenhouse: Roof + Glass + BPillar


def build_greenhouse3(c, sh, mats, b_pillar):
    s = c["shape"]
    X, Y, Z, W = sh.X, sh.Y, sh.Z, sh.W
    green = sh.build_green(mats["Paint"])
    shell_of(green, 0.04)
    cowl, deck = sh.cowl, sh.deck
    # header (top of the windscreen) and backlight top: where the centre line nears the roof
    header = s.get("header") or next(x for x, z in sh.top_m if x > cowl and z > sh.roofmax - 0.05)
    bl_top = s.get("bl_top") or next(x for x, z in reversed(sh.top_m) if x < deck and z > sh.roofmax - 0.05)
    a_off, pil = s.get("a_pillar", 0.10), s.get("pillar_w", 0.075)

    # side window outline (DLO): bottom on the belt, top under the roof edge, A-pillar in front,
    # C-pillar line (top x, bottom x) at the back
    rt, rb = s["dlo_rear"]
    dz_top = s.get("dlo_top", 0.035)

    def top_line(x):
        return sh.roof_edge(x - a_off) - dz_top

    def bot_line(x):
        return sh.zsh(x) + 0.035

    x = cowl
    while top_line(x) < bot_line(x) + 0.03 and x < header + 0.6:
        x += 0.01
    xf = x
    dlo = []
    n = 28
    for i in range(n + 1):
        xx = xf + (rt - xf) * i / n
        dlo.append((xx, max(bot_line(xx) + 0.03, top_line(xx))))
    # C-pillar edge: straight to (rb, belt), a small kink radius at the bottom
    for i in range(1, 8):
        t = i / 7
        xx = rt + (rb - rt) * t
        dlo.append((xx, dlo[-1][1] + (bot_line(rb) - top_line(rt)) / 7 if i < 7 else bot_line(rb)))
    for i in range(1, 16):
        xx = rb + (xf - rb) * i / 16
        dlo.append((xx, bot_line(xx)))
    dlo = [(xx, zz) for xx, zz in dlo]
    frame_w = s.get("frame_w", 0.035)
    frame_part = s.get("frame", "Trim")  # black (Shadowline) or "Chrome" window surround; None for none
    side_polys = [dlo]
    if not c.get("coupe"):
        bw = s.get("b_w", 0.05)
        front_w = clip(dlo, 0, b_pillar - bw, False)
        rear_w = clip(dlo, 0, b_pillar + bw, True)
        side_polys = [p for p in (front_w, rear_w) if len(p) >= 3]

    def glass_edge(x, p=pil):  # roof-edge half-width minus the pillar, metres
        pts = sh.section_m(x)[1]
        return pts[sum(UP_COUNTS[:3]) - 1][0] - p if pts else 0.2

    c_pil = s.get("c_pillar", 0.16)

    ws = []
    for i in range(17):
        xx = cowl - 0.3 + (header - cowl + 0.3) * i / 16
        ws.append((max(0.15, glass_edge(min(max(xx, cowl + 0.01), deck))), xx))
    ws = ws + [(-a, b) for a, b in reversed(ws)]
    bl = []
    for i in range(17):
        xx = bl_top + (deck + 0.3 - bl_top) * i / 16
        bl.append((max(0.15, glass_edge(min(xx, deck - 0.01), c_pil)), xx))
    bl = bl + [(-a, b) for a, b in reversed(bl)]

    def cutter(name, grow):
        bm_ = bmesh.new()
        for poly in side_polys:
            axis_prism(bm_, offset_poly(poly, grow), lambda a, b, t: (t, Y(a), Z(b)), -W, W)
        axis_prism(bm_, offset_poly(ws, grow), lambda a, b, t: (X(a), Y(b), t), Z(sh.zsh(cowl) + 0.02), Z(3.0))
        axis_prism(bm_, offset_poly(bl, grow), lambda a, b, t: (X(a), Y(b), t), Z(sh.zsh(deck) + 0.03), Z(3.0))
        return obj_from_bm(name, bm_, mats["Glass"])

    def copy_of(o):
        n_ = o.copy()
        n_.data = o.data.copy()
        bpy.context.collection.objects.link(n_)
        return n_

    wcut = cutter("WinCut", 0.0)
    glass = copy_of(green)
    boolean(glass, wcut, "INTERSECT")
    if frame_part:
        fcut = cutter("WinCut2", frame_w)
        frame = copy_of(green)
        boolean(frame, fcut, "INTERSECT")
        boolean(frame, wcut, "DIFFERENCE")
        boolean(green, fcut, "DIFFERENCE")
        remove(fcut)
        frame.data.materials.clear()
        frame.data.materials.append(mats[frame_part])
        frame.name = frame.data.name = frame_part + "_frame"
        smooth(frame, 40)
        D["_frames"].append(frame)
    else:
        boolean(green, wcut, "DIFFERENCE")
    remove(wcut)
    glass.data.materials.clear()
    glass.data.materials.append(mats["Glass"])
    glass.name = glass.data.name = "Glass"
    green.name = green.data.name = "Roof"
    green.data.materials.clear()
    green.data.materials.append(mats["Carbon"] if c.get("black_roof") else mats["Paint"])
    smooth(glass, 40)
    smooth(green, 40)
    # black B-pillar applique on the side glass line
    gbm = bmesh.new()
    if not c.get("coupe"):
        bp = [(b_pillar - 0.05, bot_line(b_pillar) + 0.01), (b_pillar + 0.05, bot_line(b_pillar) + 0.01),
              (b_pillar + 0.05, top_line(b_pillar) + 0.01), (b_pillar - 0.05, top_line(b_pillar) + 0.01)]
        for side in (-1, 1):
            def gp(a, b, off, side=side):
                y, z = Y(a), Z(b)
                return (side * (sh.green_half(y, z) + off), y, z)

            gp.hint = Vector((side, 0, 0))
            prism(gbm, bp if side > 0 else bp[::-1], gp, (0.014, 0.0), step=0.03)
    if gbm.verts:
        D["g"]["finish"]("BPillar", gbm, mats["Trim"], recalc=False)
    else:
        gbm.free()
    return Y(cowl), Y(deck)


# ------------------------------------------------------------------ per-car shapes (metres)
# cowl / deck: where the windscreen and the backlight meet the body. belt: beltline / fender line
# (side view, nose to tail). dlo_rear: C-pillar line (x at the roof edge, x at the belt).
# section: tuck (rocker), ts (shoulder height as a fraction of the side), topk (belt width / max),
# shelf, tumble (glass tumblehome m/m), hood_n (hood crown exponent).

SHAPE = {
    "ElantisN": dict(  # sporty fastback sedan: long rising roof to a short deck, 6-light DLO, pedestal wing
        trace=True, cowl=1.33, deck=4.05, header=2.20, bl_top=3.25,
        top_fix=[(4.10, 1.08), (4.30, 1.065), (4.55, 1.04), (4.66, 1.0), (4.71, 0.86)],
        belt=[(0.0, 0.55), (0.15, 0.66), (0.6, 0.79), (1.33, 0.96), (2.0, 1.0), (3.0, 1.03), (3.9, 1.06), (4.3, 1.04), (4.6, 1.0), (4.71, 0.85)],
        bottom=[(0.0, 0.30), (0.2, 0.16), (0.9, 0.15), (4.3, 0.17), (4.55, 0.26), (4.71, 0.38)],
        plan=[(0.0, 0.66), (0.1, 0.85), (0.35, 0.95), (0.9, 1.0), (1.4, 0.98), (3.3, 0.98), (3.7, 1.0), (4.3, 0.96), (4.6, 0.88), (4.71, 0.78)],
        roof_plan=[(1.33, 0.82), (2.3, 0.72), (3.3, 0.70), (4.05, 0.60)],
        dlo_rear=(3.92, 4.0), a_pillar=0.12, frame="Trim", c_over=dict(wing=dict(style="pedestal", x=4.50, h=0.07, chord=0.22, span=0.80)),
        section=dict(tuck=0.86, ts=0.60, topk=0.91, shelf=0.05, tumble=0.45, hood_n=2.2), arch_gap=0.08, tyre_k=1.03,
    ),
    "CivixR": dict(  # hatchback: long flat roof, short sloping hatch under a swan-neck wing, flared arches
        trace=True, cowl=1.40, deck=4.20, header=2.25, bl_top=3.65,
        top_fix=[(4.10, 1.23), (4.25, 1.15), (4.40, 1.10), (4.52, 1.06), (4.595, 0.95)],
        belt=[(0.0, 0.52), (0.15, 0.66), (0.6, 0.80), (1.40, 0.96), (2.0, 0.98), (3.0, 1.0), (3.9, 1.04), (4.2, 1.06), (4.45, 1.03), (4.595, 0.92)],
        bottom=[(0.0, 0.26), (0.2, 0.14), (0.9, 0.13), (4.25, 0.15), (4.45, 0.24), (4.595, 0.38)],
        plan=[(0.0, 0.68), (0.1, 0.86), (0.35, 0.96), (0.95, 1.0), (1.45, 0.97), (3.3, 0.97), (3.73, 1.0), (4.3, 0.97), (4.595, 0.86)],
        roof_plan=[(1.40, 0.84), (2.3, 0.76), (3.6, 0.74), (4.20, 0.66)],
        dlo_rear=(3.85, 3.92), a_pillar=0.12, c_pillar=0.12, frame="Trim", c_over=dict(wing=dict(style="swan", x=4.42, h=0.17, chord=0.28, span=0.86)),
        section=dict(tuck=0.85, ts=0.58, topk=0.91, shelf=0.05, tumble=0.40, hood_n=2.4), arch_gap=0.2, tyre_k=1.03,
    ),
    "MercC3": dict(  # three-box saloon: long hood, cab-backward greenhouse, short high deck, chrome DLO
        trace=True, cowl=1.59, deck=4.03, header=2.29, bl_top=3.45,
        belt=[(0.0, 0.58), (0.15, 0.70), (0.6, 0.82), (1.59, 0.99), (2.0, 1.0), (3.0, 1.03), (3.9, 1.06), (4.4, 1.06), (4.65, 1.02), (4.751, 0.88)],
        bottom=[(0.0, 0.32), (0.2, 0.21), (0.9, 0.20), (4.35, 0.21), (4.6, 0.30), (4.751, 0.42)],
        plan=[(0.0, 0.70), (0.1, 0.87), (0.35, 0.95), (0.85, 1.0), (1.4, 0.98), (3.3, 0.98), (3.71, 1.0), (4.4, 0.96), (4.65, 0.88), (4.751, 0.80)],
        roof_plan=[(1.59, 0.82), (2.4, 0.72), (3.3, 0.70), (4.03, 0.62)],
        dlo_rear=(3.74, 3.86), a_pillar=0.12, frame="Chrome", frame_w=0.025,
        section=dict(tuck=0.88, ts=0.62, topk=0.93, shelf=0.05, tumble=0.42, hood_n=2.0), arch_gap=0.09,
    ),
    "TLS": dict(  # long-hood sport sedan: low swept roof to a long deck with a ducktail, chrome DLO
        trace=True, cowl=1.66, deck=4.31, header=2.31, bl_top=3.55,
        belt=[(0.0, 0.58), (0.15, 0.70), (0.6, 0.83), (1.66, 1.0), (2.0, 1.0), (3.0, 1.02), (3.9, 1.04), (4.5, 1.06), (4.85, 1.04), (4.943, 0.88)],
        bottom=[(0.0, 0.30), (0.2, 0.17), (0.9, 0.165), (4.55, 0.18), (4.8, 0.28), (4.943, 0.40)],
        plan=[(0.0, 0.66), (0.1, 0.85), (0.35, 0.95), (1.0, 1.0), (1.5, 0.98), (3.4, 0.98), (3.9, 1.0), (4.6, 0.96), (4.85, 0.88), (4.943, 0.80)],
        roof_plan=[(1.66, 0.82), (2.4, 0.72), (3.4, 0.70), (4.31, 0.60)],
        dlo_rear=(3.85, 3.95), a_pillar=0.12, frame="Chrome", frame_w=0.025,
        section=dict(tuck=0.87, ts=0.60, topk=0.92, shelf=0.05, tumble=0.44, hood_n=2.2), arch_gap=0.08, tyre_k=1.03,
    ),
    "KamriTRS": dict(  # family sedan in TRS kit: fastback-ish roof, black roof, rear wing, wide skirts
        trace=True, cowl=1.55, deck=4.22, header=2.25, bl_top=3.62,
        top_fix=[(4.25, 1.12), (4.50, 1.10), (4.75, 1.07), (4.885, 0.90)],
        belt=[(0.0, 0.58), (0.15, 0.71), (0.6, 0.84), (1.55, 1.0), (2.0, 1.02), (3.0, 1.04), (3.9, 1.06), (4.5, 1.07), (4.8, 1.04), (4.885, 0.88)],
        bottom=[(0.0, 0.26), (0.2, 0.15), (0.9, 0.15), (4.5, 0.17), (4.75, 0.27), (4.885, 0.38)],
        plan=[(0.0, 0.66), (0.1, 0.85), (0.35, 0.95), (1.0, 1.0), (1.5, 0.98), (3.4, 0.98), (3.83, 1.0), (4.5, 0.96), (4.8, 0.88), (4.885, 0.80)],
        roof_plan=[(1.55, 0.82), (2.4, 0.72), (3.4, 0.70), (4.22, 0.60)],
        dlo_rear=(3.78, 3.90), a_pillar=0.12, frame="Trim", c_over=dict(black_roof=True),
        section=dict(tuck=0.86, ts=0.60, topk=0.92, shelf=0.05, tumble=0.44, hood_n=2.2), arch_gap=0.08, tyre_k=1.03,
    ),
    "AvdiS5": dict(  # Sportback: long arching roof sliding into a hatch with a lip, tornado line, chrome DLO
        trace=True, cowl=1.62, deck=4.45, header=2.30, bl_top=3.45,
        belt=[(0.0, 0.52), (0.15, 0.64), (0.6, 0.78), (1.62, 0.95), (2.0, 0.96), (3.0, 0.98), (4.0, 1.0), (4.45, 1.0), (4.68, 0.97), (4.76, 0.84)],
        bottom=[(0.0, 0.28), (0.2, 0.17), (0.9, 0.17), (4.35, 0.18), (4.6, 0.27), (4.76, 0.38)],
        plan=[(0.0, 0.66), (0.1, 0.85), (0.35, 0.95), (0.9, 1.0), (1.4, 0.98), (3.3, 0.98), (3.7, 1.0), (4.4, 0.96), (4.66, 0.88), (4.76, 0.80)],
        roof_plan=[(1.62, 0.82), (2.4, 0.72), (3.4, 0.68), (4.2, 0.58), (4.45, 0.54)],
        dlo_rear=(3.86, 3.93), a_pillar=0.12, c_pillar=0.16, frame="Chrome", frame_w=0.025,
        section=dict(tuck=0.87, ts=0.66, topk=0.92, shelf=0.05, tumble=0.44, hood_n=2.2, crease=0.016), arch_gap=0.08, tyre_k=1.03,
    ),
    "NissonZed": dict(  # Nissan Z (RZ34): long hood, low cowl, steady fastback to a short ducktail, chrome Z-line over the DLO
        cowl=1.80, deck=4.12, header=2.45, bl_top=3.0,
        top=[(0.0, 0.50), (0.04, 0.60), (0.10, 0.66), (0.4, 0.73), (1.0, 0.82), (1.5, 0.875), (1.80, 0.915), (2.1, 1.09), (2.45, 1.26),
             (2.75, 1.315), (3.05, 1.30), (3.4, 1.20), (3.8, 1.07), (4.12, 0.985), (4.30, 0.975), (4.36, 0.93), (4.38, 0.86)],
        belt=[(0.0, 0.48), (0.10, 0.62), (0.5, 0.72), (1.0, 0.80), (1.8, 0.86), (2.4, 0.875), (3.0, 0.90), (3.6, 0.93), (4.1, 0.95), (4.3, 0.94), (4.38, 0.84)],
        bottom=[(0.0, 0.26), (0.2, 0.15), (0.9, 0.14), (3.95, 0.15), (4.2, 0.25), (4.38, 0.36)],
        plan=[(0.0, 0.66), (0.1, 0.85), (0.35, 0.94), (0.88, 0.97), (1.5, 0.95), (2.6, 0.95), (3.2, 0.99), (3.45, 1.0), (4.0, 0.96), (4.3, 0.88), (4.38, 0.80)],
        roof_plan=[(1.80, 0.80), (2.6, 0.66), (3.4, 0.60), (4.12, 0.50)],
        dlo_rear=(3.50, 3.72), a_pillar=0.12, c_pillar=0.14, frame="Chrome", frame_w=0.025,
        section=dict(tuck=0.87, ts=0.58, topk=0.90, shelf=0.06, tumble=0.48, hood_n=1.8), arch_gap=0.12,
    ),
    "Stallion": dict(  # Mustang (S650): shark nose, long hood with bulge, fastback to a short deck, wide rear haunches
        cowl=1.95, deck=3.95, header=2.55, bl_top=3.05,
        top=[(0.0, 0.62), (0.05, 0.70), (0.12, 0.75), (0.5, 0.80), (1.0, 0.86), (1.5, 0.91), (1.95, 0.97), (2.25, 1.18), (2.55, 1.36),
             (2.85, 1.40), (3.05, 1.39), (3.4, 1.27), (3.7, 1.14), (3.95, 1.06), (4.3, 1.045), (4.65, 1.035), (4.76, 1.0), (4.81, 0.92)],
        belt=[(0.0, 0.58), (0.12, 0.70), (0.6, 0.79), (1.2, 0.86), (1.95, 0.92), (2.5, 0.95), (3.2, 0.98), (3.7, 1.0), (4.3, 1.02), (4.7, 0.98), (4.81, 0.90)],
        bottom=[(0.0, 0.30), (0.2, 0.16), (1.0, 0.15), (4.4, 0.17), (4.65, 0.27), (4.81, 0.40)],
        plan=[(0.0, 0.70), (0.1, 0.86), (0.4, 0.95), (0.95, 0.98), (1.6, 0.95), (2.9, 0.95), (3.5, 1.0), (4.2, 0.98), (4.6, 0.92), (4.81, 0.84)],
        roof_plan=[(1.95, 0.80), (2.7, 0.66), (3.4, 0.60), (3.95, 0.54)],
        dlo_rear=(3.50, 3.68), a_pillar=0.12, c_pillar=0.16, frame="Trim",
        section=dict(tuck=0.88, ts=0.62, topk=0.90, shelf=0.06, tumble=0.48, hood_n=1.6), arch_gap=0.10,
    ),
    "AvdiRS3": dict(  # Audi RS3 saloon: compact three-box, bulging quattro arches, short deck, black window line
        cowl=1.45, deck=3.85, header=2.20, bl_top=3.15,
        top=[(0.0, 0.55), (0.05, 0.63), (0.12, 0.68), (0.5, 0.77), (1.0, 0.88), (1.45, 0.97), (1.8, 1.18), (2.2, 1.37), (2.5, 1.41),
             (3.05, 1.40), (3.35, 1.30), (3.65, 1.17), (3.85, 1.09), (4.2, 1.075), (4.45, 1.06), (4.52, 1.0), (4.54, 0.92)],
        belt=[(0.0, 0.50), (0.12, 0.66), (0.6, 0.79), (1.45, 0.95), (2.2, 0.98), (3.0, 1.01), (3.8, 1.05), (4.3, 1.04), (4.54, 0.88)],
        bottom=[(0.0, 0.28), (0.2, 0.16), (0.9, 0.15), (4.1, 0.17), (4.38, 0.27), (4.54, 0.38)],
        plan=[(0.0, 0.68), (0.1, 0.86), (0.35, 0.96), (0.9, 1.0), (1.35, 0.95), (3.1, 0.95), (3.53, 1.0), (4.1, 0.96), (4.4, 0.88), (4.54, 0.80)],
        roof_plan=[(1.45, 0.82), (2.3, 0.72), (3.1, 0.70), (3.85, 0.60)],
        dlo_rear=(3.58, 3.70), a_pillar=0.12, frame="Trim",
        section=dict(tuck=0.86, ts=0.62, topk=0.90, shelf=0.06, tumble=0.44, hood_n=2.0, crease=0.016), arch_gap=0.08, tyre_k=1.03,
    ),
    "Suprema": dict(  # Supra (A80): low long nose, bubble cabin, steep rear glass, long flat tail under the hoop wing, rising beltline
        cowl=1.85, deck=3.75, header=2.45, bl_top=3.0,
        top=[(0.0, 0.46), (0.05, 0.54), (0.12, 0.58), (0.6, 0.70), (1.2, 0.78), (1.85, 0.86), (2.15, 1.06), (2.45, 1.23), (2.75, 1.275),
             (2.95, 1.27), (3.2, 1.20), (3.5, 1.09), (3.75, 1.0), (4.1, 0.99), (4.42, 0.98), (4.50, 0.94), (4.52, 0.86)],
        belt=[(0.0, 0.44), (0.12, 0.56), (0.6, 0.67), (1.2, 0.75), (1.85, 0.80), (2.6, 0.86), (3.5, 0.93), (4.2, 0.96), (4.45, 0.95), (4.52, 0.84)],
        bottom=[(0.0, 0.24), (0.2, 0.14), (1.0, 0.14), (4.15, 0.16), (4.4, 0.26), (4.52, 0.36)],
        plan=[(0.0, 0.62), (0.1, 0.82), (0.45, 0.94), (0.98, 0.98), (1.6, 0.95), (2.8, 0.96), (3.4, 1.0), (4.1, 0.97), (4.42, 0.88), (4.52, 0.80)],
        roof_plan=[(1.85, 0.78), (2.6, 0.64), (3.2, 0.60), (3.75, 0.52)],
        dlo_rear=(3.30, 3.52), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.56, topk=0.89, shelf=0.06, tumble=0.55, hood_n=1.8), arch_gap=0.10,
    ),
    "MercC63": dict(  # AMG C63 saloon (W206): the C-class body, wider arches, power domes, chrome window line
        trace=True, trace_from="MercC3", cowl=1.64, deck=4.11, header=2.34, bl_top=3.52,
        belt=[(0.0, 0.58), (0.15, 0.70), (0.6, 0.82), (1.64, 0.99), (2.0, 1.0), (3.0, 1.03), (4.0, 1.06), (4.5, 1.06), (4.74, 1.02), (4.84, 0.88)],
        bottom=[(0.0, 0.30), (0.2, 0.18), (0.9, 0.17), (4.45, 0.19), (4.7, 0.28), (4.84, 0.40)],
        plan=[(0.0, 0.70), (0.1, 0.87), (0.35, 0.96), (0.86, 1.0), (1.35, 0.95), (3.3, 0.95), (3.74, 1.0), (4.45, 0.96), (4.74, 0.88), (4.84, 0.80)],
        roof_plan=[(1.64, 0.80), (2.4, 0.70), (3.3, 0.68), (4.11, 0.60)],
        dlo_rear=(3.80, 3.92), a_pillar=0.12, frame="Chrome", frame_w=0.025,
        section=dict(tuck=0.87, ts=0.62, topk=0.91, shelf=0.06, tumble=0.42, hood_n=1.9, crease=0.016), arch_gap=0.08, tyre_k=1.02,
    ),
    "BmvM3": dict(  # BMW M3 (G80): upright three-box saloon, long hood, Hofmeister kink, short deck, black window surround
        cowl=1.65, deck=4.02, header=2.35, bl_top=3.30,
        top=[(0.0, 0.60), (0.05, 0.69), (0.12, 0.74), (0.5, 0.81), (1.0, 0.90), (1.65, 1.0), (2.0, 1.21), (2.35, 1.40), (2.65, 1.43),
             (3.2, 1.425), (3.5, 1.33), (3.8, 1.19), (4.02, 1.09), (4.4, 1.08), (4.70, 1.065), (4.77, 1.0), (4.79, 0.92)],
        belt=[(0.0, 0.56), (0.12, 0.72), (0.6, 0.82), (1.65, 0.98), (2.4, 1.0), (3.2, 1.02), (3.9, 1.05), (4.5, 1.05), (4.79, 0.88)],
        bottom=[(0.0, 0.30), (0.2, 0.17), (0.9, 0.16), (4.4, 0.18), (4.65, 0.27), (4.79, 0.40)],
        plan=[(0.0, 0.70), (0.1, 0.87), (0.35, 0.96), (0.85, 1.0), (1.35, 0.96), (3.3, 0.96), (3.71, 1.0), (4.4, 0.96), (4.7, 0.88), (4.79, 0.80)],
        roof_plan=[(1.65, 0.80), (2.4, 0.70), (3.3, 0.68), (4.02, 0.60)],
        dlo_rear=(3.72, 3.78), a_pillar=0.12, frame="Trim",
        section=dict(tuck=0.86, ts=0.62, topk=0.90, shelf=0.06, tumble=0.44, hood_n=1.9, crease=0.016), arch_gap=0.08, tyre_k=1.03,
    ),
    "NissonGTX": dict(  # GT-R (R35): bluff nose, tall body, short cabin with the kinked shark-fin C-pillar, high deck + wing
        cowl=1.70, deck=3.95, header=2.35, bl_top=3.0,
        top=[(0.0, 0.58), (0.05, 0.66), (0.12, 0.72), (0.5, 0.80), (1.0, 0.88), (1.70, 0.98), (2.0, 1.16), (2.35, 1.33), (2.65, 1.37),
             (2.9, 1.36), (3.2, 1.27), (3.6, 1.15), (3.95, 1.08), (4.3, 1.075), (4.62, 1.07), (4.68, 1.02), (4.71, 0.94)],
        belt=[(0.0, 0.54), (0.12, 0.70), (0.6, 0.80), (1.7, 0.93), (2.5, 0.96), (3.2, 0.99), (3.8, 1.02), (4.4, 1.03), (4.71, 0.92)],
        bottom=[(0.0, 0.28), (0.2, 0.15), (1.0, 0.14), (4.3, 0.16), (4.55, 0.26), (4.71, 0.38)],
        plan=[(0.0, 0.70), (0.1, 0.87), (0.4, 0.96), (0.96, 1.0), (1.5, 0.96), (3.2, 0.96), (3.74, 1.0), (4.3, 0.97), (4.6, 0.90), (4.71, 0.82)],
        roof_plan=[(1.70, 0.80), (2.5, 0.68), (3.2, 0.62), (3.95, 0.54)],
        dlo_rear=(3.30, 3.55), a_pillar=0.12, c_pillar=0.15, frame="Trim",
        section=dict(tuck=0.87, ts=0.60, topk=0.90, shelf=0.06, tumble=0.50, hood_n=1.8), arch_gap=0.08,
    ),
    "Ferrara812": dict(  # 812 Superfast: very long hood, cab-rearward fastback, raised front fenders, Kamm tail
        cowl=2.05, deck=3.85, header=2.60, bl_top=3.15,
        top=[(0.0, 0.46), (0.05, 0.55), (0.12, 0.60), (0.6, 0.72), (1.2, 0.81), (1.6, 0.86), (2.05, 0.93), (2.35, 1.10), (2.60, 1.24),
             (2.85, 1.276), (3.05, 1.27), (3.35, 1.17), (3.65, 1.07), (3.85, 1.02), (4.2, 1.01), (4.55, 1.0), (4.63, 0.95), (4.657, 0.88)],
        belt=[(0.0, 0.44), (0.12, 0.60), (0.6, 0.72), (1.2, 0.82), (2.05, 0.88), (2.7, 0.90), (3.3, 0.94), (3.7, 0.98), (4.3, 0.98), (4.657, 0.86)],
        bottom=[(0.0, 0.24), (0.2, 0.13), (1.0, 0.12), (4.25, 0.14), (4.5, 0.24), (4.657, 0.36)],
        plan=[(0.0, 0.62), (0.1, 0.82), (0.45, 0.94), (1.0, 0.98), (1.7, 0.94), (3.0, 0.95), (3.72, 1.0), (4.3, 0.96), (4.6, 0.86), (4.657, 0.80)],
        roof_plan=[(2.05, 0.78), (2.7, 0.62), (3.3, 0.56), (3.85, 0.50)],
        valley=[(0.15, 0.0), (0.4, 0.025), (1.6, 0.025), (2.0, 0.0), (4.657, 0.0)],
        dlo_rear=(3.30, 3.48), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.52, topk=0.88, shelf=0.06, tumble=0.55, hood_n=1.6), arch_gap=0.10,
    ),
    "Porshe991": dict(  # 911 (992): frog-eye front fenders over a low frunk, one continuous roof-to-tail slope, rear engine haunches
        cowl=1.55, deck=3.45, header=2.15, bl_top=2.75,
        top=[(0.0, 0.50), (0.05, 0.57), (0.12, 0.62), (0.4, 0.69), (1.0, 0.78), (1.55, 0.86), (1.85, 1.06), (2.15, 1.25), (2.4, 1.295),
             (2.75, 1.27), (3.1, 1.20), (3.45, 1.11), (3.8, 1.02), (4.1, 0.95), (4.35, 0.89), (4.46, 0.83), (4.50, 0.75)],
        belt=[(0.0, 0.48), (0.12, 0.61), (0.4, 0.68), (1.0, 0.77), (1.55, 0.83), (2.2, 0.85), (2.9, 0.89), (3.4, 0.92), (3.9, 0.92), (4.3, 0.87), (4.50, 0.73)],
        bottom=[(0.0, 0.26), (0.2, 0.14), (0.9, 0.13), (4.1, 0.15), (4.35, 0.24), (4.50, 0.36)],
        plan=[(0.0, 0.62), (0.1, 0.82), (0.45, 0.93), (0.93, 0.96), (1.5, 0.92), (2.6, 0.93), (3.15, 0.99), (3.38, 1.0), (4.0, 0.97), (4.4, 0.88), (4.50, 0.80)],
        roof_plan=[(1.55, 0.76), (2.3, 0.62), (2.9, 0.58), (3.45, 0.50)],
        valley=[(0.08, 0.0), (0.3, 0.06), (1.2, 0.05), (1.5, 0.0), (4.5, 0.0)],
        dlo_rear=(3.18, 3.32), a_pillar=0.12, c_pillar=0.12, frame="Chrome", frame_w=0.022,
        section=dict(tuck=0.88, ts=0.56, topk=0.88, shelf=0.06, tumble=0.58, hood_n=1.5), arch_gap=0.10,
    ),
    "CorvettZR1": dict(  # Corvette C8: mid-engine cab-forward wedge, short cabin, long rear deck over the engine, big side scoops
        cowl=1.35, deck=2.95, header=2.05, bl_top=2.75,
        top=[(0.0, 0.44), (0.05, 0.52), (0.12, 0.56), (0.5, 0.68), (1.0, 0.78), (1.35, 0.84), (1.7, 1.03), (2.05, 1.19), (2.35, 1.235),
             (2.65, 1.225), (2.95, 1.19), (3.3, 1.13), (3.8, 1.07), (4.3, 1.04), (4.6, 0.99), (4.685, 0.90)],
        belt=[(0.0, 0.42), (0.12, 0.55), (0.5, 0.66), (1.0, 0.76), (1.35, 0.81), (2.0, 0.85), (2.6, 0.92), (3.2, 0.99), (3.8, 1.01), (4.4, 0.99), (4.685, 0.88)],
        bottom=[(0.0, 0.22), (0.2, 0.12), (1.0, 0.11), (4.2, 0.13), (4.5, 0.22), (4.685, 0.34)],
        plan=[(0.0, 0.60), (0.1, 0.80), (0.5, 0.93), (1.0, 0.96), (1.6, 0.92), (2.6, 0.92), (3.3, 1.0), (3.72, 1.0), (4.3, 0.96), (4.6, 0.88), (4.685, 0.82)],
        roof_plan=[(1.35, 0.78), (2.1, 0.64), (2.6, 0.58), (2.95, 0.54)],
        valley=[(0.1, 0.0), (0.3, 0.03), (1.1, 0.03), (1.35, 0.0), (3.0, 0.0), (3.4, 0.02), (4.2, 0.02), (4.5, 0.0)],
        dlo_rear=(2.60, 2.80), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.50, topk=0.88, shelf=0.07, tumble=0.58, hood_n=1.6), arch_gap=0.10,
    ),
    "AvdiR8": dict(  # R8: mid-engine, low nose, cab-forward bubble, flying-buttress rear sloping to a high square tail
        cowl=1.40, deck=3.0, header=2.05, bl_top=2.80,
        top=[(0.0, 0.46), (0.05, 0.54), (0.12, 0.58), (0.5, 0.71), (1.0, 0.81), (1.40, 0.87), (1.75, 1.05), (2.05, 1.19), (2.35, 1.24),
             (2.7, 1.225), (3.0, 1.18), (3.4, 1.12), (3.9, 1.08), (4.25, 1.05), (4.38, 1.0), (4.43, 0.90)],
        belt=[(0.0, 0.44), (0.12, 0.57), (0.5, 0.69), (1.0, 0.79), (1.4, 0.84), (2.2, 0.88), (2.9, 0.96), (3.5, 1.0), (4.2, 0.99), (4.43, 0.88)],
        bottom=[(0.0, 0.24), (0.2, 0.13), (1.0, 0.12), (4.0, 0.14), (4.28, 0.23), (4.43, 0.34)],
        plan=[(0.0, 0.62), (0.1, 0.82), (0.45, 0.94), (0.9, 0.97), (1.5, 0.93), (2.6, 0.94), (3.2, 1.0), (3.55, 1.0), (4.1, 0.96), (4.38, 0.88), (4.43, 0.82)],
        roof_plan=[(1.40, 0.78), (2.1, 0.64), (2.6, 0.60), (3.0, 0.56)],
        valley=[(0.1, 0.0), (0.3, 0.03), (1.1, 0.03), (1.4, 0.0), (4.43, 0.0)],
        dlo_rear=(2.62, 2.85), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.52, topk=0.88, shelf=0.07, tumble=0.56, hood_n=1.6), arch_gap=0.10,
    ),
    "Hurricane": dict(  # Huracan: pure wedge, one straight line from the nose tip to the roof and one from the roof to the tail
        cowl=1.45, deck=2.85, header=2.15, bl_top=2.65,
        top=[(0.0, 0.40), (0.05, 0.47), (0.12, 0.51), (0.5, 0.63), (1.0, 0.75), (1.45, 0.84), (1.8, 1.02), (2.15, 1.18), (2.38, 1.22),
             (2.6, 1.205), (2.85, 1.17), (3.3, 1.10), (3.8, 1.04), (4.3, 0.98), (4.5, 0.95), (4.55, 0.87)],
        belt=[(0.0, 0.38), (0.12, 0.50), (0.5, 0.61), (1.0, 0.73), (1.45, 0.81), (2.2, 0.86), (2.8, 0.91), (3.5, 0.95), (4.3, 0.94), (4.55, 0.85)],
        bottom=[(0.0, 0.20), (0.2, 0.11), (1.0, 0.10), (4.2, 0.12), (4.45, 0.21), (4.55, 0.32)],
        plan=[(0.0, 0.58), (0.1, 0.80), (0.5, 0.93), (0.98, 0.96), (1.6, 0.92), (2.6, 0.93), (3.3, 1.0), (3.6, 1.0), (4.2, 0.96), (4.5, 0.88), (4.55, 0.82)],
        roof_plan=[(1.45, 0.76), (2.2, 0.62), (2.6, 0.58), (2.85, 0.54)],
        valley=[(0.1, 0.0), (0.3, 0.025), (1.2, 0.025), (1.45, 0.0), (4.55, 0.0)],
        dlo_rear=(2.55, 2.78), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.48, topk=0.86, shelf=0.07, tumble=0.60, hood_n=1.6), arch_gap=0.10,
    ),
    "McLaronP1": dict(  # P1: teardrop canopy on a very low body, huge front ducts, long tapering engine deck to the wing
        cowl=1.30, deck=3.10, header=2.05, bl_top=2.80,
        top=[(0.0, 0.40), (0.05, 0.47), (0.12, 0.50), (0.5, 0.60), (1.0, 0.68), (1.30, 0.73), (1.7, 0.98), (2.05, 1.15), (2.32, 1.188),
             (2.6, 1.17), (2.9, 1.11), (3.10, 1.05), (3.5, 1.0), (4.0, 0.98), (4.4, 0.97), (4.55, 0.94), (4.588, 0.86)],
        belt=[(0.0, 0.38), (0.12, 0.49), (0.5, 0.58), (1.0, 0.66), (1.3, 0.70), (2.2, 0.80), (3.0, 0.90), (3.6, 0.94), (4.4, 0.93), (4.588, 0.84)],
        bottom=[(0.0, 0.20), (0.2, 0.11), (1.0, 0.10), (4.25, 0.12), (4.48, 0.21), (4.588, 0.32)],
        plan=[(0.0, 0.58), (0.1, 0.80), (0.5, 0.93), (1.0, 0.96), (1.6, 0.92), (2.6, 0.92), (3.3, 1.0), (3.67, 1.0), (4.3, 0.96), (4.55, 0.88), (4.588, 0.84)],
        roof_plan=[(1.30, 0.74), (2.1, 0.58), (2.6, 0.50), (3.10, 0.40)],
        valley=[(0.1, 0.0), (0.3, 0.03), (1.0, 0.03), (1.3, 0.0), (4.588, 0.0)],
        dlo_rear=(2.70, 2.95), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.48, topk=0.86, shelf=0.10, tumble=0.70, hood_n=1.5), arch_gap=0.10,
    ),
    "Chyron": dict(  # Chiron: horseshoe nose, short domed cabin, long engine deck, high tail with the wing
        cowl=1.45, deck=3.00, header=2.15, bl_top=2.78,
        top=[(0.0, 0.48), (0.05, 0.58), (0.12, 0.63), (0.5, 0.72), (1.0, 0.80), (1.45, 0.86), (1.8, 1.04), (2.15, 1.17), (2.42, 1.212),
             (2.7, 1.20), (3.0, 1.15), (3.5, 1.08), (4.0, 1.04), (4.4, 1.02), (4.52, 0.98), (4.544, 0.90)],
        belt=[(0.0, 0.46), (0.12, 0.61), (0.5, 0.70), (1.0, 0.78), (1.45, 0.84), (2.4, 0.88), (3.2, 0.95), (3.8, 0.99), (4.4, 0.98), (4.544, 0.88)],
        bottom=[(0.0, 0.24), (0.2, 0.12), (1.0, 0.11), (4.15, 0.13), (4.42, 0.23), (4.544, 0.34)],
        plan=[(0.0, 0.62), (0.1, 0.82), (0.5, 0.94), (0.95, 0.97), (1.6, 0.94), (2.6, 0.94), (3.3, 1.0), (3.66, 1.0), (4.2, 0.97), (4.5, 0.90), (4.544, 0.84)],
        roof_plan=[(1.45, 0.76), (2.2, 0.62), (2.7, 0.56), (3.00, 0.50)],
        valley=[(0.1, 0.0), (0.3, 0.02), (1.2, 0.02), (1.45, 0.0), (4.544, 0.0)],
        dlo_rear=(2.65, 2.85), a_pillar=0.12, c_pillar=0.14, frame="Trim",
        section=dict(tuck=0.88, ts=0.52, topk=0.88, shelf=0.07, tumble=0.58, hood_n=1.6), arch_gap=0.10,
    ),
    "BmvM44": dict(
        trace=True, cowl=1.50, deck=4.45, header=2.30, bl_top=3.30,
        belt=[(0.0, 0.50), (0.12, 0.68), (0.5, 0.76), (1.0, 0.86), (1.5, 0.955), (2.5, 1.00), (3.5, 1.04), (4.2, 1.07), (4.55, 1.08), (4.72, 1.02), (4.783, 0.80)],
        bottom=[(0.0, 0.30), (0.20, 0.17), (0.9, 0.17), (4.3, 0.19), (4.6, 0.26), (4.783, 0.40)],
        plan=[(0.0, 0.66), (0.08, 0.84), (0.3, 0.94), (0.85, 1.0), (1.4, 0.98), (2.3, 0.975), (3.4, 0.985), (3.75, 1.0), (4.3, 0.97), (4.65, 0.90), (4.783, 0.80)],
        roof_plan=[(1.5, 0.80), (2.4, 0.70), (3.4, 0.66), (4.2, 0.58), (4.45, 0.54)],
        dlo_rear=(3.95, 3.98), a_pillar=0.12, crown=0.05, ws_lag=0.12, bl_lag=0.12,
        section=dict(tuck=0.86, ts=0.62, topk=0.90, shelf=0.05, tumble=0.45, hood_n=2.0), arch_gap=0.07, tyre_k=1.05,
    ),
}


def apply_shape(car_id):
    c = CARS[car_id]
    s = SHAPE[car_id]
    c["id"] = car_id
    c["shape"] = s
    for k in ("bottom", "plan", "arch_gap"):
        if k in s:
            c[k] = s[k]
    c.update(s.get("c_over", {}))
    if s.get("tyre_k") and not c.get("_tyre0"):
        c["_tyre0"] = c["tyre"]
        c["tyre"] = c["tyre"] * s["tyre_k"]
        c["rim"] = c["rim"] * s["tyre_k"]
    sh = Shell3(dict(c))
    # keep the coarse spec curves the detail pass reads consistent with the new body
    xs_c = [s["cowl"], (s["cowl"] + s.get("header", s["cowl"] + 0.7)) / 2, s.get("header", s["cowl"] + 0.7)]
    bl_top = s.get("bl_top", s["deck"] - 0.8)
    xs_c += [(xs_c[-1] + bl_top) / 2, bl_top, (bl_top + s["deck"]) / 2, s["deck"]]
    c["cabin"] = [(x, sh.zt(x)) for x in xs_c]
    Lm = c["L"]
    body_top = [(x, sh.zsh(x) + 0.012 if sh.in_cabin(x) else sh.zt(x) - lin(sh.valley_m, x)) for x in (0, 0.08, 0.36, 1.0, s["cowl"], (s["cowl"] + s["deck"]) / 2, s["deck"], Lm - 0.15, Lm)]
    # the tail lamps are fitted under top[-2]: use the deck height over the last half metre
    zr = max(sh.zt(Lm - 0.6 + 0.05 * i) if not sh.in_cabin(Lm - 0.6 + 0.05 * i) else sh.zsh(Lm - 0.6 + 0.05 * i) for i in range(11))
    body_top[-2] = (Lm - 0.15, zr + 0.03)
    c["top"] = body_top
    fit_front(c, sh)
    return c


def fit_front(c, sh):
    """Scale the front graphics (lamps, grille, intakes, lip) sideways so they sit on this nose's face
    instead of wrapping onto the fenders."""
    s_ = c["shape"]
    # move graphics that poke above the hood's leading edge down onto the fascia
    edge = min(sh.zt(x) for x in (0.12, 0.16, 0.20)) - s_.get("lamp_gap", 0.03)
    lamp_top = max(b for a, b in c["head_housing"])
    dz = max(-0.06, min(0.0, edge - lamp_top))
    if dz < 0:
        for key in ("head_housing", "drl"):
            c[key] = [(a, b + dz) for a, b in c[key]]
        c["projectors"] = [(a, b + dz) for a, b in c["projectors"]]
    for key in ("grille_c", "kidneys"):
        if c.get(key):
            top_ = max(b for a, b in c[key])
            d2 = max(-0.06, min(0.0, edge + 0.01 - top_))
            if d2 < 0:  # squash from the top, keep the bottom edge
                bot_ = min(b for a, b in c[key])
                k_ = (top_ + d2 - bot_) / (top_ - bot_)
                c[key] = [(a, bot_ + (b - bot_) * k_) for a, b in c[key]]
    sec = sh.section_m(s_.get("fit_x", 0.16))[0]

    def width_at(z):
        best = 0.0
        for (x0, z0), (x1, z1) in zip(sec, sec[1:]):
            if (z0 - z) * (z1 - z) <= 0 and z0 != z1:
                best = max(best, x0 + (x1 - x0) * (z - z0) / (z1 - z0))
        return best

    def scale_list(key, polys, f):
        if key not in c or not c[key]:
            return
        if polys:
            c[key] = [[(a * f, b) for a, b in poly] for poly in c[key]]
        else:
            c[key] = [(a * f, b) for a, b in c[key]]

    lamp = c["head_housing"]
    lx = max(abs(a) for a, b in lamp)
    lz = max(b for a, b in lamp)
    fl = min(1.0, 1.0 * width_at(sum(b for a, b in lamp) / len(lamp)) / lx)
    for key in ("head_housing", "drl", "projectors"):
        scale_list(key, False, fl)
    for key, polys in (("grille_c", False), ("grille2_c", False), ("kidneys", False), ("intakes", True), ("lip", False)):
        if not c.get(key):
            continue
        pts = [p for poly in c[key] for p in poly] if polys else c[key]
        mx = max(abs(a) for a, b in pts)
        zm = sum(b for a, b in pts) / len(pts)
        f = min(1.0, 0.96 * width_at(zm) / mx) if mx > 0 else 1.0
        scale_list(key, polys, f)
    return fl


class _ShellFactory:
    """detailcars.build_car calls Shell2(c); hand it the shaped shell instead."""

    def __call__(self, c):
        return Shell3(c)


def install():
    D["Shell2"] = _ShellFactory()
    D["build_greenhouse"] = build_greenhouse3


# ------------------------------------------------------------------ previews


def _load(path):
    import numpy as np

    im = bpy.data.images.load(path)
    w, h = im.size
    return np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)


def _resize(px, w, h):
    import numpy as np

    yi = (np.arange(h) * px.shape[0] / h).astype(int).clip(0, px.shape[0] - 1)
    xi = (np.arange(w) * px.shape[1] / w).astype(int).clip(0, px.shape[1] - 1)
    return px[yi][:, xi]


def _save(px, path):
    img = bpy.data.images.new("out", px.shape[1], px.shape[0], alpha=True)
    img.pixels = px.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def preview(car_id, sh):
    """Reference side view / orthographic side render at the same scale / 3/4 front, 3/4 rear, front."""
    import numpy as np

    gm = bpy.data.materials.get("Glass")  # preview only (exported already): see-through-ish glass reads as windows
    if gm and gm.node_tree:
        b_ = gm.node_tree.nodes["Principled BSDF"]
        b_.inputs["Base Color"].default_value = (0.16, 0.19, 0.22, 1)
        b_.inputs["Metallic"].default_value = 0.2
    W_ = 1200
    hz = sh.Z(sh.roofmax)
    span = sh.L * 1.04
    side_h = int(W_ * hz * 1.3 / span)
    base = os.path.join(PREVIEW_DIR, car_id)
    D["render_preview"](base + "_s.png", False, views=[((40, 0, hz * 0.6), (0, 0, hz * 0.6), "ORTHO", span)], res=(W_, side_h))
    D["render_preview"](base + "_v.png", False, views=[
        ((-10.5, -12.5, 4.2), (0, -0.9, 1.5), "PERSP", 50),
        ((10.0, 12.5, 4.6), (0, 0.9, 1.6), "PERSP", 50),
        ((0, -40, hz * 0.55), (0, 0, hz * 0.55), "ORTHO", sh.W * 1.25)], res=(400, 300))
    rows = [_load(base + "_v.png"), _load(base + "_s.png")]  # bottom-up stacking
    ref_png = os.path.join(TRACE_DIR, f"{car_id}_side.png")
    if os.path.exists(ref_png):
        ref = _load(ref_png)
        rw = int(W_ / 1.04)
        rh = int(ref.shape[0] * rw / ref.shape[1])
        canvas = np.ones((rh, W_, 4), dtype=np.float32)
        x0 = (W_ - rw) // 2
        canvas[:, x0:x0 + rw] = _resize(ref, rw, rh)
        rows.append(canvas)
    _save(np.concatenate(rows, axis=0), base + ".png")
    if "--closeup" in sys.argv:
        D["render_preview"](base + "_close.png", False, views=[((-6.5, -9.0, 3.2), (0, -sh.L / 2 + 1.2, 1.4), "PERSP", 50), ((6.0, 9.0, 3.4), (0, sh.L / 2 - 1.2, 1.6), "PERSP", 50)], res=(640, 420))
    for p in (base + "_s.png", base + "_v.png"):
        os.remove(p)


def join_frames():
    """Window surrounds made in build_greenhouse3 join the Trim / Chrome part."""
    for fr in D.get("_frames", []):
        name = fr.name.split("_frame")[0]
        target = bpy.data.objects.get(name)
        if target is None:
            fr.name = fr.data.name = name
            continue
        for o in bpy.context.selected_objects:
            o.select_set(False)
        target.select_set(True)
        fr.select_set(True)
        bpy.context.view_layer.objects.active = target
        bpy.ops.object.join()
    D["_frames"] = []


def main():
    import time

    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    noexport = "--noexport" in args
    ids = [a for a in args if not a.startswith("--")] or [i for i in CARS if i in SHAPE]
    install()
    export_path = os.path.join(HERE, "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    log = []
    for car_id in ids:
        t0 = time.time()
        try:
            apply_shape(car_id)
            D["_frames"] = []
            sh, result = D["build_car"](car_id, False)
            join_frames()
            if not noexport:
                ens["export"]("Nafis", f"{car_id}Car")
            preview(car_id, sh)
            tr = result["triangles"]
            log.append(f"{car_id}: {time.time() - t0:.0f}s size {result['size']} tris {result['total']} parts {tr}")
        except Exception as e:
            import traceback

            log.append(f"{car_id}: FAILED {e}\n{traceback.format_exc()}")
        print(log[-1], flush=True)
    with open(os.path.join(PREVIEW_DIR, "shapecars-log.txt"), "a", encoding="utf-8") as fh:
        fh.write("\n".join(log) + "\n")


if __name__ == "__main__":
    main()
