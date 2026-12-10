"""Hyundra Elantis N v13 (2024 Elantra N CN7 facelift, Performance Blue).

v13 = v12 geometry + LOD tiers and budget report. Decisions (2026-12-10): 1 Blender unit = 1 m,
4 studs per metre, nose -Y, Z up, origin at ground midway between the axles. LOD0 budget 60,000
triangles; LOD1 30,000, LOD2 12,000, LOD3 3,000 (exported as ElantisN_v13_LOD1..3.fbx).
Blender -> Roblox conversion (X, Y, Z) -> (-4X, 4Z, 4Y) is what the FBX export applies
(axis_forward -Z, axis_up Y, bake_space_transform), applied once. Shape still needs work
against the top-down reference; see the report for the bounds check.

Earlier notes (v10 attempt 3 lineage):

Attempt 1 (scrapped/build_elantis_n_v10_1.py): generic boxy coupe, scrapped.
Attempt 2 (scrapped/build_elantis_n_v10_2.py): silhouette right (pointed nose, long DLO,
fastback roof) but no identity: side facets invisible in clay, boxy tail, flat lamps.
Attempt 3 keeps attempt 2's silhouette curves (the part that passed the side/top check)
and rebuilds layer C (deep planar side facets with a raised ridge on the upper line),
the rear volume (strong plan taper, lamp ledge over an undercut, bumper below) and
the light units, with readable dark-grey forged rims.

Run headless:
    blender-launcher.exe --background --factory-startup --python build_elantis_n_v10_3.py -- <out_dir> <name> [--export]

Units: everything is authored in metres from the parameter file, then scaled once by
S = 4 studs per metre (scale_studs_per_meter in all_vehicle_parameters.json).
Axes: X lateral (+X = car's left), Y longitudinal with the nose toward -Y, Z up,
ground at Z=0, origin midway between the axles.

Layers (brief section 3):
 A  proportion cage: wheel centres, tyre envelopes, overhangs and every landmark curve
    below (ZBOT, ZSH, XSH, XMAX, ZBELT, XRAIL, HDC, ZC, GE, ZDLO, L1, L2) traced by eye
    from the three local photos (front_straight.png, front34.png, rear34.webp).
 B  body skin: one welded half-shell (mirrored) of hand-authored sections; wheel openings
    are the body's lower edge rising round each tyre envelope, with a returned lip and tubs.
 C  side sculpting: the two diagonal lines L1/L2 are body rows that swap at their crossing,
    with real offsets (surface normal changes), not decals.
 D/E front and rear fascia: landmark quad nets with true holes, rims, inner walls, backing.
 F  greenhouse: windscreen, roof and rear glass share the welded shell; side glass rows.
 G  wheels: tyre, multi-spoke rim, disc and non-rotating red caliper as separate meshes.
"""

import bisect
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = ARGV[0] if len(ARGV) > 0 else os.path.join(REPO, "art", "preview")
NAME = ARGV[1] if len(ARGV) > 1 else "ElantisN_v13"
DO_EXPORT = "--export" in ARGV
PFX = "EN10_"

# ---------------------------------------------------------------- fixed inputs (metres)
S = 4.0                      # studs per metre
L_ALL = 4.67614
W_ALL = 1.82626
H_ALL = 1.41478
WB = 2.72034
TRACK_F = 1.58496
TRACK_R = 1.57988
GC = 0.1397
TYRE_D = 0.6541
WR = TYRE_D / 2
TYRE_W = 0.245
RIM_R = 0.4826 / 2
FA = -WB / 2                 # front axle y (nose toward -Y)
RA = WB / 2
FRONT_OH = 0.930             # split of the 1.9558 m combined overhang, from the photos
REAR_OH = 1.9558 - FRONT_OH
Y_FRONT = FA - FRONT_OH      # -2.29017
Y_REAR = RA + REAR_OH        # 2.38597
BF0 = 0.240                  # plan-view nose: fascia centre ahead of the loft end
BR0 = 0.150
Y_F = Y_FRONT + BF0          # front end of the side loft
Y_R = Y_REAR - BR0           # rear end of the side loft
ARCH_R = 0.385
RAMP = 0.035


def lerp(a, b, t):
    return a + (b - a) * t


def clamp(v, a, b):
    return max(a, min(b, v))


