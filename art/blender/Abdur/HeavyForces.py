"""The 5+ star police forces, rebuilt with far more detail (2026-11-19).

Replaces the simple ArmyTank.py / SwatVan.py / ArmyTruck.py / UFO.py bodies and
tools/blender/helicopter.py. Same footprints, same part names the game code relies on:

  ArmyTank          Barrel (Server/ArmyTank aims with it and puts the muzzle flash on it), Hull, Turret
  SwatVan/ArmyTruck Body (PoliceCarBuilder sizes the hitbox from it and tints it), Glass,
                    LightLeft / LightRight (flashing bar), Headlights, Taillights, Wheels, Rims
  PoliceHelicopter  Body, Rotor (spun round its own Y), TailRotor (spun round its own X), Searchlight
  UFO               Dome (Server/Escalation finds "up" from it), Hull

Every other part is visual only. Colours are per part (one material per object); Roblox's
Import 3D drops them, so tools/roblox/SetupPoliceForces.luau paints the imported parts by name
from the table this script prints (keep the two in step).

1 unit = 1 stud, front = -Y, up = +Z, origin at the bottom centre (docs/art-pipeline.md).

Run headless (builds, renders art/blender/Abdur/previews/<Name>.png, exports art/export/Abdur/<Name>.fbx):
  blender-launcher.exe --background --factory-startup --python art/blender/Abdur/HeavyForces.py -- [Tank Swat Truck Heli Ufo] [--noexport]
"""

import math
import os
import random
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402

TAU = math.tau

# ----------------------------------------------------------------------------------------
# Geometry helpers. Every shape is built in its own temporary bmesh, then merged (with an
# optional transform) into the part it belongs to.


def T(x, y, z):
    return Matrix.Translation((x, y, z))


def R(axis, deg):
    return Matrix.Rotation(math.radians(deg), 4, axis)


def xr(side, a, b):
    """Sorted x range side*a .. side*b (for left/right mirrored boxes)."""
    return sorted((side * a, side * b))


def merge(dst, src, mat=None):
    vmap = {}
    for v in src.verts:
        vmap[v] = dst.verts.new(mat @ v.co if mat is not None else v.co)
    for f in src.faces:
        try:
            dst.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    src.free()


def s_box(lo, hi, bevel=0.0):
    bm = bmesh.new()
    ab.add_box(bm, lo, hi)
    if bevel > 0:
        ab.bevel_all(bm, bevel, segments=1)
    return bm


def s_cbox(size, bevel=0.0):
    """Box of `size` centred on the origin (place it with a matrix)."""
    sx, sy, sz = size
    return s_box((-sx / 2, -sy / 2, -sz / 2), (sx / 2, sy / 2, sz / 2), bevel)


def s_cyl(r, depth, axis="Z", seg=16, r2=None):
    """Capped cylinder (or cone with r2) centred on the origin along `axis`."""
    bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    rot = {"X": R("Y", 90), "Y": R("X", -90), "Z": Matrix.Identity(4)}[axis]
    bmesh.ops.transform(bm, matrix=rot, verts=res["verts"])
    return bm


