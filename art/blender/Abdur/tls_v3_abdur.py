"""Akura TLS A-Spec v3 (Abdur, 2026-12-10). NOT FOR IMPORT until Abdur approves the renders.

Reference: 2024 Acura TLX A-Spec SH-AWD (art/reference/cars/TLS.webp, "Akura TLS A-Spec").
Project decision: 4 studs per metre, real size, no resize to the legacy 14.7-stud collider.
  length 4.943 m (19.771 studs)   body width 1.910 m (7.640)   height 1.4325 m (5.730)
  wheelbase 2.870 m (11.481)      track F/R 1.6255 / 1.6408 m (6.502 / 6.563)
  tyre 0.6865 m dia (2.746) x 0.255 m (1.020), 19 x 8.5 in wheels
Blender: 1 unit = 1 m, nose -Y, Z up, origin on the ground midway between the axles.

How the body is built (lessons in memory/car-modelling-lessons.md):
  * side profile: hand-sculpted knots (SIDE_TOP), Catmull-Rom smoothed; not the auto trace
  * each station: lower body + shoulder crease + greenhouse with tumblehome, blended into a
    crowned hood / deck where there is no cabin; plan taper at nose and tail
  * every detail part is placed from the body surface helpers (body_lat_at, top_surface_z)
  * closed solids get normals recalculated; open shells (glass, strips, liners) are wound outward
Part names follow the game contract: Body, Glass, Mirrors, Headlights, Taillights, Wheels, Rims,
Brakes, Calipers, Interior, Trim, Chrome, Accents, GrilleMesh, Spoiler.

Run headless (tls_v3_render_abdur.py runs this, then renders):
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/tls_v3_abdur.py
Saves art/blender/Abdur/TLS_v3.blend and art/blender/Abdur/previews/TLSv3_report.json. Exports nothing.
"""

import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))

# ---- real dimensions (metres)
L = 4.943
W = 1.910
H = 1.4325
WB = 2.870
FRONT_OH = 1.073
X_FRONT = FRONT_OH  # front axle, metres from the nose
X_REAR = FRONT_OH + WB  # rear axle
X_MID = (X_FRONT + X_REAR) / 2  # origin along the car
TRACK_F = 1.6255
TRACK_R = 1.6408
TYRE_R = 0.6865 / 2
TYRE_W = 0.255
RIM_R = 0.4826 / 2
WHEEL_Z = TYRE_R
STUDS = 4.0


def y_of(x):
    """Metres from the nose -> Blender Y (nose toward -Y, origin at the axle midpoint)."""
    return x - X_MID


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def linspace(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


# ---- materials (Workbench shows the viewport colour)
def mat(name, rgb, metal=0.0, rough=0.5):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1.0)
    return m


PAINT = mat("Paint", (0.86, 0.87, 0.89), 0.2, 0.25)
GLASS = mat("Glass", (0.06, 0.08, 0.10), 0.1, 0.05)
TRIM = mat("Trim", (0.025, 0.025, 0.03), 0.0, 0.4)
CHROME = mat("Chrome", (0.72, 0.73, 0.76), 1.0, 0.15)
RED = mat("Red", (0.78, 0.05, 0.05), 0.0, 0.4)
SHARK = mat("SharkGray", (0.20, 0.21, 0.23), 0.6, 0.35)
TYRE = mat("Tyre", (0.035, 0.035, 0.04), 0.0, 0.9)
LAMP = mat("Lamp", (0.88, 0.92, 0.97), 0.0, 0.1)
TAIL = mat("Tail", (0.62, 0.03, 0.04), 0.0, 0.15)
INTERIOR = mat("Interior", (0.07, 0.07, 0.08), 0.0, 0.8)


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def shade_smooth(ob, angle_deg=30.0):
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    try:
        me.set_sharp_from_angle(angle=math.radians(angle_deg))
    except AttributeError:
        pass
    me.update()


def link(name, bm, material, recalc=True, smooth=False):
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(material)
    if smooth:
        shade_smooth(ob)
    return ob


def join(target, others):
    bpy.ops.object.select_all(action="DESELECT")
    for o in others:
        o.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()
    return target