def smoothstep(a, b, x):
    t = clamp((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def pchip(pts):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    n = len(xs)
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1 = 2 * h[i] + h[i - 1]
            w2 = h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(x):
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = min(bisect.bisect_right(xs, x) - 1, n - 2)
        hh = h[i]
        t = (x - xs[i]) / hh
        t2, t3 = t * t, t * t * t
        return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * hh * m[i]
                + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * hh * m[i + 1])
    return f


# ---------------------------------------------------------------- layer A: landmark curves
ZBOT = pchip([(Y_F, 0.160), (-1.85, 0.160), (-1.0, 0.150), (0.0, 0.145), (1.0, 0.150),
              (1.8, 0.215), (Y_R, 0.270)])
ZSH = pchip([(Y_F, 0.625), (-1.95, 0.665), (-1.75, 0.725), (-1.36, 0.790), (-0.9, 0.830),
             (0.0, 0.868), (0.9, 0.900), (1.5, 0.925), (1.9, 0.935), (2.1, 0.930), (Y_R, 0.915)])
XSH = pchip([(Y_F, 0.715), (-1.95, 0.780), (-1.82, 0.835), (-1.65, 0.865), (-1.36, 0.880),
             (-0.9, 0.872), (0.0, 0.864), (0.9, 0.870), (1.36, 0.884), (1.8, 0.876),
             (2.05, 0.825), (Y_R, 0.722)])
XMAX = pchip([(Y_F, 0.735), (-1.95, 0.800), (-1.82, 0.855), (-1.65, 0.893), (-1.36, 0.906),
              (-1.05, 0.898), (-0.7, 0.884), (0.3, 0.882), (0.85, 0.892), (1.36, 0.906),
              (1.75, 0.898), (2.0, 0.862), (Y_R, 0.740)])
ZBELT = pchip([(Y_F, 0.680), (-1.5, 0.820), (-0.9, 0.915), (0.0, 0.955), (0.8, 0.990),
               (1.3, 1.025), (1.62, 1.045), (2.0, 1.056), (Y_R, 1.050)])
XRAIL = pchip([(Y_F, 0.450), (-1.5, 0.550), (-0.95, 0.655), (-0.40, 0.645), (0.2, 0.628),
               (0.8, 0.622), (1.3, 0.632), (1.7, 0.640), (2.0, 0.610), (Y_R, 0.545)])
HDC = pchip([(Y_F, 0.695), (-1.85, 0.770), (-1.5, 0.855), (-1.2, 0.900), (-0.98, 0.922),
             (-0.6, 0.935), (-0.2, 0.930), (1.2, 0.950), (1.45, 0.990), (1.70, 1.030),
             (2.0, 1.050), (2.15, 1.058), (Y_R, 1.064)])
HCR = pchip([(Y_F, 0.015), (-1.7, 0.045), (-0.9, 0.060), (0.0, 0.050), (1.5, 0.040), (Y_R, 0.030)])
ZC = pchip([(-1.04, 0.900), (-0.99, 0.928), (-0.70, 1.080), (-0.40, 1.235), (-0.15, 1.352),
            (0.05, 1.402), (0.25, 1.4147), (0.55, 1.405), (0.80, 1.365), (1.05, 1.280),
            (1.35, 1.175), (1.62, 1.090), (1.76, 1.050), (1.82, 1.030)])
GE = pchip([(-1.04, 0.840), (-0.92, 0.925), (-0.60, 1.090), (-0.30, 1.245), (-0.08, 1.325),
            (0.15, 1.345), (0.55, 1.335), (0.80, 1.285), (1.10, 1.200), (1.40, 1.110),
            (1.64, 1.050), (1.78, 0.990)])
ZDLO = pchip([(-0.92, 0.925), (-0.60, 1.060), (-0.30, 1.200), (-0.08, 1.287), (0.15, 1.306),
              (0.50, 1.297), (0.85, 1.235), (1.15, 1.150), (1.45, 1.077), (1.62, 1.052)])
Y_HDR = -0.15      # windscreen header
Y_RHDR = 0.80      # rear glass header
G_Y0, G_Y1 = -1.04, 1.82
DLO_Y0, DLO_Y1 = -0.93, 1.62

# side character lines (layer C), traced from rear34.webp
L1A, L1B = (-1.00, 0.80), (0.95, 0.50)   # from the front fender, falling rearward
L2A, L2B = (-0.85, 0.40), (2.00, 0.90)   # from the lower front door, rising to the lamp


def L1(y):
    return L1A[1] + (L1B[1] - L1A[1]) * (y - L1A[0]) / (L1B[0] - L1A[0])


def L2(y):
    return L2A[1] + (L2B[1] - L2A[1]) * (y - L2A[0]) / (L2B[0] - L2A[0])


_s1 = (L1B[1] - L1A[1]) / (L1B[0] - L1A[0])
_s2 = (L2B[1] - L2A[1]) / (L2B[0] - L2A[0])
YX = (L2A[1] - _s2 * L2A[0] - L1A[1] + _s1 * L1A[0]) / (_s1 - _s2)


def tent(y, a, p, b):
    if y <= a or y >= b:
        return 0.0
    return (y - a) / (p - a) if y < p else (b - y) / (b - p)


def HD(x, y):
    return HDC(y) - HCR(y) * (x / 0.8) ** 2


def G(x, y):
    if y < G_Y0 or y > G_Y1:
        return -9.0
    s = min(1.0, abs(x) / XRAIL(y))
    return GE(y) + (ZC(y) - GE(y)) * (1 - s * s)


def ztop(x, y):
    return max(HD(x, y), G(x, y))


def side_base(y, z):
    zb, zs, xm, xs = ZBOT(y), ZSH(y), XMAX(y), XSH(y)
    xr = xm - 0.035
    z3 = zb + 0.15
    zm = z3 + 0.55 * (zs - z3)
    f = pchip([(zb, xr - 0.02), (zb + 0.065, xr), (z3, xm - 0.010), (zm, xm), (zs, xs)])
    return f(z)


def crease(y):
    zb, zs = ZBOT(y), ZSH(y)
    z3 = zb + 0.15
    Ad = z3 + 0.66 * (zs - z3)
    Bd = z3 + 0.33 * (zs - z3)
    p1 = smoothstep(-1.15, -1.0, y) * (1 - smoothstep(0.95, 1.10, y))
    p2 = smoothstep(-1.0, -0.85, y) * (1 - smoothstep(2.0, 2.15, y))
    l1, l2 = L1(y), L2(y)
    if p1 > 0 and p2 > 0:
        if l1 >= l2:
            up, pu, lo, pl = l1, p1, l2, p2
        else:
            up, pu, lo, pl = l2, p2, l1, p1
        zA, zB = lerp(Ad, up, pu), lerp(Bd, lo, pl)
    elif p1 > 0:
        zA, zB = lerp(Ad, l1, p1), Bd
    elif p2 > 0:
        zA, zB = lerp(Ad, l2, p2), Bd
    else:
        zA, zB = Ad, Bd
    zA = min(zA, zs - 0.035)
    zB = clamp(zB, z3 + 0.035, zA)
    tf = 0.070 * tent(y, -0.85, -0.35, YX)
    tr = 0.055 * tent(y, YX, 0.70, 0.95)
    tk = 0.032 * clamp((y - 0.70) / 0.25, 0, 1) * clamp((2.05 - y) / 0.45, 0, 1)
    oB = -(tf + tr + tk)
    o3b = -(0.30 * (tf + tr) + tk)
    o3 = -0.5 * tk
    # raised ridge on the upper line so it catches light as a sharp convex fold
    oA = 0.014 * (tent(y, -1.0, -0.35, YX) + tent(y, YX, 0.70, 0.95)) + 0.010 * (tk / 0.032)
    return zA, zB, oB, o3b, o3, oA


def arch_edge(y):
    for cy, zt in ((FA, 0.785), (RA, 0.800)):
        d = abs(y - cy)
        if d <= ARCH_R:
            return WR + math.sqrt(max(0.0, ARCH_R ** 2 - d * d)), zt
        if d <= ARCH_R + RAMP:
            t = (d - ARCH_R) / RAMP
            return lerp(WR, ZBOT(y), t), zt
    return None, None


def in_arch_zone(y):
    return any(abs(y - cy) <= ARCH_R + RAMP + 1e-6 for cy in (FA, RA))


NROW = 21
SIDE_SHARP_ROWS = (5, 6, 7, 9, 11)


def section(y):
    """Half section (x >= 0) rows bottom -> centre, plus info."""
    zb, zs, xs = ZBOT(y), ZSH(y), XSH(y)
    zA, zB, oB, o3b, o3, oA = crease(y)
    z3 = zb + 0.15
    rz = [None, zb, zb + 0.02, zb + 0.065, z3, 0.5 * (z3 + zB), zB, zA, 0.5 * (zA + zs)]
    offs = [0, 0, 0, 0, o3, o3b, oB, oA, 0]
    P = [None] * NROW
    for j in range(1, 9):
        P[j] = (side_base(y, rz[j]) + offs[j], rz[j])
    P[9] = (xs, zs)
    P[10] = (xs - 0.032, zs + 0.035)
    P[0] = (P[1][0] - 0.12, zb + 0.004)
    ze, zt = arch_edge(y)
    arch = ze is not None and ze > zb + 1e-5
    if arch:
        for j in range(1, 9):
            z = rz[j]
            if z < zt:
                z2 = ze + (z - zb) / (zt - zb) * (zt - ze)
                fl = 0.007 * max(0.0, 1 - (z2 - ze) / 0.05)
                P[j] = (side_base(y, z2) + offs[j] + fl, z2)
        P[0] = (P[1][0] - 0.05, ze + 0.012)
    # top rows
    xb = xs - 0.075
    zbelt = max(ZBELT(y), zs + 0.06)
    k0 = Vector((xb, zbelt))
    xr = XRAIL(y)
    k4 = Vector((xr, ztop(xr, y)))
    dz = k4.y - zbelt
    wg = smoothstep(0.02, 0.06, dz) if DLO_Y0 < y < DLO_Y1 + 0.02 else 0.0
    seg = (k4 - k0).length
    t1g = min(0.3, 0.012 / max(seg, 1e-6))
    t3g = clamp((ZDLO(y) - zbelt) / dz if dz > 1e-6 else 0.0, t1g + 0.02, 0.97)
    t1 = lerp(0.25, t1g, wg)
    t3 = lerp(0.75, t3g, wg)
    t2 = 0.5 * (t1 + t3)
    P[11] = (k0.x, k0.y)
    for j, t in ((12, t1), (13, t2), (14, t3)):
        p = k0.lerp(k4, t)
        P[j] = (p.x, max(p.y, HD(p.x, y)))
    P[15] = (k4.x, k4.y)
    for j, f in ((16, 0.94), (17, 0.70), (18, 0.45), (19, 0.22), (20, 0.0)):
        x = xr * f
        z = ztop(x, y)
        if j == 17 and G(x, y) <= HD(x, y) + 1e-4:
            z += 0.008 * smoothstep(Y_F, Y_F + 0.12, y) * (1 - smoothstep(-1.15, -1.0, y))
        P[j] = (x, z)
    return P, {"wg": wg, "arch": arch, "glass_side": wg > 0.5 and DLO_Y0 + 0.01 < y < DLO_Y1}


# ---------------------------------------------------------------- mesh builder
class MB:
    def __init__(self):
        self.v = {}
        self.co = []
        self.f = []
        self.fm = []
        self.sharp = set()

    def vid(self, p):
        k = (round(p[0], 5), round(p[1], 5), round(p[2], 5))
        i = self.v.get(k)
        if i is None:
            i = len(self.co)
            self.v[k] = i
            self.co.append(Vector((p[0], p[1], p[2])))
        return i

    def _face(self, pts, mat, hint):
        ids = []
        for p in pts:
            i = self.vid(p)
            if i not in ids:
                ids.append(i)
        if len(ids) < 3:
            return
        n = Vector((0, 0, 0))
        for a, b in zip(ids, ids[1:] + ids[:1]):
            pa, pb = self.co[a], self.co[b]
            n.x += (pa.y - pb.y) * (pa.z + pb.z)
            n.y += (pa.z - pb.z) * (pa.x + pb.x)
            n.z += (pa.x - pb.x) * (pa.y + pb.y)
        if n.length < 1e-11:
            return
        if hint is not None and n.dot(Vector(hint)) < 0:
            ids.reverse()
        self.f.append(ids)
        self.fm.append(mat)

    def face(self, pts, mat, hint=None, mirror=False):
        self._face(pts, mat, hint)
        if mirror:
            mp = [(-p[0], p[1], p[2]) for p in pts]
            if hint is None:
                self._face(mp[::-1], mat, None)
            else:
                self._face(mp, mat, (-hint[0], hint[1], hint[2]))

    def mark(self, p, q, mirror=False):
        a, b = self.vid(p), self.vid(q)
        self.sharp.add((min(a, b), max(a, b)))
        if mirror:
            a, b = self.vid((-p[0], p[1], p[2])), self.vid((-q[0], q[1], q[2]))
            self.sharp.add((min(a, b), max(a, b)))


def V3(x, y, z):
    return (x, y, z)


def box(mb, lo4, hi4, mat, mirror=False, mats=None):
    """lo4/hi4: 4 corners each (same order). mats: optional per-face material list."""
    cs = lo4 + hi4
    c = Vector((sum(p[0] for p in cs) / 8, sum(p[1] for p in cs) / 8, sum(p[2] for p in cs) / 8))
    quads = [lo4[::-1], hi4] + [[lo4[i], lo4[(i + 1) % 4], hi4[(i + 1) % 4], hi4[i]] for i in range(4)]
    for k, q in enumerate(quads):
        fc = Vector((sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4, sum(p[2] for p in q) / 4))
        mb.face(q, mats[k] if mats else mat, tuple(fc - c), mirror)


def aabox(mb, x0, x1, y0, y1, z0, z1, mat, mirror=False):
    lo = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    hi = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    box(mb, lo, hi, mat, mirror)


def sweep(mb, secs, mat, mirror=False, cap=True):
    cents = [Vector((sum(p[0] for p in s) / len(s), sum(p[1] for p in s) / len(s),
                     sum(p[2] for p in s) / len(s))) for s in secs]
    n = len(secs[0])
    for i in range(len(secs) - 1):
        cc = (cents[i] + cents[i + 1]) / 2
        for j in range(n):
            k = (j + 1) % n
            q = [secs[i][j], secs[i][k], secs[i + 1][k], secs[i + 1][j]]
            fc = Vector((sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4, sum(p[2] for p in q) / 4))
            mb.face(q, mat, tuple(fc - cc), mirror)
    if cap:
        mb.face(secs[0], mat, tuple(cents[0] - cents[1]), mirror)
        mb.face(secs[-1], mat, tuple(cents[-1] - cents[-2]), mirror)


def lathe(mb, prof, segs, centre, side, mat, phi0=0.0, phi1=2 * math.pi, closed=True):
    full = abs(phi1 - phi0 - 2 * math.pi) < 1e-6
    cnt = segs if full else segs + 1
    cx, cy, cz = centre
    ac = sum(p[0] for p in prof) / len(prof)
    rc = sum(p[1] for p in prof) / len(prof)

    def P(a, r, ph):
        return (cx + side * a, cy + r * math.cos(ph), cz + r * math.sin(ph))
    phs = [phi0 + (phi1 - phi0) * k / segs for k in range(cnt)]
    n = len(prof)
    m = n if closed else n - 1
    pairs = list(range(cnt - 1)) + ([cnt - 1] if full else [])
    for k in pairs:
        k2 = (k + 1) % cnt
        pm = 0.5 * (phs[k] + (phs[k2] if k2 else phi1 if full else phs[k2]))
        if full and k2 == 0:
            pm = phs[k] + math.pi / segs
        for j in range(m):
            jj = (j + 1) % n
            q = [P(*prof[j], phs[k]), P(*prof[jj], phs[k]), P(*prof[jj], phs[k2]), P(*prof[j], phs[k2])]
            fc = Vector((sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4, sum(p[2] for p in q) / 4))
            pc = Vector(P(ac, rc, pm))
            mb.face(q, mat, tuple(fc - pc))
    if not full and closed:
        for ph, sg in ((phs[0], -1), (phs[-1], 1)):
            ring = [P(a, r, ph) for a, r in prof]
            tdir = (0, -math.sin(ph) * sg, math.cos(ph) * sg)
            mb.face(ring, mat, tdir)


# ---------------------------------------------------------------- stations
def build_stations():
    pts = {}

    def add(y, pr):
        pts[round(y, 5)] = max(pr, pts.get(round(y, 5), 0))
    zones = [(cy - ARCH_R - RAMP, cy + ARCH_R + RAMP) for cy in (FA, RA)]
    y = Y_F
    while y < Y_R - 0.03:
        if not any(a - 0.02 < y < b + 0.02 for a, b in zones):
            add(y, 0)
        y += 0.06
    add(Y_F, 9)
    add(Y_R, 9)
    for cy in (FA, RA):
        n = 22
        for k in range(n + 1):
            add(cy - ARCH_R * math.cos(math.pi * k / n), 5)
        for d in (-RAMP, -RAMP * 0.5):
            add(cy - ARCH_R + d, 5)
            add(cy + ARCH_R - d, 5)
    y = -1.10
    while y < -0.70:
        add(y, 2)
        y += 0.03
    y = Y_F
    while y < -1.80:
        add(y, 2)
        y += 0.035
    for s in (Y_HDR, Y_HDR - 0.05, Y_RHDR, Y_RHDR + 0.05, 0.12, 0.22, 1.62, YX, -0.30, 0.68,
              -1.0, -0.85, 0.95, 2.0, 2.10, 1.66, 1.72, 1.78, 0.98, 1.01, -1.90, 2.20):
        add(s, 3)
    shuts = [-0.915, 0.170, 0.925]
    for s in shuts:
        add(s, 8)
        add(s + 0.006, 8)
    ys = sorted(pts)
    keep = []
    for y in ys:
        if keep and y - keep[-1] < 0.015:
            if pts[y] > pts[keep[-1]] and pts[keep[-1]] < 8:
                keep[-1] = y
            elif pts[y] >= 8 and pts[keep[-1]] >= 8:
                keep.append(y)
            continue
        keep.append(y)
    return keep, shuts


# ---------------------------------------------------------------- body shell
SHELL = MB()
PARTS = MB()


def rocker_zone(y):
    return FA + ARCH_R + RAMP + 0.005 < y < RA - ARCH_R - RAMP - 0.005


def loft_mat(j, y0, y1, info0, info1, q3d, shuts):
    yc = 0.5 * (y0 + y1)
    arch = info0["arch"] or info1["arch"]
    shut = any(abs(y0 - s) < 1e-4 and abs(y1 - (s + 0.006)) < 1e-4 for s in shuts)
    rear_bumper = yc > RA + ARCH_R + RAMP
    if j == 0:
        return "Well"
    if j == 1:
        if arch:
            return "Paint"
        if rocker_zone(yc) or rear_bumper:
            return "Red"
        return "Trim" if yc < FA else "Paint"
    if j in (2, 3):
        if arch:
            return "Paint"
        if rocker_zone(yc) or rear_bumper:
            return "Trim"
        return "Paint"
    if shut and 3 <= j <= 11:
        return "Shut"
    if 4 <= j <= 10:
        if yc > 2.10 and j in (8, 9):
            return "TailRed"
        if yc < -1.97 and j == 8:
            return "Lens"          # headlamp wrapping round the corner onto the fender
        if yc < -1.94 and j == 9:
            return "LightW"        # DRL edge of the wrap
        return "Paint"
    gs = info0["glass_side"] and info1["glass_side"]
    if j == 11:
        return "Trim" if gs else "Paint"
    if j in (12, 13):
        if not gs:
            return "Paint"
        if 0.12 <= yc <= 0.22 or 0.98 <= yc <= 1.01:
            return "Trim"          # black B-pillar and rear-door / quarter-glass divider
        return "Glass"
    if j == 14:
        return "Paint"
    # top rows 15..19
    corners = [G(p[0], p[1]) > HD(p[0], p[1]) + 0.003 for p in q3d]
    if not any(corners):
        return "Paint"
    if not all(corners):
        return "Trim"
    if yc < Y_HDR:
        if j == 15 or yc > Y_HDR - 0.05:
            return "Trim"
        return "Glass"
    if yc > Y_RHDR:
        if j == 15 or yc < Y_RHDR + 0.05:
            return "Trim"
        return "Glass"
    return "Paint"


def build_loft():
    st, shuts = build_stations()
    secs = []
    for y in st:
        P, info = section(y)
        secs.append(([(p[0], y, p[1]) for p in P], info))
    for i in range(len(st) - 1):
        A, ia = secs[i]
        B, ib = secs[i + 1]
        for j in range(NROW - 1):
            q = [A[j], B[j], B[j + 1], A[j + 1]]
            mat = loft_mat(j, st[i], st[i + 1], ia, ib, q, shuts)
            SHELL.face(q, mat, None, mirror=True)
        for j in SIDE_SHARP_ROWS + (10,):
            SHELL.mark(A[j], B[j], True)
        if ia["arch"] or ib["arch"]:
            SHELL.mark(A[1], B[1], True)
    return st, secs


# ---------------------------------------------------------------- fascia nets
def sec_x_at(P, z):
    """x of the section polyline (rows 1..11) at height z."""
    for j in range(1, 11):
        x0, z0 = P[j][0], P[j][2]
        x1, z1 = P[j + 1][0], P[j + 1][2]
        if z0 <= z <= z1 and z1 > z0:
            return lerp(x0, x1, (z - z0) / (z1 - z0))
    return P[1][0] if z < P[1][2] else P[11][0]


def cell_loop(cells):
    edges = set()
    for (c, r) in cells:
        for a, b in (((c, r), (c + 1, r)), ((c + 1, r), (c + 1, r + 1)),
                     ((c + 1, r + 1), (c, r + 1)), ((c, r + 1), (c, r))):
            edges.add((a, b))
    bd = [(a, b) for (a, b) in edges if (b, a) not in edges]
    nxt = {a: b for a, b in bd}
    start = min(nxt)
    loop = [start]
    cur = nxt[start]
    while cur != start:
        loop.append(cur)
        cur = nxt[cur]
    return loop


def hole_cells(mb, cells, grid, into, depth, rim_mat, wall_mat, back_mat, mirror=True, inset=1.0):
    """Recessed opening from a set of net cells (works for non-convex shapes): rim chamfer,
    inner wall and a backing built cell by cell at depth."""
    into = Vector(into)
    loop = cell_loop(cells)
    pts = [Vector(grid[c][r]) for c, r in loop]
    n = len(pts)
    nin = []
    for i in range(n):
        d = pts[(i + 1) % n] - pts[i]
        v = Vector((-d.z, 0.0, d.x))
        nin.append(v.normalized() if v.length > 1e-9 else Vector())
    ins = []
    for i in range(n):
        v = nin[i - 1] + nin[i]
        if abs(pts[i].x) < 1e-6:
            v.x = 0.0
        ins.append(v.normalized() if v.length > 1e-9 else Vector())
    p1 = [p + into * 0.006 + ins[i] * 0.005 * inset for i, p in enumerate(pts)]
    p2 = [p + into * (0.012 + depth) + ins[i] * 0.013 * inset for i, p in enumerate(pts)]
    for i in range(n):
        k = (i + 1) % n
        if abs(pts[i].x) < 1e-6 and abs(pts[k].x) < 1e-6:
            continue
        mb.face([pts[i], pts[k], p1[k], p1[i]], rim_mat, tuple(nin[i] - into * 0.3), mirror)
        mb.face([p1[i], p1[k], p2[k], p2[i]], wall_mat, tuple(nin[i]), mirror)
        mb.mark(pts[i], pts[k], mirror)
        mb.mark(p1[i], p1[k], mirror)
    back = {cr: p2[i] for i, cr in enumerate(loop)}

    def bp(c, r):
        return back.get((c, r), Vector(grid[c][r]) + into * (0.012 + depth))
    for c, r in cells:
        mb.face([bp(c, r), bp(c + 1, r), bp(c + 1, r + 1), bp(c, r + 1)], back_mat, tuple(-into), mirror)
    return p2


def hole_walls(mb, loop_pts, into, depth, rim_mat, wall_mat, back_mat, mirror=True):
    into = Vector(into)
    pts = [Vector(p) for p in loop_pts]
    cen = sum(pts, Vector()) / len(pts)

    def inset(p):
        d = cen - p
        d -= into * d.dot(into)
        if abs(p.x) < 1e-6:
            d.x = 0.0
        return d.normalized() if d.length > 1e-9 else Vector()
    p1 = [p + into * 0.006 + inset(p) * 0.005 for p in pts]
    p2 = [p + into * (0.006 + depth) + inset(p) * 0.008 for p in p1]
    n = len(pts)
    for i in range(n):
        k = (i + 1) % n
        if abs(pts[i].x) < 1e-6 and abs(pts[k].x) < 1e-6:
            continue
        mid = (pts[i] + pts[k]) / 2
        h = cen - mid
        h -= into * h.dot(into)
        if abs(pts[i].x) < 1e-6 or abs(pts[k].x) < 1e-6:
            pass
        mb.face([pts[i], pts[k], p1[k], p1[i]], rim_mat, tuple(h - into * 0.3), mirror)
        mb.face([p1[i], p1[k], p2[k], p2[i]], wall_mat, tuple(h), mirror)
        mb.mark(pts[i], pts[k], mirror)
        mb.mark(p1[i], p1[k], mirror)
    c2 = sum(p2, Vector()) / n
    for i in range(n):
        k = (i + 1) % n
        mb.face([c2, p2[i], p2[k]], back_mat, tuple(-into), mirror)
    return p2


def zipper(mb, P, Q, mat, hint_fn, mirror=True):
    def cum(L):
        d = [0.0]
        for a, b in zip(L, L[1:]):
            d.append(d[-1] + (Vector(b) - Vector(a)).length)
        return [x / d[-1] for x in d]
    tp, tq = cum(P), cum(Q)
    i = j = 0
    tris = []
    while i < len(P) - 1 or j < len(Q) - 1:
        if j == len(Q) - 1 or (i < len(P) - 1 and tp[i + 1] <= tq[j + 1]):
            tris.append([P[i], P[i + 1], Q[j]])
            i += 1
        else:
            tris.append([P[i], Q[j + 1], Q[j]])
            j += 1
    # the strip is consistently wound by construction; orient it as a whole
    score = 0.0
    for tri in tris:
        a, b, c = (Vector(p) for p in tri)
        score += (b - a).cross(c - a).dot(hint_fn((a + b + c) / 3))
    for tri in tris:
        t = tri if score >= 0 else tri[::-1]
        mb.face(t, mat, None, mirror)


# front ---------------------------------------------------------------
# rows traced from front_straight.png (ground py 440, roof py 75 -> 3.88 mm/px)
FZ = [0.150, 0.185, 0.205, 0.330, 0.460, 0.515, 0.600, 0.648, 0.662, 0.676]
FCOLS = [
    [0, 0.12, 0.24, 0.33, 0.40, 0.52, 0.60],
    [0, 0.12, 0.24, 0.36, 0.43, 0.53, 0.61],
    [0, 0.12, 0.25, 0.38, 0.45, 0.54, 0.62],
    [0, 0.13, 0.27, 0.45, 0.52, 0.585, 0.645],
    [0, 0.14, 0.29, 0.53, 0.59, 0.625, 0.66],
    [0, 0.14, 0.29, 0.43, 0.55, 0.60, 0.65],
    [0, 0.14, 0.29, 0.43, 0.55, 0.60, 0.65],
    [0, 0.14, 0.29, 0.43, 0.55, 0.60, 0.65],
    [0, 0.14, 0.29, 0.43, 0.52, 0.56, 0.60],
    [0, 0.14, 0.29, 0.40, 0.49, 0.54, 0.58],
]
VF = pchip([(0.150, 0.90), (0.25, 0.97), (0.36, 1.0), (0.46, 0.97), (0.55, 0.86), (0.62, 0.72),
            (0.662, 0.56), (0.676, 0.42)])


def yf(x, z):
    return Y_F - (0.025 + (BF0 - 0.025) * max(0.0, 1 - (x / 0.72) ** 2)) * VF(z)


VR = pchip([(0.270, 0.85), (0.36, 0.97), (0.50, 1.0), (0.60, 0.93), (0.70, 0.80), (0.79, 0.55),
            (0.82, 0.74), (0.885, 0.62), (0.95, 0.46), (1.00, 0.26)])


def yr(x, z):
    return Y_R + (0.020 + (BR0 - 0.020) * max(0.0, 1 - (x / 0.75) ** 2)) * VR(z)


def fit_cols(cols, xo):
    out = list(cols)
    for c in range(len(out)):
        out[c] = min(out[c], xo - 0.018 * (len(out) - c)) if c else 0.0
    return out


def build_front(PF):
    nr, ncol = len(FZ), 8
    grid = [[None] * nr for _ in range(ncol)]
    for r, z in enumerate(FZ):
        xo = sec_x_at(PF, z) - 0.02
        cols = fit_cols(FCOLS[r], xo)
        for c in range(ncol):
            x = cols[c] if c < 7 else xo
            grid[c][r] = (x, yf(x, z), z)
    holes = {
        "intake": [(c, r) for c in range(0, 3) for r in (1, 2, 3)],
        "duct": [(c, r) for c in (4, 5) for r in (2, 3)],
        "grille": [(c, 5) for c in range(0, 4)],
        "lamp": [(c, 6) for c in (4, 5, 6)],
    }
    holecells = {cr: k for k, v in holes.items() for cr in v}
    for c in range(ncol - 1):
        for r in range(nr - 1):
            if (c, r) in holecells:
                continue
            if r == 0 or (r == 1 and c in (4, 5)):
                mat = "Trim"
            elif r == 7:
                mat = "LightW"
            elif r == 6 and c < 4:
                mat = "Fascia"
            else:
                mat = "Paint"
            q = [grid[c][r], grid[c + 1][r], grid[c + 1][r + 1], grid[c][r + 1]]
            SHELL.face(q, mat, (0, -1, 0), True)
    for r in (5, 6, 7):
        for c in range(ncol - 1):
            SHELL.mark(grid[c][r], grid[c + 1][r], True)
    spec = {"intake": (0.12, "Fascia", "Fascia", "Grille"),
            "duct": (0.14, "Fascia", "Fascia", "Grille"),
            "grille": (0.06, "Fascia", "Fascia", "Grille"),
            "lamp": (0.035, "Lens", "Lens", "Lens")}
    backs = {}
    for k, cells in holes.items():
        loop = cell_loop(cells)
        d, rm, wm, bm_ = spec[k]
        backs[k] = hole_cells(SHELL, cells, grid, (0, 1, 0), d, rm, wm, bm_)
    # zipper: section at Y_F (rows 1..20) to the net boundary
    P = [PF[j] for j in range(1, NROW)]
    Q = [grid[ncol - 1][r] for r in range(nr)] + [grid[c][nr - 1] for c in range(ncol - 2, -1, -1)]
    zipper(SHELL, P, Q, "Paint", lambda c: c - Vector((0, Y_F + 0.6, 0.45)))
    return grid, backs


def fin(x0, x1, z, d0, d1, h, mat, n=8, slope=0.0):
    """Horizontal slat following the curved fascia: from d0 to d1 behind the face, mirrored."""
    for k in range(n):
        a = lerp(x0, x1, k / n)
        b = lerp(x0, x1, (k + 1) / n)
        za, zb = z + slope * a, z + slope * b
        lo = [(a, yf(a, za) + d0, za - h), (b, yf(b, zb) + d0, zb - h),
              (b, yf(b, zb) + d1, zb - h), (a, yf(a, za) + d1, za - h)]
        hi = [(p[0], p[1], p[2] + 2 * h) for p in lo]
        box(PARTS, lo, hi, mat, True)


def build_front_details(grid):
    # slim upper grille: two slats (opening x 0..0.55, z 0.515..0.60, depth 0.06)
    for z in (0.543, 0.572):
        fin(0.0, 0.535, z, 0.012, 0.066, 0.0035, "GrilleBar")
    # lower intake: three slats following the trapezoid
    for z in (0.25, 0.32, 0.39):
        w = lerp(0.36, 0.53, (z - 0.185) / (0.46 - 0.185)) - 0.03
        fin(0.0, w, z, 0.02, 0.128, 0.005, "GrilleBar")
    # corner ducts: two angled slats
    for z in (0.28, 0.38):
        x0 = lerp(0.45, 0.59, (z - 0.205) / (0.46 - 0.205)) + 0.02
        fin(x0, x0 + 0.08, z, 0.03, 0.15, 0.005, "GrilleBar", n=3)
    # headlamp internals on the housing back: DRL strip along the top, three projectors
    for k in range(6):
        a = lerp(0.56, 0.66, k / 6)
        b = lerp(0.56, 0.66, (k + 1) / 6)
        ya, yb2 = yf(a, 0.625) + 0.041, yf(b, 0.625) + 0.041
        lo = [(a, ya - 0.018, 0.636), (b, yb2 - 0.018, 0.636), (b, yb2, 0.636), (a, ya, 0.636)]
        hi = [(p[0], p[1], 0.643) for p in lo]
        box(PARTS, lo, hi, "LightW", True)
    for x in (0.58, 0.615, 0.65):
        yb = yf(x, 0.62) + 0.041
        aabox(PARTS, x - 0.013, x + 0.013, yb - 0.02, yb, 0.607, 0.628, "LightW", True)
    # splitter: black plate with a narrow red front lip
    xs = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.58]
    for a, b in zip(xs, xs[1:]):
        ya, yb2 = yf(a, 0.150) - 0.008, yf(b, 0.150) - 0.008
        lo = [(a, ya, 0.140), (b, yb2, 0.140), (b, yb2 + 0.16, 0.140), (a, ya + 0.16, 0.140)]
        hi = [(p[0], p[1], 0.150) for p in lo]
        box(PARTS, lo, hi, "Trim", True, mats=["Trim", "Trim", "Red", "Trim", "Trim", "Trim"])
    # plate (blank, no text), top edge against the body bar above the intake
    aabox(PARTS, -0.26, 0.26, yf(0, 0.49) - 0.016, yf(0, 0.49) - 0.004, 0.375, 0.485, "Plate")