def s_tube(a, b, r, seg=8):
    """Cylinder from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = s_cyl(r, d.length, "Z", seg)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=bm.verts)
    return bm


def s_prism_x(profile, x0, x1, bevel=0.0):
    """Extrudes a closed (y, z) side profile across x0..x1."""
    bm = bmesh.new()
    left = [bm.verts.new((x0, y, z)) for y, z in profile]
    right = [bm.verts.new((x1, y, z)) for y, z in profile]
    n = len(profile)
    bm.faces.new(left)
    bm.faces.new(list(reversed(right)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([left[i], left[j], right[j], right[i]])
    if bevel > 0:
        ab.bevel_all(bm, bevel, segments=1)
    return bm


def s_prism_y(profile, y0, y1):
    """Extrudes a closed (x, z) front profile along y0..y1."""
    bm = bmesh.new()
    ab.add_prism_y(bm, profile, y0, y1)
    return bm


def s_loft(rings, cap=True):
    """Joins closed rings (lists of equal length) into one surface, capping both ends."""
    bm = bmesh.new()
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new([a[i], a[j], b[j], b[i]])
    if cap:
        bm.faces.new(vr[0])
        bm.faces.new(list(reversed(vr[-1])))
    return bm


def s_lathe(profile, seg=32):
    """Revolves an (r, z) profile round Z (closed when the profile starts/ends at r ~ 0)."""
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = TAU * i / seg
        c, s = math.cos(a), math.sin(a)
        rings.append([bm.verts.new((r * c, r * s, z)) for r, z in profile])
    for i in range(seg):
        j = (i + 1) % seg
        for k in range(len(profile) - 1):
            bm.faces.new([rings[i][k], rings[j][k], rings[j][k + 1], rings[i][k + 1]])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.02)
    return bm


def s_slab(p0, p1, p2, p3, normal, t0=0.0, t1=0.05):
    """Thin plate on a quad (corners in order), lifted t0..t1 along `normal`."""
    n = Vector(normal).normalized()
    pts = [Vector(p) for p in (p0, p1, p2, p3)]
    bm = bmesh.new()
    lo = [bm.verts.new(p + n * t0) for p in pts]
    hi = [bm.verts.new(p + n * t1) for p in pts]
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new([lo[i], lo[j], hi[j], hi[i]])
    return bm


def superellipse(cx, y, hw, zb, zt, n=20, p=2.6, a0=0.0, a1=TAU, inflate=0.0, closed=True):
    """Rounded-rectangle cross-section at y (x half-width hw, z from zb to zt)."""
    zc, hh = (zb + zt) / 2, (zt - zb) / 2
    pts = []
    count = n if closed else n + 1
    for i in range(count):
        a = a0 + (a1 - a0) * i / n
        c, s = math.cos(a), math.sin(a)
        x = cx + (hw + inflate) * math.copysign(abs(c) ** (2 / p), c)
        z = zc + (hh + inflate) * math.copysign(abs(s) ** (2 / p), s)
        pts.append((x, y, z))
    return pts


PIXEL_FONT = {
    "S": ["###", "#..", "###", "..#", "###"],
    "W": ["#...#", "#...#", "#.#.#", "#.#.#", ".#.#."],
    "A": [".#.", "#.#", "###", "#.#", "#.#"],
    "T": ["###", ".#.", ".#.", ".#.", ".#."],
    "P": ["##.", "#.#", "##.", "#..", "#.."],
    "O": ["###", "#.#", "#.#", "#.#", "###"],
    "L": ["#..", "#..", "#..", "#..", "###"],
    "I": ["#", "#", "#", "#", "#"],
    "C": ["###", "#..", "#..", "#..", "###"],
    "E": ["###", "#..", "##.", "#..", "###"],
    "R": ["##.", "#.#", "##.", "#.#", "#.#"],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
    "Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
}


def text_on_side(bm, word, x, y_start, z_top, px, direction, depth=0.05):
    """Block letters on a side wall at x, reading along +y (direction 1) or -y (-1)."""
    sx = 1 if x > 0 else -1
    cursor = 0.0
    for ch in word:
        rows = PIXEL_FONT[ch]
        for r, row in enumerate(rows):
            for c, cell in enumerate(row):
                if cell != "#":
                    continue
                ya = y_start + direction * (cursor + c * px)
                yb = ya + direction * px
                za = z_top - (r + 1) * px
                xa, xb = sorted((x, x + sx * depth))
                merge(bm, s_box((xa, min(ya, yb), za), (xb, max(ya, yb), za + px)))
        cursor += (len(rows[0]) + 1) * px


def star(bm, centre, radius, normal_axis, depth=0.04):
    """Five-point star (army marking) on a plane facing +/- along normal_axis ('X+', 'X-', 'Z+')."""
    pts2 = []
    for i in range(10):
        a = math.pi / 2 + TAU * i / 10
        r = radius if i % 2 == 0 else radius * 0.4
        pts2.append((r * math.cos(a), r * math.sin(a)))
    cx, cy, cz = centre
    sign = 1 if normal_axis.endswith("+") else -1

    def place(u, v, off):
        if normal_axis[0] == "X":
            return Vector((cx + sign * off, cy - sign * u, cz + v))
        return Vector((cx + u, cy - v, cz + off))

    s = bmesh.new()
    for off in (0.0, depth):
        c = s.verts.new(place(0, 0, off))
        ring = [s.verts.new(place(u, v, off)) for u, v in pts2]
        for i in range(10):
            j = (i + 1) % 10
            s.faces.new([c, ring[i], ring[j]] if off else [c, ring[j], ring[i]])
    lo = s.verts[:11]
    hi = s.verts[11:]
    for i in range(10):
        j = (i + 1) % 10
        s.faces.new([lo[1 + i], lo[1 + j], hi[1 + j], hi[1 + i]])
    merge(bm, s)


def camo_patches(bm, rng, p0, p1, p3, outward_ref, count, rmin, rmax):
    """Irregular paint blobs on the plane through p0 (u = p1 - p0, v = p3 - p0)."""
    p0, p1, p3 = Vector(p0), Vector(p1), Vector(p3)
    u, v = p1 - p0, p3 - p0
    n = u.cross(v).normalized()
    if n.dot(p0 - Vector(outward_ref)) < 0:
        n = -n
    lu, lv = u.length, v.length
    for _ in range(count):
        cs, ct = rng.uniform(0.08, 0.92), rng.uniform(0.08, 0.92)
        rad = rng.uniform(rmin, rmax)
        k = 9
        rim = []
        for i in range(k):
            a = TAU * i / k + rng.uniform(-0.25, 0.25)
            rr = rad * rng.uniform(0.55, 1.3)
            s = min(max(cs + rr * math.cos(a) / lu, 0.015), 0.985)
            t = min(max(ct + rr * math.sin(a) / lv, 0.015), 0.985)
            rim.append(p0 + u * s + v * t)
        centre = p0 + u * cs + v * ct
        patch = bmesh.new()
        layers = []
        for off in (0.012, 0.035):
            c = patch.verts.new(centre + n * off)
            ring = [patch.verts.new(p + n * off) for p in rim]
            layers.append((c, ring))
        (c0, r0), (c1, r1) = layers
        for i in range(k):
            j = (i + 1) % k
            patch.faces.new([c0, r0[j], r0[i]])
            patch.faces.new([c1, r1[i], r1[j]])
            patch.faces.new([r0[i], r0[j], r1[j], r1[i]])
        merge(bm, patch)


def treaded_wheel(tyres, rims, centre, r, width, side, rim_r=None, blocks=20, rim_color_bolts=True, chevron=False):
    """Tyre with tread blocks plus a rim with hub and lug bolts on the outer face."""
    x, y, z = centre
    merge(tyres, s_cyl(r - 0.12, width, "X", 24), T(x, y, z))
    for i in range(blocks):
        a = TAU * i / blocks
        rot = R("X", math.degrees(a))
        if chevron:
            for half in (-1, 1):
                off = 0.12 if (i % 2 == 0) == (half > 0) else -0.12
                blk = s_cbox((width * 0.46, 0.34, 0.18))
                merge(tyres, blk, T(x + half * width * 0.25, y, z) @ rot @ T(0, off, r - 0.09))
        else:
            blk = s_cbox((width * 0.96, 0.3, 0.16))
            merge(tyres, blk, T(x, y, z) @ rot @ T(0, 0, r - 0.08))
    rim_r = rim_r or r * 0.6
    face = x + side * (width / 2)
    merge(rims, s_cyl(rim_r, 0.12, "X", 20), T(face - side * 0.02, y, z))
    merge(rims, s_cyl(rim_r * 0.42, 0.22, "X", 12), T(face + side * 0.06, y, z))
    if rim_color_bolts:
        for i in range(8):
            a = TAU * i / 8
            merge(rims, s_cyl(0.06, 0.12, "X", 6), T(face + side * 0.08, y + math.cos(a) * rim_r * 0.62, z + math.sin(a) * rim_r * 0.62))


# ----------------------------------------------------------------------------------------
# Parts registry: one bmesh per named part, finished into objects at the end.


class Parts:
    def __init__(self):
        self.order = []
        self.data = {}

    def __call__(self, name, color, rough=0.5, smooth=False):
        if name not in self.data:
            self.data[name] = (bmesh.new(), color, rough, smooth)
            self.order.append(name)
        return self.data[name][0]

    def finish(self):
        objs = []
        for name in self.order:
            bm, color, rough, smooth = self.data[name]
            obj = ab.finish(name, bm, (*color, 1.0) if len(color) == 3 else color, roughness=rough)
            if smooth:
                for poly in obj.data.polygons:
                    poly.use_smooth = True
                if hasattr(obj.data, "set_sharp_from_angle"):
                    obj.data.set_sharp_from_angle(angle=math.radians(40))
            objs.append(obj)
        return objs


# Colours (linear RGB) and the Roblox material each part gets (SetupPoliceForces.luau).
OLIVE = (0.13, 0.16, 0.07)
DARK_METAL = (0.045, 0.048, 0.05)
RUBBER = (0.018, 0.018, 0.02)
WHITE = (0.8, 0.8, 0.78)
RED = (1.0, 0.04, 0.04)
BLUE = (0.04, 0.15, 1.0)
HEAD = (1.0, 0.95, 0.8)
TAIL = (0.8, 0.02, 0.02)
GLASS = (0.03, 0.045, 0.07)


# ----------------------------------------------------------------------------------------
# ArmyTank: modern main battle tank, 10.9 x 22.8 x 7.3 studs.


def tank():
    P = Parts()
    rng = random.Random(7)
    hull = P("Hull", OLIVE, 0.8)
    armour = P("Armour", (0.15, 0.18, 0.085), 0.8)
    tracks = P("Tracks", (0.03, 0.03, 0.03), 0.95)
    wheels = P("Wheels", RUBBER, 0.9)
    hubs = P("Hubs", (0.12, 0.14, 0.06), 0.7)
    turret = P("Turret", OLIVE, 0.8)
    barrel = P("Barrel", (0.09, 0.11, 0.05), 0.6)
    det = P("Details", DARK_METAL, 0.7)
    gear = P("Gear", (0.3, 0.26, 0.15), 0.95)
    camo_d = P("CamoDark", (0.035, 0.045, 0.025), 0.85)
    camo_t = P("CamoTan", (0.36, 0.3, 0.16), 0.85)
    glass = P("Glass", (0.02, 0.06, 0.08), 0.1)
    lights = P("Headlights", HEAD, 0.3)
    tail = P("Taillights", TAIL, 0.3)

    TX, TW = 4.15, 2.3  # track centre line and width
    # --- Hull: belly between the tracks, upper hull with a long glacis over them.
    merge(hull, s_prism_x([(-8.3, 1.5), (-7.2, 0.8), (7.3, 0.8), (8.4, 1.5), (8.4, 2.7), (-8.3, 2.7)], -3.0, 3.0))
    upper = [(-8.9, 2.65), (-8.9, 3.0), (-5.0, 4.0), (7.9, 4.0), (8.8, 3.5), (8.8, 2.65)]
    merge(hull, s_prism_x(upper, -5.3, 5.3, bevel=0.06))
    glacis_dz = 1.0 / 3.9

    def glacis_z(y):
        return 3.0 + (y + 8.9) * glacis_dz

    glacis_deg = math.degrees(math.atan(glacis_dz))
    # Armour tiles on the glacis, driver's hatch and periscopes.
    for ix in range(-3, 4):
        if ix == 0:
            continue
        for iy in range(2):
            y = -8.2 + iy * 1.15
            m = T(ix * 0.95 - math.copysign(0.0, ix), y, glacis_z(y)) @ R("X", glacis_deg)
            merge(armour, s_cbox((0.85, 1.0, 0.16), 0.03), m @ T(0, 0, 0.08))
    hatch_y = -5.6
    merge(det, s_cyl(0.6, 0.14, "Z", 14), T(0, hatch_y, glacis_z(hatch_y)) @ R("X", glacis_deg) @ T(0, 0, 0.07))
    for dx in (-0.55, 0.0, 0.55):
        merge(det, s_cbox((0.42, 0.22, 0.3), 0.03), T(dx, hatch_y - 0.75, glacis_z(hatch_y - 0.75) + 0.12))
        merge(glass, s_cbox((0.34, 0.03, 0.12)), T(dx, hatch_y - 0.87, glacis_z(hatch_y - 0.75) + 0.16))
    # Headlight clusters with guards, front corners of the glacis.
    for side in (-1, 1):
        x, y = side * 4.3, -8.5
        z = glacis_z(y) + 0.25
        merge(det, s_cbox((0.9, 0.5, 0.5), 0.04), T(x, y, z))
        merge(lights, s_cyl(0.16, 0.05, "Y", 10), T(x - 0.2, y - 0.26, z + 0.05))
        merge(lights, s_cyl(0.12, 0.05, "Y", 10), T(x + 0.22, y - 0.26, z + 0.05))
        merge(det, s_tube((x - 0.5, y - 0.45, z - 0.25), (x - 0.5, y - 0.45, z + 0.35), 0.04, 6))
        merge(det, s_tube((x + 0.5, y - 0.45, z - 0.25), (x + 0.5, y - 0.45, z + 0.35), 0.04, 6))
        merge(det, s_tube((x - 0.5, y - 0.45, z + 0.35), (x + 0.5, y - 0.45, z + 0.35), 0.04, 6))
        # Tow hooks front and rear.
        merge(det, s_cbox((0.35, 0.5, 0.35), 0.05), T(side * 2.2, -8.5, 1.7))
        merge(det, s_cbox((0.35, 0.5, 0.35), 0.05), T(side * 2.2, 8.55, 1.9))
        merge(tail, s_cbox((0.5, 0.06, 0.25)), T(side * 4.4, 8.83, 3.2))
    # Engine deck: louvred grilles, access panels, exhausts.
    for i in range(9):
        y = 5.0 + i * 0.32
        merge(det, s_box((-2.6, y, 4.0), (2.6, y + 0.16, 4.1)))
    for side in (-1, 1):
        merge(det, s_box((side * 3.2 - 0.9, 1.8, 4.0), (side * 3.2 + 0.9, 4.3, 4.06)))
        merge(det, s_box((side * 2.6 - 0.7, 8.75, 3.0), (side * 2.6 + 0.7, 8.95, 3.45)))  # exhaust grilles
    # Fender stowage: toolboxes, jerrycans, a shovel and a tow cable.
    for side in (-1, 1):
        merge(det, s_box((side * 4.3 - 0.45, 4.6, 4.0), (side * 4.3 + 0.45, 7.6, 4.55)), None)
        for k in range(2):
            merge(gear, s_cbox((0.5, 0.35, 0.75), 0.05), T(side * 4.75, 6.9 + k * 0.4, 4.4))
        merge(det, s_tube((side * 4.6, -3.5, 4.07), (side * 4.6, 0.4, 4.07), 0.07, 6))
        merge(det, s_cbox((0.12, 0.6, 0.45)), T(side * 4.6, -3.9, 4.1))
        for k in range(7):
            merge(det, s_cyl(0.09, 0.28, "X", 6), T(side * 5.2, -3.0 + k * 0.6, 4.02))
    # --- Track run: road wheels, idler, sprocket, return rollers and a linked track.
    sprocket = (7.6, 1.35, 1.15)
    idler = (-7.7, 1.35, 1.1)
    path = [(-6.4, 0.11), (6.4, 0.11)]
    ys, zs, rs = sprocket
    for i in range(0, 13):
        a = -math.pi / 2 + math.pi * i / 12
        path.append((ys + (rs + 0.11) * math.cos(a), zs + (rs + 0.11) * math.sin(a)))
    yi, zi, ri = idler
    for i in range(0, 13):
        a = math.pi / 2 + math.pi * i / 12
        path.append((yi + (ri + 0.11) * math.cos(a), zi + (ri + 0.11) * math.sin(a)))
    # Resample the loop into evenly spaced links.
    seg_lens = []
    for i in range(len(path)):
        a, b = Vector(path[i]), Vector(path[(i + 1) % len(path)])
        seg_lens.append((a, b, (b - a).length))
    total = sum(s[2] for s in seg_lens)
    links = int(total / 0.42)
    step = total / links
    for side in (-1, 1):
        x = side * TX
        dist, si, acc = 0.0, 0, 0.0
        for k in range(links):
            target = k * step
            while acc + seg_lens[si][2] < target:
                acc += seg_lens[si][2]
                si += 1
            a, b, length = seg_lens[si]
            t = (target - acc) / length
            p = a.lerp(b, t)
            d = (b - a).normalized()
            ang = math.degrees(math.atan2(d.y, d.x))
            m = T(x, p.x, p.y) @ R("X", ang)
            merge(tracks, s_cbox((TW, 0.36, 0.2)), m)
            merge(tracks, s_cbox((TW + 0.12, 0.1, 0.08)), m @ T(0, 0.1, -0.12))  # grouser
            merge(tracks, s_cbox((0.18, 0.2, 0.24)), m @ T(0, 0, 0.2))  # guide horn
        del dist
        # Double road wheels with olive hubs.
        for i in range(7):
            y = -5.7 + i * 1.9
            for dx in (-0.47, 0.47):
                merge(wheels, s_cyl(0.84, 0.56, "X", 20), T(x + dx, y, 1.06))
                merge(hubs, s_cyl(0.6, 0.6, "X", 16), T(x + dx, y, 1.06))
            merge(det, s_cyl(0.22, 0.3, "X", 8), T(x + side * 0.9, y, 1.06))
        # Sprocket (rear) with teeth, idler (front), return rollers.
        merge(hubs, s_cyl(1.0, 0.5, "X", 22), T(x, ys, zs))
        for i in range(12):
            a = TAU * i / 12
            merge(det, s_cbox((0.6, 0.3, 0.32)), T(x, ys, zs) @ R("X", math.degrees(a)) @ T(0, 0, 1.08))
        merge(det, s_cyl(0.35, 0.8, "X", 10), T(x, ys, zs))
        merge(wheels, s_cyl(0.98, 0.9, "X", 20), T(x, yi, zi))
        merge(hubs, s_cyl(0.7, 0.96, "X", 16), T(x, yi, zi))
        for y in (-3.0, 0.5, 4.0):
            merge(det, s_cyl(0.24, 1.2, "X", 10), T(x, y, 2.12))
        # Side skirts in six bolted panels.
        edges = [-8.3, -5.6, -2.9, -0.2, 2.5, 5.2, 7.7]
        for k in range(6):
            y0, y1 = edges[k] + 0.04, edges[k + 1] - 0.04
            xa, xb = sorted((side * 5.32, side * 5.52))
            zb = 1.45 if k else 1.9
            merge(armour, s_box((xa, y0, zb), (xb, y1, 2.75), 0.03))
            for by in (y0 + 0.25, y1 - 0.25):
                for bz in (zb + 0.2, 2.55):
                    merge(det, s_cyl(0.07, 0.08, "X", 6), T(side * 5.55, by, bz))
    # --- Turret: wedge-fronted frustum (planar faces so the camo can sit on them).
    base = [(-1.45, -4.6), (1.45, -4.6), (3.35, -3.3), (3.6, 1.6), (3.3, 4.4), (-3.3, 4.4), (-3.6, 1.6), (-3.35, -3.3)]
    cx, cy = 0.0, 0.0
    k = 0.86
    top = [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in base]
    z0, z1 = 4.0, 6.0
    rb = [(x, y, z0) for x, y in base]
    rt = [(x, y, z1) for x, y in top]
    merge(turret, s_loft([rb, rt]))
    merge(det, s_cyl(3.1, 0.2, "Z", 32), T(0, 0.3, 4.0))  # turret ring
    # Cheek armour modules either side of the mantlet, gun mantlet, bustle.
    for side in (-1, 1):
        merge(armour, s_prism_x([(-5.4, 4.2), (-4.3, 4.2), (-3.2, 5.9), (-4.5, 5.9)], *xr(side, 1.3, 3.1)))
    merge(turret, s_box((-1.05, -5.2, 4.35), (1.05, -4.2, 5.75), 0.12))
    merge(turret, s_box((-2.9, 3.6, 4.3), (2.9, 5.2, 5.8), 0.1))
    # Bustle basket with stowed bags.
    for z in (5.0, 5.8):
        merge(det, s_tube((-3.0, 5.2, z), (-3.0, 6.1, z), 0.05, 6))
        merge(det, s_tube((3.0, 5.2, z), (3.0, 6.1, z), 0.05, 6))
        merge(det, s_tube((-3.0, 6.1, z), (3.0, 6.1, z), 0.05, 6))
    for x in (-3.0, -1.0, 1.0, 3.0):
        merge(det, s_tube((x, 6.1, 4.6), (x, 6.1, 5.85), 0.05, 6))
    merge(det, s_box((-3.0, 5.2, 4.55), (3.0, 6.1, 4.65)))
    for x, w in ((-2.1, 1.4), (-0.4, 1.5), (1.4, 1.2), (2.5, 0.7)):
        merge(gear, s_cbox((w, 0.8, rng.uniform(0.6, 1.0)), 0.14), T(x, 5.65, 5.0))
    # Barrel: thermal sleeve, bore evacuator, muzzle reference.
    gz = 5.05
    merge(barrel, s_cyl(0.8, 1.0, "Y", 18), T(0, -5.6, gz))
    merge(barrel, s_cyl(0.42, 4.2, "Y", 16), T(0, -8.0, gz))
    merge(barrel, s_cyl(0.37, 4.6, "Y", 16), T(0, -11.6, gz))
    for y in (-6.4, -7.6, -9.2, -10.6, -12.0):
        merge(barrel, s_cyl(0.46, 0.14, "Y", 16), T(0, y, gz))
    merge(barrel, s_cyl(0.55, 1.4, "Y", 18), T(0, -9.9, gz))  # bore evacuator
    merge(barrel, s_cyl(0.45, 0.6, "Y", 16), T(0, -13.7, gz))
    merge(barrel, s_cyl(0.08, 0.6, "Y", 6), T(0, -13.6, gz + 0.48))  # muzzle reference
    # Roof: commander's cupola with periscopes, loader's hatch with MG, sights, antennas.
    cup = (1.7, 1.6)
    merge(det, s_cyl(0.95, 0.42, "Z", 20), T(cup[0], cup[1], 6.2))
    merge(turret, s_cyl(0.78, 0.14, "Z", 20), T(cup[0], cup[1], 6.47))
    for i in range(7):
        a = TAU * i / 7
        merge(glass, s_cbox((0.26, 0.05, 0.14)), T(cup[0], cup[1], 6.26) @ R("Z", math.degrees(a)) @ T(0, -0.96, 0))
    merge(turret, s_cyl(0.7, 0.14, "Z", 18), T(-1.6, 1.8, 6.07))
    merge(det, s_tube((-1.6, 0.9, 6.0), (-1.6, 0.9, 6.7), 0.07, 6))
    merge(det, s_cbox((0.32, 1.1, 0.32), 0.04), T(-1.6, 0.6, 6.8))
    merge(det, s_tube((-1.6, 0.05, 6.82), (-1.6, -1.2, 6.82), 0.05, 6))
    merge(gear, s_cbox((0.25, 0.3, 0.3), 0.04), T(-1.35, 0.8, 6.65))  # ammo can
    merge(det, s_box((1.5, -3.3, 6.0), (2.5, -2.3, 6.75), 0.06))  # gunner's sight
    merge(glass, s_box((1.6, -3.33, 6.2), (2.4, -3.29, 6.6)))
    merge(det, s_tube((-0.4, -1.4, 6.0), (-0.4, -1.4, 6.9), 0.18, 10))  # panoramic sight
    merge(det, s_cbox((0.75, 0.8, 0.6), 0.08), T(-0.4, -1.4, 7.15))
    merge(glass, s_box((-0.7, -1.82, 7.0), (-0.1, -1.79, 7.35)))
    for x in (-2.5, 2.5):
        merge(det, s_cyl(0.16, 0.25, "Z", 8), T(x, 3.5, 6.12))
        merge(det, s_tube((x, 3.5, 6.2), (x, 3.75, 10.2), 0.035, 5))
    # Smoke grenade dischargers, two banks of four on each side of the turret.
    for side in (-1, 1):
        bx, by, bz = side * 3.25, -2.2, 5.1
        merge(det, s_box((bx - 0.25, by - 0.6, bz - 0.45), (bx + 0.25, by + 0.6, bz + 0.15), 0.04))
        for row in range(2):
            for col in range(4):
                p = Vector((bx + side * 0.15, by - 0.45 + col * 0.3, bz + row * 0.35))
                m = T(*p) @ R("Z", -side * 35) @ R("X", 30)
                merge(det, s_cyl(0.13, 0.7, "Y", 8), m @ T(0, -0.3, 0))
        # Spare track links on the turret side behind the dischargers.
        for i in range(4):
            merge(tracks, s_cbox((0.12, 0.36, 0.9)), T(side * 3.42, 0.2 + i * 0.42, 5.0) @ R("Y", side * 6))
    # --- Camouflage: three-tone blobs on the big flat faces.
    ref = (0, 0, 2.5)
    for side in (-1, 1):
        x = side * 5.52
        for part, cnt in ((camo_d, 4), (camo_t, 3)):
            camo_patches(part, rng, (x, -8.2, 1.9), (x, 7.6, 1.9), (x, -8.2, 2.75), ref, cnt, 0.6, 1.2)
        x = side * 5.3
        camo_patches(camo_d, rng, (x, -8.9, 2.75), (x, 8.8, 2.75), (x, -8.9, 3.0), ref, 2, 0.5, 0.9)
    gl = [(-5.3, -8.9, 3.0), (5.3, -8.9, 3.0), (-5.3, -5.0, 4.0)]
    camo_patches(camo_d, rng, *gl, ref, 3, 0.8, 1.4)
    camo_patches(camo_t, rng, *gl, ref, 2, 0.7, 1.2)
    deck = [(-5.3, -5.0, 4.0), (5.3, -5.0, 4.0), (-5.3, 8.0, 4.0)]
    camo_patches(camo_d, rng, *deck, ref, 5, 0.9, 1.5)
    camo_patches(camo_t, rng, *deck, ref, 4, 0.8, 1.3)
    tref = (0, 0, 4.8)
    n = len(rb)
    for i in range(n):
        j = (i + 1) % n
        if (Vector(rb[i]) - Vector(rb[j])).length < 2.0:
            continue
        camo_patches(camo_d, rng, rb[i], rb[j], rt[i], tref, 2, 0.5, 0.9)
        camo_patches(camo_t, rng, rb[i], rb[j], rt[i], tref, 1, 0.45, 0.8)
    rtop = [(-2.9, -3.0, 6.0), (2.9, -3.0, 6.0), (-2.9, 3.6, 6.0)]
    camo_patches(camo_d, rng, *rtop, tref, 3, 0.6, 1.1)
    camo_patches(camo_t, rng, *rtop, tref, 2, 0.5, 0.9)
    return P.finish()


# ----------------------------------------------------------------------------------------
# SwatVan: armoured tactical truck on the police 7 x 15 footprint.


def swat():
    P = Parts()
    body = P("Body", (0.02, 0.024, 0.032), 0.5)
    doors = P("Doors", (0.075, 0.08, 0.095), 0.55)
    glass = P("Glass", GLASS, 0.08)
    tyres = P("Wheels", RUBBER, 0.9)
    rims = P("Rims", (0.12, 0.12, 0.13), 0.35)
    trim = P("Trim", (0.035, 0.035, 0.04), 0.4)
    livery = P("Livery", WHITE, 0.5)
    ll = P("LightLeft", RED, 0.3)
    lr = P("LightRight", BLUE, 0.3)
    push = P("PushBar", (0.05, 0.05, 0.055), 0.45)
    head = P("Headlights", HEAD, 0.2)
    tail = P("Taillights", TAIL, 0.3)

    HW = 3.25
    WHEEL_YS = (-4.55, 4.75)
    WR = 1.35
    # Body: narrow lower tub between the wheels + the full-width armoured upper body.
    merge(body, s_box((-2.55, -6.9, 0.85), (2.55, 7.1, 3.0), 0.08))
    prof = [(-7.0, 2.9), (-6.75, 3.3), (-4.75, 3.5), (-3.65, 5.6), (-3.35, 6.15), (6.95, 6.15), (7.2, 5.9), (7.2, 2.9)]
    merge(body, s_prism_x(prof, -HW, HW, bevel=0.1))
    merge(body, s_prism_x([(-7.0, 1.4), (-7.0, 2.95), (-6.0, 2.95), (-6.0, 1.4)], -HW, HW, bevel=0.05))
    merge(body, s_box((-HW, 6.3, 1.2), (HW, 7.2, 2.95), 0.05))
    # Side armour panels between the arches, bolted plates, cab doors.
    for side in (-1, 1):
        xa, xb = sorted((side * 2.55, side * HW))
        merge(doors, s_box((xa, -2.95, 1.25), (xb, 3.15, 2.95), 0.04))
        xo = side * (HW + 0.03)
        xa, xb = sorted((side * HW, xo))
        merge(doors, s_box((xa, -3.3, 3.1), (xb, -0.6, 5.8)))  # cab door
        merge(doors, s_box((xa, -0.3, 3.1), (xb, 6.6, 5.85)))  # rear armour plate
        for y in [-0.1 + 0.85 * i for i in range(9)]:
            for z in (3.25, 5.7):
                merge(trim, s_cyl(0.06, 0.08, "X", 6), T(side * (HW + 0.05), y, z))
        merge(trim, s_box((side * (HW + 0.03) - 0.04, -2.2, 4.5), (side * (HW + 0.03) + 0.04, -1.6, 4.62)))  # handle
        # Wheel arch flares.
        for wy in WHEEL_YS:
            for k in range(9):
                a = math.pi * k / 8
                m = T(side * (HW - 0.1), wy, 1.35) @ R("X", math.degrees(a) - 90) @ T(0, 0, WR + 0.32)
                merge(trim, s_cbox((0.5, 0.55, 0.16)), m)
        # Running boards and a fold-down rear step.
        xa, xb = sorted((side * 2.6, side * 3.7))
        merge(trim, s_box((xa, -2.9, 1.15), (xb, -0.9, 1.3)))
        merge(trim, s_box((xa, 0.4, 1.15), (xb, 3.0, 1.3)))
        # Mirrors on arms.
        merge(trim, s_tube((side * HW, -3.4, 4.6), (side * (HW + 0.75), -3.6, 4.9), 0.05, 6))
        merge(trim, s_box((side * (HW + 0.6) - 0.12, -3.75, 4.6), (side * (HW + 0.6) + 0.12, -3.45, 5.5), 0.04))
        # Roof grab rails.
        for y in (-2.6, 1.0, 4.5, 6.6):
            merge(trim, s_tube((side * 3.0, y, 6.15), (side * 3.0, y, 6.55), 0.05, 6))
        merge(trim, s_tube((side * 3.0, -2.6, 6.55), (side * 3.0, 6.6, 6.55), 0.06, 8))
        # SWAT on the sides.
        text_on_side(livery, "SWAT", side * (HW + 0.03), 0.0 if side > 0 else 6.0, 4.5, 0.27, 1 if side > 0 else -1)
        # Stripe below the lettering.
        xa, xb = sorted((side * (HW + 0.03), side * (HW + 0.06)))
        merge(livery, s_box((xa, -6.9, 2.94), (xb, 6.95, 3.07)))
    # Glass: split windscreen on the slope, armoured side windows, rear door ports.
    A, B = Vector((0, -4.75, 3.5)), Vector((0, -3.65, 5.6))
    sl = (B - A)
    nrm = Vector((0, -sl.z, sl.y)).normalized()
    for xa, xb in ((-2.95, -0.12), (0.12, 2.95)):
        p = [Vector((xa, 0, 0)) + A + sl * 0.1, Vector((xb, 0, 0)) + A + sl * 0.1, Vector((xb, 0, 0)) + A + sl * 0.92, Vector((xa, 0, 0)) + A + sl * 0.92]
        merge(glass, s_slab(*p, nrm, 0.0, 0.06))
    merge(trim, s_slab(Vector((-0.12, 0, 0)) + A + sl * 0.08, Vector((0.12, 0, 0)) + A + sl * 0.08, Vector((0.12, 0, 0)) + A + sl * 0.95, Vector((-0.12, 0, 0)) + A + sl * 0.95, nrm, 0.0, 0.1))
    for side in (-1, 1):
        xa, xb = sorted((side * (HW + 0.03), side * (HW + 0.08)))
        merge(glass, s_box((xa, -3.1, 4.3), (xb, -1.0, 5.55)))
        for y0 in (0.4, 3.3):
            merge(glass, s_box((xa, y0, 4.65), (xb, y0 + 1.4, 5.25)))
            merge(trim, s_cyl(0.16, 0.1, "X", 8), T(side * (HW + 0.08), y0 + 0.7, 4.3))  # gun port
    for side in (-1, 1):
        merge(glass, s_box((side * 1.6 - 0.65, 7.2, 4.4), (side * 1.6 + 0.65, 7.26, 5.4)))
        merge(doors, s_box((side * 1.6 - 1.45, 7.2, 1.35), (side * 1.6 + 1.45, 7.24, 5.8)))
        merge(trim, s_box((side * 0.25 - 0.06, 7.24, 3.2), (side * 0.25 + 0.06, 7.3, 3.6)))  # handles
        for z in (2.0, 4.9):
            merge(trim, s_box((side * 2.95 - 0.08, 7.24, z), (side * 2.95 + 0.08, 7.32, z + 0.4)))  # hinges
    merge(trim, s_box((-0.04, 7.2, 1.35), (0.04, 7.28, 5.8)))
    # Rear: bumper step, ladder up the right door, taillights, strobes.
    merge(trim, s_box((-3.1, 7.2, 1.0), (3.1, 7.75, 1.35)))
    for z in (2.0, 2.8, 3.6, 4.4, 5.2, 6.0):
        merge(trim, s_box((2.1, 7.32, z), (2.85, 7.42, z + 0.08)))
    for x in (2.1, 2.85):
        merge(trim, s_tube((x, 7.37, 1.6), (x, 7.37, 6.5), 0.05, 6))
    for side in (-1, 1):
        merge(tail, s_box((side * 3.0 - 0.25, 7.2, 2.0), (side * 3.0 + 0.25, 7.28, 3.0)))
    merge(ll, s_box((-1.4, 7.2, 5.95), (-0.5, 7.26, 6.1)))
    merge(lr, s_box((0.5, 7.2, 5.95), (1.4, 7.26, 6.1)))
    # Front: grille, protected headlights, grille strobes, ram.
    for i in range(7):
        x = -1.5 + i * 0.5
        merge(trim, s_box((x - 0.08, -7.06, 1.7), (x + 0.08, -6.98, 2.85)))
    for side in (-1, 1):
        merge(head, s_cyl(0.32, 0.08, "Y", 14), T(side * 2.45, -7.03, 2.35))
        merge(trim, s_cyl(0.42, 0.06, "Y", 14), T(side * 2.45, -7.0, 2.35))
        for z in (2.15, 2.35, 2.55):
            merge(trim, s_box((side * 2.45 - 0.45, -7.12, z - 0.025), (side * 2.45 + 0.45, -7.08, z + 0.025)))
    merge(ll, s_box((-1.2, -7.04, 1.5), (-0.6, -6.98, 1.65)))
    merge(lr, s_box((0.6, -7.04, 1.5), (1.2, -6.98, 1.65)))
    # Ram: ribbed plate on two push arms, with a top bar.
    merge(push, s_prism_x([(-7.9, 0.85), (-7.45, 0.85), (-7.25, 2.75), (-7.6, 2.75)], -3.0, 3.0, bevel=0.04))
    for x in (-2.4, -1.2, 0.0, 1.2, 2.4):
        merge(push, s_prism_x([(-8.05, 1.0), (-7.85, 1.0), (-7.62, 2.7), (-7.78, 2.7)], x - 0.1, x + 0.1))
    for side in (-1, 1):
        merge(push, s_box((side * 1.7 - 0.2, -7.4, 1.4), (side * 1.7 + 0.2, -6.9, 1.9)))
    merge(push, s_tube((-3.0, -7.5, 2.95), (3.0, -7.5, 2.95), 0.13, 10))
    # Roof: full-width light bar, hatch, spotlights, antennas.
    merge(trim, s_box((-2.6, -3.1, 6.15), (2.6, -2.3, 6.3), 0.03))
    merge(ll, s_box((-2.5, -3.0, 6.3), (-0.12, -2.4, 6.68), 0.06))
    merge(lr, s_box((0.12, -3.0, 6.3), (2.5, -2.4, 6.68), 0.06))
    merge(trim, s_box((-0.12, -3.0, 6.3), (0.12, -2.4, 6.6)))
    merge(doors, s_box((-1.0, 1.5, 6.15), (1.0, 3.3, 6.3), 0.05))  # hatch
    merge(trim, s_box((-0.3, 3.1, 6.3), (0.3, 3.3, 6.42)))
    for side in (-1, 1):
        merge(trim, s_tube((side * 2.6, -3.45, 6.0), (side * 2.6, -3.45, 6.45), 0.05, 6))
        merge(trim, s_cyl(0.22, 0.3, "Y", 12), T(side * 2.6, -3.6, 6.55))
        merge(head, s_cyl(0.17, 0.04, "Y", 12), T(side * 2.6, -3.77, 6.55))
        merge(trim, s_tube((side * 2.4, 6.4, 6.15), (side * 2.4, 6.4, 8.4), 0.03, 5))
    # Wheels: big run-flat tyres.
    for side in (-1, 1):
        for wy in WHEEL_YS:
            treaded_wheel(tyres, rims, (side * 2.95, wy, WR), WR, 0.8, side, rim_r=0.82, blocks=22)
    return P.finish()


# ----------------------------------------------------------------------------------------
# ArmyTruck: 6x6 military cargo truck with a canvas tilt, bull bar, same footprint.


def truck():
    P = Parts()
    body = P("Body", OLIVE, 0.75)
    doors = P("Doors", (0.11, 0.135, 0.06), 0.75)
    canvas = P("Canvas", (0.2, 0.19, 0.1), 0.95, smooth=True)
    straps = P("Straps", (0.09, 0.085, 0.045), 0.95)
    glass = P("Glass", GLASS, 0.08)
    tyres = P("Wheels", RUBBER, 0.9)
    rims = P("Rims", (0.1, 0.12, 0.055), 0.7)
    trim = P("Trim", DARK_METAL, 0.6)
    livery = P("Livery", WHITE, 0.6)
    ll = P("LightLeft", RED, 0.3)
    lr = P("LightRight", BLUE, 0.3)
    push = P("PushBar", (0.04, 0.042, 0.04), 0.5)
    head = P("Headlights", HEAD, 0.2)
    tail = P("Taillights", TAIL, 0.3)

    HW = 3.3
    WR = 1.42
    AXLES = (-4.75, 2.85, 5.75)
    # Chassis rails and the cab, hood, fenders.
    for side in (-1, 1):
        xa, xb = sorted((side * 1.3, side * 1.9))
        merge(trim, s_box((xa, -6.9, 1.55), (xb, 7.1, 2.3)))
    merge(body, s_box((-2.25, -7.0, 2.3), (2.25, -4.0, 4.15), 0.12))  # hood
    for i in range(6):
        merge(trim, s_box((-1.4, -6.5 + i * 0.4, 4.15), (1.4, -6.35 + i * 0.4, 4.2)))  # louvres
    cab = [(-4.05, 2.3), (-4.05, 4.15), (-3.85, 4.25), (-3.55, 5.95), (-3.35, 6.1), (-0.9, 6.1), (-0.9, 2.3)]
    merge(body, s_prism_x(cab, -HW, HW, bevel=0.08))
    for side in (-1, 1):
        # Flat military fenders over the front wheels, with steps behind them.
        xa, xb = sorted((side * 2.2, side * HW))
        merge(body, s_box((xa, -6.55, 3.0), (xb, -3.05, 3.2), 0.04))
        merge(body, s_box((side * (HW - 0.08) - 0.08, -6.55, 2.4), (side * (HW - 0.08) + 0.08, -3.05, 3.05)))
        merge(trim, s_box((xa, -3.0, 1.3), (xb, -1.1, 1.42)))
        merge(trim, s_box((xa, -3.0, 2.0), (xb, -1.1, 2.12)))
        # Cab door, handle, star.
        xd = side * (HW + 0.03)
        xa, xb = sorted((side * HW, xd))
        merge(doors, s_box((xa, -3.3, 2.5), (xb, -1.15, 5.95)))
        merge(trim, s_box((xd - 0.04, -1.7, 4.0), (xd + 0.04, -1.3, 4.12)))
        star(livery, (xd, -2.25, 3.4), 0.55, "X+" if side > 0 else "X-")
        # Mirrors.
        merge(trim, s_tube((side * HW, -3.7, 5.0), (side * (HW + 0.8), -3.9, 5.2), 0.05, 6))
        merge(trim, s_box((side * (HW + 0.75) - 0.1, -4.0, 4.5), (side * (HW + 0.75) + 0.1, -3.75, 5.6), 0.03))
    star(livery, (0, -5.6, 4.21), 0.75, "Z+")
    # Grille, headlights in the fenders, blackout lights.
    for i in range(9):
        x = -1.8 + i * 0.45
        merge(trim, s_box((x - 0.07, -7.08, 2.5), (x + 0.07, -7.0, 4.0)))
    for side in (-1, 1):
        merge(trim, s_cyl(0.45, 0.35, "Y", 16), T(side * 2.75, -6.45, 3.55))
        merge(head, s_cyl(0.36, 0.06, "Y", 16), T(side * 2.75, -6.65, 3.55))
        for k in range(3):
            merge(trim, s_box((side * 2.75 - 0.42, -6.72, 3.32 + k * 0.23), (side * 2.75 + 0.42, -6.68, 3.36 + k * 0.23)))
        merge(head, s_box((side * 2.75 - 0.15, -6.62, 3.05), (side * 2.75 + 0.15, -6.56, 3.15)))
    # Bumper, winch, bull bar.
    merge(push, s_box((-HW, -7.4, 1.35), (HW, -6.9, 2.15), 0.06))
    merge(trim, s_cyl(0.32, 1.6, "X", 14), T(0, -7.35, 1.75))
    for side in (-1, 1):
        merge(push, s_cbox((0.25, 0.5, 0.4)), T(side * 2.6, -7.55, 1.6))  # tow hooks
        merge(push, s_tube((side * 1.7, -7.6, 1.6), (side * 1.7, -7.6, 4.5), 0.13, 10))
        merge(push, s_tube((side * 1.7, -7.6, 4.5), (side * 2.9, -7.25, 3.9), 0.11, 10))
        merge(push, s_tube((side * 2.9, -7.25, 3.9), (side * 3.1, -7.2, 2.15), 0.11, 10))
    merge(push, s_tube((-1.7, -7.6, 4.5), (1.7, -7.6, 4.5), 0.13, 10))
    for z in (2.8, 3.65):
        merge(push, s_tube((-1.7, -7.6, z), (1.7, -7.6, z), 0.08, 8))
    # Windscreen and side windows.
    A, B = Vector((0, -3.85, 4.25)), Vector((0, -3.55, 5.95))
    sl = B - A
    nrm = Vector((0, -sl.z, sl.y)).normalized()
    for xa, xb in ((-3.0, -0.15), (0.15, 3.0)):
        p = [Vector((xa, 0, 0)) + A + sl * 0.12, Vector((xb, 0, 0)) + A + sl * 0.12, Vector((xb, 0, 0)) + A + sl * 0.9, Vector((xa, 0, 0)) + A + sl * 0.9]
        merge(glass, s_slab(*p, nrm, 0.0, 0.06))
    for side in (-1, 1):
        xa, xb = sorted((side * (HW + 0.03), side * (HW + 0.08)))
        merge(glass, s_box((xa, -3.1, 4.4), (xb, -1.4, 5.7)))
        merge(glass, s_box((side * 1.6 - 1.1, -0.92, 4.6), (side * 1.6 + 1.1, -0.86, 5.6)))
    # Roof: hatch ring, beacons (the police flasher), antenna.
    merge(trim, s_cyl(0.75, 0.25, "Z", 18), T(-1.0, -2.2, 6.15))
    merge(doors, s_cyl(0.6, 0.12, "Z", 18), T(-1.0, -2.2, 6.32))
    merge(trim, s_box((0.6, -3.0, 6.1), (2.9, -2.4, 6.22)))
    merge(ll, s_cyl(0.3, 0.42, "Z", 14), T(1.1, -2.7, 6.43))
    merge(lr, s_cyl(0.3, 0.42, "Z", 14), T(2.4, -2.7, 6.43))
    merge(trim, s_tube((-2.9, -1.2, 6.1), (-2.9, -1.2, 9.5), 0.035, 5))
    # Exhaust stack and air intake behind the cab.
    merge(trim, s_cyl(0.22, 4.3, "Z", 12), T(3.05, -0.6, 4.15))
    merge(trim, s_cyl(0.28, 0.6, "Z", 12), T(3.05, -0.6, 4.6))
    merge(body, s_cyl(0.4, 2.0, "Z", 14), T(-3.0, -0.65, 4.6))
    merge(trim, s_cyl(0.48, 0.3, "Z", 14), T(-3.0, -0.65, 5.75))
    # Cargo bed: platform, slatted sideboards and tailgate.
    merge(body, s_box((-HW, -0.6, 2.3), (HW, 7.15, 2.62), 0.04))
    for side in (-1, 1):
        xa, xb = sorted((side * (HW - 0.15), side * HW))
        merge(body, s_box((xa, -0.6, 2.62), (xb, 7.15, 3.65)))
        xa, xb = xr(side, HW, HW + 0.04)
        for k in range(3):
            merge(trim, s_box((xa, -0.6, 2.85 + k * 0.33), (xb, 7.15, 2.92 + k * 0.33)))
        xa, xb = xr(side, HW, HW + 0.06)
        for y in (0.2, 2.0, 3.9, 6.6):
            merge(trim, s_box((xa, y - 0.08, 2.4), (xb, y + 0.08, 3.7)))
    merge(body, s_box((-HW, 7.0, 2.62), (HW, 7.15, 3.65)))
    # Canvas tilt over the bed with hoop bands, side straps, rolled rear flap.
    arch = [(-3.25, 3.55), (3.25, 3.55), (3.25, 5.6), (2.85, 6.25), (1.7, 6.55), (-1.7, 6.55), (-2.85, 6.25), (-3.25, 5.6)]
    merge(canvas, s_prism_y(arch, -0.45, 7.05))
    big = [(x * 1.02, (z - 3.55) * 1.02 + 3.55) for x, z in arch]
    for y in (-0.45, 1.4, 3.25, 5.1, 6.9):
        merge(straps, s_prism_y(big, y, y + 0.15))
    for side in (-1, 1):
        for y in (0.45, 2.3, 4.2, 6.0):
            xa, xb = sorted((side * 3.25, side * 3.31))
            merge(straps, s_box((xa, y - 0.06, 2.9), (xb, y + 0.06, 5.5)))
    merge(canvas, s_cyl(0.32, 6.0, "X", 12), T(0, 7.15, 5.95))  # rolled rear flap
    merge(trim, s_box((-3.0, 7.05, 3.65), (3.0, 7.1, 5.6)))  # dark opening behind it
    # Rear: bumper, taillights, mud flaps, jerrycans, fuel tank, toolbox.
    merge(push, s_box((-3.0, 7.0, 1.4), (3.0, 7.4, 1.8)))
    for side in (-1, 1):
        merge(tail, s_box((side * 2.6 - 0.25, 7.38, 1.45), (side * 2.6 + 0.25, 7.44, 1.75)))
        for wy in AXLES:
            xa, xb = sorted((side * 2.5, side * 3.3))
            merge(trim, s_box((xa, wy + 1.5, 0.55), (xb, wy + 1.58, 2.3)))
        merge(body, s_cbox((0.5, 0.25, 0.75), 0.04), T(side * 2.5, 7.55, 2.3))
    merge(body, s_cyl(0.55, 2.2, "Y", 16), T(-2.65, 0.25, 1.95))
    merge(trim, s_box((2.2, -0.75, 1.5), (3.2, 1.25, 2.35), 0.04))
    # Wheels: six big off-road tyres with chevron tread.
    for side in (-1, 1):
        for wy in AXLES:
            treaded_wheel(tyres, rims, (side * 2.85, wy, WR), WR, 0.9, side, rim_r=0.8, blocks=18, chevron=True)
    return P.finish()


# ----------------------------------------------------------------------------------------
# PoliceHelicopter: twin-engine police chopper, 26-stud rotor.


def heli():
    P = Parts()
    navy = (0.03, 0.045, 0.11)
    body = P("Body", navy, 0.35, smooth=True)
    glass = P("Glass", (0.05, 0.08, 0.12), 0.05, smooth=True)
    livery = P("Livery", WHITE, 0.4, smooth=True)
    boom = P("TailBoom", navy, 0.35, smooth=True)
    rotor = P("Rotor", (0.04, 0.04, 0.045), 0.5)
    trotor = P("TailRotor", (0.04, 0.04, 0.045), 0.5)
    skids = P("Skids", (0.05, 0.05, 0.055), 0.4)
    trim = P("Trim", (0.06, 0.065, 0.075), 0.4)
    search = P("Searchlight", (1.0, 0.97, 0.88), 0.2)
    ll = P("LightLeft", RED, 0.3)
    lr = P("LightRight", BLUE, 0.3)

    secs = [
        (-6.7, 0.15, 2.55, 2.95),
        (-6.45, 0.95, 1.95, 3.75),
        (-5.8, 1.65, 1.55, 4.55),
        (-4.6, 2.05, 1.35, 5.0),
        (-2.6, 2.2, 1.28, 5.15),
        (-0.2, 2.2, 1.3, 5.2),
        (1.7, 2.05, 1.45, 5.3),
        (3.0, 1.55, 1.95, 5.1),
        (4.2, 0.9, 2.75, 4.65),
        (5.0, 0.62, 3.15, 4.35),
    ]
    merge(body, s_loft([superellipse(0, y, hw, zb, zt, n=28) for y, hw, zb, zt in secs]))
    # Canopy: the upper front of the nose and cockpit, slightly proud of the body.
    can = [s for s in secs if s[0] <= -1.4]
    rings = [superellipse(0, y, hw, zb, zt, n=22, a0=math.radians(-12), a1=math.radians(192), inflate=0.04, closed=False) for y, hw, zb, zt in can]
    merge(glass, s_loft(rings))
    # Chin windows.
    for side in (-1, 1):
        rings = [superellipse(0, y, hw, zb, zt, n=6, a0=math.radians(-60 if side > 0 else 210), a1=math.radians(-28 if side > 0 else 238), inflate=0.035, closed=False) for y, hw, zb, zt in secs[1:4]]
        merge(glass, s_loft(rings))
    # Livery: white band low on each side and POLICE on the boom.
    for side in (-1, 1):
        a0, a1 = (math.radians(-40), math.radians(-18)) if side > 0 else (math.radians(198), math.radians(220))
        rings = [superellipse(0, y, hw, zb, zt, n=4, a0=a0, a1=a1, inflate=0.03, closed=False) for y, hw, zb, zt in secs[3:9]]
        merge(livery, s_loft(rings))
    # Door frames and door handles.
    for side in (-1, 1):
        for y in (-2.5, 0.6):
            ring = superellipse(0, y, 2.2, 1.28, 5.15, n=10, a0=math.radians(-35 if side > 0 else 125), a1=math.radians(55 if side > 0 else 215), inflate=0.06, closed=False)
            for a, b in zip(ring, ring[1:]):
                merge(trim, s_tube(a, b, 0.06, 6))
        xa, xb = xr(side, 2.2, 2.3)
        merge(trim, s_box((xa, -1.2, 3.0), (xb, -0.8, 3.1)))
    # Engine cowling, intakes, exhausts, mast fairing.
    merge(body, s_box((-1.35, -1.6, 4.9), (1.35, 3.4, 5.85), 0.35))
    for side in (-1, 1):
        xa, xb = xr(side, 1.3, 1.42)
        merge(trim, s_box((xa, -1.0, 5.1), (xb, 0.2, 5.6)))
        merge(trim, s_tube((side * 0.85, 3.2, 5.45), (side * 1.2, 4.3, 5.2), 0.26, 10))
    merge(body, s_cyl(0.7, 0.6, "Z", 16, r2=0.45), T(0, -0.5, 6.1))
    # Tail boom, fin, stabiliser with end plates.
    bsecs = [(4.6, 0.68, 3.22, 4.3), (8.5, 0.45, 3.6, 4.32), (12.6, 0.3, 3.85, 4.35)]
    merge(boom, s_loft([superellipse(0, y, hw, zb, zt, n=16) for y, hw, zb, zt in bsecs]))
    merge(boom, s_prism_x([(11.5, 4.1), (12.7, 6.6), (13.5, 6.7), (13.3, 4.0), (13.4, 3.2), (12.6, 3.0)], -0.12, 0.12, bevel=0.03))
    merge(boom, s_box((-2.1, 9.9, 3.9), (2.1, 10.9, 4.05), 0.03))
    for side in (-1, 1):
        merge(boom, s_prism_x([(9.8, 3.6), (10.6, 3.6), (11.0, 4.5), (10.2, 4.5)], side * 2.1 - 0.06, side * 2.1 + 0.06))
    merge(ll, s_cyl(0.12, 0.2, "X", 8), T(-2.25, 10.2, 4.0))
    merge(lr, s_cyl(0.12, 0.2, "X", 8), T(2.25, 10.2, 4.0))
    merge(ll, s_cbox((0.3, 0.3, 0.2), 0.05), T(0, 1.0, 1.25))  # belly strobe
    merge(lr, s_cbox((0.25, 0.25, 0.25), 0.05), T(0, 13.35, 6.8))  # fin-top strobe
    text_on_side(livery, "POLICE", 0.68 * 0.98, 5.0, 4.15, 0.13, 1)
    text_on_side(livery, "POLICE", -0.68 * 0.98, 7.5, 4.15, 0.13, -1)
    # Tail rotor on the left of the fin: spins round its own X.
    tx, ty, tz = -0.32, 13.0, 5.35
    merge(trotor, s_cyl(0.22, 0.3, "X", 10), T(tx, ty, tz))
    for a in (0, 90, 180, 270):
        merge(trotor, s_cbox((0.06, 0.3, 1.45)), T(tx - 0.08, ty, tz) @ R("X", a + 20) @ T(0, 0, 0.8))
    # Main rotor: mast, hub, four blades (symmetric so the part spins about the mast).
    mx, my = 0.0, -0.5
    merge(rotor, s_cyl(0.22, 0.9, "Z", 12), T(mx, my, 6.75))
    merge(rotor, s_cyl(0.55, 0.32, "Z", 16), T(mx, my, 7.1))
    for a in (45, 135, 225, 315):
        m = T(mx, my, 7.1) @ R("Z", a)
        merge(rotor, s_cbox((0.75, 1.0, 0.18), 0.04), m @ T(0, 0.9, 0))
        merge(rotor, s_cbox((0.7, 11.6, 0.09)), m @ T(0, 7.1, 0))
        merge(rotor, s_cbox((0.72, 0.3, 0.11)), m @ T(0, 12.8, 0))
    # Skids with upturned toes and cross tubes.
    for side in (-1, 1):
        x = side * 2.25
        merge(skids, s_tube((x, -3.6, 0.15), (x, 3.4, 0.15), 0.14, 10))
        merge(skids, s_tube((x, -3.6, 0.15), (x, -4.5, 0.6), 0.14, 10))
        merge(skids, s_tube((x, 3.4, 0.15), (x, 3.75, 0.3), 0.14, 10))
        for y in (-2.2, 1.9):
            merge(skids, s_tube((x, y, 0.15), (side * 1.55, y, 1.45), 0.11, 8))
        merge(trim, s_box((x - 0.25, -1.6, 0.82), (x + 0.25, -0.2, 0.9)))  # step
    for y in (-2.2, 1.9):
        merge(skids, s_tube((-1.55, y, 1.45), (1.55, y, 1.45), 0.11, 8))
    # Nose: searchlight gimbal (right), FLIR ball (left), antennas, pitot.
    merge(trim, s_tube((0.9, -4.9, 1.45), (0.9, -4.9, 1.05), 0.1, 6))
    merge(trim, s_cyl(0.42, 0.7, "Y", 16), T(0.9, -4.9, 0.85))
    merge(search, s_cyl(0.36, 0.06, "Y", 16), T(0.9, -5.27, 0.85))
    merge(trim, s_tube((-0.9, -5.0, 1.5), (-0.9, -5.0, 1.15), 0.1, 6))
    merge(trim, s_lathe([(0.01, -0.42), (0.3, -0.36), (0.42, 0.0), (0.3, 0.36), (0.01, 0.42)], 14), T(-0.9, -5.0, 0.85))
    merge(glass, s_cyl(0.18, 0.05, "Y", 12), T(-0.9, -5.4, 0.85))
    merge(trim, s_tube((0.3, -6.3, 3.4), (0.3, -7.2, 3.4), 0.04, 5))
    merge(trim, s_tube((0, 2.5, 1.45), (0, 2.9, 0.75), 0.03, 5))
    merge(trim, s_tube((0, 3.0, 5.2), (0, 3.4, 5.9), 0.03, 5))
    return P.finish()


# ----------------------------------------------------------------------------------------
# UFO: 37-stud flying saucer.


def ufo():
    P = Parts()
    rng = random.Random(3)
    hull = P("Hull", (0.5, 0.53, 0.6), 0.2, smooth=True)
    seams = P("Seams", (0.1, 0.11, 0.14), 0.4)
    dome = P("Dome", (0.12, 1.0, 0.4), 0.05, smooth=True)
    frame = P("DomeFrame", (0.3, 0.32, 0.38), 0.25)
    pilot = P("Pilot", (0.02, 0.05, 0.03), 0.6, smooth=True)
    rim = P("RimLights", (0.7, 0.25, 1.0), 0.2)
    pods = P("Pods", (0.18, 0.19, 0.24), 0.3)
    thr = P("Thrusters", (0.25, 0.26, 0.3), 0.3)
    core = P("Core", (0.2, 0.95, 1.0), 0.2)
    emitter = P("Emitter", (0.35, 1.0, 0.6), 0.2)
    legs = P("Legs", (0.3, 0.31, 0.35), 0.3)

    Rr = 18.0
    prof = [
        (0.01, -2.6), (4.2, -2.6), (4.6, -2.2), (9.0, -1.85), (14.0, -1.15), (17.6, -0.45),
        (18.15, -0.2), (18.15, 0.25), (17.4, 0.6), (13.2, 1.5), (12.8, 1.95), (9.6, 2.45),
        (9.3, 2.85), (7.3, 3.05), (0.01, 3.1),
    ]
    merge(hull, s_lathe(prof, 56))
    # Raised seam rings and radial panel lines top and bottom.
    for r, z0, z1 in ((13.0, 1.5, 1.98), (9.45, 2.4, 2.9), (17.5, 0.55, 0.68)):
        merge(seams, s_lathe([(r - 0.12, z0), (r + 0.12, z0), (r + 0.12, z1), (r - 0.12, z1), (r - 0.12, z0)], 56))
    for i in range(24):
        a = 360 * i / 24
        merge(seams, s_box((9.7, -0.08, 2.32), (12.8, 0.08, 2.45)), R("Z", a) @ T(9.7, 0, 2.38) @ R("Y", 9.2) @ T(-9.7, 0, -2.38))
        merge(seams, s_box((13.3, -0.08, 1.15), (17.3, 0.08, 1.28)), R("Z", a) @ T(13.3, 0, 1.22) @ R("Y", 12.0) @ T(-13.3, 0, -1.22))
        merge(seams, s_box((5.0, -0.08, -2.35), (13.5, 0.08, -2.22)), R("Z", a) @ T(5.0, 0, -2.28) @ R("Y", -8.0) @ T(-5.0, 0, 2.28))
    # Rim: a continuous glowing band and 24 light pods in dark housings.
    merge(rim, s_lathe([(18.1, -0.12), (18.45, -0.08), (18.45, 0.12), (18.1, 0.16), (18.1, -0.12)], 64))
    for i in range(24):
        a = TAU * (i + 0.5) / 24
        c, s = math.cos(a), math.sin(a)
        merge(pods, s_cyl(0.75, 0.95, "Z", 12), T(c * 18.4, s * 18.4, 0.02))
        merge(rim, s_cyl(0.5, 0.2, "Z", 12), T(c * 18.4, s * 18.4, 0.55))
        merge(rim, s_cyl(0.5, 0.2, "Z", 12), T(c * 18.4, s * 18.4, -0.5))
    # Upper deck: vents and three antennas with glowing tips.
    for i in range(12):
        a = 360 * i / 12 + 15
        merge(seams, s_cbox((1.6, 0.9, 0.3), 0.08), R("Z", a) @ T(11.2, 0, 2.15) @ R("Y", 9))
        for k in range(3):
            merge(pods, s_cbox((1.3, 0.1, 0.1)), R("Z", a) @ T(11.2, -0.25 + k * 0.25, 2.33) @ R("Y", 9))
    for i in range(3):
        a = TAU * i / 3 + 0.3
        c, s = math.cos(a), math.sin(a)
        merge(legs, s_tube((c * 15.5, s * 15.5, 1.0), (c * 16.2, s * 16.2, 3.6), 0.08, 6))
        merge(rim, s_cyl(0.22, 0.3, "Z", 8), T(c * 16.2, s * 16.2, 3.7))
    # Dome with a ribbed frame, a pilot inside and a beacon on top.
    dprof = [(6.9, 3.0), (6.6, 4.5), (5.6, 6.0), (3.9, 7.3), (2.0, 8.0), (0.01, 8.25)]
    merge(dome, s_lathe(dprof, 36))
    merge(frame, s_lathe([(7.0, 2.9), (7.35, 2.9), (7.35, 3.35), (7.0, 3.35), (7.0, 2.9)], 48))
    for i in range(8):
        a = TAU * i / 8
        c, s = math.cos(a), math.sin(a)
        pts = [(c * (r + 0.07), s * (r + 0.07), z) for r, z in dprof[:-1]] + [(0, 0, 8.3)]
        for p, q in zip(pts, pts[1:]):
            merge(frame, s_tube(p, q, 0.12, 6))
    merge(frame, s_cyl(0.6, 0.3, "Z", 12), T(0, 0, 8.35))
    merge(rim, s_cyl(0.3, 0.6, "Z", 10, r2=0.1), T(0, 0, 8.8))
    merge(pilot, s_cyl(1.0, 1.8, "Z", 12, r2=0.7), T(0, 0, 4.0))
    merge(pilot, s_lathe([(0.01, 4.8), (0.7, 4.9), (1.35, 5.6), (1.45, 6.4), (1.0, 7.0), (0.01, 7.15)], 16))
    for side in (-1, 1):
        merge(seams, s_cbox((0.55, 0.2, 0.32)), T(side * 0.55, -1.25, 6.1) @ R("Z", side * 20))
    merge(seams, s_box((-1.8, -2.4, 3.1), (1.8, -1.6, 4.4), 0.1))  # control console
    # Underside: glow ring, tractor-beam emitter with fins, three thrusters.
    merge(rim, s_lathe([(9.3, -1.95), (10.0, -1.95), (10.0, -1.8), (9.3, -1.8), (9.3, -1.95)], 48))
    merge(thr, s_lathe([(0.01, -2.6), (4.4, -2.6), (4.0, -3.1), (2.8, -3.4), (0.01, -3.45)], 32))
    merge(emitter, s_lathe([(0.01, -3.4), (2.6, -3.4), (2.2, -3.75), (0.01, -3.85)], 24))
    for i in range(8):
        a = 360 * i / 8
        merge(thr, s_cbox((1.6, 0.18, 0.7)), R("Z", a) @ T(3.6, 0, -3.0))
    for i in range(3):
        a = TAU * i / 3 + 0.5
        c, s = math.cos(a), math.sin(a)
        merge(thr, s_lathe([(0.01, -1.9), (1.7, -1.9), (1.8, -2.5), (1.4, -2.9), (0.01, -2.9)], 18), T(c * 13, s * 13, 0))
        merge(core, s_cyl(1.05, 0.12, "Z", 18), T(c * 13, s * 13, -2.92))
    # Folded landing legs.
    for i in range(3):
        a = TAU * i / 3 + 1.55
        c, s = math.cos(a), math.sin(a)
        merge(legs, s_tube((c * 7.5, s * 7.5, -2.0), (c * 11.0, s * 11.0, -3.2), 0.28, 8))
        merge(legs, s_cyl(0.85, 0.22, "Z", 12), T(c * 11.0, s * 11.0, -3.35))
    del rng
    return P.finish()


# ----------------------------------------------------------------------------------------

MODELS = {
    "Tank": ("ArmyTank", tank),
    "Swat": ("SwatVan", swat),
    "Truck": ("ArmyTruck", truck),
    "Heli": ("PoliceHelicopter", heli),
    "Ufo": ("UFO", ufo),
}


def render_preview(path, objects, elevation_views, ground_drop=0.0):
    import numpy as np

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "MATERIAL"
    sh.show_cavity = True
    sh.show_shadows = True
    sh.show_specular_highlight = True
    sh.background_type = "VIEWPORT"
    sh.background_color = (0.86, 0.88, 0.9)
    scene.render.resolution_x, scene.render.resolution_y = 720, 460
    scene.render.image_settings.file_format = "PNG"
    lo = Vector((math.inf,) * 3)
    hi = Vector((-math.inf,) * 3)
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
    centre = (lo + hi) / 2
    size = max(hi - lo)
    bm = bmesh.new()
    ab.add_box(bm, (-200, -200, lo.z - 0.04 - ground_drop), (200, 200, lo.z - 0.02 - ground_drop))
    ground = ab.finish("PreviewGround", bm, (0.6, 0.62, 0.64, 1.0))
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    tmp = path[:-4]
    shots = []
    for i, (direction, kind) in enumerate(elevation_views):
        d = Vector(direction).normalized()
        cam_data.type = kind
        cam_data.lens = 50
        cam_data.ortho_scale = size * 1.12
        cam.location = centre + d * size * 1.55
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{tmp}_{i}.png"
        bpy.ops.render.render(write_still=True)
        shots.append(f"{tmp}_{i}.png")
    imgs = [bpy.data.images.load(p) for p in shots]
    w, h = imgs[0].size
    cols = 2
    rows = (len(imgs) + 1) // 2
    out = np.ones((h * rows, w * cols, 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        r = rows - 1 - i // cols
        c = i % cols
        out[r * h : (r + 1) * h, c * w : (c + 1) * w] = px
    big = bpy.data.images.new("Sheet", w * cols, h * rows, alpha=True)
    big.pixels = out.ravel().tolist()
    big.filepath_raw = path
    big.file_format = "PNG"
    big.save()
    for p in shots:
        os.remove(p)
    for obj in (cam, ground):
        bpy.data.objects.remove(obj, do_unlink=True)


VIEWS = [((-1.0, -1.15, 0.5), "PERSP"), ((1.0, 1.1, 0.55), "PERSP"), ((1.0, 0.0, 0.02), "ORTHO"), ((-0.25, -1.0, 0.9), "PERSP")]
UFO_VIEWS = [((-1.0, -1.1, 0.55), "PERSP"), ((0.8, -1.0, -0.45), "PERSP"), ((1.0, 0.0, 0.02), "ORTHO"), ((0.0, -0.2, 1.0), "PERSP")]


def luau_colours(objects):
    """Name -> Color3 / material lines for tools/roblox/SetupPoliceForces.luau."""
    lines = []
    for obj in objects:
        c = obj.data.materials[0].diffuse_color
        srgb = [round(255 * (v ** (1 / 2.2))) for v in c[:3]]
        lines.append(f"{obj.name} = {{{srgb[0]}, {srgb[1]}, {srgb[2]}}},")
    return lines


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    keys = [a for a in args if not a.startswith("--")] or list(MODELS)
    export_path = os.path.join(REPO, "tools", "blender", "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(HERE, "previews")
    os.makedirs(preview_dir, exist_ok=True)
    # Headless Blender's stdout is not captured on this machine, so log to a file as well.
    log_path = args[args.index("--log") + 1] if "--log" in args else None
    keys = [k for k in keys if k in MODELS]
    lines = []

    def print(*parts):  # noqa: A001
        lines.append(" ".join(str(p) for p in parts))
        if log_path:
            with open(log_path, "w", encoding="utf-8") as f:
                f.write("\n".join(lines) + "\n")

    for key in keys:
        name, builder = MODELS[key]
        ab.clear_scene()
        for m in list(bpy.data.materials):
            bpy.data.materials.remove(m)
        objs = builder()
        rep = ab.report(objs)
        print(f"== {name}: size {rep['size']} min {rep['min']} tris {rep['total_triangles']}")
        print("   per part:", rep["triangles"])
        print("   colours:", " ".join(luau_colours(objs)))
        if not noexport:
            result = ens["export"]("Abdur", name)
            print("   exported", {k: v for k, v in result.items() if k != "triangles"})
        render_preview(os.path.join(preview_dir, f"{name}.png"), objs, UFO_VIEWS if key == "Ufo" else VIEWS, 40.0 if key == "Ufo" else 0.0)


if __name__ == "__main__":
    main()