# ---- side profile (metres from the nose, height above ground): hand-sculpted from the sheet.
# Long low hood, steep windscreen from x~1.95, roof apex over the middle, sloped rear glass,
# short deck ending at a crisp lip. Front axle x=1.073, rear axle x=3.943.
SIDE_TOP = [
    (0.00, 0.70), (0.06, 0.76), (0.20, 0.80), (0.50, 0.83), (0.90, 0.86), (1.30, 0.89),
    (1.65, 0.93), (1.90, 0.98), (2.10, 1.08), (2.40, 1.27), (2.70, 1.38), (3.00, 1.42),
    (3.30, 1.43), (3.60, 1.40), (3.85, 1.33), (4.10, 1.20), (4.35, 1.09), (4.60, 1.05),
    (4.80, 1.03), (L - 0.03, 1.00), (L, 0.97),
]


def catmull(pts, x):
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    i = 0
    while i < len(pts) - 2 and pts[i + 1][0] < x:
        i += 1
    p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
    t = (x - p1[0]) / max(1e-9, p2[0] - p1[0])
    return 0.5 * (
        2 * p1[1]
        + (-p0[1] + p2[1]) * t
        + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t * t
        + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t**3
    )


def top_z(x):
    return catmull(SIDE_TOP, x)


def bottom_z(x):
    """Sill ~0.17 m; the bumpers lift toward the nose (0.24) and the tail (0.30)."""
    return 0.17 + 0.07 * smoothstep((0.40 - x) / 0.35) + 0.13 * smoothstep((x - (L - 0.45)) / 0.40)


def half_width(x):
    """Plan view: rounded nose taper, full width over the fenders, wide rear shoulders, tail corners."""
    if x < 1.0:
        # fast rise: the nose corners sweep back round a ~0.3 m radius instead of a flat front wall
        k = 0.62 + 0.38 * (1 - (1 - x) ** 5)
    elif x < 3.6:
        k = 1.0
    elif x < 4.3:
        k = 1.0 - 0.06 * (x - 3.6) / 0.7
    else:
        k = 0.94 - 0.06 * (x - 4.3) / (L - 4.3)
    t = max(0.0, (x - (L - 0.15)) / 0.15)
    k *= 1.0 - 0.08 * t * t
    return 0.5 * W * k


def belt_z(x):
    """Beltline: 0.97 m at the A-pillar base, rising toward the rear (sheet: 'rising toward rear')."""
    return 0.97 + 0.07 * smoothstep((x - 1.95) / 2.0)


def shoulder_z(x):
    return min(belt_z(x), top_z(x) - 0.05)


def greenhouse(x):
    """0 over the hood and deck, 1 where the cabin stands full height."""
    return smoothstep((top_z(x) - shoulder_z(x) - 0.06) / 0.22)


N_CTRL = 12
I_SHOULDER, I_BASE, I_RAIL = 7, 8, 9  # control indices: shoulder crease, glass base, roof rail
SUB = 3  # dense points per control segment
M = (N_CTRL - 1) * SUB + 1  # dense points per half section
K = 2 * M - 2  # points per closed ring


def control_half(x):
    """Right half of the section at x, from the bottom centre up to the top centre."""
    hw, zb, zt, zs, g = half_width(x), bottom_z(x), top_z(x), shoulder_z(x), greenhouse(x)
    zw = zb + 0.55 * (zs - zb)  # widest point
    pts = [
        (0.0, zb),
        (0.78 * hw, zb),
        (0.93 * hw, zb + 0.05),  # rocker
        (0.985 * hw, zb + 0.40 * (zw - zb)),
        (hw, zw),
        (0.99 * hw, zw + 0.55 * (zs - zw)),
        (0.968 * hw, zs - 0.012),
        (0.945 * hw, zs),  # shoulder crease
    ]
    # hood / deck: low outer panel, a crease at ~0.52 hw, raised centre (the TLX's twin hood creases)
    hood = [(0.80 * hw, zs + 0.30 * (zt - zs)), (0.52 * hw, zs + 0.90 * (zt - zs)),
            (0.28 * hw, zs + 0.97 * (zt - zs)), (0.0, zt)]
    cabin = [(0.90 * hw, zs + 0.03), (0.70 * hw, zt - 0.06), (0.38 * hw, zt - 0.012), (0.0, zt)]
    for (hx, hz), (cx, cz) in zip(hood, cabin):
        pts.append((hx + (cx - hx) * g, hz + (cz - hz) * g))
    return pts