# rear ----------------------------------------------------------------
RZ = [0.270, 0.285, 0.380, 0.500, 0.600, 0.700, 0.790, 0.820, 0.885, 0.905, 0.945, 0.980]
RCOLS = [0, 0.14, 0.28, 0.41, 0.47, 0.57, 0.67]


def build_rear(PR):
    nr, ncol = len(RZ), 8
    grid = [[None] * nr for _ in range(ncol)]
    for r, z in enumerate(RZ):
        xo = sec_x_at(PR, z) - 0.03
        cols = fit_cols(RCOLS, xo)
        for c in range(ncol):
            x = cols[c] if c < 7 else xo
            grid[c][r] = (x, yr(x, z), z)
    holes = {
        "exhaust": [(5, 1)],
        "plate": [(0, 3), (1, 3)],
        "lamp": [(c, 8) for c in range(0, 4)] + [(c, r) for c in (4, 5, 6) for r in (6, 7, 8, 9)],
    }
    holecells = {cr: k for k, v in holes.items() for cr in v}
    for c in range(ncol - 1):
        for r in range(nr - 1):
            if (c, r) in holecells:
                continue
            if r == 0:
                mat = "Red"
            elif r <= 3:
                mat = "Trim"
            elif r == 4 and c == 6:
                mat = "TailRed"
            else:
                mat = "Paint"
            q = [grid[c][r], grid[c + 1][r], grid[c + 1][r + 1], grid[c][r + 1]]
            SHELL.face(q, mat, (0, 1, 0), True)
    for r in (1, 4, 5, 6, 7):
        for c in range(ncol - 1):
            SHELL.mark(grid[c][r], grid[c + 1][r], True)
    spec = {"exhaust": (0.08, "Trim", "Fascia", "Well"),
            "plate": (0.008, "Trim", "Trim", "Trim"),
            "lamp": (0.030, "Paint", "Lens", "TailRed")}
    for k, cells in holes.items():
        loop = cell_loop(cells)
        d, rm, wm, bm_ = spec[k]
        hole_cells(SHELL, cells, grid, (0, -1, 0), d, rm, wm, bm_, inset=0.4 if k == "lamp" else 1.0)
    P = [PR[j] for j in range(1, NROW)]
    Q = [grid[ncol - 1][r] for r in range(nr)] + [grid[c][nr - 1] for c in range(ncol - 2, -1, -1)]
    zipper(SHELL, P, Q, "Paint", lambda c: c - Vector((0, Y_R - 0.6, 0.55)))
    return grid


