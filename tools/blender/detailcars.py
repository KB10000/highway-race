"""Realism pass on the 21 player cars (2026-11-23), built on the specs in startercars.py.

What this adds over startercars.build_car:
  * Sculpted body: coke-bottle waist with haunches over the wheels, a hood / engine-cover valley
    between raised fenders (per car), denser shell.
  * Real openings: grilles, intakes, headlight and taillight housings, exhaust ports are boolean
    pockets cut into the body (walls and floor take the housing material), with the light
    elements, grille pattern and blades sitting inside the recess, and a clear Lens over the lamps.
  * Clean glass: the greenhouse is a thin shell; windows (windscreen, side DLO, backlight) are cut
    out of it exactly, so Glass and Roof meet on smooth edges instead of stair steps.
  * Wheels: lathed tyres with rounded shoulders, deep-dish rims with tapered concave spokes,
    centre caps and lug nuts, hat + rotor discs, arc-shaped calipers.
  * Shaped mirrors with a mirror face, tubular exhaust tips, panel shut lines.

Same part contract and file names as startercars.py (art/export/Nafis/<Id>Car.fbx), plus one new
visual-only part "Lens" (clear glass over the lamps; tools/roblox/SetupCarSkins.luau styles it).

Run headless:
  blender-launcher.exe --background --factory-startup --python tools/blender/detailcars.py -- [Id ...] [--noexport] [--fast]
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
_sc = {"__name__": "startercars", "__file__": os.path.join(HERE, "startercars.py")}
exec(compile(open(_sc["__file__"], encoding="utf-8").read(), _sc["__file__"], "exec"), _sc)
g = _sc  # startercars + cars helpers
CARS, Shell, FOOT, GLASS_P = g["CARS"], g["Shell"], g["FOOT"], g["GLASS_P"]
clear_scene, material, sample, cosine_spacing = g["clear_scene"], g["material"], g["sample"], g["cosine_spacing"]
link_mesh, loft, add_box, add_wheel_cylinder = g["link_mesh"], g["loft"], g["add_box"], g["add_wheel_cylinder"]
bevel, smooth, cut_arches, stats, select_only = g["bevel"], g["smooth"], g["cut_arches"], g["stats"], g["select_only"]
prism, densify, mirror_x, inside, scale_poly, clip = g["prism"], g["densify"], g["mirror_x"], g["inside"], g["scale_poly"], g["clip"]
frange, tube, circ = g["frange"], g["tube"], g["circ"]
BLACK, CHROME = g["BLACK"], g["CHROME"]

# Per-car sculpt + detail overrides (metres unless noted).
#  dip_f / dip_r: hood / engine-cover valley between the fenders; waist: side indentation between
#  the wheels (fraction of half-width); hf / hr: how much of the full width the front / rear haunch
#  reaches; rim_style: "spoke", "split", "turbine" or "multi"; pocket depths in studs.
V2 = {
    "ElantisN": dict(dip_f=0.015, waist=0.03, hf=0.9, hr=1.0, rim_style="split"),
    "CivixR": dict(dip_f=0.02, waist=0.035, hf=1.0, hr=1.0, rim_style="multi"),
    "MercC3": dict(dip_f=0.01, waist=0.025, hf=0.9, hr=1.0, rim_style="multi"),
    "TLS": dict(dip_f=0.01, waist=0.025, hf=0.9, hr=1.0, rim_style="split"),
    "KamriTRS": dict(dip_f=0.015, waist=0.03, hf=0.9, hr=1.0, rim_style="split"),
    "AvdiS5": dict(dip_f=0.01, waist=0.03, hf=0.95, hr=1.0, rim_style="split"),
    "BmvM44": dict(dip_f=0.015, waist=0.03, hf=0.95, hr=1.0, rim_style="multi"),
    "NissonZed": dict(dip_f=0.02, waist=0.04, hf=0.95, hr=1.0, rim_style="spoke"),
    "Stallion": dict(dip_f=0.0, waist=0.035, hf=0.95, hr=1.0, rim_style="split", hood_bulge=0.03),
    "AvdiRS3": dict(dip_f=0.01, waist=0.04, hf=1.0, hr=1.0, rim_style="multi"),
    "Suprema": dict(dip_f=0.02, waist=0.045, hf=0.95, hr=1.0, rim_style="spoke"),
    "MercC63": dict(dip_f=0.01, waist=0.035, hf=1.0, hr=1.0, rim_style="multi", hood_bulge=0.02),
    "BmvM3": dict(dip_f=0.015, waist=0.04, hf=1.0, hr=1.0, rim_style="multi"),
    "NissonGTX": dict(dip_f=0.02, waist=0.04, hf=1.0, hr=1.0, rim_style="spoke"),
    "Porshe991": dict(dip_f=0.10, dip_r=0.03, waist=0.06, hf=0.92, hr=1.0, rim_style="split"),
    "CorvettZR1": dict(dip_f=0.04, dip_r=0.03, waist=0.06, hf=0.95, hr=1.0, rim_style="turbine"),
    "AvdiR8": dict(dip_f=0.04, dip_r=0.03, waist=0.06, hf=0.95, hr=1.0, rim_style="split"),
    "Hurricane": dict(dip_f=0.035, dip_r=0.03, waist=0.06, hf=0.95, hr=1.0, rim_style="spoke"),
    "Ferrara812": dict(dip_f=0.05, waist=0.05, hf=1.0, hr=0.95, rim_style="split"),
    "McLaronP1": dict(dip_f=0.05, dip_r=0.04, waist=0.07, hf=0.95, hr=1.0, rim_style="turbine"),
    "Chyron": dict(dip_f=0.04, dip_r=0.03, waist=0.06, hf=0.95, hr=1.0, rim_style="multi"),
}


def smoothstep(a, b, x):
    if b == a:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


class Shell2(Shell):
    """Shell with a coke-bottle waist, haunches over the wheels and a valley between the fenders."""

    def __init__(self, c):
        c = dict(c)
        hl_top = max(p[1] for p in c["head_housing"])
        top = list(c["top"])
        # hood leading edge above the lamps, so they sit in the fascia instead of on the hood
        top[0] = (top[0][0], max(top[0][1], hl_top - 0.03))
        top[1] = (top[1][0], max(top[1][1], hl_top + 0.05))
        c["top"] = top
        super().__init__(c)
        self.waist = c.get("waist", 0.03)
        self.hf, self.hr = c.get("hf", 1.0), c.get("hr", 1.0)
        self.ya = (self.Y(c["FO"]), self.Y(c["FO"] + c["WB"]))
        self.sig = c["tyre"] * self.k * 0.85
        self.c0 = self.Y(c["cabin"][0][0])
        self.c1 = self.Y(c["cabin"][-1][0])
        self.dip_f = self.Z(c.get("dip_f", 0.0))
        self.dip_r = self.Z(c.get("dip_r", 0.0))
        self.bulge = self.Z(c.get("hood_bulge", 0.0))
        # rounder than startercars: softer corners, more tuck under the shoulder, more rounded top
        self.p, self.tuck, self.topr, self.vs = c.get("sp", 5.2), c.get("tuck2", 0.86), c.get("topr2", 0.85), 0.30

    def wf(self, y, v):
        b = max(self.hf * math.exp(-(((y - self.ya[0]) / self.sig) ** 2)), self.hr * math.exp(-(((y - self.ya[1]) / self.sig) ** 2)))
        band = math.exp(-(((v - 0.1) / 0.55) ** 2))
        return 1 - self.waist * (1 - b * band)

    def dip(self, y):
        d = self.dip_f * (1 - smoothstep(self.c0 - 1.2, self.c0 + 0.2, y)) * smoothstep(self.y0 - 0.2, self.y0 + 0.6, y)
        d += self.dip_r * smoothstep(self.c1 - 0.2, self.c1 + 0.8, y) * (1 - smoothstep(self.y1 - 0.9, self.y1, y))
        d -= self.bulge * (1 - smoothstep(self.c0 - 1.5, self.c0, y)) * smoothstep(self.y0 + 0.5, self.y0 + 2.0, y)
        return d

    def half_at(self, y, z):
        h = super().half_at(y, z)
        if h <= 0:
            return h
        zc, hh, w = self.section(y)
        return h * self.wf(y, (z - zc) / hh)

    def top_z(self, x, y):
        z = super().top_z(x, y)
        if z is None:
            return None
        w = sample(self.plan, y)
        return z - self.dip(y) * math.exp(-(((x / max(w, 0.1)) / 0.55) ** 2))

    def build(self, mat):
        bm = bmesh.new()
        ring = 64
        rings = []
        for y in cosine_spacing(self.y0, self.y1, 84):
            zc, hh, w = self.section(y)
            d = self.dip(y)
            verts = []
            for i in range(ring):
                a = 2 * math.pi * i / ring
                ca, sa = math.cos(a), math.sin(a)
                u = math.copysign(abs(ca) ** (2 / self.p), ca)
                v = math.copysign(abs(sa) ** (2 / self.p), sa)
                x = u * w * self.f(v) * self.wf(y, v)
                z = zc + v * hh - d * max(0.0, v) ** 3 * math.exp(-((u / 0.55) ** 2))
                verts.append(bm.verts.new((x, y, z)))
            rings.append(verts)
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(ring):
                j = (i + 1) % ring
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
        return link_mesh("Body", bm, mat)


# ------------------------------------------------------------------ mesh helpers


def solid_prism(bm, poly, project, out_off, in_off, step=0.04):
    """Closed prism between project(a, b, +out_off) and project(a, b, -in_off) (offsets may be negative)."""
    poly = densify(poly, step)
    if len(poly) < 3:
        return
    front = [bm.verts.new(project(a, b, out_off)) for a, b in poly]
    back = [bm.verts.new(project(a, b, -in_off)) for a, b in poly]
    made = []
    for ring in (front, list(reversed(back))):
        try:
            made.append(bm.faces.new(ring))
        except ValueError:
            pass
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        try:
            made.append(bm.faces.new((front[i], back[i], back[j], front[j])))
        except ValueError:
            pass
    if made:
        bmesh.ops.recalc_face_normals(bm, faces=made)


def axis_prism(bm, poly, to3d, lo, hi):
    """Straight prism: to3d(a, b, t) -> 3D, t from lo to hi along the extrusion axis."""
    poly = densify(poly, 0.05)
    a_ = [bm.verts.new(to3d(a, b, lo)) for a, b in poly]
    b_ = [bm.verts.new(to3d(a, b, hi)) for a, b in poly]
    made = [bm.faces.new(a_), bm.faces.new(list(reversed(b_)))]
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        made.append(bm.faces.new((a_[i], a_[j], b_[j], b_[i])))
    bmesh.ops.recalc_face_normals(bm, faces=made)


def obj_from_bm(name, bm, mat):
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    return link_mesh(name, bm, mat)


def boolean(target, cutter, op, transfer=False):
    mod = target.modifiers.new("B", "BOOLEAN")
    mod.operation = op
    mod.object = cutter
    mod.solver = "EXACT"
    mod.use_self = True
    mod.use_hole_tolerant = True
    if transfer:
        mod.material_mode = "TRANSFER"
    select_only(target)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def _sane(obj, ref_faces, ref_box):
    n = len(obj.data.polygons)
    if n < ref_faces * 0.8:
        return False
    xs = [v.co for v in obj.data.vertices]
    for i in range(3):
        if abs(min(v[i] for v in xs) - ref_box[0][i]) > 0.05 or abs(max(v[i] for v in xs) - ref_box[1][i]) > 0.05:
            return False
    return True


def safe_cut(target, bms_, mat):
    """Boolean-difference a list of cutter bmeshes from target. Tries them all at once; if the
    result looks broken (EXACT occasionally eats the mesh), redoes them one by one and skips any
    cutter that breaks the shell. Returns how many cutters were skipped."""
    if not bms_:
        return 0
    vs = [v.co.copy() for v in target.data.vertices]
    box = ([min(v[i] for v in vs) for i in range(3)], [max(v[i] for v in vs) for i in range(3)])
    faces0 = len(target.data.polygons)
    backup = target.data.copy()
    joined = bmesh.new()
    for b in bms_:
        tmp = bpy.data.meshes.new("t")
        b.to_mesh(tmp)
        joined.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    cutter = obj_from_bm("Cut", joined, mat)
    boolean(target, cutter, "DIFFERENCE", transfer=True)
    remove(cutter)
    if _sane(target, faces0, box):
        for b in bms_:
            b.free()
        bpy.data.meshes.remove(backup)
        return 0
    bad = target.data
    target.data = backup
    bpy.data.meshes.remove(bad)
    skipped = 0
    for b in bms_:
        keep = target.data.copy()
        cutter = obj_from_bm("Cut", b, mat)
        boolean(target, cutter, "DIFFERENCE", transfer=True)
        remove(cutter)
        if _sane(target, faces0, box):
            bpy.data.meshes.remove(keep)
        else:
            bad = target.data
            target.data = keep
            bpy.data.meshes.remove(bad)
            skipped += 1
    print(f"safe_cut: one-by-one, skipped {skipped}/{len(bms_)}", flush=True)
    return skipped


def separate_by_material(obj):
    """Split obj by material; returns {material name: object}."""
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    out = {}
    for o in list(bpy.context.selected_objects) + [obj]:
        used = {p.material_index for p in o.data.polygons}
        if not used:
            continue
        mat = o.data.materials[used.pop()]
        o.data.materials.clear()
        o.data.materials.append(mat)
        for p in o.data.polygons:
            p.material_index = 0
        out[mat.name] = o
    return out


def remove(obj):
    if obj is not None:
        bpy.data.objects.remove(obj, do_unlink=True)


def shell_of(obj, inward):
    """Remove caps (faces whose normal is along Y at the ends) and give the surface thickness."""
    mod = obj.modifiers.new("S", "SOLIDIFY")
    mod.thickness = inward
    mod.offset = -1
    select_only(obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)


# ------------------------------------------------------------------ wheels


def lathe(bm, profile, center, side, seg=40):
    """Revolve (radius, x-offset) profile points around the X axis at center; side flips x."""
    cx, cy, cz = center
    rings = []
    for rad, dx in profile:
        rings.append([bm.verts.new((cx + side * dx, cy + rad * math.cos(2 * math.pi * i / seg), cz + rad * math.sin(2 * math.pi * i / seg))) for i in range(seg)])
    faces = []
    for r0, r1 in zip(rings, rings[1:] + rings[:1]):
        for i in range(seg):
            j = (i + 1) % seg
            try:
                faces.append(bm.faces.new((r0[i], r0[j], r1[j], r1[i])))
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def hexa(bm, pts):
    """8 points (4 near, 4 far, same winding) -> closed hexahedron."""
    v = [bm.verts.new(p) for p in pts]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    made = []
    for f in fs:
        try:
            made.append(bm.faces.new([v[i] for i in f]))
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=made)


def build_wheels(c, sh, axles, mats):
    W = sh.W
    r = c["tyre"] / 2 * sh.kz
    tw = c["tw"] * sh.kx * 1.05
    track = W / 2 - tw / 2 - 0.05
    rim_r = c["rim"] / 2 * sh.kz + 0.12
    rs = c["rims"]
    style = c.get("rim_style", "spoke")
    tyres, rims, discs, cals = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    for s in (-1, 1):
        x = s * track
        for y in axles:
            ctr = (x, y, r)
            # tyre: inner bead at the rim, sidewall bulge, rounded shoulder, flat tread
            h = tw / 2
            side_h = r - rim_r
            prof = [
                (rim_r * 0.99, -h * 0.86), (rim_r + side_h * 0.35, -h * 0.98), (rim_r + side_h * 0.75, -h * 1.0),
                (r - 0.10, -h * 0.94), (r - 0.02, -h * 0.80), (r, -h * 0.60), (r, h * 0.60), (r - 0.02, h * 0.80),
                (r - 0.10, h * 0.94), (rim_r + side_h * 0.75, h * 1.0), (rim_r + side_h * 0.35, h * 0.98), (rim_r * 0.99, h * 0.86),
            ]
            lathe(tyres, prof, ctr, s, seg=44)
            # rim barrel: outer lip flange -> barrel -> inner (dark well face)
            face_x = h * 0.80  # spoke face plane, outboard
            barrel = [(rim_r * 1.02, face_x + 0.02), (rim_r * 1.02, face_x - 0.06), (rim_r * 0.95, face_x - 0.08), (rim_r * 0.92, -h * 0.7),
                      (rim_r * 0.86, -h * 0.7), (rim_r * 0.89, face_x - 0.10), (rim_r * 0.93, face_x + 0.0)]
            lathe(rims, barrel, ctr, s, seg=40)
            # dark well behind the spokes (tyre part = rubber colour)
            add_wheel_cylinder(tyres, rim_r * 0.88, 0.04, (x - s * h * 0.55, y, r), 28)
            # rotor + hat, inboard of the spokes
            disc_x = x + s * (face_x - 0.42)
            lathe(discs, [(rim_r * 0.80, -0.07), (rim_r * 0.80, 0.07), (rim_r * 0.36, 0.07), (rim_r * 0.30, 0.16), (rim_r * 0.18, 0.16), (rim_r * 0.18, -0.07)],
                  (disc_x, y, r), s, seg=32)
            # caliper: an arc block hugging the rotor's trailing-top edge
            a_mid = math.radians(55 if y < 0 else 125)
            arc = [a_mid + math.radians(d) for d in (-28, -14, 0, 14, 28)]
            ri, ro = rim_r * 0.58, rim_r * 0.88
            cx0, cx1 = disc_x - s * 0.15, disc_x + s * 0.17
            for a0, a1 in zip(arc, arc[1:]):
                def P(rad, a, xx):
                    return (xx, y + rad * math.cos(a), r + rad * math.sin(a))
                hexa(cals, [P(ri, a0, cx0), P(ro, a0, cx0), P(ro, a1, cx0), P(ri, a1, cx0), P(ri, a0, cx1), P(ro, a0, cx1), P(ro, a1, cx1), P(ri, a1, cx1)])
            # spokes: tapered, concave (hub sits deeper than the lip)
            n = rs["spokes"]
            hub_r = rim_r * 0.24
            depth = 0.14 if style in ("spoke", "split", "turbine") else 0.10
            fx = x + s * face_x
            pair = rs["pair"] if style == "split" else 0.0
            if style == "split" and not pair:
                pair = 0.09
            ang = []
            for k in range(n):
                base = 2 * math.pi * k / n
                ang += [base - pair, base + pair] if pair else [base]
            if style == "multi" and n < 10:
                ang = [2 * math.pi * k / 10 for k in range(10)]
            w_hub = rs["w"] * sh.k * (0.75 if pair else 1.0)
            w_lip = w_hub * (0.75 if style in ("multi", "split") else 1.15)
            if style == "turbine":
                ang = [2 * math.pi * k / 14 for k in range(14)]
                w_hub, w_lip = 0.07, 0.16
            twist = 0.18 if style == "turbine" else 0.0
            for a in ang:
                def Q(rad, aa, off, xx):
                    # point at radius rad, angle aa, tangential offset off, axial position xx
                    ca, sa = math.cos(aa), math.sin(aa)
                    return (xx, y + rad * ca - off * sa, r + rad * sa + off * ca)
                a_l = a + twist
                t0, t1 = 0.06, 0.05  # spoke thickness (axial) at hub / lip
                hexa(rims, [
                    Q(hub_r, a, -w_hub / 2, fx - s * depth), Q(rim_r * 0.92, a_l, -w_lip / 2, fx), Q(rim_r * 0.92, a_l, w_lip / 2, fx), Q(hub_r, a, w_hub / 2, fx - s * depth),
                    Q(hub_r, a, -w_hub / 2, fx - s * (depth + t0)), Q(rim_r * 0.92, a_l, -w_lip / 2, fx - s * t1), Q(rim_r * 0.92, a_l, w_lip / 2, fx - s * t1), Q(hub_r, a, w_hub / 2, fx - s * (depth + t0)),
                ])
            # hub face, centre cap and lug nuts
            lathe(rims, [(hub_r * 1.15, -depth - 0.06), (hub_r * 1.15, -depth + 0.01), (hub_r * 0.55, -depth + 0.03), (hub_r * 0.55, -depth + 0.06), (0.001, -depth + 0.07), (0.001, -depth - 0.06)],
                  (fx, y, r), s, seg=20)
            for k in range(5):
                a = 2 * math.pi * k / 5 + 0.3
                add_wheel_cylinder(rims, 0.045, 0.06, (fx - s * (depth - 0.03), y + hub_r * 0.8 * math.cos(a), r + hub_r * 0.8 * math.sin(a)), 6)
    wheels = obj_from_bm("Wheels", tyres, mats["Rubber"])
    smooth(wheels, 50)
    rim_o = obj_from_bm("Rims", rims, mats["Rims"])
    smooth(rim_o, 35)
    br = obj_from_bm("Brakes", discs, mats["Brakes"])
    smooth(br, 35)
    ca = obj_from_bm("Calipers", cals, mats["Calipers"])
    bevel(ca, 0.03, 1, angle=40)
    smooth(ca, 35)


# ------------------------------------------------------------------ the car


def build_greenhouse(c, sh, mats, b_pillar):
    """Roof + Glass + BPillar over the body; returns the cabin y range (c0, c1). shapecars.py overrides this."""
    X, Y, Z, W = sh.X, sh.Y, sh.Z, sh.W
    xs_cab = [p[0] for p in c["cabin"]]
    # ================= GREENHOUSE: thin shell, windows cut out cleanly
    cab = [(Y(x), Z(z)) for x, z in c["cabin"]]
    c0, c1 = cab[0][0], cab[-1][0]
    belt = [(y, sample(sh.top, y) - 0.25) for y in cosine_spacing(c0, c1, 10)]
    half_b = [(y, sh.half_at(y, zb) * 0.85) for y, zb in belt]
    cw0, cw1 = c["cabin_w"]
    cw1 = cw1 * 1.1
    half_t = [(c0, W * (cw1 - 0.05)), ((c0 + c1) / 2, W * cw1), (c1, W * (cw1 - 0.04))]
    green = loft("Greenhouse", cosine_spacing(c0, c1, 56), belt, cab, half_b, half_t, mats["Paint"], ring=72, power=GLASS_P)
    # drop the end caps, then thicken inward: a surface, not a solid
    gbm = bmesh.new()
    gbm.from_mesh(green.data)
    caps = [f for f in gbm.faces if len(f.verts) > 4]
    bmesh.ops.delete(gbm, geom=caps, context="FACES")
    gbm.to_mesh(green.data)
    gbm.free()
    shell_of(green, 0.04)

    def glass_half(y, z):
        zb, zt = sample(belt, y), sample(cab, y)
        zc, hh = (zb + zt) / 2, (zt - zb) / 2
        v = max(-1.0, min(1.0, (z - zc) / hh))
        ss = abs(v) ** (GLASS_P / 2)
        cc = math.sqrt(max(0.0, 1 - ss * ss)) ** (2 / GLASS_P)
        wb, wt = sample(half_b, y), sample(half_t, y)
        return cc * (wb + (wt - wb) * (v + 1) / 2)

    zs_cab = [p[1] for p in c["cabin"]]
    belt_g = lambda xm: sample(sh.top, Y(xm)) / sh.kz
    cab_m = lambda xm: sample(cab, Y(xm)) / sh.kz
    a0 = xs_cab[0] + c.get("a_pillar", 0.28)
    r_top = xs_cab[4] + c.get("dlo_rear", 0.0)
    r_bot = xs_cab[5] - 0.05 + c.get("dlo_rear", 0.0)
    dlo = [(a0, belt_g(a0) + 0.03)]
    for i in range(1, 13):
        t = i / 12
        xm = a0 + (xs_cab[2] + 0.06 - a0) * t
        dlo.append((xm, min(cab_m(xm - 0.16) - 0.06, belt_g(a0) + 0.03 + (zs_cab[2] - 0.09 - belt_g(a0) - 0.03) * math.sin(t * math.pi / 2) ** 0.8)))
    for i in range(1, 13):
        xm = xs_cab[2] + 0.06 + (r_top - xs_cab[2] - 0.06) * i / 12
        dlo.append((xm, cab_m(xm) - 0.09))
    # rounded rear corner down to the belt
    for i in range(1, 7):
        t = i / 6
        xm = r_top + (r_bot - r_top) * t
        dlo.append((xm + 0.04 * math.sin(t * math.pi), cab_m(r_top) - 0.09 - (cab_m(r_top) - 0.09 - belt_g(r_bot) - 0.05) * t ** 1.5))
    for i in range(1, 12):
        xm = r_bot + (a0 - r_bot) * i / 12
        dlo.append((xm, belt_g(xm) + 0.03))
    # windows prism set (studs)
    wbm = bmesh.new()
    pieces = [dlo]
    if not c.get("coupe"):
        bw = 0.05
        front_w = clip(dlo, 0, b_pillar - bw, False)
        rear_w = clip(dlo, 0, b_pillar + bw, True)
        pieces = [p for p in (front_w, rear_w) if len(p) >= 3]
    for poly in pieces:
        axis_prism(wbm, poly, lambda a, b, t: (t, Y(a), Z(b)), -W, W)
    # windscreen + backlight in plan view, pillars left at the edges
    hdr = xs_cab[2] - 0.02
    ws = []
    ysw = [xs_cab[0] - 0.4 + (hdr - xs_cab[0] + 0.4) * i / 14 for i in range(15)]
    for xm in ysw:
        y = Y(xm)
        hw = glass_half(y, sample(cab, y) - 0.15) - Z(0.09)
        ws.append((hw / sh.kx, xm))
    ws = ws + [(-a, b) for a, b in reversed(ws)]
    axis_prism(wbm, ws, lambda a, b, t: (X(a), Y(b), t), Z(0.4), Z(3.0))
    rg0 = xs_cab[4] + 0.03 + c.get("dlo_rear", 0.0) * 0.0
    rg1 = xs_cab[-1] + 0.4
    bl = []
    for i in range(15):
        xm = rg0 + (rg1 - rg0) * i / 14
        y = Y(min(xm, xs_cab[-1] - 0.02))
        hw = glass_half(y, sample(cab, y) - 0.12) - Z(0.12)
        bl.append((max(hw, 0.3) / sh.kx, xm))
    bl = bl + [(-a, b) for a, b in reversed(bl)]
    axis_prism(wbm, bl, lambda a, b, t: (X(a), Y(b), t), sample(sh.top, Y(xs_cab[-1])) + 0.08, Z(3.0))
    wcut = obj_from_bm("WinCut", wbm, mats["Glass"])
    glass = green.copy()
    glass.data = green.data.copy()
    bpy.context.collection.objects.link(glass)
    boolean(glass, wcut, "INTERSECT")
    boolean(green, wcut, "DIFFERENCE")
    remove(wcut)
    glass.data.materials.clear()
    glass.data.materials.append(mats["Glass"])
    glass.name = glass.data.name = "Glass"
    green.name = green.data.name = "Roof"
    green.data.materials.clear()
    green.data.materials.append(mats["Carbon"] if c.get("black_roof") else mats["Paint"])
    for o in (glass, green):  # drop what is buried in the body (unseen, saves triangles)
        tb = bmesh.new()
        tb.from_mesh(o.data)
        dead = [f for f in tb.faces if all(v.co.z < sample(sh.top, v.co.y) - 0.03 for v in f.verts)]
        bmesh.ops.delete(tb, geom=dead, context="FACES")
        tb.to_mesh(o.data)
        tb.free()
    smooth(glass, 40)
    smooth(green, 40)
    # black B-pillar applique and window seals (thin strips along the DLO)
    gbm = bmesh.new()
    if not c.get("coupe"):
        bp = [(b_pillar - 0.05, belt_g(b_pillar) + 0.02), (b_pillar + 0.05, belt_g(b_pillar) + 0.02), (b_pillar + 0.05, cab_m(b_pillar) - 0.08), (b_pillar - 0.05, cab_m(b_pillar) - 0.08)]
        for side in (-1, 1):
            def gp(a, b, off, side=side):
                y, z = Y(a), Z(b)
                return (side * (glass_half(y, z) + off), y, z)
            gp.hint = Vector((side, 0, 0))
            prism(gbm, bp if side > 0 else bp[::-1], gp, (0.012, 0.0), step=0.03)
    if gbm.verts:
        g["finish"]("BPillar", gbm, mats["Trim"], recalc=False)
    else:
        gbm.free()
    return c0, c1


def build_car(car_id, fast=False):
    c = dict(CARS[car_id])
    c.update(V2.get(car_id, {}))
    clear_scene()
    sh = Shell2(c)
    L, W = sh.L, sh.W
    X, Y, Z = sh.X, sh.Y, sh.Z

    mats = {
        "Paint": material("Paint", c["paint"], metallic=0.6, rough=0.2),
        "Glass": material("Glass", (0.03, 0.04, 0.05), metallic=0.4, rough=0.03),
        "Trim": material("Trim", BLACK, rough=0.35),
        "Chrome": material("Chrome", CHROME, metallic=1.0, rough=0.12),
        "Accents": material("Accents", (0.75, 0.02, 0.03), rough=0.4),
        "GrilleMesh": material("GrilleMesh", (0.07, 0.07, 0.075), rough=0.5),
        "Headlights": material("Headlight", (1.0, 0.98, 0.94), emission=4.0),
        "Taillights": material("Taillight", (0.8, 0.02, 0.02), emission=4.0),
        "Lens": material("Lens", (0.85, 0.88, 0.9), metallic=0.0, rough=0.02),
        "Rubber": material("Rubber", (0.03, 0.03, 0.03), rough=0.85),
        "Rims": material("Rim", c["rims"]["color"], metallic=0.9, rough=0.2),
        "Brakes": material("Brakes", (0.35, 0.35, 0.37), metallic=0.8, rough=0.35),
        "Calipers": material("Calipers", c["caliper"], rough=0.3),
        "Interior": material("Interior", (0.05, 0.05, 0.055), rough=0.7),
        "Carbon": material("Carbon", (0.025, 0.025, 0.028), rough=0.25),
    }
    lens_m = mats["Lens"]
    lens_m.blend_method = "BLEND" if hasattr(lens_m, "blend_method") else None
    bsdf = lens_m.node_tree.nodes["Principled BSDF"]
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = 0.25
    for m in mats.values():
        b_ = m.node_tree.nodes["Principled BSDF"]
        m.diffuse_color = b_.inputs["Base Color"].default_value
    bms = {k: bmesh.new() for k in ("Trim", "Chrome", "Accents", "GrilleMesh", "Headlights", "Taillights", "Lens")}
    pockets = {"Trim": [], "Chrome": []}

    body = sh.build(mats["Paint"])
    r = c["tyre"] / 2 * sh.kz
    axles = (Y(c["FO"]), Y(c["FO"] + c["WB"]))
    cut_arches(body, axles, r + c.get("arch_gap", 0.16), r + 0.03, W - 0.2, well_depth=1.0)

    # --- surface projections (outlines in metres)
    def surf(base, hint):
        hint = Vector(hint)

        def p(a, b, off):
            P = Vector(base(a, b))
            if not off:
                return tuple(P)
            e = 0.012
            n = (Vector(base(a + e, b)) - Vector(base(a - e, b))).cross(Vector(base(a, b + e)) - Vector(base(a, b - e)))
            if n.length < 1e-9:
                n = hint.copy()
            n.normalize()
            if n.dot(hint) < 0:
                n = -n
            if n.dot(hint) < 0.4:
                n = (n + hint * 1.5).normalized()
            return tuple(P + n * off)

        p.hint = hint
        return p

    pf = surf(lambda a, b: (X(a), min(sh.front_y(X(a), Z(b)), sh.y0 + 1.4), Z(b)), (0, -1, 0))
    pr = surf(lambda a, b: (X(a), max(sh.rear_y(X(a), Z(b)), sh.y1 - 1.4), Z(b)), (0, 1, 0))

    def side_proj(side):
        return surf(lambda a, b: (side * sh.half_at(Y(a), Z(b)), Y(a), Z(b)), (side, 0, 0))

    top_proj = surf(lambda a, b: (X(a), Y(b), sh.top_z(X(a), Y(b)) or Z(0.9)), (0, 0, 1))

    def both(poly):
        return [poly, mirror_x(poly)]

    def pocket(poly, proj, depth, wall="Trim"):
        pbm = bmesh.new()
        solid_prism(pbm, poly, proj, 0.5, depth)
        pockets[wall].append(pbm)

    def inset(part, poly, proj, top, bottom, step=0.03):
        """Solid element inside a pocket: from -bottom up to -top (studs below the surface)."""
        solid_prism(bms[part], poly, proj, -top, bottom, step)

    def decal(part, poly, proj, off=0.03, step=0.04):
        prism(bms[part], poly, proj, (off, 0.1), step=step)

    # ================= FRONT
    hd = 0.20  # headlight pocket depth (studs)
    for poly in both(c["head_housing"]):
        pocket(poly, pf, hd, "Chrome")
        decal("Lens", poly, pf, off=0.008, step=0.035)
        # black inner bezel at the pocket floor so the lamp reads as a unit
        inset("Trim", scale_poly(poly, 0.97), pf, hd - 0.02, hd + 0.05)
    for poly in both(c["drl"]):
        zc_ = sum(p[1] for p in poly) / len(poly)
        poly = [(a, zc_ + (b - zc_) * 1.6) for a, b in poly]
        inset("Headlights", poly, pf, 0.08, hd + 0.04)
    for side in (-1, 1):
        for px, pz in c["projectors"]:
            ring = circ(side * px, pz, 0.034, 16)
            inset("Headlights", ring, pf, 0.07, hd + 0.04)
            inset("Chrome", circ(side * px, pz, 0.046, 16), pf, 0.10, hd + 0.04)

    gstyle = c.get("grille_style", "mesh")

    def grille(poly, frame_part):
        depth = 0.30
        pocket(poly, pf, depth, "Trim")
        # surround: a thin frame proud of the body around the opening
        outer = scale_poly(poly, 1.045)
        ring_strips(frame_part, poly, outer, pf)
        xs = [p[0] for p in poly]
        zs = [p[1] for p in poly]
        inner = scale_poly(poly, 0.97)
        part = "Chrome" if gstyle in ("dots", "vslats") else "GrilleMesh"
        top, bot = 0.06, depth + 0.03
        if gstyle == "slats":
            z = min(zs) + 0.03
            while z < max(zs) - 0.02:
                row = [x for x in frange(min(xs), max(xs), 0.008) if inside(inner, x, z)]
                if row:
                    inset(part, [(row[0], z - 0.009), (row[-1], z - 0.009), (row[-1], z + 0.009), (row[0], z + 0.009)], pf, top, bot)
                z += 0.042
            return
        if gstyle == "vslats":
            x = min(xs) + 0.025
            while x < max(xs) - 0.02:
                col = [z for z in frange(min(zs), max(zs), 0.008) if inside(inner, x, z)]
                if col:
                    inset(part, [(x - 0.008, col[0]), (x + 0.008, col[0]), (x + 0.008, col[-1]), (x - 0.008, col[-1])], pf, top, bot)
                x += 0.036
            return
        sp = {"diamond": 0.055, "hex": 0.05, "mesh": 0.04, "dots": 0.045}[gstyle]
        sz = {"diamond": 0.022, "hex": 0.021, "mesh": 0.016, "dots": 0.011}[gstyle]
        row = 0
        z = min(zs) + sp / 2
        while z < max(zs):
            x = min(xs) + (sp / 2 if row % 2 else 0)
            while x < max(xs):
                if inside(inner, x, z) and inside(inner, x + sz, z) and inside(inner, x - sz, z) and inside(inner, x, z + sz) and inside(inner, x, z - sz):
                    if gstyle in ("diamond", "mesh"):
                        cell = [(x - sz, z), (x, z - sz * 0.8), (x + sz, z), (x, z + sz * 0.8)]
                    elif gstyle == "hex":
                        cell = [(x + sz * math.cos(a), z + sz * 0.85 * math.sin(a)) for a in [i * math.pi / 3 for i in range(6)]]
                    else:
                        cell = [(x - sz, z - sz), (x + sz, z - sz), (x + sz, z + sz), (x - sz, z + sz)]
                    inset(part, cell, pf, top + 0.02, bot, step=1.0)
                x += sp
            z += sp * 0.86
            row += 1

    def ring_strips(part, inner, outer, proj):
        """A frame between two outlines with the same vertex count: one quad cell decal per edge."""
        n = len(inner)
        for i in range(n):
            j = (i + 1) % n
            quad = [inner[i], inner[j], outer[j], outer[i]]
            # orient counter-clockwise for the cell decal
            area = sum(quad[k][0] * quad[(k + 1) % 4][1] - quad[(k + 1) % 4][0] * quad[k][1] for k in range(4))
            if area < 0:
                quad = quad[::-1]
            prism(bms[part], quad, proj, (0.03, 0.1), step=0.03)

    if "grille_c" in c:
        grille(c["grille_c"], c["grille_frame"])
    if "grille2_c" in c:
        grille(c["grille2_c"], c["grille_frame"])
    if "kidneys" in c:
        for poly in both(c["kidneys"]):
            grille(poly, c["grille_frame"])
    if "badge" in c:
        bd = c["badge"]
        cc = [(bd["r"] * math.cos(a), bd["z"] + bd["r"] * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]]
        solid_prism(bms["Chrome"], cc, pf, 0.12, 0.05, step=1.0)
        solid_prism(bms["Trim"], scale_poly(cc, 0.78), pf, 0.13, 0.0, step=1.0)
    for poly in c.get("intakes", []):
        for pp in both(poly):
            pocket(pp, pf, 0.30, "Trim")
            if c.get("intake_frame"):
                ring_strips("Chrome", pp, scale_poly(pp, 1.06), pf)
            xs = [p[0] for p in pp]
            zs = [p[1] for p in pp]
            if c.get("intake_blades"):
                for k in range(1, 4):
                    zz = min(zs) + (max(zs) - min(zs)) * k / 4
                    row = [x for x in frange(min(xs), max(xs), 0.008) if inside(pp, x, zz)]
                    if row:
                        inset("GrilleMesh", [(row[0], zz - 0.011), (row[-1], zz - 0.011), (row[-1], zz + 0.011), (row[0], zz + 0.011)], pf, 0.03, 0.33)
            else:  # honeycomb insert in the intake
                sp_, sz_ = 0.045, 0.016
                z = min(zs) + sp_ / 2
                rw = 0
                while z < max(zs):
                    x = min(xs) + (sp_ / 2 if rw % 2 else 0)
                    while x < max(xs):
                        if all(inside(pp, x + dx, z + dz) for dx, dz in ((sz_, 0), (-sz_, 0), (0, sz_), (0, -sz_))):
                            cell = [(x + sz_ * math.cos(a), z + sz_ * 0.85 * math.sin(a)) for a in [i * math.pi / 3 for i in range(6)]]
                            inset("GrilleMesh", cell, pf, 0.10, 0.33, step=1.0)
                        x += sp_
                    z += sp_ * 0.86
                    rw += 1
    fb = c["bottom"][0][1]
    if "lip" in c:
        lip = c["lip"]
        if c.get("lip_part", "Accents") != "Chrome":
            dz = fb + 0.015 - min(p[1] for p in lip)
            lip = [(a, b + dz) for a, b in lip]
        decal(c.get("lip_part", "Accents"), lip, pf, off=0.05, step=0.04)
        spl = [(-0.86, fb - 0.01), (0.86, fb - 0.01), (0.86, fb + 0.02), (-0.86, fb + 0.02)]
        decal("Trim", spl, pf, off=0.08, step=0.04)
    px, pz = c["plate"]
    plate = [(-0.26, pz - 0.057), (0.26, pz - 0.057), (0.26, pz + 0.057), (-0.26, pz + 0.057)]
    decal("Trim", plate, pf, off=0.03, step=0.05)

    if c.get("hood_vents"):
        for side in (-1, 1):
            vent = [(side * 0.40, 0.70), (side * 0.60, 0.66), (side * 0.64, 0.84), (side * 0.44, 0.88)]
            pocket(vent, top_proj, 0.15, "Trim")
            xs = [p[1] for p in vent]
            for k in range(1, 5):
                yy = min(xs) + (max(xs) - min(xs)) * k / 5
                inset("Trim", [(side * 0.38, yy - 0.006), (side * 0.66, yy - 0.006), (side * 0.66, yy + 0.006), (side * 0.38, yy + 0.006)], top_proj, 0.02, 0.17)
    # hood shut lines (two lines from the headlights back to the cowl) and the bumper split
    hood_end = c["cabin"][0][0] - 0.03
    hl_x = max(abs(p[0]) for p in c["head_housing"]) * 0.82
    for side in (-1, 1):
        line = [(side * (hl_x - 0.004), 0.25), (side * (hl_x + 0.004), 0.25), (side * (hl_x * 0.95 + 0.004), hood_end), (side * (hl_x * 0.95 - 0.004), hood_end)]
        if side < 0:
            line = line[::-1]
        pass  # hood shut lines dropped: they smear where the hood rolls into the fender
    cowl = [(-0.8, hood_end - 0.006), (0.8, hood_end - 0.006), (0.8, hood_end + 0.012), (-0.8, hood_end + 0.012)]
    decal("Trim", cowl, top_proj, off=0.015, step=0.04)

    for part, poly in c.get("side_decals", []):
        for side in (-1, 1):
            sp_ = side_proj(side)
            pp = poly if side > 0 else poly[::-1]
            if part == "Trim":
                pocket(pp, sp_, 0.25, "Trim")
            else:
                decal(part, pp, sp_, off=0.03)
    for part, poly in c.get("top_decals", []):
        decal(part, poly, top_proj, off=0.03)

    # ================= REAR
    deck_top = c["top"][-2][1] - 0.05
    tail_polys = list(c["tails"]) + ([c["tail_c"]] if c.get("tail_c") else [])
    zmax = max(p[1] for poly in tail_polys for p in poly)
    xmax = max(abs(p[0]) for poly in tail_polys for p in poly)
    dz = min(0.0, deck_top - 0.07 - zmax)
    fx = min(1.0, 0.92 * c["W"] / 2 / xmax)
    fit = lambda poly: [(a * fx, b + dz) for a, b in poly]
    if c.get("tail_panel"):
        decal("Trim", fit(c["tail_panel"]), pr, off=0.02, step=0.04)
    td = 0.14
    for poly in c["tails"]:
        for pp in both(fit(poly)):
            pocket(pp, pr, td, "Trim")
            inset("Taillights", scale_poly(pp, 0.9), pr, 0.04, td + 0.04)
            # inner light guide: a darker stripe through the lamp reads as LED graphics
            inset("Taillights", pp, pr, 0.09, td + 0.04)
            decal("Lens", pp, pr, off=0.008, step=0.035)
    if c.get("tail_c"):
        tc = fit(c["tail_c"])
        pocket(tc, pr, 0.10, "Trim")
        inset("Taillights", tc, pr, 0.02, 0.14)
    rb = c["bottom"][1][1] + 0.12
    shift = rb - min(p[1] for p in c["diffuser"])
    diffuser = [(a, b + shift) for a, b in c["diffuser"]]
    pocket(diffuser, pr, 0.25, "Trim")
    dxs = [p[0] for p in diffuser]
    dzs = [p[1] for p in diffuser]
    for k in range(-3, 4):  # diffuser fins
        xx = k * (max(dxs) - min(dxs)) / 8
        col = [z for z in frange(min(dzs), max(dzs), 0.01) if inside(diffuser, xx, z)]
        if len(col) > 2:
            inset("Trim", [(xx - 0.012, col[0]), (xx + 0.012, col[0]), (xx + 0.012, col[-1] - 0.03), (xx - 0.012, col[-1] - 0.03)], pr, -0.04, 0.27)
    if c.get("diff_accent"):
        decal("Accents", [(-0.7, rb - 0.005), (0.7, rb - 0.005), (0.7, rb + 0.02), (-0.7, rb + 0.02)], pr, off=0.06)
    decal("Trim", [(-0.26, rb + 0.22), (0.26, rb + 0.22), (0.26, rb + 0.33), (-0.26, rb + 0.33)], pr, off=0.02)
    for zl in (rb + 0.40, deck_top - 0.03):
        decal("Trim", [(-0.9, zl - 0.005), (0.9, zl - 0.005), (0.9, zl + 0.005), (-0.9, zl + 0.005)], pr, off=0.012, step=0.05)

    ex = c["exhaust"]
    xs_ex = []
    if ex["style"] == "center":
        xs_ex = [(0.0, ex["r"])]
    elif ex["style"] == "triple":
        xs_ex = [(0.0, ex["r"] * 1.25)] + [(s * ex["xs"][1], ex["r"]) for s in (-1, 1)]
    else:
        for xe in ex["xs"]:
            for s in (-1, 1):
                xs_ex.append((s * xe, ex["r"]))
    for xe, re in xs_ex:
        if ex["style"] == "trapezoid":
            outline = [(xe - 0.15, ex["z"] - 0.04), (xe + 0.15, ex["z"] - 0.04), (xe + 0.12, ex["z"] + 0.04), (xe - 0.12, ex["z"] + 0.04)]
        elif ex["style"] == "oval":
            outline = [(xe + re * 1.3 * math.cos(a), ex["z"] + re * 0.8 * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]]
        else:
            outline = [(xe + re * math.cos(a), ex["z"] + re * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]]
        pocket(scale_poly(outline, 1.12), pr, 0.2, "Trim")
        # tip: chrome tube sticking out of the pocket, dark inside
        inner = scale_poly(outline, 0.80)
        solid_prism(bms["Chrome"], outline, pr, 0.08, 0.22, step=1.0)
        solid_prism(bms["Trim"], inner, pr, 0.085, 0.0, step=1.0)

    # ================= SIDES
    fr, rr_ = c["FO"] + c["tyre"] / 2 + 0.08, c["FO"] + c["WB"] - c["tyre"] / 2 - 0.08
    sill = c["bottom"][1][1]
    xs_cab = [p[0] for p in c["cabin"]]
    b_pillar = (xs_cab[2] + xs_cab[4]) / 2 + 0.05
    for side in (-1, 1):
        sp_ = side_proj(side)

        def sd(part, poly, off=0.03, step=0.05):
            decal(part, poly if side > 0 else poly[::-1], sp_, off=off, step=step)

        sd("Trim", [(fr, sill + 0.01), (rr_, sill + 0.01), (rr_, sill + 0.09), (fr, sill + 0.09)], off=0.035)
        if c.get("skirt_accent"):
            sd("Accents", [(fr + 0.05, sill + 0.005), (rr_ - 0.05, sill + 0.005), (rr_ - 0.05, sill + 0.025), (fr + 0.05, sill + 0.025)], off=0.05)
        belt_m = lambda xm: sample(sh.top, Y(xm)) / sh.kz - 0.04
        door_lines = (c["cabin"][0][0] + 0.12, b_pillar + 0.35) if c.get("coupe") else (c["cabin"][0][0] + 0.12, b_pillar, rr_ - 0.12)
        for xm in door_lines:
            sd("Trim", [(xm - 0.005, sill + 0.13), (xm + 0.005, sill + 0.13), (xm + 0.005 + 0.03, belt_m(xm)), (xm - 0.005 + 0.03, belt_m(xm))], off=0.012, step=0.04)
        # door bottom line along the sill
        sd("Trim", [(door_lines[0], sill + 0.125), (door_lines[-1], sill + 0.125), (door_lines[-1], sill + 0.135), (door_lines[0], sill + 0.135)], off=0.012)
        for xm in (b_pillar - 0.35, rr_ - 0.45) if not c.get("coupe") else (b_pillar - 0.05,):
            zh = belt_m(xm) - 0.10
            hp = "Chrome" if c.get("belt_chrome") else "Trim"
            sd(hp, [(xm, zh - 0.014), (xm + 0.17, zh - 0.014), (xm + 0.17, zh + 0.014), (xm, zh + 0.014)], off=0.03)
        # side repeater / marker on the front fender
        sd("Headlights", [(fr + 0.05, belt_m(fr) - 0.10), (fr + 0.14, belt_m(fr) - 0.10), (fr + 0.14, belt_m(fr) - 0.085), (fr + 0.05, belt_m(fr) - 0.085)], off=0.02)
        if c.get("arch_trim"):
            for xa in (c["FO"], c["FO"] + c["WB"]):
                ro, ri = c["tyre"] / 2 + 0.10, c["tyre"] / 2 + 0.06
                zc = c["tyre"] / 2
                outer = [(xa + ro * math.cos(a), zc + ro * math.sin(a)) for a in [math.pi * i / 16 for i in range(17)]]
                inner = [(xa + ri * math.cos(a), zc + ri * math.sin(a)) for a in [math.pi * i / 16 for i in range(16, -1, -1)]]
                sd("Trim", outer + inner, off=0.05)
        if c.get("belt_chrome"):
            x0, x1 = xs_cab[0] + 0.15, xs_cab[-1] - 0.05
            pts = [x0 + (x1 - x0) * i / 16 for i in range(17)]
            strip = [(x, belt_m(x) + 0.02) for x in pts] + [(x, belt_m(x) + 0.045) for x in reversed(pts)]
            sd("Chrome", strip, off=0.02, step=0.04)

    # ================= cut the pockets into the body
    for wall, items in pockets.items():
        safe_cut(body, items, mats[wall])
    parts = separate_by_material(body)
    extra = {}
    for mname, o in parts.items():
        if mname == "Paint":
            continue
        pname = "Trim" if mname == "Trim" else "Chrome"
        o.name = o.data.name = pname + "_pocket"
        smooth(o, 30)
        extra.setdefault(pname, []).append(o)
    body = parts.get("Paint")
    body.name = body.data.name = "Body"
    smooth(body, 32)

    c0, c1 = build_greenhouse(c, sh, mats, b_pillar)


    # ================= WING / SPOILER
    wg = c["wing"]
    wbm2 = bmesh.new()
    deck_y = Y(wg["x"])
    deck_z = (sh.top_z(0, deck_y) or sample(sh.top, deck_y))
    span = W * wg["span"]

    def airfoil(cy, cz, chord, thick, span_, pitch):
        """Wing element: an airfoil section extruded across the span, with tapered ends."""
        sec = []
        for i in range(12):
            t = i / 11
            yy = -chord / 2 + chord * t
            zz = thick * (0.6 * math.sqrt(t) - 0.6 * t + 0.25 * math.sin(math.pi * t))
            sec.append((yy, zz))
        for i in range(10, 0, -1):
            t = i / 11
            yy = -chord / 2 + chord * t
            sec.append((yy, -thick * 0.25 * math.sin(math.pi * t)))
        rot = Matrix.Rotation(pitch, 2)
        sec = [tuple(rot @ Vector(p)) for p in sec]
        axis_prism(wbm2, [(p[0] + cy, p[1] + cz) for p in sec][::-1], lambda a, b, t: (t, a, b), -span_ / 2, span_ / 2)

    if wg["style"] == "lip":
        chord = wg["chord"] * sh.k
        airfoil(deck_y + chord * 0.15, deck_z + 0.02, chord, 0.22, span, -0.20)
        wing_name = "Spoiler"
    else:
        h = Z(wg["h"])
        chord = wg["chord"] * sh.k
        airfoil(deck_y, deck_z + h, chord, 0.28, span, 0.12)
        for s in (-1, 1):
            if wg["style"] == "hoop":
                add_box(wbm2, (0.16, chord * 0.7, h + 0.12), (s * span * 0.47, deck_y + 0.05, deck_z + h / 2))
                continue
            plate = [(-chord * 0.62, -0.12), (chord * 0.55, -0.20), (chord * 0.60, 0.30), (-chord * 0.45, 0.22)]
            axis_prism(wbm2, [(deck_y + a, deck_z + h + b) for a, b in plate], lambda a, b, t: (t, a, b), s * span / 2 - 0.035, s * span / 2 + 0.035)
            if wg["style"] == "swan":
                add_box(wbm2, (0.10, 0.35, h + 0.15), (s * span * 0.30, deck_y - chord * 0.25, deck_z + h / 2 + 0.05), Matrix.Rotation(-0.35, 3, "X"))
            else:
                add_box(wbm2, (0.10, chord * 0.55, h + 0.1), (s * span * 0.33, deck_y, deck_z + h / 2))
        wing_name = "Wing"
        if c.get("roof_fin"):
            y0f = Y(c["cabin"][4][0])
            add_box(wbm2, (0.08, deck_y - y0f, Z(0.10)), (0, (y0f + deck_y) / 2, sample(sh.top, (y0f + deck_y) / 2) + Z(0.05)))
    wobj = obj_from_bm(wing_name, wbm2, mats["Carbon"])
    smooth(wobj, 35)

    # ================= MIRRORS: arm + teardrop head with a mirror face
    mbm = bmesh.new()
    my = Y(c["cabin"][0][0] + 0.25)
    mz = sample(sh.top, my) + 0.14
    hx = sh.half_at(my, mz - 0.3)
    for s in (-1, 1):
        add_box(mbm, (0.32, 0.14, 0.10), (s * (hx - 0.02), my + 0.12, mz - 0.07))
        res = bmesh.ops.create_uvsphere(mbm, u_segments=14, v_segments=8, radius=1.0)
        sv = res["verts"]
        for v in sv:
            # teardrop: blunt rear (mirror face, +Y), rounded nose (-Y)
            yy = v.co.y
            v.co = Vector((v.co.x * 0.30, (yy * 0.20 if yy > 0 else yy * 0.32), v.co.z * 0.19))
        bmesh.ops.rotate(mbm, verts=sv, cent=(0, 0, 0), matrix=Matrix.Rotation(s * 0.15, 3, "Z"))
        bmesh.ops.translate(mbm, verts=sv, vec=(s * (hx + 0.24), my + 0.12, mz + 0.06))
        # mirror glass on the rear face
        add_box(bms["Chrome"], (0.44, 0.02, 0.26), (s * (hx + 0.24), my + 0.12 + 0.205, mz + 0.06), Matrix.Rotation(s * 0.15, 3, "Z"))
    mo = obj_from_bm("Mirrors", mbm, mats["Paint"])
    smooth(mo, 40)

    # ================= WHEELS
    build_wheels(c, sh, axles, mats)

    # ================= INTERIOR (dash, binnacle, screen, console, shaped buckets, door cards)
    ib = bmesh.new()
    cowl_y, cowl_z = Y(c["cabin"][0][0]), sample(sh.top, Y(c["cabin"][0][0]))
    cab_mid = (c0 + c1) / 2
    floor = Z(c["bottom"][1][1]) + 0.25
    dash_y = cowl_y + 0.75
    add_box(ib, (W * 0.80, 1.4, 0.55), (0, dash_y, cowl_z - 0.32))
    add_box(ib, (W * 0.78, 0.6, 0.45), (0, dash_y + 0.75, cowl_z - 0.62), Matrix.Rotation(0.5, 3, "X"))
    for s in (-1, 1):  # gauge hood over the driver (left) and a screen in the middle
        if s < 0:
            add_box(ib, (1.1, 0.55, 0.22), (s * W * 0.19, dash_y + 0.35, cowl_z - 0.02), Matrix.Rotation(0.25, 3, "X"))
    add_box(bms["Trim"], (1.0, 0.06, 0.55), (0, dash_y + 0.42, cowl_z + 0.05), Matrix.Rotation(-0.25, 3, "X"))
    add_box(ib, (0.85, 3.4, 0.65), (0, cab_mid - 0.4, floor + 0.45))
    add_box(ib, (0.75, 1.2, 0.5), (0, dash_y + 1.0, floor + 0.9), Matrix.Rotation(-0.4, 3, "X"))
    for s in (-1, 1):
        sx = s * W * 0.19
        sy = cab_mid + 0.6
        add_box(ib, (1.35, 1.6, 0.40), (sx, sy, floor + 0.45))
        add_box(ib, (1.35, 0.35, 2.0), (sx, sy + 0.9, floor + 1.45), Matrix.Rotation(-0.22, 3, "X"))
        add_box(ib, (0.85, 0.32, 0.5), (sx, sy + 1.12, floor + 2.65), Matrix.Rotation(-0.22, 3, "X"))
        for bx in (-1, 1):
            add_box(ib, (0.25, 1.5, 0.45), (sx + bx * 0.62, sy, floor + 0.78))
            add_box(ib, (0.25, 0.35, 1.5), (sx + bx * 0.62, sy + 0.82, floor + 1.4), Matrix.Rotation(-0.22, 3, "X"))
        # door card + armrest
        dx = s * (W / 2 - 0.55)
        add_box(ib, (0.12, abs(c1 - c0) * 0.6, 1.1), (dx, cab_mid, floor + 1.0))
        add_box(ib, (0.35, 1.4, 0.15), (dx - s * 0.2, cab_mid, floor + 1.25))
    rear_y = c1 - 1.6
    if not c.get("two_seat"):
        add_box(ib, (W * 0.64, 1.5, 0.5), (0, rear_y - 0.2, floor + 0.5))
        add_box(ib, (W * 0.64, 0.4, 1.7), (0, rear_y + 0.7, floor + 1.35), Matrix.Rotation(-0.3, 3, "X"))
    else:  # bulkhead behind the seats
        add_box(ib, (W * 0.70, 0.3, 2.2), (0, cab_mid + 2.2, floor + 1.2), Matrix.Rotation(-0.15, 3, "X"))
    io = obj_from_bm("Interior", ib, mats["Interior"])
    bevel(io, 0.06, 2, angle=40)
    smooth(io, 40)

    # ================= assemble decal parts (+ pocket walls) by name
    for name, bm_ in bms.items():
        if not bm_.verts:
            bm_.free()
            continue
        o = g["finish"](name, bm_, mats[name], recalc=False)
        smooth(o, 30)
        extra.setdefault(name, []).insert(0, o)
    for name, objs in extra.items():
        objs = [o for o in objs if o is not None]
        if not objs:
            continue
        for o in bpy.context.selected_objects:
            o.select_set(False)
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = o.data.name = name
    # tidy: no stray helper objects
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and (o.name.startswith("Cut") or o.name.startswith("WinCut") or o.name.startswith("Greenhouse")):
            remove(o)
    return sh, stats()


# ------------------------------------------------------------------ preview


def render_preview(path, fast=False, views=None, res=(800, 480)):
    """EEVEE studio render: front 3/4, rear 3/4, side (or the given views: (loc, target, kind, lens_or_ortho_scale)). Falls back to Workbench."""
    import numpy as np

    scene = bpy.context.scene
    engines = ["BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"] if not fast else []
    ok = False
    for e in engines:
        try:
            scene.render.engine = e
            ok = True
            break
        except TypeError:
            continue
    if not ok:
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.color_type = "MATERIAL"
        scene.display.shading.show_cavity = True
        scene.display.shading.show_shadows = True
    else:
        try:
            scene.eevee.taa_render_samples = 24
        except Exception:
            pass
        for attr in ("use_gtao", "use_ssr", "use_shadows", "use_raytracing"):
            if hasattr(scene.eevee, attr):
                try:
                    setattr(scene.eevee, attr, True)
                except Exception:
                    pass
        try:
            scene.view_settings.view_transform = "AgX"
        except TypeError:
            scene.view_settings.view_transform = "Filmic"
        scene.view_settings.look = "None"
    world = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    # simple studio gradient: sky colour above, darker below
    for n in list(nt.nodes):
        if n.type not in ("BACKGROUND", "OUTPUT_WORLD"):
            nt.nodes.remove(n)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.18, 0.19, 0.2, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.95, 0.97, 1.0, 1)
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    mapr = nt.nodes.new("ShaderNodeMapRange")
    nt.links.new(tc.outputs["Normal"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mapr.inputs["Value"])
    mapr.inputs["From Min"].default_value = -1
    mapr.inputs["From Max"].default_value = 1
    nt.links.new(mapr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.0
    sun_d = bpy.data.lights.new("Sun", "SUN")
    sun_d.energy = 3.5
    sun_d.angle = math.radians(8)
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    scene.collection.objects.link(sun)
    if bpy.data.objects.get("Lens"):  # clear in game (Glass, transparent); EEVEE would show it opaque
        bpy.data.objects["Lens"].hide_render = True
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.image_settings.file_format = "PNG"
    bm = bmesh.new()
    add_box(bm, (80, 80, 0.02), (0, 0, -0.01))
    gm = material("PreviewGround", (0.30, 0.31, 0.32), rough=0.6)
    gm.diffuse_color = (0.45, 0.46, 0.47, 1)
    ground = link_mesh("PreviewGround", bm, gm)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    shots = []
    views = views or [((-12.5, -14.5, 4.6), (0, -0.6, 1.7), "PERSP", 45), ((12.0, 14.0, 5.0), (0, 0.6, 1.8), "PERSP", 45), ((30, 0, 2.4), (0, 0, 2.4), "ORTHO", 17)]
    tmp = path[:-4]
    for i, (loc, target, kind, lens) in enumerate(views):
        cam_data.type = kind
        cam_data.lens = lens if kind == "PERSP" else 45
        cam_data.ortho_scale = lens if kind == "ORTHO" else 17
        cam.location = loc
        d = Vector(target) - Vector(loc)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{tmp}_{i}.png"
        bpy.ops.render.render(write_still=True)
        shots.append(f"{tmp}_{i}.png")
    imgs = [bpy.data.images.load(p) for p in shots]
    w, h = imgs[0].size
    out = np.zeros((h, w * len(imgs), 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        out[:, i * w : (i + 1) * w] = px
    big = bpy.data.images.new("Sheet", w * len(imgs), h, alpha=True)
    big.pixels = out.ravel().tolist()
    big.filepath_raw = path
    big.file_format = "PNG"
    big.save()
    for p in shots:
        os.remove(p)
    for obj in (cam, ground, sun):
        bpy.data.objects.remove(obj, do_unlink=True)


def main():
    import time

    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    fast = "--fast" in args
    ids = [a for a in args if not a.startswith("--")] or list(CARS)
    export_path = os.path.join(HERE, "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(REPO, "art", "blender", "Abdur", "previews", "detail")
    os.makedirs(preview_dir, exist_ok=True)
    log = []
    for car_id in ids:
        t0 = time.time()
        try:
            sh, result = build_car(car_id, fast)
            if not noexport:
                ens["export"]("Nafis", f"{car_id}Car")
            render_preview(os.path.join(preview_dir, f"{car_id}.png"), fast)
            tr = result["triangles"]
            big = {k: v for k, v in tr.items() if v > 15000}
            if tr.get("Body", 0) < 6000 or tr.get("Roof", 0) < 500 or tr.get("Glass", 0) < 500:
                big["WARN"] = (tr.get("Body"), tr.get("Roof"), tr.get("Glass"))
            log.append(f"{car_id}: {time.time() - t0:.0f}s size {result['size']} tris {result['total']} big {big} parts {sorted(result['triangles'])}")
        except Exception as e:
            import traceback

            log.append(f"{car_id}: FAILED {e}\n{traceback.format_exc()}")
        print(log[-1], flush=True)
    with open(os.path.join(preview_dir, "detailcars-log.txt"), "a", encoding="utf-8") as fh:
        fh.write("\n".join(log) + "\n")
    if len(ids) > 1:
        g["contact_sheet"]([os.path.join(preview_dir, f"{i}.png") for i in ids], os.path.join(preview_dir, "_AllCars.png"))


if __name__ == "__main__":
    main()