def _cr(p0, p1, p2, p3, t):
    return tuple(
        0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t**3)
        for a, b, c, d in zip(p0, p1, p2, p3)
    )


def dense_half(x):
    c = control_half(x)
    ext = [(-c[1][0], c[1][1])] + c + [(-c[-2][0], c[-2][1])]  # mirror phantoms: square to the centre line
    out = []
    for i in range(len(c) - 1):
        for s in range(SUB):
            px, pz = _cr(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], s / SUB)
            out.append((max(0.0, px) if out else 0.0, pz))
    out.append(c[-1])
    return out


def ring(x):
    """Closed section: up the right side (+X) from the bottom centre, then down the left side."""
    h = dense_half(x)
    return h + [(-px, pz) for px, pz in reversed(h[1:-1])]


def body_lat_at(x, z):
    """Outer half-width of the body at station x and height z."""
    h = dense_half(x)
    best = 0.0
    for (x0, z0), (x1, z1) in zip(h, h[1:]):
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1:
            best = max(best, x0 + (x1 - x0) * (z - z0) / (z1 - z0))
    return best


def top_surface_z(x, lat):
    """Height of the upper surface (shoulder to centre) at station x, lateral offset lat."""
    h = dense_half(x)[I_SHOULDER * SUB :]
    lat = abs(lat)
    for (x0, z0), (x1, z1) in zip(h, h[1:]):
        if (x0 - lat) * (x1 - lat) <= 0 and x0 != x1:
            return z0 + (z1 - z0) * (lat - x0) / (x1 - x0)
    return top_z(x)


N_ST = 130
STATIONS = [L * i / (N_ST - 1) for i in range(N_ST)]


def build_body():
    bm = bmesh.new()
    rings = [[bm.verts.new((px, y_of(x), pz)) for px, pz in ring(x)] for x in STATIONS]
    for a, b in zip(rings, rings[1:]):
        for j in range(K):
            jn = (j + 1) % K
            bm.faces.new((a[j], a[jn], b[jn], b[j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return bm


def band(bm, x0, x1, js, d=0.004):
    """Open strip over ring indices js (ascending) for stations in [x0, x1], d metres off the body,
    wound so its normals face outward."""
    rows = []
    for x in STATIONS:
        if x0 <= x <= x1:
            r = ring(x)
            zc = 0.5 * (bottom_z(x) + top_z(x))
            row = []
            for j in js:
                px, pz = r[j]
                n = math.hypot(px, pz - zc) or 1.0
                row.append(bm.verts.new((px + px / n * d, y_of(x), pz + (pz - zc) / n * d)))
            rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(len(js) - 1):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))


JB, JR = I_BASE * SUB, I_RAIL * SUB
SIDE_R = list(range(JB + 1, JR))
SIDE_L = sorted(K - j for j in SIDE_R)
TOP_SPAN = list(range(JR + 1, K - JR))  # rail to rail over the top


def build_glass():
    bm = bmesh.new()
    band(bm, 2.02, 2.76, TOP_SPAN)  # windscreen
    band(bm, 3.66, 4.25, TOP_SPAN)  # rear window
    for x0, x1 in ((2.20, 2.97), (3.05, 3.82)):  # front and rear side glass, B-pillar between
        band(bm, x0, x1, SIDE_R)
        band(bm, x0, x1, SIDE_L)
    return bm


# ---- primitives
def cylinder(bm, radius, depth, axis, centre, segments=32):
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                                radius1=radius, radius2=radius, depth=depth)
    if axis == "X":
        bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi / 2, 4, "Y"), verts=res["verts"])
    elif axis == "Y":
        bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi / 2, 4, "X"), verts=res["verts"])
    bmesh.ops.translate(bm, verts=res["verts"], vec=centre)