def rstrip(x0, x1, z0, z1, back, thick, mat, n=8, zs0=None, zs1=None):
    """Light strip standing on the lamp backing (back = distance behind the rear face)."""
    for k in range(n):
        a = lerp(x0, x1, k / n)
        b = lerp(x0, x1, (k + 1) / n)
        za0 = z0 if zs0 is None else lerp(zs0[0], zs0[1], k / n)
        zb0 = z0 if zs0 is None else lerp(zs0[0], zs0[1], (k + 1) / n)
        h = z1 - z0
        ya, yb2 = yr(a, z0) - back, yr(b, z0) - back
        lo = [(a, ya, za0), (b, yb2, zb0), (b, yb2 + thick, zb0), (a, ya + thick, za0)]
        hi = [(p[0], p[1], p[2] + h) for p in lo]
        box(PARTS, lo, hi, mat, True)


def build_rear_details(grid):
    dep = 0.006 + 0.030
    # thin cross-car light on the lamp backing
    rstrip(0.0, 0.46, 0.889, 0.901, dep, 0.008, "LightR", n=10)
    # angular corner lamps: top bar, outer vertical stroke, inner diagonal
    rstrip(0.48, 0.69, 0.928, 0.940, dep, 0.010, "LightR", n=5)
    rstrip(0.68, 0.695, 0.80, 0.94, dep, 0.010, "LightR", n=1)
    rstrip(0.50, 0.64, 0.0, 0.012, dep, 0.010, "LightR", n=5, zs0=(0.925, 0.805))
    # exhaust tubes in the square cut-outs
    for sg in (1, -1):
        x, z = 0.62 * sg, 0.3325
        y0 = yr(0.62, z)
        prof = [(0.07, 0.044), (-0.012, 0.044), (-0.012, 0.036), (0.07, 0.036)]
        # lathe about Y: write directly
        n = 28
        rings = []
        for a, r in prof:
            rings.append([(x + r * math.cos(2 * math.pi * k / n), y0 - a, z + r * math.sin(2 * math.pi * k / n))
                          for k in range(n)])
        for i in range(len(prof)):
            ii = (i + 1) % len(prof)
            for k in range(n):
                kk = (k + 1) % n
                q = [rings[i][k], rings[i][kk], rings[ii][kk], rings[ii][k]]
                fc = Vector(q[0]) + Vector(q[2])
                fc /= 2
                pc = Vector((x, fc.y, z))
                out = fc - pc
                if i == 2:
                    out = -out
                if i == 1:
                    out = Vector((0, 1, 0))
                if i == 3:
                    out = Vector((0, -1, 0))
                PARTS.face(q, "Chrome", tuple(out))
        PARTS.face([(x + 0.036 * math.cos(2 * math.pi * k / n), y0 - 0.05,
                     z + 0.036 * math.sin(2 * math.pi * k / n)) for k in range(n)], "Well", (0, 1, 0))
    # centre triangular red reflector
    yc = yr(0, 0.32)
    tri = [(0, 0.298), (0.035, 0.343), (-0.035, 0.343)]
    lo = [(x, yc - 0.001, z) for x, z in tri]
    hi = [(x, yc + 0.004, z) for x, z in tri]
    PARTS.face(hi, "LightR", (0, 1, 0))
    PARTS.face(lo, "LightR", (0, -1, 0))
    for a, b in zip(range(3), [1, 2, 0]):
        PARTS.face([lo[a], lo[b], hi[b], hi[a]], "LightR", tuple(
            Vector(((lo[a][0] + lo[b][0]) / 2, 0, (lo[a][2] + lo[b][2]) / 2 - 0.32))))
    # diffuser: underside panel rising to the bumper edge, with fins
    xsd = [0.0, 0.14, 0.28, 0.42, 0.55]
    for a, b in zip(xsd, xsd[1:]):
        ya, yb2 = yr(a, 0.27) - 0.004, yr(b, 0.27) - 0.004
        lo = [(a, 1.95, 0.165), (b, 1.95, 0.165), (b, yb2, 0.258), (a, ya, 0.258)]
        hi = [(p[0], p[1], p[2] + 0.01) for p in lo]
        box(PARTS, lo, hi, "Trim", True)
    yb0 = yr(0.36, 0.27)
    for x in (-0.36, -0.18, 0.0, 0.18, 0.36):
        y1 = min(yb0, yr(abs(x), 0.27)) - 0.02
        lo = [(x - 0.006, 2.05, 0.18), (x + 0.006, 2.05, 0.18), (x + 0.006, y1, 0.215), (x - 0.006, y1, 0.215)]
        hi = [(x - 0.006, 2.05, lerp(0.165, 0.255, (2.05 - 1.95) / (yb0 - 1.95))),
              (x + 0.006, 2.05, lerp(0.165, 0.255, (2.05 - 1.95) / (yb0 - 1.95))),
              (x + 0.006, y1, 0.253), (x - 0.006, y1, 0.253)]
        box(PARTS, lo, hi, "Trim")
    # rear plate on the recess backing
    yp = yr(0, 0.55) - 0.014
    aabox(PARTS, -0.26, 0.26, yp - 0.004, yp, 0.508, 0.592, "Plate")


# ---------------------------------------------------------------- other exterior parts
def build_wing():
    prof = [(0.0, 0.0), (0.02, 0.014), (0.06, 0.024), (0.12, 0.027), (0.18, 0.022), (0.24, 0.013),
            (0.24, 0.005), (0.18, 0.003), (0.12, 0.0), (0.06, -0.002), (0.02, -0.002)]
    secs = []
    xs = [-0.70, -0.62, -0.50, -0.35, -0.18, 0.0, 0.18, 0.35, 0.50, 0.62, 0.70]
    for x in xs:
        u = abs(x) / 0.70
        ch = 1.0 - 0.25 * u ** 3
        lift = 0.030 * u ** 3
        y0 = 2.00 + 0.03 * u ** 2
        secs.append([(x, y0 + a * ch, 1.135 + lift + b * ch) for a, b in prof])
    sweep(PARTS, secs, "Trim")
    for x in (0.40,):
        ys = (2.06, 2.16)
        lo = [(x - 0.011, ys[0], HD(x, ys[0]) - 0.002), (x + 0.011, ys[0], HD(x, ys[0]) - 0.002),
              (x + 0.011, ys[1], HD(x, ys[1]) - 0.002), (x - 0.011, ys[1], HD(x, ys[1]) - 0.002)]
        hi = [(x - 0.011, 2.08, 1.137), (x + 0.011, 2.08, 1.137), (x + 0.011, 2.17, 1.137), (x - 0.011, 2.17, 1.137)]
        box(PARTS, lo, hi, "Trim", True)
    return 1.135


def build_mirrors():
    y0 = -0.80
    zb = ZBELT(y0)
    xb = XSH(y0) - 0.075
    # base (sail) on the belt
    lo = [(xb - 0.01, y0 - 0.07, zb - 0.01), (xb + 0.035, y0 - 0.07, zb - 0.01),
          (xb + 0.035, y0 + 0.05, zb - 0.01), (xb - 0.01, y0 + 0.05, zb - 0.01)]
    hi = [(xb - 0.01, y0 - 0.02, zb + 0.07), (xb + 0.03, y0 - 0.02, zb + 0.07),
          (xb + 0.03, y0 + 0.04, zb + 0.07), (xb - 0.01, y0 + 0.04, zb + 0.07)]
    box(PARTS, lo, hi, "Trim", True)
    # arm to the housing
    aabox(PARTS, xb + 0.03, 0.86, y0 - 0.005, y0 + 0.035, zb + 0.035, zb + 0.065, "Trim", True)
    # housing: rounded front, flat glass at the back
    zc = zb + 0.095
    sec = []
    for k in range(12):
        a = math.pi / 2 + math.pi * k / 11      # front half (toward -Y)
        sec.append((-0.055 * abs(math.cos(a)) ** 0.8 * (1 if math.cos(a) < 0 else 0), math.sin(a)))
    secs = []
    for x, sc in ((0.855, 0.80), (0.90, 1.0), (0.96, 1.0), (1.005, 0.85), (1.02, 0.55)):
        ring = []
        for k in range(12):
            a = math.pi / 2 + math.pi * k / 11
            ring.append((x, y0 + 0.03 + sc * 0.055 * math.cos(a), zc + sc * 0.058 * math.sin(a)))
        secs.append(ring)
    sweep(PARTS, secs, "Trim", mirror=True)
    # mirror glass on the flat back
    aabox(PARTS, 0.87, 0.995, y0 + 0.030, y0 + 0.034, zc - 0.045, zc + 0.045, "Chrome", True)