def prism(bm, poly, axis, a0, a1):
    """Closed extrusion of a 2D outline. axis 'Y': poly in (x, z), y from a0 to a1.
    axis 'X': poly in (y, z), x from a0 to a1. Normals are fixed later by recalc."""
    def p(u, v, a):
        return (u, a, v) if axis == "Y" else (a, u, v)

    v0 = [bm.verts.new(p(u, v, a0)) for u, v in poly]
    v1 = [bm.verts.new(p(u, v, a1)) for u, v in poly]
    bm.faces.new(v0)
    bm.faces.new(list(reversed(v1)))
    for i in range(len(poly)):
        j = (i + 1) % len(poly)
        bm.faces.new((v0[i], v0[j], v1[j], v1[i]))


def box(bm, size, centre):
    res = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, verts=res["verts"], vec=size)
    bmesh.ops.translate(bm, verts=res["verts"], vec=centre)


# ---- wheels
def wheel_centres():
    return {
        "FL": (-TRACK_F / 2, y_of(X_FRONT), WHEEL_Z),
        "FR": (TRACK_F / 2, y_of(X_FRONT), WHEEL_Z),
        "RL": (-TRACK_R / 2, y_of(X_REAR), WHEEL_Z),
        "RR": (TRACK_R / 2, y_of(X_REAR), WHEEL_Z),
    }


def add_tyre(bm, c):
    cx, cy, cz = c
    w = TYRE_W / 2
    prof = [(TYRE_R - 0.105, -w + 0.005), (TYRE_R - 0.06, -w), (TYRE_R - 0.015, -w + 0.008), (TYRE_R, -w + 0.035),
            (TYRE_R, w - 0.035), (TYRE_R - 0.015, w - 0.008), (TYRE_R - 0.06, w), (TYRE_R - 0.105, w - 0.005)]
    seg = 48
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        rings.append([bm.verts.new((cx + lw, cy + r * math.cos(a), cz + r * math.sin(a))) for r, lw in prof])
    for i in range(seg):
        a, b = rings[i], rings[(i + 1) % seg]
        for j in range(len(prof) - 1):
            bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        bm.faces.new((a[-1], a[0], b[0], b[-1]))


def add_rim_solids(bm, c, s):
    """Five split spokes (ten blades) and the hub at the outer face of the wheel. s = +1 right, -1 left."""
    cx, cy, cz = c
    face = cx + s * (TYRE_W / 2 - 0.035)
    for i in range(5):
        base = 2 * math.pi * i / 5 + math.pi / 2
        for off in (-0.13, 0.13):
            a = base + off
            ca, sa = math.cos(a), math.sin(a)
            pa, pb = -sa, ca  # perpendicular
            r0, r1, w0, w1 = 0.070, RIM_R - 0.018, 0.022, 0.016
            poly = [(cy + r0 * ca - w0 * pa, cz + r0 * sa - w0 * pb), (cy + r1 * ca - w1 * pa, cz + r1 * sa - w1 * pb),
                    (cy + r1 * ca + w1 * pa, cz + r1 * sa + w1 * pb), (cy + r0 * ca + w0 * pa, cz + r0 * sa + w0 * pb)]
            prism(bm, poly, "X", face - s * 0.030, face)
    cylinder(bm, 0.078, 0.040, "X", (face - s * 0.015, cy, cz), segments=24)


def add_rim_shells(bm, c, s):
    """Barrel (normals face the axle, it is seen from outside) and the outer lip (faces outward)."""
    cx, cy, cz = c
    face = cx + s * (TYRE_W / 2 - 0.035)
    seg = 40
    lo, hi = sorted((cx - s * 0.10, face))

    def circle(lat, r):
        return [bm.verts.new((lat, cy + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)))
                for i in range(seg)]

    a_ring, b_ring = circle(lo, RIM_R - 0.004), circle(hi, RIM_R - 0.004)
    for i in range(seg):
        n = (i + 1) % seg
        bm.faces.new((a_ring[i], b_ring[i], b_ring[n], a_ring[n]))
    inner, outer = circle(face, RIM_R - 0.022), circle(face, RIM_R + 0.006)
    for i in range(seg):
        n = (i + 1) % seg
        quad = (inner[i], outer[i], outer[n], inner[n])
        bm.faces.new(quad if s > 0 else tuple(reversed(quad)))