def build_small():
    # door handles (body colour), sitting on the surface just under the shoulder line
    for ym in (-0.30, 0.55):
        z = ZSH(ym) - 0.035
        sx = side_base(ym, z)
        aabox(PARTS, sx - 0.002, sx + 0.012, ym - 0.07, ym + 0.07, z - 0.012, z + 0.012, "Paint", True)
    # shark-fin antenna
    yb, yt = 0.70, 0.86
    lo = [(-0.018, yb, G(0, yb) - 0.002), (0.018, yb, G(0, yb) - 0.002),
          (0.018, yt, G(0, yt) - 0.002), (-0.018, yt, G(0, yt) - 0.002)]
    hi = [(-0.006, yb + 0.10, G(0, yb) + 0.022), (0.006, yb + 0.10, G(0, yb) + 0.022),
          (0.006, yt, G(0, yt) + 0.004), (-0.006, yt, G(0, yt) + 0.004)]
    box(PARTS, lo, hi, "Trim")
    # wipers resting on the windscreen base
    for x0, x1 in ((-0.55, -0.05), (0.02, 0.50)):
        segs = 6
        for k in range(segs):
            a = lerp(x0, x1, k / segs)
            b = lerp(x0, x1, (k + 1) / segs)
            ya, yb2 = -0.90 + 0.04 * (a - x0), -0.90 + 0.04 * (b - x0)
            za, zb2 = G(a, ya), G(b, yb2)
            lo = [(a, ya, za), (b, yb2, zb2), (b, yb2 + 0.012, zb2 + 0.007), (a, ya + 0.012, za + 0.007)]
            hi = [(p[0], p[1] - 0.004, p[2] + 0.010) for p in lo]
            box(PARTS, lo, hi, "Trim")
    # underbody tray and wheel tubs
    PARTS.face([(-0.62, -2.05, 0.16), (0.62, -2.05, 0.16), (0.62, 1.95, 0.16), (-0.62, 1.95, 0.16)],
               "Well", (0, 0, -1))
    for cy in (FA, RA):
        rt = ARCH_R + 0.015
        a0 = -math.asin((WR - 0.15) / rt)
        xi = 0.45 if cy == FA else 0.60
        prof = [(xi, rt), (0.86, rt)]
        segs = 24
        ph0, ph1 = a0, math.pi - a0
        for k in range(segs):
            p0 = ph0 + (ph1 - ph0) * k / segs
            p1 = ph0 + (ph1 - ph0) * (k + 1) / segs
            q = [(x, cy + r * math.cos(p), WR + r * math.sin(p)) for (x, r), p in
                 ((prof[0], p0), (prof[1], p0), (prof[1], p1), (prof[0], p1))]
            mid = (p0 + p1) / 2
            PARTS.face(q, "Well", (0, -math.cos(mid), -math.sin(mid)), mirror=True)
            PARTS.face([(xi, cy, WR), (xi, cy + rt * math.cos(p0), WR + rt * math.sin(p0)),
                        (xi, cy + rt * math.cos(p1), WR + rt * math.sin(p1))], "Well", (1, 0, 0), mirror=True)


def build_interior():
    I = "Interior"
    aabox(PARTS, -0.70, 0.70, -0.66, -0.36, 0.72, 0.93, I)                  # dashboard
    aabox(PARTS, 0.22, 0.52, -0.46, -0.40, 0.93, 0.99, I)                   # cluster hood
    aabox(PARTS, -0.11, 0.11, -0.40, 0.30, 0.25, 0.52, I)                   # console
    aabox(PARTS, -0.03, 0.03, -0.05, 0.03, 0.52, 0.60, I)                   # shifter
    aabox(PARTS, -0.60, 0.60, -0.70, 1.20, 0.16, 0.26, I)                   # floor
    for xc in (0.37, -0.37):                                                # bucket seats
        aabox(PARTS, xc - 0.25, xc + 0.25, -0.08, 0.40, 0.28, 0.42, I)
        lo = [(xc - 0.26, 0.34, 0.42), (xc + 0.26, 0.34, 0.42), (xc + 0.26, 0.46, 0.42), (xc - 0.26, 0.46, 0.42)]
        hi = [(xc - 0.24, 0.48, 1.05), (xc + 0.24, 0.48, 1.05), (xc + 0.24, 0.56, 1.05), (xc - 0.24, 0.56, 1.05)]
        box(PARTS, lo, hi, I)
        aabox(PARTS, xc - 0.27, xc - 0.22, -0.02, 0.40, 0.42, 0.50, I)      # side bolsters
        aabox(PARTS, xc + 0.22, xc + 0.27, -0.02, 0.40, 0.42, 0.50, I)
    aabox(PARTS, -0.66, 0.66, 0.70, 1.15, 0.28, 0.44, I)                    # rear bench
    lo = [(-0.66, 1.08, 0.44), (0.66, 1.08, 0.44), (0.66, 1.20, 0.44), (-0.66, 1.20, 0.44)]
    hi = [(-0.62, 1.25, 0.98), (0.62, 1.25, 0.98), (0.62, 1.33, 0.98), (-0.62, 1.33, 0.98)]
    box(PARTS, lo, hi, I)
    for sg in (1, -1):                                                      # door cards
        aabox(PARTS, sg * 0.74 - 0.01, sg * 0.74 + 0.01, -0.70, 1.00, 0.40, 0.92, I)
    # steering wheel (left-hand drive: driver on +X) ring + column
    cx, cy, cz = 0.37, -0.30, 0.90
    tilt = math.radians(25)
    segs = 16
    ring = []
    for k in range(segs):
        a = 2 * math.pi * k / segs
        lx, lz = 0.175 * math.cos(a), 0.175 * math.sin(a)
        ring.append(Vector((cx + lx, cy + lz * math.sin(tilt), cz + lz * math.cos(tilt))))
    for k in range(segs):
        p, q = ring[k], ring[(k + 1) % segs]
        d = (q - p).normalized()
        nrm = Vector((0, math.cos(tilt), -math.sin(tilt)))
        sd = d.cross(nrm).normalized() * 0.015
        nn = nrm * 0.015
        lo = [tuple(p - sd - nn), tuple(q - sd - nn), tuple(q + sd - nn), tuple(p + sd - nn)]
        hi = [tuple(p - sd + nn), tuple(q - sd + nn), tuple(q + sd + nn), tuple(p + sd + nn)]
        box(PARTS, lo, hi, I)
    aabox(PARTS, cx - 0.02, cx + 0.02, -0.40, -0.29, cz - 0.03, cz + 0.01, I)
    aabox(PARTS, cx - 0.17, cx + 0.17, -0.31, -0.29, cz - 0.015, cz + 0.015, I)


# ---------------------------------------------------------------- wheels (layer G)
TYRE_PROF = [(-0.110, 0.245), (-0.118, 0.262), (-0.1225, 0.285), (-0.118, 0.305), (-0.105, 0.320),
             (-0.080, 0.3265), (-0.050, 0.32705), (-0.047, 0.3205), (-0.040, 0.3205), (-0.037, 0.32705),
             (0.0, 0.32705), (0.037, 0.32705), (0.040, 0.3205), (0.047, 0.3205), (0.050, 0.32705),
             (0.080, 0.3265), (0.105, 0.320), (0.118, 0.305), (0.1225, 0.285), (0.118, 0.262),
             (0.110, 0.245)]
RIM_PROF = [(-0.100, 0.222), (-0.100, 0.240), (-0.104, 0.247), (-0.094, 0.247), (-0.088, 0.2413),
            (0.088, 0.2413), (0.094, 0.247), (0.106, 0.250), (0.110, 0.244), (0.104, 0.232),
            (0.090, 0.226), (0.070, 0.222)]


def build_wheel(tag, cx, cy, side, rd):
    O = (0.0, 0.0, 0.0)
    tyre, rim, brake, cal = MB(), MB(), MB(), MB()
    lathe(tyre, TYRE_PROF, 56, O, side, "Tyre", closed=False)
    lathe(rim, RIM_PROF, 56, O, side, "Rim")
    # ten forged radial spokes with open windows between them
    for i in range(10):
        ph = 2 * math.pi * i / 10 + math.pi / 10
        d = Vector((0, math.cos(ph), math.sin(ph)))
        t = Vector((0, -math.sin(ph), math.cos(ph)))
        ax = Vector((side, 0, 0))
        ends = ((0.070, 0.050, 0.017, 0.012), (0.222, 0.086, 0.011, 0.011))
        corners = []
        for r, a, hw, ht in ends:
            c = d * r + ax * a
            corners.append([tuple(c - t * hw - ax * ht), tuple(c + t * hw - ax * ht),
                            tuple(c + t * hw + ax * ht), tuple(c - t * hw + ax * ht)])
        box(rim, corners[0], corners[1], "Rim")
    hub = [(0.040, 0.0), (0.040, 0.078), (0.060, 0.078), (0.066, 0.068), (0.068, 0.0)]
    lathe(rim, hub, 40, O, side, "Rim")
    for i in range(5):
        ph = 2 * math.pi * i / 5
        c = Vector((0, 0.052 * math.cos(ph), 0.052 * math.sin(ph)))
        hexlo, hexhi = [], []
        for k in range(6):
            a = 2 * math.pi * k / 6
            p = c + Vector((0, 0.011 * math.cos(a), 0.011 * math.sin(a)))
            hexlo.append((side * 0.064, p.y, p.z))
            hexhi.append((side * 0.077, p.y, p.z))
        cen = Vector((side * 0.0705, c.y, c.z))
        for k in range(6):
            k2 = (k + 1) % 6
            q = [hexlo[k], hexlo[k2], hexhi[k2], hexhi[k]]
            fc = (Vector(q[0]) + Vector(q[2])) / 2
            rim.face(q, "Rim", tuple(fc - cen))
        rim.face(hexhi, "Rim", (side, 0, 0))
    disc = [(-0.014, 0.10), (-0.014, rd), (0.014, rd), (0.014, 0.095), (0.040, 0.09), (0.040, 0.04),
            (0.020, 0.04), (0.020, 0.08), (-0.014, 0.08)]
    lathe(brake, disc, 48, O, side, "Brake")
    # caliper: outboard and inboard pads joined by a bridge above the disc (no overlap)
    th = math.radians(25)
    r0 = rd - 0.055
    for prof in ([(0.016, r0), (0.016, rd + 0.025), (0.036, rd + 0.025), (0.036, r0)],
                 [(-0.034, r0), (-0.034, rd + 0.025), (-0.016, rd + 0.025), (-0.016, r0)],
                 [(-0.016, rd + 0.004), (-0.016, rd + 0.025), (0.016, rd + 0.025), (0.016, rd + 0.004)]):
        lathe(cal, prof, 8, O, side, "Caliper", th - 0.38, th + 0.38)
    return {"Wheel_" + tag: tyre, "Rim_" + tag: rim, "Brake_" + tag: brake, "Caliper_" + tag: cal}


# ---------------------------------------------------------------- materials & objects
MAT_DEF = [
    ("Paint", (0.224, 0.420, 1.00), 0.0, 0.40, None),
    ("Trim", (0.014, 0.014, 0.016), 0.0, 0.30, None),
    ("Shut", (0.010, 0.010, 0.012), 0.0, 0.60, None),
    ("Glass", (0.020, 0.024, 0.030), 0.0, 0.05, None),
    ("Well", (0.008, 0.008, 0.008), 0.0, 0.9, None),
    ("Grille", (0.010, 0.010, 0.011), 0.0, 0.6, None),
    ("GrilleBar", (0.06, 0.062, 0.068), 0.3, 0.3, None),
    ("LightW", (0.95, 0.96, 1.00), 0.0, 0.2, 4.0),
    ("Lens", (0.16, 0.17, 0.19), 0.6, 0.1, None),
    ("TailRed", (0.30, 0.012, 0.012), 0.0, 0.1, None),
    ("LightR", (1.00, 0.06, 0.05), 0.0, 0.2, 4.0),
    ("Red", (0.80, 0.035, 0.025), 0.0, 0.35, None),
    ("Chrome", (0.62, 0.64, 0.68), 1.0, 0.15, None),
    ("Plate", (0.85, 0.86, 0.88), 0.0, 0.5, None),
    ("Tyre", (0.025, 0.025, 0.027), 0.0, 0.85, None),
    ("Rim", (0.090, 0.092, 0.100), 0.5, 0.30, None),
    ("Brake", (0.30, 0.30, 0.31), 0.7, 0.4, None),
    ("Caliper", (0.80, 0.03, 0.02), 0.0, 0.35, None),
    ("Fascia", (0.030, 0.032, 0.036), 0.0, 0.45, None),
    ("Interior", (0.045, 0.045, 0.05), 0.0, 0.7, None),
]
# Workbench colour for the paint, unchanged from the v9 tuning against the photo.
VIEW_COL = {"Paint": (0.46, 0.86, 2.05)}
OBJ_NAME = {"Paint": "Body", "Trim": "Trim", "Shut": "Shutlines", "Glass": "Glass", "Well": "WheelWells",
            "Grille": "Grille", "GrilleBar": "GrilleBars", "LightW": "Lights_Front",
            "Lens": "Headlamp_Housing", "TailRed": "Lights_Rear", "LightR": "Lights_Rear_Glow",
            "Red": "Trim_Red", "Chrome": "Exhaust_Mirror", "Plate": "Plate", "Fascia": "Fascia",
            "Interior": "Interior"}
MATS = {}


def make_materials():
    for name, rgb, met, rough, emit in MAT_DEF:
        m = bpy.data.materials.new(PFX + name)
        m.diffuse_color = (*VIEW_COL.get(name, rgb), 1.0)
        m.metallic = met
        m.roughness = rough
        m.use_nodes = True
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            b.inputs["Base Color"].default_value = (*rgb, 1.0)
            b.inputs["Metallic"].default_value = met
            b.inputs["Roughness"].default_value = rough
            if emit:
                for key in ("Emission Color", "Emission"):
                    if key in b.inputs:
                        b.inputs[key].default_value = (*rgb, 1.0)
                        break
                if "Emission Strength" in b.inputs:
                    b.inputs["Emission Strength"].default_value = emit
        MATS[name] = m


def make_object(name, faces, origin=(0, 0, 0), col=None, local=False):
    """faces: list of (mb, idlist, mat). Coordinates scaled to studs. local: mesh already
    authored about the origin (wheels), so only the object location moves."""
    sub = (0, 0, 0) if local else origin
    vmap = {}
    co = []
    fl = []
    mats = []
    sharp = set()
    for mb, ids, mat in faces:
        nids = []
        for i in ids:
            key = (id(mb), i)
            if key not in vmap:
                vmap[key] = len(co)
                c = mb.co[i]
                co.append(((c.x - sub[0]) * S, (c.y - sub[1]) * S, (c.z - sub[2]) * S))
            nids.append(vmap[key])
        fl.append(nids)
        if mat not in mats:
            mats.append(mat)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bv = [bm.verts.new(c) for c in co]
    bm.verts.ensure_lookup_table()
    midx = {m: k for k, m in enumerate(mats)}
    fmats = []
    for (mb, ids, mat), nids in zip(faces, fl):
        try:
            f = bm.faces.new([bv[i] for i in nids])
        except ValueError:
            continue
        f.material_index = midx[mat]
        f.smooth = True
    # v11: triangulate the authored quads (beauty split) so the smooth shading
    # does not interpolate across non-planar quads (the X-shaped shading on the doors).
    bm.faces.ensure_lookup_table()
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    # sharp edges: from builder marks and by angle
    inv = {}
    for (mbid, i), n in vmap.items():
        inv[(mbid, i)] = n
    marks = set()
    for mb, _, _ in faces:
        for a, b in mb.sharp:
            ka, kb = (id(mb), a), (id(mb), b)
            if ka in inv and kb in inv:
                marks.add(frozenset((inv[ka], inv[kb])))
    bm.edges.ensure_lookup_table()
    for e in bm.edges:
        key = frozenset((e.verts[0].index, e.verts[1].index))
        if key in marks:
            e.smooth = False
        elif len(e.link_faces) == 2:
            try:
                if e.calc_face_angle() > math.radians(40):
                    e.smooth = False
            except ValueError:
                pass
        if len(e.link_faces) != 2:
            pass
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(MATS[m])
    ob = bpy.data.objects.new(name, me)
    ob.location = (origin[0] * S, origin[1] * S, origin[2] * S)
    (col or bpy.context.scene.collection).objects.link(ob)
    return ob


def shell_checks(mb):
    edges = {}
    for fi, ids in enumerate(mb.f):
        for a, b in zip(ids, ids[1:] + ids[:1]):
            edges.setdefault((a, b), []).append(fi)
    incons = sum(1 for (a, b), fs in edges.items() if len(fs) > 1)
    und = {}
    for (a, b), fs in edges.items():
        k = (min(a, b), max(a, b))
        und[k] = und.get(k, 0) + len(fs)
    nonman = sum(1 for v in und.values() if v > 2)
    boundary = sum(1 for v in und.values() if v == 1)
    bad = [[round(c, 3) for c in (mb.co[a] + mb.co[b]) / 2] for (a, b), fs in edges.items() if len(fs) > 1]
    return {"bad_edge_mid_m": bad[:40], "faces": len(mb.f), "verts": len(mb.co), "same_direction_edges": incons,
            "nonmanifold_edges": nonman, "boundary_edges": boundary}


def build(report):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    make_materials()
    st, secs = build_loft()
    PF = secs[0][0]
    PR = secs[-1][0]
    fgrid, backs = build_front(PF)
    build_front_details(fgrid)
    rgrid = build_rear(PR)
    build_rear_details(rgrid)
    report["wing_z"] = build_wing()
    build_mirrors()
    build_small()
    build_interior()
    report["shell_check"] = shell_checks(SHELL)
    report["stations"] = len(st)
    report["crossing_y_m"] = round(YX, 3)
    objs = {}
    bym = {}
    for mb in (SHELL, PARTS):
        for ids, m in zip(mb.f, mb.fm):
            bym.setdefault(m, []).append((mb, ids, m))
    for m, faces in bym.items():
        objs[OBJ_NAME[m]] = make_object(OBJ_NAME[m], faces)
    centres = {}
    for tag, x, y, side, rd in (("FL", TRACK_F / 2, FA, 1, 0.180), ("FR", -TRACK_F / 2, FA, -1, 0.180),
                                ("RL", TRACK_R / 2, RA, 1, 0.157), ("RR", -TRACK_R / 2, RA, -1, 0.157)):
        parts = build_wheel(tag, x, y, side, rd)
        for nm, mb in parts.items():
            objs[nm] = make_object(nm, [(mb, ids, m) for ids, m in zip(mb.f, mb.fm)], origin=(x, y, WR),
                                   local=True)
        centres[tag] = [round(x * S, 4), round(y * S, 4), round(WR * S, 4)]
    bpy.context.view_layer.update()
    return objs, centres


# ---------------------------------------------------------------- checks
def world_tris(o):
    me = o.data
    me.calc_loop_triangles()
    mw = o.matrix_world
    vs = [mw @ v.co for v in me.vertices]
    return vs, [tuple(t.vertices) for t in me.loop_triangles]