def add_brake(bm_disc, bm_cal, c, s):
    cx, cy, cz = c
    cylinder(bm_disc, 0.165, 0.028, "X", (cx - s * 0.02, cy, cz), segments=36)
    box(bm_cal, (0.085, 0.11, 0.11), (cx, cy + 0.105, cz + 0.105))


def cut_arches(body_obj):
    """Real wheel openings: boolean the body with a cylinder round each tyre envelope."""
    for name, (cx, cy, cz) in wheel_centres().items():
        cut = bmesh.new()
        cylinder(cut, TYRE_R + 0.045, 2.6, "X", (0.0, cy, cz), segments=48)
        me = bpy.data.meshes.new(f"ArchCut_{name}")
        cut.to_mesh(me)
        cut.free()
        tool = bpy.data.objects.new(me.name, me)
        bpy.context.collection.objects.link(tool)
        bpy.context.view_layer.objects.active = body_obj
        mod = body_obj.modifiers.new(f"Arch{name}", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = tool
        mod.solver = "EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(tool, do_unlink=True)
        bpy.data.meshes.remove(me)


def add_arch_liners(bm):
    """Dark wheel-well liners just inside each opening (normals face the axle)."""
    for name, (cx, cy, cz) in wheel_centres().items():
        s = 1 if cx > 0 else -1
        x_car = X_FRONT if name[0] == "F" else X_REAR
        lo, hi = sorted((s * (abs(cx) - 0.22), s * 0.90 * half_width(x_car)))
        r = TYRE_R + 0.040
        seg = 28
        angs = [math.radians(-25 + 230 * i / seg) for i in range(seg + 1)]
        a_row = [bm.verts.new((lo, cy + r * math.cos(t), cz + r * math.sin(t))) for t in angs]
        b_row = [bm.verts.new((hi, cy + r * math.cos(t), cz + r * math.sin(t))) for t in angs]
        for i in range(seg):
            bm.faces.new((a_row[i], b_row[i], b_row[i + 1], a_row[i + 1]))


# ---- surface-placed detail helpers
def side_strip(bm, xs, zlo, zhi, side, d=0.004):
    """Open quad strip on the body side, normals outward. xs ascending; zlo/zhi are functions of x."""
    rows = []
    for x in xs:
        lo, hi = zlo(x), zhi(x)
        rows.append((bm.verts.new((side * (body_lat_at(x, lo) + d), y_of(x), lo)),
                     bm.verts.new((side * (body_lat_at(x, hi) + d), y_of(x), hi))))
    for (a0, a1), (b0, b1) in zip(rows, rows[1:]):
        quad = (a0, b0, b1, a1)
        bm.faces.new(quad if side > 0 else tuple(reversed(quad)))


def on_face(bm, poly_xz, x_station, proud, mirror=True):
    """Closed prism on the nose (x=0) or tail (x=L) end face, `proud` metres out of it."""
    y = y_of(x_station)
    out = -1 if x_station < L / 2 else 1
    for side in ((1, -1) if mirror else (1,)):
        pts = [(side * u, v) for u, v in poly_xz]
        prism(bm, pts, "Y", y - out * 0.004, y + out * proud)


def build_rear(sol, shl):
    """Rear fascia: angular wrap-around taillights, plate, badge, lip spoiler, diffuser, two round exhausts."""
    hw_t = body_lat_at(L, 0.90) - 0.012
    on_face(sol["Taillights"], [(0.34, 0.905), (hw_t, 0.925), (hw_t, 0.872), (0.60, 0.866), (0.42, 0.878)], L, 0.010)
    for side in (1, -1):
        side_strip(shl["Taillights"], linspace(L - 0.20, L - 0.005, 7),
                   lambda x: 0.872 + 0.022 * (1 - (x - (L - 0.20)) / 0.20),
                   lambda x: 0.925 - 0.006 * (1 - (x - (L - 0.20)) / 0.20), side)
    r_out = body_lat_at(L, 0.48) - 0.02
    on_face(sol["Taillights"], [(0.66, 0.470), (r_out, 0.470), (r_out, 0.495), (0.66, 0.495)], L, 0.006)  # reflectors
    trim, chrome = sol["Trim"], sol["Chrome"]
    # trunk lid: plate recess, plate, badge, shut line
    on_face(trim, [(-0.175, 0.605), (0.175, 0.605), (0.175, 0.775), (-0.175, 0.775)], L, 0.004, mirror=False)
    on_face(chrome, [(-0.155, 0.62), (0.155, 0.62), (0.155, 0.76), (-0.155, 0.76)], L, 0.008, mirror=False)
    on_face(chrome, [(0.0, 0.875), (0.045, 0.86), (0.035, 0.815), (0.0, 0.80), (-0.035, 0.815), (-0.045, 0.86)],
            L, 0.010, mirror=False)
    lat_shut = body_lat_at(L, 0.585) - 0.06
    on_face(trim, [(-lat_shut, 0.582), (lat_shut, 0.582), (lat_shut, 0.588), (-lat_shut, 0.588)], L, 0.002,
            mirror=False)
    # diffuser with fins, and two round exhaust finishers (A-Spec, not Type S quads)
    on_face(trim, [(-0.64, 0.302), (0.64, 0.302), (0.64, 0.44), (-0.64, 0.44)], L, 0.012, mirror=False)
    for lat in (-0.24, -0.08, 0.08, 0.24):
        prism(trim, [(lat - 0.006, 0.302), (lat + 0.006, 0.302), (lat + 0.006, 0.40), (lat - 0.006, 0.40)], "Y",
              y_of(L), y_of(L) + 0.045)
    for side in (1, -1):
        cylinder(chrome, 0.050, 0.07, "Y", (side * 0.50, y_of(L) + 0.025, 0.37), segments=28)
        cylinder(trim, 0.038, 0.012, "Y", (side * 0.50, y_of(L) + 0.058, 0.37), segments=28)
    # black lip spoiler on the deck edge, following the deck crown
    sp = sol["Spoiler"]
    xa, xb = L - 0.10, L
    rows = []
    for lat in linspace(-0.60, 0.60, 17):
        za, zb_ = top_surface_z(xa, lat), top_surface_z(xb - 0.01, lat)
        rows.append([sp.verts.new((lat, y_of(xa), za - 0.004)),
                     sp.verts.new((lat, y_of(xb) + 0.008, zb_ + 0.030)),
                     sp.verts.new((lat, y_of(xb) + 0.008, zb_ - 0.006))])
    for a, b in zip(rows, rows[1:]):
        for i in range(3):
            j = (i + 1) % 3
            sp.faces.new((a[i], a[j], b[j], b[i]))
    sp.faces.new(rows[0])
    sp.faces.new(list(reversed(rows[-1])))


def build_front(sol, shl):
    """Front fascia blockout: frameless pentagon grille with radial diamonds, badge, Jewel Eye lamps,
    A-Spec corner intakes and a lower lip. (Pass 4 refines this.)"""
    grille, chrome = sol["GrilleMesh"], sol["Chrome"]
    pent = [(-0.31, 0.665), (0.31, 0.665), (0.37, 0.56), (0.20, 0.30), (-0.20, 0.30), (-0.37, 0.56)]
    on_face(grille, pent, 0.0, 0.006, mirror=False)

    def inside(px, pz):
        hit = False
        for (x0, z0), (x1, z1) in zip(pent, pent[1:] + pent[:1]):
            if (z0 > pz) != (z1 > pz) and px < x0 + (x1 - x0) * (pz - z0) / (z1 - z0):
                hit = not hit
        return hit

    cz0 = 0.50
    step = 0.052
    for iz in range(-6, 7):
        for ix in range(-8, 9):
            px = ix * step + (step / 2 if iz % 2 else 0.0)
            pz = cz0 + iz * step * 0.62
            if math.hypot(px, pz - cz0) < 0.085 or not inside(px, pz):
                continue
            ang = math.atan2(pz - cz0, px)  # each diamond points at the badge: the radial pattern
            ca, sa = math.cos(ang), math.sin(ang)
            dia = [(px + 0.020 * ca, pz + 0.020 * sa), (px - 0.010 * sa, pz + 0.010 * ca),
                   (px - 0.020 * ca, pz - 0.020 * sa), (px + 0.010 * sa, pz - 0.010 * ca)]
            if all(inside(u, v) for u, v in dia):
                prism(grille, dia, "Y", y_of(0.0) - 0.004, y_of(0.0) - 0.016)
    on_face(chrome, [(0.0, 0.565), (0.055, 0.545), (0.042, 0.47), (0.0, 0.445), (-0.042, 0.47), (-0.055, 0.545)],
            0.0, 0.020, mirror=False)
    # Jewel Eye headlights: black housings at the upper corners wrapping onto the fenders; the lit
    # parts (Headlights) are the Chicane DRL strip and the five jewel elements.
    hw_f = body_lat_at(0.0, 0.64) - 0.01
    on_face(sol["Trim"], [(0.36, 0.668), (hw_f, 0.656), (hw_f, 0.622), (0.44, 0.612)], 0.0, 0.008)
    drl = [(0.40, 0.620), (0.48, 0.620), (0.51, 0.628), (hw_f - 0.01, 0.628), (hw_f - 0.01, 0.636),
           (0.505, 0.636), (0.475, 0.628), (0.40, 0.628)]
    on_face(sol["Headlights"], drl, 0.0, 0.014)
    for i in range(5):
        u = 0.39 + i * 0.034
        on_face(sol["Headlights"], [(u, 0.640), (u + 0.024, 0.640), (u + 0.024, 0.656), (u, 0.656)], 0.0, 0.012)
    for side in (1, -1):
        side_strip(shl["Trim"], linspace(0.01, 0.42, 8), lambda x: 0.622 + 0.10 * x / 0.42,
                   lambda x: 0.656 + 0.11 * x / 0.42, side)
        side_strip(shl["Headlights"], linspace(0.01, 0.40, 8), lambda x: 0.628 + 0.10 * x / 0.42,
                   lambda x: 0.636 + 0.10 * x / 0.42, side, d=0.007)
    # A-Spec corner intakes and the lower lip
    on_face(sol["Trim"], [(0.38, 0.50), (0.53, 0.53), (0.53, 0.30), (0.46, 0.27), (0.35, 0.35)], 0.0, 0.006)
    on_face(sol["Accents"], [(-0.52, 0.245), (0.52, 0.245), (0.49, 0.262), (-0.49, 0.262)], 0.0, 0.030,
            mirror=False)


def build_side_details(sol, shl):
    """Mirrors on the doors, door cut lines, B-pillar black-out."""
    xm = 2.20
    zs = shoulder_z(xm)
    y0, z0 = y_of(xm + 0.02), zs + 0.085
    housing = [(y0 - 0.10, z0 - 0.035), (y0 + 0.06, z0 - 0.05), (y0 + 0.10, z0 - 0.005), (y0 + 0.08, z0 + 0.045),
               (y0 - 0.05, z0 + 0.055), (y0 - 0.115, z0 + 0.01)]
    sail = [(y0 - 0.13, zs + 0.005), (y0 + 0.05, zs + 0.005), (y0 - 0.09, zs + 0.085)]
    for side in (1, -1):
        base = body_lat_at(xm, zs + 0.02)
        lo, hi = sorted((side * (base - 0.03), side * (base + 0.04)))
        prism(sol["Mirrors"], sail, "X", lo, hi)  # door sail, sits on the window corner
        lo, hi = sorted((side * (base + 0.02), side * (base + 0.21)))
        prism(sol["Mirrors"], housing, "X", lo, hi)  # teardrop housing
    for side in (1, -1):
        for xc, zlo in ((2.02, None), (3.00, None), (3.62, 0.60)):
            lo = (lambda x: bottom_z(x) + 0.07) if zlo is None else (lambda x, z=zlo: z)
            side_strip(shl["Trim"], [xc - 0.003, xc + 0.003], lo, lambda x: shoulder_z(x) - 0.01, side, d=0.0015)
    band(shl["Trim"], 2.97, 3.05, SIDE_R, d=0.003)
    band(shl["Trim"], 2.97, 3.05, SIDE_L, d=0.003)


def build_interior(bm):
    for side in (1, -1):
        box(bm, (0.50, 0.55, 0.50), (side * 0.37, y_of(2.62), 0.55))  # front seats
    box(bm, (1.30, 0.50, 0.45), (0.0, y_of(3.50), 0.52))  # rear bench
    box(bm, (1.40, 0.35, 0.12), (0.0, y_of(2.15), 0.85))  # dash, under the windscreen


def report(objs):
    tris = 0
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for o in objs:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        for v in o.data.vertices:
            for i in range(3):
                lo[i] = min(lo[i], v.co[i])
                hi[i] = max(hi[i], v.co[i])

    def roblox(p):  # locked conversion: (X, Y, Z) -> (-4X, 4Z, 4Y)
        return [round(-STUDS * p[0], 3), round(STUDS * p[2], 3), round(STUDS * p[1], 3)]

    return {
        "status": "NOT FOR IMPORT (awaiting visual and integration approval)",
        "triangles_lod0": tris,
        "lod0_budget": 60000,
        "bounds_m": {"min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi]},
        "size_studs_xyz": [round(STUDS * (hi[i] - lo[i]), 3) for i in range(3)],
        "target_studs": {"length": 19.771, "width": 7.640, "height": 5.730, "wheelbase": 11.481,
                         "track_f": 6.502, "track_r": 6.563, "tyre_dia": 2.746, "tyre_w": 1.020},
        "wheel_centres_roblox_studs": {k: roblox(v) for k, v in wheel_centres().items()},
        "parts": sorted(o.name for o in objs),
    }


PART_MATS = {
    "Headlights": LAMP, "Taillights": TAIL, "Trim": TRIM, "Chrome": CHROME, "Spoiler": TRIM,
    "GrilleMesh": TRIM, "Accents": TRIM, "Mirrors": PAINT,
}


def main():
    clear()
    body = link("Body", build_body(), PAINT)
    cut_arches(body)
    shade_smooth(body)
    link("Glass", build_glass(), GLASS, recalc=False, smooth=True)

    tyres, rims, discs, cals = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    for c in wheel_centres().values():
        s = 1 if c[0] > 0 else -1
        add_tyre(tyres, c)
        add_rim_solids(rims, c, s)
        add_brake(discs, cals, c, s)
    bmesh.ops.recalc_face_normals(rims, faces=rims.faces[:])
    for c in wheel_centres().values():
        add_rim_shells(rims, c, 1 if c[0] > 0 else -1)
    link("Wheels", tyres, TYRE, smooth=True)
    link("Rims", rims, SHARK, recalc=False)
    link("Brakes", discs, CHROME)
    link("Calipers", cals, RED)

    sol = {name: bmesh.new() for name in PART_MATS}
    shl = {name: bmesh.new() for name in PART_MATS}
    build_rear(sol, shl)
    build_front(sol, shl)
    build_side_details(sol, shl)
    add_arch_liners(shl["Trim"])
    for name, material in PART_MATS.items():
        have_sol, have_shl = len(sol[name].faces) > 0, len(shl[name].faces) > 0
        a = link(name, sol[name], material) if have_sol else None
        b = link(name + "_shell", shl[name], material, recalc=False) if have_shl else None
        if a and b:
            join(a, [b])
        elif b:
            b.name = name
    it = bmesh.new()
    build_interior(it)
    link("Interior", it, INTERIOR)

    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    out = os.path.join(HERE, "previews")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "TLSv3_report.json"), "w", encoding="utf-8") as fh:
        json.dump(report(objs), fh, indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "TLS_v3.blend"))


main()