def geometry_checks(objs):
    out = {}
    bvh = {}
    for n, o in objs.items():
        vs, ts = world_tris(o)
        bvh[n] = (BVHTree.FromPolygons(vs, ts), vs)
    body = bvh["Body"][0]
    tyre_body = {}
    for tag in ("FL", "FR", "RL", "RR"):
        hits = 0
        for other in ("Body", "Trim", "WheelWells", "Trim_Red", "Shutlines"):
            if other in bvh:
                hits += len(bvh["Wheel_" + tag][0].overlap(bvh[other][0]))
        tyre_body[tag] = hits
    out["tyre_vs_body_overlapping_tri_pairs"] = tyre_body
    out["tyre_min_z_studs"] = {t: round(min(v.z for v in bvh["Wheel_" + t][1]), 4) for t in ("FL", "FR", "RL", "RR")}
    # floating: min distance from each part to any other object
    gaps = {}
    for n, (tree, vs) in bvh.items():
        best = 1e9
        for m, (t2, _) in bvh.items():
            if m == n:
                continue
            for v in vs[::max(1, len(vs) // 400)]:
                r = t2.find_nearest(v)
                if r[0] is not None:
                    best = min(best, r[3])
            if best < 0.02:
                break
        gaps[n] = round(best, 4)
    out["min_gap_to_other_objects_studs"] = gaps
    out["floating_parts"] = [n for n, g in gaps.items() if g > 0.05]
    return out


# ---------------------------------------------------------------- renders (v9 setup; framing scaled to the new car size)
K = S * 0.28   # camera distances and ortho scales were authored for the 0.28 m/stud size


def look_at(cam, loc, target):
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_previews(out_dir, name):
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "MATERIAL"
    sh.show_cavity = True
    sh.cavity_type = "BOTH"
    sh.show_shadows = True
    sh.shadow_intensity = 0.4
    sh.show_specular_highlight = True
    try:
        scene.display.render_aa = "16"
    except Exception:
        pass
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.color = (0.30, 0.31, 0.32)
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"

    bpy.ops.mesh.primitive_plane_add(size=120 * K, location=(0, 0, 0))
    ground = bpy.context.active_object
    ground.name = "_Ground"
    gm = bpy.data.materials.new("_GroundMat")
    gm.diffuse_color = (0.42, 0.42, 0.43, 1)
    ground.data.materials.append(gm)

    cam_data = bpy.data.cameras.new("_Cam")
    cam = bpy.data.objects.new("_Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    shots = [
        ("side", (40, 0.0, 2.55), (0, 0.0, 2.55), "ORTHO", 18.6, (1800, 720), False),
        ("front", (0, -27.0, 5.0), (0, -6.0, 2.2), "PERSP", 85.0, (1200, 900), False),
        ("rear", (0, 27.5, 4.4), (0, 6.5, 2.2), "PERSP", 85.0, (1200, 900), False),
        ("front34", (19.9, -16.7, 5.0), (0, 0.0, 2.0), "PERSP", 50.0, (1536, 1152), False),
        ("rear34", (19.7, 13.8, 1.9), (0, 1.5, 2.1), "PERSP", 50.0, (1500, 1500), False),
        ("clay_side", (40, 0.0, 2.55), (0, 0.0, 2.55), "ORTHO", 18.6, (1800, 720), True),
        ("clay_front", (0, -40, 2.6), (0, 0, 2.6), "ORTHO", 8.4, (1200, 800), True),
        ("clay_rear", (0, 40, 2.6), (0, 0, 2.6), "ORTHO", 8.4, (1200, 800), True),
        ("clay_top", (0, 0.0, 40), (0, 0.0, 0), "ORTHO", 18.6, (1800, 900), True),
        ("clay_front34", (19.9, -16.7, 5.0), (0, 0.0, 2.0), "PERSP", 50.0, (1536, 1152), True),
        ("clay_rear34", (17.5, 17.0, 4.5), (0, 1.0, 2.0), "PERSP", 50.0, (1536, 1152), True),
    ]
    only = os.environ.get("EN10_SHOTS")
    if only:
        keep = set(only.split(","))
        shots = [s for s in shots if s[0] in keep]
    colours = {m.name: tuple(m.diffuse_color) for m in bpy.data.materials}
    clay = {PFX + "Glass": 0.16, PFX + "Tyre": 0.12, PFX + "Grille": 0.1, PFX + "Well": 0.1,
            PFX + "Lens": 0.14, PFX + "Fascia": 0.2, PFX + "Brake": 0.22}
    paths = []
    for sname, loc, tgt, kind, val, res, is_clay in shots:
        loc = tuple(c * K for c in loc)
        tgt = tuple(c * K for c in tgt)
        for m in bpy.data.materials:
            if m.name.startswith(PFX):
                if is_clay:
                    g = clay.get(m.name, 0.55)
                    m.diffuse_color = (g, g, g, 1)
                else:
                    m.diffuse_color = colours[m.name]
        sh.show_specular_highlight = not is_clay
        scene.display.light_direction = (0.55, -0.25, 0.45) if is_clay else (0.35, -0.45, 0.82)
        if sname == "clay_top":
            cam.rotation_euler = (0, 0, math.pi / 2)
            cam.location = loc
        else:
            look_at(cam, loc, tgt)
        cam_data.type = kind
        if kind == "ORTHO":
            cam_data.ortho_scale = val * K
        else:
            cam_data.lens = val
        cam_data.clip_end = 300
        scene.render.resolution_x, scene.render.resolution_y = res
        scene.render.resolution_percentage = 100
        path = os.path.join(out_dir, f"{name}_{sname}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        paths.append(path)
    for m in bpy.data.materials:
        if m.name in colours:
            m.diffuse_color = colours[m.name]
    bpy.data.objects.remove(ground, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    return paths


def tri_counts(objs):
    out = {}
    for name, o in objs.items():
        o.data.calc_loop_triangles()
        out[name] = len(o.data.loop_triangles)
    return out


# ---------------------------------------------------------------- LOD tiers (brief: 60k / 30k / 12k / 3k)
LOD_BUDGET = {"LOD0": 60000, "LOD1": 30000, "LOD2": 12000, "LOD3": 3000}


def lod_copies(objs, ratio):
    """Decimated copies of every mesh (collapse, triangles only), linked into the scene."""
    copies = []
    for name, o in objs.items():
        d = o.copy()
        d.data = o.data.copy()
        d.name = f"{name}_lod"
        bpy.context.collection.objects.link(d)
        mod = d.modifiers.new("LOD", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.01, min(1.0, ratio))
        bpy.context.view_layer.objects.active = d
        bpy.ops.object.modifier_apply(modifier=mod.name)
        copies.append(d)
    return copies


def export_selection(copies, name):
    """FBX of only the given copies, same Roblox axis settings as tools/blender/export_fbx.py."""
    export_dir = os.path.join(REPO, "art", "export", "Abdur")
    os.makedirs(export_dir, exist_ok=True)
    path = os.path.join(export_dir, f"{name}.fbx")
    bpy.ops.object.select_all(action="DESELECT")
    for d in copies:
        d.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=True,
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        path_mode="COPY",
        embed_textures=True,
    )
    return path


def export_lods(objs, base):
    """LOD1..LOD3 from the LOD0 meshes, ratio chosen from the current triangle total."""
    total = sum(tri_counts(objs).values())
    out = {}
    for lod in ("LOD1", "LOD2", "LOD3"):
        # Collapse does not land exactly on small targets (tiny parts keep minimum faces), so
        # retry with the ratio corrected by the miss, at most four passes.
        ratio = LOD_BUDGET[lod] / max(1, total)
        for attempt in range(4):
            copies = lod_copies(objs, ratio)
            tris = sum(tri_counts({c.name: c for c in copies}).values())
            if tris <= LOD_BUDGET[lod] * 1.02 or attempt == 3:
                break
            for c in copies:
                bpy.data.objects.remove(c, do_unlink=True)
            ratio *= LOD_BUDGET[lod] / tris
        path = export_selection(copies, f"{base}_{lod}")
        out[lod] = {"ratio": round(ratio, 3), "triangles": tris, "budget": LOD_BUDGET[lod], "fbx": path}
        for c in copies:
            bpy.data.objects.remove(c, do_unlink=True)
    return out


def main():
    report = {"errors": [], "name": NAME, "scale_studs_per_m": S}
    try:
        objs, centres = build(report)
        report["triangles"] = tri_counts(objs)
        report["triangles_total"] = sum(report["triangles"].values())
        report["mesh_count"] = len(objs)
        report["max_mesh"] = max(report["triangles"].items(), key=lambda kv: kv[1])
        allv = []
        nomirror = []
        for n, o in objs.items():
            vs = [o.matrix_world @ v.co for v in o.data.vertices]
            allv += vs
            if n not in ("Exhaust_Mirror",):
                nomirror += vs
        report["bounds_studs"] = {ax: [round(min(v[i] for v in allv), 3), round(max(v[i] for v in allv), 3)]
                                  for ax, i in (("x", 0), ("y", 1), ("z", 2))}
        bx = [v.x for v in nomirror if not (abs(v.y / S - (-0.80)) < 0.12 and v.z / S > 0.9)]
        report["width_excl_mirrors_studs"] = round(max(bx) - min(bx), 3)
        report["target_studs"] = {"length": round(L_ALL * S, 3), "width": round(W_ALL * S, 3),
                                  "height": round(H_ALL * S, 3), "wheelbase": round(WB * S, 3)}
        report["wheel_centres_studs"] = centres
        report["checks"] = geometry_checks(objs)
        if DO_EXPORT:
            exp_path = os.path.join(REPO, "tools", "blender", "export_fbx.py")
            ns = {"__name__": "export_fbx", "__file__": exp_path}
            exec(compile(open(exp_path, encoding="utf-8").read(), exp_path, "exec"), ns)
            report["export"] = ns["export"]("Abdur", NAME)
            report["lods"] = export_lods(objs, NAME)
        report["lod0_budget"] = LOD_BUDGET["LOD0"]
        report["lod0_within_budget"] = report["triangles_total"] <= LOD_BUDGET["LOD0"]
        report["renders"] = render_previews(OUT_DIR, NAME)
    except Exception:
        import traceback
        report["errors"].append(traceback.format_exc())
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(OUT_DIR, f"{NAME}_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1, default=str)


main()
