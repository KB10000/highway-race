"""Car kit (Abdur, 2026-12-10): the generic half of the TLS v3 build, reusable for every car.

A car script fills a SPEC dict (real dimensions in metres, sculpted side profile, plan, belt, glass
ranges, wheel style) and writes its own front / rear fascia builders with the helpers here.
Lessons baked in (memory/car-modelling-lessons.md):
  * hand-sculpted side profile, Catmull-Rom smoothed (never the auto trace)
  * sections = lower body + shoulder crease + greenhouse with tumblehome, blended into a creased
    hood / deck where there is no cabin; fast nose-corner taper in plan
  * details placed from the body surface (body_lat_at, top_surface_z), never fixed boxes
  * closed solids get recalculated normals; open shells are wound outward by construction
  * smooth shading with sharp-by-angle; clay renders are the gate; LODs only after approval
Blender: 1 unit = 1 m, nose -Y, Z up, origin on the ground midway between the axles.
Game: 4 studs per metre, real size; part names follow the CarBuilder contract.

Use (from a car script):
    kit = {"__name__": "carkit", "__file__": KIT}; exec(compile(open(KIT).read(), KIT, "exec"), kit)
    kit["configure"](SPEC); kit["run"](build_front, build_rear, build_extra)
"""

import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix

STUDS = 4.0
DEFAULTS = {
    "SILL": 0.17, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.13, "NOSE_K": 0.62, "NOSE_RUN": 1.0,
    "TAIL_ROUND": 0.15, "HOOD_DROP": 0.05, "TUMBLE_BASE": 0.90, "TUMBLE_RAIL": 0.70,
    "N_ST": 96, "PAINT_RGB": (0.86, 0.87, 0.89), "RIM_RGB": (0.20, 0.21, 0.23), "CALIPER_RGB": (0.78, 0.05, 0.05),
    "RIM_SPOKES": 5, "RIM_PAIR": (-0.13, 0.13), "MIRROR_X": None, "DOOR_LINES": (), "SIDE_GLASS": (),
    "BPILLAR": None, "ACCENT_IS_RED": False,
    # v2 (2026-12-10): rounded ends instead of a flat front / rear wall. Over the first NOSE_R metres
    # the section grows from NOSE_CAPW x NOSE_CAPH of its size (about a centre NOSE_ZC up the face)
    # along a quarter circle; same at the tail. 0 = off (the v1 flat end).
    "NOSE_R": 0.0, "NOSE_CAPW": 0.86, "NOSE_CAPH": 0.80, "NOSE_ZC": 0.42,
    "TAIL_R": 0.0, "TAIL_CAPW": 0.90, "TAIL_CAPH": 0.82, "TAIL_ZC": 0.50,
    # v2 per-car section: WAIST = height of the widest point (0 sill .. 1 shoulder); ROCKER / FLOOR =
    # how far the lower body tucks in; SHOULDER_IN = shoulder edge width (lower = rounder, more
    # tumblehome); FENDER = extra width over each axle (haunches / flares), FENDER_RUN its half
    # length; SCOOP = concave lower door (character line), SCOOP_X = where it is deepest.
    "WAIST": 0.55, "ROCKER": 0.93, "FLOOR": 0.78, "SHOULDER_IN": 0.945,
    "FENDER": 0.0, "FENDER_RUN": 0.50, "SCOOP": 0.0, "SCOOP_X": None,
    # v3 (2026-12-10): wheel style "split" (spoke pairs, RIM_PAIR), "spoke", "y" (each spoke forks
    # near the rim) or "mesh" (spokes + inner ring + cross spokes); RIM_DISH = how far the hub sits
    # behind the rim lip (concave wheel face). MIRROR_STYLE "pod" = rounded teardrop on a stalk.
    "RIM_STYLE": "split", "RIM_DISH": 0.035, "RIM_FORK": 0.16, "MIRROR_STYLE": "pod",
    # v4 (2026-12-10): door handles ("body" colour, "chrome", or None), placed ahead of each door
    # line unless HANDLES lists their x; CHAR_LINE = a sharp horizontal crease along the door at
    # this fraction between waist and shoulder (0 = off); LHD = driver on the car's left.
    "HANDLE_STYLE": "body", "HANDLES": None, "CHAR_LINE": 0.0, "LHD": True,
    # v5 hard-surface (2026-12-10): HARD = section control indices that are real creases (split
    # spline + sharp edges along the car). Indices: 1 floor edge, 2 rocker, 3 lower door, 4 waist,
    # 5 character line, 6 under-shoulder, 7 shoulder / fender top, 8 hood edge or glass base,
    # 9 hood crease or roof rail, 10 inner hood. SECTION_FN(x, pts) -> pts lets a car sculpt its
    # own section (power domes, flat flanks, boxy arches). SMOOTH_ANGLE = auto-sharp angle.
    "HARD": (), "SECTION_FN": None, "SMOOTH_ANGLE": 30.0, "DLO_STYLE": "black", "ANTENNA": True, "FUEL_DOOR": True, "LUG_NUTS": 5, "COWL_WIDE": 1.0, "COWL_RUN": 0.55, "ROOF_BLACK": False, "MIRROR_BLACK": False, "MIRROR_CHROME": False,
    "HOOD_LINES": True, "HOOD_X0": 0.32, "HOOD_LAT": 0.74, "HOOD_CREASES": (), "CREASE_W": 0.06, "OPEN_WINDOWS": True, "FRONT_SEAM": True,
    "REAR_SEAM": True, "MARKERS": True, "SKIRT": None,
    # v16.2 (2026-12-13, EXOTIC): REAR_SEATS False = two-seat cabin; TYRE_W_REAR = wider rear tyres
    # (staggered set, rear wheel centres keep TYRE_R); None = same as the front.
    "REAR_SEATS": True, "TYRE_W_REAR": None,
}


def configure(spec):
    g = globals()
    g.update(DEFAULTS)
    g.update(spec)
    g["X_FRONT"] = FRONT_OH  # noqa: F821  (set by the spec)
    g["X_REAR"] = FRONT_OH + WB  # noqa: F821
    g["X_MID"] = (g["X_FRONT"] + g["X_REAR"]) / 2
    g["WHEEL_Z"] = TYRE_R  # noqa: F821
    st = {round(L * i / (N_ST - 1), 5) for i in range(N_ST)}  # noqa: F821
    if NOSE_R > 0:  # noqa: F821  extra stations round the nose so the roll-off is smooth
        st |= {round(NOSE_R * (1 - math.cos(math.pi / 2 * i / 12)), 5) for i in range(13)}  # noqa: F821
    if TAIL_R > 0:  # noqa: F821
        st |= {round(L - TAIL_R * (1 - math.cos(math.pi / 2 * i / 12)), 5) for i in range(13)}  # noqa: F821
    g["STATIONS"] = sorted(st)
    _END_CACHE.clear()
    _make_materials()


def y_of(x):
    """Metres from the nose -> Blender Y (nose toward -Y, origin at the axle midpoint)."""
    return x - X_MID


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def linspace(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


# ---- materials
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


def _make_materials():
    g = globals()
    g["PAINT"] = mat("Paint", PAINT_RGB, 0.2, 0.25)  # noqa: F821
    g["GLASS"] = mat("Glass", (0.06, 0.08, 0.10), 0.1, 0.05)
    g["GLASS"].diffuse_color = (0.06, 0.08, 0.10, 0.45 if OPEN_WINDOWS else 1.0)  # noqa: F821  v15 see-through
    g["TRIM"] = mat("Trim", (0.025, 0.025, 0.03), 0.0, 0.4)
    g["CHROME"] = mat("Chrome", (0.72, 0.73, 0.76), 1.0, 0.15)
    g["RED"] = mat("Red", CALIPER_RGB, 0.0, 0.4)  # noqa: F821
    g["ACCENT_RED"] = mat("AccentRed", (0.80, 0.04, 0.05), 0.0, 0.35)
    g["RIM"] = mat("RimFinish", RIM_RGB, 0.6, 0.35)  # noqa: F821
    g["TYRE"] = mat("Tyre", (0.035, 0.035, 0.04), 0.0, 0.9)
    g["LAMP"] = mat("Lamp", (0.88, 0.92, 0.97), 0.0, 0.1)
    g["TAIL"] = mat("Tail", (0.62, 0.03, 0.04), 0.0, 0.15)
    g["INTERIOR"] = mat("Interior", (0.07, 0.07, 0.08), 0.0, 0.8)
    g["INT_TRIM"] = mat("InteriorTrim", (0.42, 0.43, 0.46), 0.8, 0.35)
    g["SCREEN"] = mat("Screens", (0.01, 0.012, 0.016), 0.0, 0.05)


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
    loose = [v for v in bm.verts if not v.link_faces]  # v14: no stray verts in shipped meshes
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges[:])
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


# ---- body shape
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
    return catmull(SIDE_TOP, x)  # noqa: F821


def bottom_z(x):
    return SILL + NOSE_LIFT * smoothstep((0.40 - x) / 0.35) + TAIL_LIFT * smoothstep((x - (L - 0.45)) / 0.40)  # noqa: F821


def half_width(x):
    if x < NOSE_RUN:  # noqa: F821
        k = NOSE_K + (1.0 - NOSE_K) * (1 - (1 - x / NOSE_RUN) ** 5)  # noqa: F821
    else:
        k = catmull(PLAN_REAR, x)  # noqa: F821
    t = max(0.0, (x - (L - TAIL_ROUND)) / TAIL_ROUND)  # noqa: F821
    k *= 1.0 - 0.08 * t * t
    return 0.5 * W * k / (1.0 + FENDER)  # noqa: F821  W is the overall width, flares included


def belt_z(x):
    z0, rise, x0, run = BELT  # noqa: F821
    return z0 + rise * smoothstep((x - x0) / run)


def shoulder_z(x):
    return min(belt_z(x), top_z(x) - HOOD_DROP)  # noqa: F821


def greenhouse(x):
    return smoothstep((top_z(x) - shoulder_z(x) - 0.06) / 0.22)


N_CTRL = 12
I_SHOULDER, I_BASE, I_RAIL = 7, 8, 9
SUB = 3
GH_SUB = 6  # v15: rows from belt to roof rail, so the side window openings are a fine fit
TOP_SUB = 5  # v14: dense across the hood/roof so creases are real panel relief, not strips
JB = I_BASE * SUB
JR = JB + GH_SUB * (I_RAIL - I_BASE)
M = JR + (N_CTRL - 1 - I_RAIL) * TOP_SUB + 1
K = 2 * M - 2


def _bump(x, xc, run):
    return math.exp(-(((x - xc) / run) ** 2))


def fender(x):
    """Extra lower-body width over the axles (0 between them)."""
    if not FENDER:  # noqa: F821
        return 0.0
    # flat-topped over the tyre (so the arch has a real lip), falling off over ~0.6 * FENDER_RUN
    full, fall = TYRE_R + 0.06, 0.8 * FENDER_RUN  # noqa: F821
    d = min(abs(x - X_FRONT), abs(x - X_REAR))  # noqa: F821
    return FENDER * smoothstep((full + fall - d) / fall)  # noqa: F821


def scoop(x):
    """Depth of the concave lower-door character line at x (fraction of half width)."""
    if not SCOOP:  # noqa: F821
        return 0.0
    xc = SCOOP_X if SCOOP_X is not None else X_MID  # noqa: F821
    run = 0.42 * (X_REAR - X_FRONT)  # noqa: F821
    return SCOOP * _bump(x, xc, run)  # noqa: F821


def end_scale(x):
    """(width factor, height factor, centre z fraction) of the rounded nose / tail at x."""
    if NOSE_R > 0 and x < NOSE_R:  # noqa: F821
        s = math.sqrt(max(0.0, 1 - (1 - x / NOSE_R) ** 2))  # noqa: F821
        return NOSE_CAPW + (1 - NOSE_CAPW) * s, NOSE_CAPH + (1 - NOSE_CAPH) * s, NOSE_ZC  # noqa: F821
    if TAIL_R > 0 and x > L - TAIL_R:  # noqa: F821
        s = math.sqrt(max(0.0, 1 - (1 - (L - x) / TAIL_R) ** 2))  # noqa: F821
        return TAIL_CAPW + (1 - TAIL_CAPW) * s, TAIL_CAPH + (1 - TAIL_CAPH) * s, TAIL_ZC  # noqa: F821
    return 1.0, 1.0, 0.5


def control_half(x):
    hw, zb, zt, zs, g = half_width(x), bottom_z(x), top_z(x), shoulder_z(x), greenhouse(x)
    zw = zb + WAIST * (zs - zb)  # noqa: F821
    fl = 1.0 + fender(x)  # flares push the lower body out, the shoulder stays put
    sc = scoop(x)
    pts = [
        (0.0, zb), (FLOOR * hw * fl, zb), (ROCKER * hw * fl, zb + 0.05),  # noqa: F821
        ((0.985 - sc) * hw * fl, zb + 0.40 * (zw - zb)), (hw * fl, zw),
        ((1.014 if CHAR_LINE else 0.99) * hw * (1 + 0.5 * (fl - 1)),  # noqa: F821
         zw + (CHAR_LINE or 0.55) * (zs - zw)),  # noqa: F821
        ((SHOULDER_IN + 0.023) * hw, zs - 0.012), (SHOULDER_IN * hw, zs),  # noqa: F821
    ]
    # v7: the hood crown widens toward the cowl so the A-pillar base sits at the real cowl width
    # (before, the windscreen pinched in at its base like a vase)
    a = COWL_WIDE * smoothstep((x - (WINDSCREEN[0] - COWL_RUN)) / COWL_RUN) * (1 - smoothstep((x - REAR_GLASS[0]) / 0.4)) if COWL_WIDE else 0.0  # noqa: F821
    hood = [(0.80 * hw, zs + (0.30 + 0.25 * a) * (zt - zs)), ((0.52 + (TUMBLE_RAIL - 0.52) * a) * hw, zs + 0.90 * (zt - zs)),  # noqa: F821
            (0.28 * hw, zs + 0.97 * (zt - zs)), (0.0, zt)]
    cabin = [(TUMBLE_BASE * hw, zs + 0.03), (TUMBLE_RAIL * hw, zt - 0.06), (0.38 * hw, zt - 0.012), (0.0, zt)]  # noqa: F821
    for (hx, hz), (cx, cz) in zip(hood, cabin):
        pts.append((hx + (cx - hx) * g, hz + (cz - hz) * g))
    sw, sh, zcf = end_scale(x)
    if sw != 1.0 or sh != 1.0:
        zc = zb + zcf * (zt - zb)
        pts = [(px * sw, zc + (pz - zc) * sh) for px, pz in pts]
    return pts


def _cr(p0, p1, p2, p3, t):
    return tuple(
        0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t**3)
        for a, b, c, d in zip(p0, p1, p2, p3)
    )


def _section(x):
    c = control_half(x)
    if SECTION_FN:  # noqa: F821  per-car sculpting of the section (hood domes, flat sides, ...)
        c = SECTION_FN(x, c)  # noqa: F821
    return c


def dense_half(x):
    """Catmull-Rom through the section's control points, except at HARD points: there the curve
    is split (one-sided tangents), so the corner stays a real crease instead of being rounded."""
    c = _section(x)
    ext = [(-c[1][0], c[1][1])] + c + [(-c[-2][0], c[-2][1])]
    hard = HARD  # noqa: F821
    out = []
    for i in range(len(c) - 1):
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        if i in hard:  # start of this span is a crease: aim straight at the next point
            p0 = (2 * p1[0] - p2[0], 2 * p1[1] - p2[1])
        if i + 1 in hard:
            p3 = (2 * p2[0] - p1[0], 2 * p2[1] - p1[1])
        n = TOP_SUB if i >= I_RAIL else GH_SUB if i >= I_BASE else SUB
        for s in range(n):
            px, pz = _cr(p0, p1, p2, p3, s / n)
            out.append((max(0.0, px) if out else 0.0, pz))
    out.append(c[-1])
    if HOOD_CREASES:  # noqa: F821
        j0 = JR
        out[j0:] = [(px, pz + crease_relief(x, px)) for px, pz in out[j0:]]
    return out


def crease_relief(x, lat):
    """v14 hood crease as a local displacement of the panel itself: tent profile
    dz = h * max(0, 1 - |d| / w) ** q around the crease curve, faded in and out along the hood."""
    x0, x1 = HOOD_X0 + 0.04, WINDSCREEN[0] - 0.04  # noqa: F821
    if not x0 < x < x1:
        return 0.0
    f = smoothstep((x - x0) / 0.18) * smoothstep((x1 - x) / 0.25)
    t = (x - x0) / (x1 - x0)
    hw = half_width(x)
    dz = 0.0
    for a, b, h in HOOD_CREASES:  # noqa: F821
        d = abs(lat) - (a + (b - a) * t) * hw
        dz = max(dz, h * f * max(0.0, 1 - abs(d) / CREASE_W) ** 1.4)  # noqa: F821
    return dz


def ring(x):
    h = dense_half(x)
    return h + [(-px, pz) for px, pz in reversed(h[1:-1])]


def body_lat_at(x, z):
    h = dense_half(x)
    best = 0.0
    for (x0, z0), (x1, z1) in zip(h, h[1:]):
        if (z0 - z) * (z1 - z) <= 0 and z0 != z1:
            best = max(best, x0 + (x1 - x0) * (z - z0) / (z1 - z0))
    return best


def top_surface_z(x, lat):
    h = dense_half(x)[I_SHOULDER * SUB :]
    lat = abs(lat)
    for (x0, z0), (x1, z1) in zip(h, h[1:]):
        if (x0 - lat) * (x1 - lat) <= 0 and x0 != x1:
            return z0 + (z1 - z0) * (lat - x0) / (x1 - x0)
    return top_z(x)


def build_body():
    bm = bmesh.new()
    rings = [[bm.verts.new((px, y_of(x), pz)) for px, pz in ring(x)] for x in STATIONS]  # noqa: F821
    win = bm.faces.layers.int.new("win")
    for (xa, a), (xb, b) in zip(zip(STATIONS, rings), zip(STATIONS[1:], rings[1:])):  # noqa: F821
        for j in range(K):
            jn = (j + 1) % K
            f = bm.faces.new((a[j], a[jn], b[jn], b[j]))
            if jn and in_window(xa, xb, j, j + 1):
                f[win] = 1
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    _CHAR_PTS.clear()
    # remember the crease verts; marked sharp after the arch booleans. HARD creases run the whole
    # length; the soft CHAR_LINE ridge only along the doors.
    marks = {i: (0.0, L) for i in HARD}  # noqa: F821
    if CHAR_LINE and 5 not in marks:  # noqa: F821
        marks[5] = (NOSE_R + 0.35, L - TAIL_R - 0.30)  # noqa: F821
    for i, (x_lo, x_hi) in marks.items():
        jc = i * SUB
        for x, r in zip(STATIONS, rings):  # noqa: F821
            if x_lo <= x <= x_hi and 0 < jc < K // 2 + 1:
                for j in {jc, (K - jc) % K}:
                    _CHAR_PTS.add(tuple(round(c, 4) for c in r[j].co))
    return bm


_CHAR_PTS = set()


def mark_char_line(ob):
    if not _CHAR_PTS:
        return
    me = ob.data
    on = [tuple(round(c, 4) for c in v.co) in _CHAR_PTS for v in me.vertices]
    attr = me.attributes.get("sharp_edge") or me.attributes.new("sharp_edge", "BOOLEAN", "EDGE")
    for e in me.edges:
        a, b = e.vertices
        if on[a] and on[b]:
            attr.data[e.index].value = True
    me.update()


def band(bm, x0, x1, js, d=0.004, hole=False):
    rows, xs = [], []
    for x in STATIONS:  # noqa: F821
        if x0 <= x <= x1:
            xs.append(x)
            r = ring(x)
            zc = 0.5 * (bottom_z(x) + top_z(x))
            row = []
            for j in js:  # j may be fractional: interpolate along the section
                j0 = int(math.floor(j)) % len(r)
                f = j - math.floor(j)
                (ax, az), (bx, bz) = r[j0], r[(j0 + 1) % len(r)]
                px, pz = ax + (bx - ax) * f, az + (bz - az) * f
                n = math.hypot(px, pz - zc) or 1.0
                row.append(bm.verts.new((px + px / n * d, y_of(x), pz + (pz - zc) / n * d)))
            rows.append(row)
    for (xa, a), (xb, b) in zip(zip(xs, rows), zip(xs[1:], rows[1:])):
        for j in range(len(js) - 1):
            if hole and in_window(xa, xb, js[j], js[j + 1], mj=0.6):
                continue  # v15: the black surround becomes a frame round the open window
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))


# v5: the side glass fills the opening from just above the belt to just under the roof rail (v1-v4
# used only the middle third of it: slit windows on every car); the windscreen likewise.
SIDE_R = linspace(JB + 0.10 * SUB, JR - 0.06 * SUB, 7)
SIDE_L = sorted(K - j for j in SIDE_R)
TOP_SPAN = linspace(JR + 0.12 * SUB, K - JR - 0.12 * SUB, 2 * (K // 2 - JR) + 1)
DLO_R = linspace(JB - 0.05 * SUB, JR, 8)  # black surround, a little bigger than the glass
DLO_L = sorted(K - j for j in DLO_R)
FRAME_SPAN = linspace(JR + 0.04 * SUB, K - JR - 0.04 * SUB, 2 * (K // 2 - JR) + 3)


# ---- v15 open windows: body, black surround and cabin lining are cut where the glass is
def _windows():
    w = [(WINDSCREEN[0], WINDSCREEN[1], TOP_SPAN[0], TOP_SPAN[-1]),  # noqa: F821
         (REAR_GLASS[0], REAR_GLASS[1], TOP_SPAN[0], TOP_SPAN[-1])]  # noqa: F821
    for x0, x1 in SIDE_GLASS:  # noqa: F821
        w += [(x0, x1, SIDE_R[0], SIDE_R[-1]), (x0, x1, SIDE_L[0], SIDE_L[-1])]
    return w


def in_window(xa, xb, ja, jb, m=0.012, mj=0.25):
    """True when the patch x in [xa, xb], ring index in [ja, jb] lies inside a glass opening
    (shrunk by m metres along the car and mj ring steps across it)."""
    if not OPEN_WINDOWS:  # noqa: F821
        return False
    for x0, x1, j0, j1 in _windows():
        if x0 + m <= xa and xb <= x1 - m and j0 + mj <= ja and jb <= j1 - mj:
            return True
    return False


def open_windows(ob):
    """Delete the body faces flagged in build_body (after the arch booleans, which keep the flag)."""
    me = ob.data
    if me.attributes.get("win") is None:
        return
    bm = bmesh.new()
    bm.from_mesh(me)
    lay = bm.faces.layers.int.get("win")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay]], context="FACES")
    bm.faces.layers.int.remove(lay)
    bm.to_mesh(me)
    bm.free()
    me.update()


def build_lining(bm, inset=0.025, step=2):
    """Dark inner skin of the cabin, normals inward, with the same window openings: without it the
    single-sided body is invisible from inside (back faces are culled) and you see straight through."""
    xa, xb = WINDSCREEN[0] - 0.12, REAR_GLASS[1] + 0.12  # noqa: F821
    xs = [x for x in STATIONS if xa <= x <= xb][::step]  # noqa: F821
    js = list(range(0, K, step))
    rows = []
    for x in xs:
        r, zc = ring(x), 0.5 * (bottom_z(x) + top_z(x))
        row = []
        for j in js:
            px, pz = r[j]
            n = math.hypot(px, pz - zc) or 1.0
            row.append(bm.verts.new((px - px / n * inset, y_of(x), pz - (pz - zc) / n * inset)))
        rows.append(row)
    nj = len(js)
    for (x0, a), (x1, b) in zip(zip(xs, rows), zip(xs[1:], rows[1:])):
        for i, j in enumerate(js):
            if in_window(x0, x1, j, j + step, m=-0.05, mj=-0.9):  # a row looser: coarse grid
                continue
            i2 = (i + 1) % nj
            bm.faces.new((a[i], b[i], b[i2], a[i2]))
    for row, x, sign in ((rows[0], xs[0], 1), (rows[-1], xs[-1], -1)):  # firewall and rear bulkhead
        zc = 0.5 * (bottom_z(x) + top_z(x))
        c = bm.verts.new((0.0, y_of(x), zc))
        for i in range(nj):
            tri = (c, row[i], row[(i + 1) % nj])
            bm.faces.new(tri if sign > 0 else tuple(reversed(tri)))


def build_glass():
    bm = bmesh.new()
    band(bm, *WINDSCREEN, TOP_SPAN, d=0.005)  # noqa: F821
    band(bm, *REAR_GLASS, TOP_SPAN, d=0.005)  # noqa: F821
    for x0, x1 in SIDE_GLASS:  # noqa: F821
        band(bm, x0, x1, SIDE_R, d=0.005)
        band(bm, x0, x1, SIDE_L, d=0.005)
    return bm


def bm_v(bm, co):
    return bm.verts.new(co)


def build_details(sol, shl):
    """v5 small parts every real car has: wipers parked on the cowl, a shark-fin antenna at the back
    of the roof, a high-mounted brake light, and a fuel door over the right rear wheel."""
    if ROOF_BLACK:  # noqa: F821  v7 contrast roof: gloss-black skin from the windscreen header to the rear glass
        xa, xb = WINDSCREEN[1] - 0.02, REAR_GLASS[0] + 0.02  # noqa: F821
        rows = []
        for x in linspace(xa, xb, 16):
            r = dense_half(x)[JR][0] * 0.98
            rows.append([bm_v(shl["Trim"], (lt, y_of(x), top_surface_z(x, lt) + 0.004)) for lt in linspace(-r, r, 13)])
        for a, b in zip(rows, rows[1:]):
            for j in range(12):
                shl["Trim"].faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    y = y_of
    xw = WINDSCREEN[0] + 0.035  # noqa: F821
    for lat0, lat1 in ((-0.64, -0.03), (0.02, 0.60)):
        zc = top_surface_z(xw, 0.5 * (lat0 + lat1)) + 0.010
        prism(sol["Trim"], [(y(xw) - 0.012, zc - 0.008), (y(xw) + 0.012, zc - 0.008), (y(xw) + 0.008, zc + 0.008),
                            (y(xw) - 0.010, zc + 0.006)], "X", lat0, lat1)
        # arm, angled back from the pivot at the outer end
        piv = lat0 if lat0 < -0.3 else lat1
        prism(sol["Trim"], [(y(xw) - 0.004, zc - 0.006), (y(xw + 0.05), zc - 0.006), (y(xw + 0.05), zc + 0.010),
                            (y(xw) - 0.004, zc + 0.008)], "X", *sorted((piv, piv - 0.06 * (1 if piv > 0 else -1))))
    if ANTENNA:  # noqa: F821
        xa = REAR_GLASS[0] - 0.16  # noqa: F821
        zr = top_surface_z(xa, 0.0) - 0.004
        prism(sol["Trim"], [(y(xa - 0.08), zr), (y(xa + 0.08), zr), (y(xa + 0.07), zr + 0.012), (y(xa - 0.035), zr + 0.062),
                            (y(xa - 0.06), zr + 0.058)], "X", -0.022, 0.022)
    xb = REAR_GLASS[0] + 0.015  # noqa: F821
    top_patch(shl["Taillights"], xb, xb + 0.030, -0.16, 0.16, d=0.008, nx=2, nl=4)
    if FUEL_DOOR:  # noqa: F821
        xf = X_REAR + 0.02  # noqa: F821
        zf = shoulder_z(xf) - 0.13
        side_pad(sol["Trim"], xf - 0.085, xf + 0.085, zf - 0.075, zf + 0.075, -1, out=0.0015, nx=6, nz=6, round_ends=False)
        side_pad(sol["Mirrors"], xf - 0.080, xf + 0.080, zf - 0.070, zf + 0.070, -1, out=0.0035, nx=6, nz=6,
                 round_ends=False)


def build_window_trim(bm, bm_frame=None):
    """Black (or chrome, DLO_STYLE) surround round every window: what makes glass read as a
    window instead of a dark decal."""
    for x0, x1 in SIDE_GLASS:  # noqa: F821
        band(bm, x0 - 0.012, x1 + 0.03, DLO_R, d=0.0028, hole=True)
        band(bm, x0 - 0.012, x1 + 0.03, DLO_L, d=0.0028, hole=True)
    xs = [g for pair in SIDE_GLASS for g in pair]  # noqa: F821
    bm_frame = bm_frame or bm
    band(bm_frame, WINDSCREEN[0] - 0.035, WINDSCREEN[1] + 0.005, FRAME_SPAN, d=0.0028, hole=True)  # noqa: F821
    band(bm_frame, REAR_GLASS[0] - 0.03, REAR_GLASS[1] + 0.035, FRAME_SPAN, d=0.0028, hole=True)  # noqa: F821
    return xs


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
    """Closed extrusion. axis 'Y': poly in (x, z), y a0..a1. 'X': poly in (y, z), x a0..a1."""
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
        "FL": (-TRACK_F / 2, y_of(X_FRONT), WHEEL_Z),  # noqa: F821
        "FR": (TRACK_F / 2, y_of(X_FRONT), WHEEL_Z),  # noqa: F821
        "RL": (-TRACK_R / 2, y_of(X_REAR), WHEEL_Z),  # noqa: F821
        "RR": (TRACK_R / 2, y_of(X_REAR), WHEEL_Z),  # noqa: F821
    }


def tyre_w(cy):
    """v16.2: tyre width for the axle at Blender y cy (rear is +y)."""
    return TYRE_W_REAR if (TYRE_W_REAR and cy > 0) else TYRE_W  # noqa: F821


def add_tyre(bm, c):
    cx, cy, cz = c
    w = tyre_w(cy) / 2
    side = TYRE_R - RIM_R  # noqa: F821
    prof = [(RIM_R + 0.003, -w + 0.005), (TYRE_R - 0.55 * side, -w), (TYRE_R - 0.015, -w + 0.008),  # noqa: F821
            (TYRE_R, -w + 0.035), (TYRE_R, w - 0.035), (TYRE_R - 0.015, w - 0.008),  # noqa: F821
            (TYRE_R - 0.55 * side, w), (RIM_R + 0.003, w - 0.005)]  # noqa: F821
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


def rim_face(c, s):
    return c[0] + s * (tyre_w(c[1]) / 2 - 0.035)


def _blade(bm, s, face, cy, cz, seg, thick=0.026):
    """One spoke piece: seg = ((r_a, ang_a, w_a), (r_b, ang_b, w_b)) from inner to outer. The face
    of the blade dishes: it sits RIM_DISH behind the lip at the hub, flush at the rim."""
    rmax = RIM_R  # noqa: F821
    front, back = [], []
    for (r, a, w), sgn in ((seg[0], -1), (seg[1], -1), (seg[1], 1), (seg[0], 1)):
        ca, sa = math.cos(a), math.sin(a)
        y, z = cy + r * ca - sgn * w * sa, cz + r * sa + sgn * w * ca
        dish = RIM_DISH * (1 - min(1.0, r / rmax)) ** 0.8  # noqa: F821
        x = face - s * dish
        front.append(bm.verts.new((x, y, z)))
        back.append(bm.verts.new((x - s * thick, y, z)))
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((front[i], back[i], back[j], front[j]))


def add_rim_solids(bm, c, s):
    cx, cy, cz = c
    face = rim_face(c, s)
    r0, r1 = 0.070, RIM_R - 0.016  # noqa: F821
    style = RIM_STYLE  # noqa: F821
    n = RIM_SPOKES  # noqa: F821
    for i in range(n):
        base = 2 * math.pi * i / n + math.pi / 2
        if style == "split":
            for off in RIM_PAIR:  # noqa: F821
                _blade(bm, s, face, cy, cz, ((r0, base + off * 0.45, 0.015), (r1, base + off, 0.011)))  # v7 slimmer: pairs read as two spokes
        elif style == "spoke":
            w = 0.034 if n <= 6 else 0.022
            _blade(bm, s, face, cy, cz, ((r0, base, w), (r1, base, w * 0.70)))
        elif style == "y":
            rm = r0 + 0.48 * (r1 - r0)
            _blade(bm, s, face, cy, cz, ((r0, base, 0.026), (rm, base, 0.022)))
            for f in (-RIM_FORK, RIM_FORK):  # noqa: F821
                _blade(bm, s, face, cy, cz, ((rm - 0.01, base + f * 0.15, 0.016), (r1, base + f, 0.013)))
        elif style == "mesh":
            rm = r0 + 0.50 * (r1 - r0)
            _blade(bm, s, face, cy, cz, ((r0, base, 0.020), (r1, base, 0.014)))
            half = math.pi / n
            for f in (-1, 1):  # cross spokes from the ring out to the rim, meeting between main spokes
                _blade(bm, s, face, cy, cz, ((rm, base + f * 0.05, 0.009), (r1, base + f * half * 0.92, 0.008)))
            a0, a1 = base, base + 2 * half
            for k in range(3):  # inner ring, in short straight pieces
                aa, ab = a0 + (a1 - a0) * k / 3, a0 + (a1 - a0) * (k + 1) / 3
                ca, sa, cb, sb = math.cos(aa), math.sin(aa), math.cos(ab), math.sin(ab)
                rr, rw = rm, 0.010
                v = []
                for (cc, ss), rad in (((ca, sa), rr - rw), ((cb, sb), rr - rw), ((cb, sb), rr + rw), ((ca, sa), rr + rw)):
                    v.append((cy + rad * cc, cz + rad * ss))
                x = face - s * RIM_DISH * (1 - rm / RIM_R) ** 0.8  # noqa: F821
                prism(bm, v, "X", *sorted((x, x - s * 0.02)))
    hub_x = face - s * (RIM_DISH + 0.004)  # noqa: F821
    cylinder(bm, 0.078, 0.040, "X", (hub_x - s * 0.015, cy, cz), segments=24)
    for i in range(LUG_NUTS):  # noqa: F821  lug nuts round the centre cap
        a = 2 * math.pi * i / LUG_NUTS + math.pi / 2  # noqa: F821
        cylinder(bm, 0.0105, 0.016, "X", (hub_x + s * 0.008, cy + 0.052 * math.cos(a), cz + 0.052 * math.sin(a)), segments=8)
    cylinder(bm, 0.030, 0.012, "X", (hub_x + s * 0.010, cy, cz), segments=16)  # centre cap


def add_rim_shells(bm, c, s):
    cx, cy, cz = c
    face = rim_face(c, s)
    seg = 40
    lo, hi = sorted((cx - s * 0.10, face))

    def circle(lat, r):
        return [bm.verts.new((lat, cy + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)))
                for i in range(seg)]

    a_ring, b_ring = circle(lo, RIM_R - 0.004), circle(hi, RIM_R - 0.004)  # noqa: F821
    for i in range(seg):
        n = (i + 1) % seg
        bm.faces.new((a_ring[i], b_ring[i], b_ring[n], a_ring[n]))
    inner, outer = circle(face, RIM_R - 0.022), circle(face, RIM_R + 0.006)  # noqa: F821
    for i in range(seg):
        n = (i + 1) % seg
        quad = (inner[i], outer[i], outer[n], inner[n])
        bm.faces.new(quad if s > 0 else tuple(reversed(quad)))


def add_brake(bm_disc, bm_cal, c, s):
    cx, cy, cz = c
    cylinder(bm_disc, 0.165, 0.028, "X", (cx - s * 0.02, cy, cz), segments=36)
    box(bm_cal, (0.085, 0.11, 0.11), (cx, cy + 0.105, cz + 0.105))


def _cut_once(body_obj, name, cy, cz, radius, segments, solver):
    cut = bmesh.new()
    cylinder(cut, radius, 2.6, "X", (0.0, cy, cz), segments=segments)
    me = bpy.data.meshes.new(f"ArchCut_{name}")
    cut.to_mesh(me)
    cut.free()
    tool = bpy.data.objects.new(me.name, me)
    bpy.context.collection.objects.link(tool)
    bpy.context.view_layer.objects.active = body_obj
    mod = body_obj.modifiers.new(f"Arch{name}", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = tool
    mod.solver = solver
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(tool, do_unlink=True)
    bpy.data.meshes.remove(me)


def cut_arches(body_obj):
    """Boolean the wheel openings. The exact solver occasionally returns an empty or gutted mesh on
    some section shapes; each cut is checked and retried with a nudged cutter, then the float solver."""
    done = set()
    for name, (cx, cy, cz) in wheel_centres().items():
        key = (round(cy, 4), round(cz, 4))
        if key in done:  # the cutter spans both sides: one cut per axle
            continue
        done.add(key)
        for radius, segs, solver in ((TYRE_R + 0.045, 48, "EXACT"), (TYRE_R + 0.048, 47, "EXACT"),  # noqa: F821
                                     (TYRE_R + 0.045, 48, "FLOAT")):  # noqa: F821
            before = body_obj.data.copy()
            n0 = len(before.polygons)
            _cut_once(body_obj, name, cy, cz, radius, segs, solver)
            if len(body_obj.data.polygons) > 0.8 * n0:
                bpy.data.meshes.remove(before)
                break
            print(f"[carkit] arch cut {name} {solver} r={radius:.3f} failed "
                  f"({n0} -> {len(body_obj.data.polygons)} faces), retrying")
            bad = body_obj.data
            body_obj.data = before
            bpy.data.meshes.remove(bad)


def add_arch_liners(bm):
    for name, (cx, cy, cz) in wheel_centres().items():
        s = 1 if cx > 0 else -1
        x_car = X_FRONT if name[0] == "F" else X_REAR  # noqa: F821
        lo, hi = sorted((s * (abs(cx) - 0.22), s * 0.90 * half_width(x_car)))
        r = TYRE_R + 0.040  # noqa: F821
        seg = 28
        angs = [math.radians(-25 + 230 * i / seg) for i in range(seg + 1)]
        a_row = [bm.verts.new((lo, cy + r * math.cos(t), cz + r * math.sin(t))) for t in angs]
        b_row = [bm.verts.new((hi, cy + r * math.cos(t), cz + r * math.sin(t))) for t in angs]
        for i in range(seg):
            bm.faces.new((a_row[i], b_row[i], b_row[i + 1], a_row[i + 1]))
        # inner wall: stops the eye seeing straight through the gap round the tyre to the far side
        wall_x = s * (abs(cx) - 0.20)
        ring_v = [bm.verts.new((wall_x, cy + (r + 0.01) * math.cos(t), cz + (r + 0.01) * math.sin(t)))
                  for t in angs]  # same arc as the liner; the chord closes it inside the tyre outline
        bm.faces.new(ring_v if s > 0 else list(reversed(ring_v)))


# ---- surface-placed helpers
def side_strip(bm, xs, zlo, zhi, side, d=0.004, nz=14):
    """Open strip on the body side, normals outward. xs ascending; zlo/zhi are functions of x.
    Sampled in nz rows up the side so it follows the curved section (v3 and earlier used one
    straight chord, which sank under the paint mid-door and left cavity blotches)."""
    rows = []
    for x in xs:
        lo, hi = zlo(x), zhi(x)
        rows.append([bm.verts.new((side * (body_lat_at(x, z) + d), y_of(x), z)) for z in linspace(lo, hi, nz)])
    for a, b in zip(rows, rows[1:]):
        for j in range(nz - 1):
            quad = (a[j], b[j], b[j + 1], a[j + 1])
            bm.faces.new(quad if side > 0 else tuple(reversed(quad)))


def side_pad(bm, x0, x1, z0, z1, side, out=0.010, nx=8, nz=5, round_ends=True):
    """Closed slab lying on the body side (door handles, badges): outer skin `out` proud of the
    paint, inner skin 5 mm under it, ends rounded in plan. Normals recalculated by link()."""
    xs, zs = linspace(x0, x1, nx), linspace(z0, z1, nz)

    def lift(i, j):  # pinch the ends so the pad reads as a rounded capsule, not a box
        if not round_ends:
            return 1.0
        u, v = 2 * i / (nx - 1) - 1, 2 * j / (nz - 1) - 1
        return max(0.25, math.sqrt(max(0.0, 1 - max(abs(u), abs(v)) ** 6)))

    outer = [[bm.verts.new((side * (body_lat_at(x, z) + out * lift(i, j)), y_of(x), z))
              for j, z in enumerate(zs)] for i, x in enumerate(xs)]
    inner = [[bm.verts.new((side * (body_lat_at(x, z) - 0.005), y_of(x), z)) for z in zs] for x in xs]
    for g in (outer, inner):
        for i in range(nx - 1):
            for j in range(nz - 1):
                bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    ring_idx = ([(i, 0) for i in range(nx)] + [(nx - 1, j) for j in range(1, nz)]
                + [(i, nz - 1) for i in range(nx - 2, -1, -1)] + [(0, j) for j in range(nz - 2, 0, -1)])
    for (i0, j0), (i1, j1) in zip(ring_idx, ring_idx[1:] + ring_idx[:1]):
        bm.faces.new((outer[i0][j0], outer[i1][j1], inner[i1][j1], inner[i0][j0]))


def top_patch(bm, x0, x1, lat0, lat1, d=0.004, nx=8, nl=6):
    """Open patch on the upper surface (hood, roof, deck), normals up."""
    xs, ls = linspace(x0, x1, nx), linspace(lat0, lat1, nl)
    grid = [[bm.verts.new((lt, y_of(x), top_surface_z(x, lt) + d)) for lt in ls] for x in xs]
    for i in range(nx - 1):
        for j in range(nl - 1):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))


_END_CACHE = {}


def end_x(x_station, lat, z):
    """Where the body surface is at (lat, z) seen from the nose (x_station 0) or the tail (L): with
    rounded ends the surface sits behind the end face toward the corners and edges."""
    front = x_station < L / 2  # noqa: F821
    key = (front, round(abs(lat), 4), round(z, 4))
    if key in _END_CACHE:
        return _END_CACHE[key]
    reach = (NOSE_R if front else TAIL_R) + 0.45  # noqa: F821

    def inside(x):
        return abs(lat) <= body_lat_at(x, z) + 1e-4

    a, b = (0.0, reach) if front else (L - reach, L)  # noqa: F821
    end = a if front else b
    if inside(end) or not inside(b if front else a):
        res = end
    else:  # bisect between outside (end side) and inside
        lo, hi = (a, b) if front else (b, a)
        for _ in range(22):
            mid = 0.5 * (lo + hi)
            if inside(mid):
                hi = mid
            else:
                lo = mid
        res = hi
    _END_CACHE[key] = res
    return res


def end_y(x_station, lat, z):
    """Blender Y of the body surface at (lat, z) on the nose (x_station 0) or tail (L)."""
    return y_of(end_x(x_station, lat, z))


def _densify(poly, step=0.03):
    out = []
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        n = max(1, int(math.hypot(x1 - x0, z1 - z0) / step))
        out += [(x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n) for i in range(n)]
    return out


def plate(bm, pts, x_station, back, front_d):
    """Closed prism whose every vertex sits on the end surface: from `back` behind it to `front_d`
    proud of it. pts in (lat, z)."""
    out = -1 if x_station < L / 2 else 1  # noqa: F821
    ys = [end_y(x_station, u, v) for u, v in pts]
    v0 = [bm.verts.new((u, y - out * back, v)) for (u, v), y in zip(pts, ys)]
    v1 = [bm.verts.new((u, y + out * front_d, v)) for (u, v), y in zip(pts, ys)]
    bm.faces.new(v0)
    bm.faces.new(list(reversed(v1)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((v0[i], v0[j], v1[j], v1[i]))


def _inside_poly(poly, px, pz):
    hit = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > pz) != (z1 > pz) and px < x0 + (x1 - x0) * (pz - z0) / (z1 - z0):
            hit = not hit
    return hit


def draped_plate(bm, poly, x_station, back, front_d, step=0.03):
    """Like plate(), but the faces are a fine triangle mesh (constrained Delaunay over the outline
    plus an interior grid), so a wide part wraps round a curved nose / tail instead of cutting
    straight across it. Closed and manifold."""
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt

    bnd = _densify(poly, step)
    us, vs = [p[0] for p in poly], [p[1] for p in poly]
    grid = []
    u = min(us) + step / 2
    while u < max(us):
        v = min(vs) + step / 2
        while v < max(vs):
            if _inside_poly(poly, u, v) and min(math.hypot(u - a, v - b) for a, b in bnd) > step * 0.35:
                grid.append((u, v))
            v += step
        u += step
    coords = [Vector(p) for p in bnd + grid]
    vo, eo, fo, *_ = delaunay_2d_cdt(coords, [], [list(range(len(bnd)))], 1, 1e-7)
    out = -1 if x_station < L / 2 else 1  # noqa: F821
    pts = [(p.x, p.y) for p in vo]
    ys = [end_y(x_station, a, b) for a, b in pts]
    fv = [bm.verts.new((a, y + out * front_d, b)) for (a, b), y in zip(pts, ys)]
    bv = [bm.verts.new((a, y - out * back, b)) for (a, b), y in zip(pts, ys)]
    count = {}
    for f in fo:
        bm.faces.new([fv[i] for i in f])
        bm.faces.new([bv[i] for i in reversed(f)])
        for i in range(len(f)):
            e = (f[i], f[(i + 1) % len(f)])
            key = tuple(sorted(e))
            count[key] = (count.get(key, (0, e))[0] + 1, e)
    for n, (a, b) in count.values():
        if n == 1:  # outline edge: side wall
            bm.faces.new((fv[b], fv[a], bv[a], bv[b]))


def on_face(bm, poly_xz, x_station, proud, mirror=True):
    """Closed part on the nose (x=0) or tail (x=L), `proud` metres out of the (curved) surface."""
    for side in ((1, -1) if mirror else (1,)):
        pts = [(side * u, v) for u, v in poly_xz]
        if side < 0:
            pts.reverse()
        draped_plate(bm, pts, x_station, 0.004, proud)


def lamp_unit(sol, housing, x_station, lenses=(), drl=(), proud=0.010, lit="Headlights", glass_tint=True):
    """v5 lamp: a real unit instead of a painted strip. Dark housing following the curved end
    (`housing`, (lat, z) outline of the right-hand lamp, mirrored), projector lenses as chrome
    rings with a lit disc (lenses: (lat, z, r)), and light-guide strips (drl: list of outlines)
    standing a little prouder. Rear lamps: lit="Taillights", x_station = L."""
    out = -1 if x_station < L / 2 else 1  # noqa: F821
    if housing:
        on_face(sol["Trim"], housing, x_station, proud)
    for lat, z, r in lenses:
        for side in (1, -1):
            u = side * lat
            ys = end_y(x_station, u, z) + out * (proud + 0.002)
            cylinder(sol["Chrome"], r, 0.012, "Y", (u, ys, z), segments=20)
            cylinder(sol[lit], r * 0.72, 0.010, "Y", (u, ys + out * 0.004, z), segments=20)
    for strip in drl:
        on_face(sol[lit], strip, x_station, proud + 0.006)


def pattern_in(bm, outline, x_station, cell, size, proud, kind="diamond", centre=None):
    """Fill an end-face outline with raised cells: radial diamonds or honeycomb hexagons."""
    def inside(px, pz):
        hit = False
        for (x0, z0), (x1, z1) in zip(outline, outline[1:] + outline[:1]):
            if (z0 > pz) != (z1 > pz) and px < x0 + (x1 - x0) * (pz - z0) / (z1 - z0):
                hit = not hit
        return hit

    xs = [p[0] for p in outline]
    zs = [p[1] for p in outline]
    cz = centre[1] if centre else 0.5 * (min(zs) + max(zs))
    rows = int((max(zs) - min(zs)) / (cell * 0.866)) + 2
    cols = int((max(xs) - min(xs)) / cell) + 2
    for iz in range(rows):
        for ix in range(-cols, cols + 1):
            px = ix * cell + (cell / 2 if iz % 2 else 0.0)
            pz = min(zs) + iz * cell * 0.866
            if centre and math.hypot(px - centre[0], pz - centre[1]) < 0.085:
                continue
            if kind == "diamond":
                ang = math.atan2(pz - cz, px - (centre[0] if centre else 0.0))
                ca, sa = math.cos(ang), math.sin(ang)
                poly = [(px + size * ca, pz + size * sa), (px - 0.5 * size * sa, pz + 0.5 * size * ca),
                        (px - size * ca, pz - size * sa), (px + 0.5 * size * sa, pz - 0.5 * size * ca)]
            else:
                poly = [(px + size * math.cos(math.radians(30 + 60 * k)), pz + size * math.sin(math.radians(30 + 60 * k)))
                        for k in range(6)]
            if all(inside(u, v) for u, v in poly):
                plate(bm, poly, x_station, -0.004, proud)


def _wrap_point(i, n_face, n_arc, n_side, lat_in, x_back, z, r0, front=False):
    """i-th plan point (lat, x) of a path that runs out along the end face (tail, or nose when
    front) from lat_in, round the rounded corner, and along the side to x_back from the end."""
    Lx = L  # noqa: F821

    def X(u):  # distance u from the end -> body station
        return u if front else Lx - u

    lat_c = max(lat_in + 0.02, body_lat_at(X(r0), z) - r0)
    if i < n_face:  # across the face
        lt = lat_in + (lat_c - lat_in) * i / n_face
        return lt, end_x(0.0 if front else Lx, lt, z)
    i -= n_face
    if i < n_arc:  # round the corner: ray from the corner centre to the surface
        th = (math.pi / 2) * i / max(1, n_arc - 1)
        dl, du = math.sin(th), math.cos(th)
        lo, hi = 0.0, 3.0 * r0 + 0.1
        for _ in range(22):
            mid = 0.5 * (lo + hi)
            lt, u = lat_c + dl * mid, r0 - du * mid
            if u >= 0 and lt <= body_lat_at(X(max(u, 0.0)), z) + 1e-4:
                lo = mid
            else:
                hi = mid
        return lat_c + dl * lo, X(r0 - du * lo)
    i -= n_arc  # along the side
    x = X(r0 + (x_back - r0) * (i + 1) / n_side)
    return body_lat_at(x, z), x


def wrap_band(bm, lat_in, x_back, zlo, zhi, d=0.006, nz=4, n_face=8, n_arc=7, n_side=6, front=False):
    """v6 lamp skin that wraps a corner: a strip from lat_in on the tail face (nose face when
    front, v10), round the rounded corner and x_back along the side, d proud along the plan normal.
    zlo / zhi are functions of t in [0, 1] (0 = inner end on the face, 1 = far end on the side), so
    a lamp can taper or kink. Mirrored to both sides; normals face outward (Roblox culls back faces)."""
    r0 = max(NOSE_R if front else TAIL_R, 0.05)  # noqa: F821
    n = n_face + n_arc + n_side
    x_back = max(x_back, r0 + 0.02)
    xc = 0.5 if front else L - 0.5  # noqa: F821  a point inside the car, for "outward"
    for side in (1, -1):
        grid = []
        for i in range(n):
            t = i / (n - 1)
            col = []
            for f in linspace(0.0, 1.0, nz):
                z = zlo(t) + (zhi(t) - zlo(t)) * f
                args = (n_face, n_arc, n_side, lat_in, x_back, z, r0, front)
                p = _wrap_point(i, *args)
                q = _wrap_point(min(i + 1, n - 1), *args)
                o = _wrap_point(max(i - 1, 0), *args)
                tl, tx = q[0] - o[0], q[1] - o[1]
                m = math.hypot(tl, tx) or 1.0
                nl, nx = tx / m, -tl / m  # plan normal, pointing out of the body
                if nl * p[0] + nx * (p[1] - xc) < 0:
                    nl, nx = -nl, -nx
                col.append(bm.verts.new((side * (p[0] + d * nl), y_of(p[1] + d * nx), z)))
            grid.append(col)
        for a, b in zip(grid, grid[1:]):
            for j in range(nz - 1):
                quad = [a[j], b[j], b[j + 1], a[j + 1]]
                cx = sum(v.co.x for v in quad) / 4
                cy = sum(v.co.y for v in quad) / 4 - y_of(xc)
                e1, e2 = quad[1].co - quad[0].co, quad[3].co - quad[0].co
                nrm = e1.cross(e2)
                if nrm.x * cx + nrm.y * cy < 0:
                    quad.reverse()
                bm.faces.new(quad)


def rear_valance(bm, z_top, x_back=None, lat_in=0.0, d=0.005):
    """v12 black lower rear valance / diffuser surround: wraps from the centre of the tail round
    the corners and forward to just behind the rear wheel arch. z_top is its top edge on the face;
    it steps down a little along the side. Stays 3 cm above the body's lower edge everywhere."""
    xa = L - (X_REAR + TYRE_R + 0.10)  # noqa: F821  distance from the tail to the arch's rear edge
    x_back = min(x_back or xa, xa)

    zb, zt = bottom_z(L), top_z(L)  # noqa: F821
    zc = zb + TAIL_ZC * (zt - zb)  # noqa: F821
    fb = zc - TAIL_CAPH * (zc - zb) if TAIL_R > 0 else zb  # noqa: F821  bottom of the rounded tail face
    rr = max(TAIL_R, 0.05)  # noqa: F821

    def zlo(t):
        u = t * x_back
        b = bottom_z(L - u)  # noqa: F821
        lift = max(0.0, fb + 0.07 - b) * (1 - smoothstep((u - 1.5 * rr) / (rr + 0.15)))  # round the corner
        return b + lift + 0.05 + 0.02 * (1 - t) + 0.06 * smoothstep((t - 0.3) / 0.5)

    wrap_band(bm, lat_in, x_back, zlo, lambda t: z_top - 0.05 * t, d=d, nz=4)


# ---- v13 panel detail: shut lines, bumper seams, hood creases, side markers, skirts
def _flip_up(faces, axis=2, sign=1):
    for f in faces:
        f.normal_update()
        if f.normal[axis] * sign < 0:
            f.normal_flip()


def _dense_path(pts, step=0.04):
    out = [pts[0]]
    for (x0, l0), (x1, l1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, l1 - l0) / step))
        out += [(x0 + (x1 - x0) * i / n, l0 + (l1 - l0) * i / n) for i in range(1, n + 1)]
    return out


def top_line(bm, pts, w=0.006, d=0.004, h=0.0, mirror=True):
    """Thin strip draped on the upper surface along a polyline of (x, lat). h > 0 makes it a
    tent-shaped ridge (a sharp crease) instead of a flat line."""
    path = _dense_path(pts)
    for s in ((1, -1) if mirror else (1,)):
        rows = []
        for i, (x, lt) in enumerate(path):
            a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
            dx, dl = b[0] - a[0], b[1] - a[1]
            n = math.hypot(dx, dl) or 1.0
            px, pl = -dl / n * w / 2, dx / n * w / 2  # perpendicular in plan
            row = []
            for f, lift in ((-1, d), (0, d + h), (1, d)):
                xx, ll = x + f * px, lt + f * pl
                row.append(bm.verts.new((s * ll, y_of(xx), top_surface_z(xx, ll) + lift)))
            rows.append(row)
        made = []
        for r0, r1 in zip(rows, rows[1:]):
            for j in range(2):
                made.append(bm.faces.new((r0[j], r0[j + 1], r1[j + 1], r1[j])))
        _flip_up(made)


def side_line(bm, x0, z0, x1, z1, side, w=0.0035, d=0.0015, n=10):
    """Thin dark seam on the body side from (x0, z0) to (x1, z1)."""
    if x1 < x0:
        x0, z0, x1, z1 = x1, z1, x0, z0
    if abs(x1 - x0) < 0.02:  # near-vertical: widen in x instead
        xm = 0.5 * (x0 + x1)
        side_strip(bm, [xm - w / 2, xm + w / 2], lambda x: min(z0, z1), lambda x: max(z0, z1), side, d=d, nz=n)
        return
    zf = lambda x: z0 + (z1 - z0) * (x - x0) / (x1 - x0)  # noqa: E731
    side_strip(bm, linspace(x0, x1, n), lambda x: zf(x) - w / 2, lambda x: zf(x) + w / 2, side, d=d, nz=2)


def build_panel_details(sol, shl):
    tr, paint = shl["Trim"], shl["Mirrors"]
    ra = TYRE_R + 0.045  # noqa: F821  arch opening radius
    fs = (X_FRONT - ra - 0.12, 0.62) if FRONT_SEAM is True else FRONT_SEAM  # noqa: F821
    rs = (X_REAR + ra + 0.12, 0.575) if REAR_SEAM is True else REAR_SEAM  # noqa: F821
    mk = ((X_FRONT - ra - 0.07, 0.50), (X_REAR + ra + 0.09, 0.52)) if MARKERS is True else MARKERS  # noqa: F821
    xw = WINDSCREEN[0]  # noqa: F821
    if HOOD_LINES:  # noqa: F821  hood shut lines: along the fender tops and across the front
        x0, x1 = HOOD_X0, xw - 0.05  # noqa: F821
        pts = [(x, HOOD_LAT * half_width(x)) for x in linspace(x0, x1, 12)]  # noqa: F821
        top_line(tr, pts, w=0.004, d=0.0025)
        top_line(tr, [(x0, 0.0), (x0, pts[0][1])], w=0.004, d=0.0025)
    for side in (1, -1):
        if fs:  # front bumper / fender seam from the arch top forward to the lamp corner
            xa, za = X_FRONT - 0.55 * ra, WHEEL_Z + 0.83 * ra  # noqa: F821
            side_line(tr, xa, za, fs[0], fs[1], side)
        if rs:  # rear bumper / quarter seam from the arch, then along to the tail corner
            xa, za = X_REAR + 0.55 * ra, WHEEL_Z + 0.83 * ra  # noqa: F821
            side_line(tr, xa, za, rs[0], rs[1], side)
            side_line(tr, rs[0], rs[1], L - TAIL_R - 0.02, rs[1], side)  # noqa: F821
        if mk:  # side marker lamps at the bumper corners
            xm, zm = mk[0]
            side_pad(sol["Headlights"], xm - 0.05, xm + 0.05, zm - 0.012, zm + 0.012, side, out=0.006, nx=6, nz=3)
            xm, zm = mk[1]
            side_pad(sol["Taillights"], xm - 0.05, xm + 0.05, zm - 0.012, zm + 0.012, side, out=0.006, nx=6, nz=3)
        if SKIRT:  # noqa: F821  black / chrome sill trim between the arches
            xs = linspace(X_FRONT + ra + 0.04, X_REAR - ra - 0.04, 12)  # noqa: F821
            part = shl["Chrome"] if SKIRT == "chrome" else tr  # noqa: F821
            lo = (lambda x: bottom_z(x) + 0.05) if SKIRT == "chrome" else (lambda x: bottom_z(x) + 0.004)
            hi = (lambda x: bottom_z(x) + 0.068) if SKIRT == "chrome" else (lambda x: bottom_z(x) + 0.075)
            side_strip(part, xs, lo, hi, side, d=0.004, nz=4)


def face_line(

bm, poly, x_station, w=0.006, proud=0.003, mirror=True):
    """Thin dark line along a (lat, z) polyline on the nose / tail face: shut lines, bumper seams."""
    for (u0, v0), (u1, v1) in zip(poly, poly[1:]):
        m = math.hypot(u1 - u0, v1 - v0) or 1.0
        nu, nv = -(v1 - v0) / m * w / 2, (u1 - u0) / m * w / 2
        on_face(bm, [(u0 - nu, v0 - nv), (u1 - nu, v1 - nv), (u1 + nu, v1 + nv), (u0 + nu, v0 + nv)],
                x_station, proud, mirror=mirror)


def trunk_lid(bm, lat_face, z_bottom, lat_deck=None, x_front=None, w=0.006, deck=True, bm_deck=None):
    """v6 trunk / hatch shut lines: across the deck just behind the rear glass, back along the deck
    to the tail, down the face at lat_face and across under the lid at z_bottom."""
    lat_deck = lat_deck or lat_face + 0.05
    x_front = x_front or REAR_GLASS[1] + 0.05  # noqa: F821
    x_end = L - max(TAIL_R, 0.03) - 0.01  # noqa: F821
    if deck and x_end - x_front > 0.05:
        top_patch(bm_deck or bm, x_front, x_front + w, -lat_deck, lat_deck, d=0.003, nx=2, nl=14)
        for s in (1, -1):
            lo, hi = sorted((s * (lat_deck - w / 2), s * (lat_deck + w / 2)))
            top_patch(bm_deck or bm, x_front, x_end, lo, hi, d=0.003, nx=10, nl=2)
    z_top = top_z(L) * 0.97  # noqa: F821
    face_line(bm, [(lat_face, z_top), (lat_face, z_bottom), (0.0, z_bottom)], L, w=w)  # noqa: F821
    out = body_lat_at(L, z_bottom) - 0.015  # noqa: F821
    if out > lat_face + 0.03:  # bumper top seam out to the corner
        face_line(bm, [(lat_face, z_bottom), (out, z_bottom)], L, w=w)  # noqa: F821


def deck_lip(bm, depth=0.10, lat=0.60, rise=0.030):
    """Lip spoiler on the deck edge, following the deck crown (closed wedge loft)."""
    xa, xb = L - depth, L  # noqa: F821
    rows = []
    for lt in linspace(-lat, lat, 17):
        za, zb_ = top_surface_z(xa, lt), top_surface_z(xb - 0.01, lt)
        rows.append([bm.verts.new((lt, y_of(xa), za - 0.004)),
                     bm.verts.new((lt, y_of(xb) + 0.008, zb_ + rise)),
                     bm.verts.new((lt, y_of(xb) + 0.008, zb_ - 0.006))])
    for a, b in zip(rows, rows[1:]):
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))


def mirror_pod(bm, side, lat0, lat1, yc, zc, ry, rz, rings=9, seg=18):
    """Rounded mirror housing: a loft of teardrop sections (round toward the nose, flatter at the
    back where the glass is) from the stalk out to a domed outer end."""
    loops = []
    for i in range(rings):
        t = i / (rings - 1)
        f = math.sqrt(max(0.0, 1 - max(0.0, (t - 0.45) / 0.55) ** 2))
        f = max(f, 0.18) * (0.82 + 0.18 * smoothstep(t / 0.35))
        lat = side * (lat0 + (lat1 - lat0) * t)
        loop = []
        for j in range(seg):
            th = 2 * math.pi * j / seg
            c, s_ = math.cos(th), math.sin(th)
            dy = ry * f * (c if c < 0 else 0.45 * c)  # -Y is forward: full round there
            dz = rz * f * s_ * (1.0 if s_ > 0 else 0.85)
            loop.append(bm.verts.new((lat, yc + dy, zc + dz)))
        loops.append(loop)
    for a, b in zip(loops, loops[1:]):
        for j in range(seg):
            k_ = (j + 1) % seg
            bm.faces.new((a[j], a[k_], b[k_], b[j]))
    bm.faces.new(list(reversed(loops[0])))
    bm.faces.new(loops[-1])


def build_mirrors(bm, sol=None):
    xm = MIRROR_X if MIRROR_X is not None else WINDSCREEN[0] + 0.18  # noqa: F821
    zs = shoulder_z(xm)
    y0, z0 = y_of(xm + 0.02), zs + 0.085
    housing = [(y0 - 0.10, z0 - 0.05), (y0 + 0.06, z0 - 0.065), (y0 + 0.10, z0 - 0.01), (y0 + 0.08, z0 + 0.06),
               (y0 - 0.05, z0 + 0.07), (y0 - 0.115, z0 + 0.015)]
    sail = [(y0 - 0.13, zs + 0.005), (y0 + 0.05, zs + 0.005), (y0 - 0.09, zs + 0.085)]
    if MIRROR_STYLE == "pod":  # noqa: F821
        # v8: black sail base filling the front corner of the side glass, a slim black arm, the
        # housing (body colour, or black on cars that have black caps) and a mirror glass on its back
        dark = sol["Trim"] if sol else bm
        cap = (sol["Chrome"] if sol and MIRROR_CHROME else dark if MIRROR_BLACK else bm)  # noqa: F821
        for side in (1, -1):
            base = body_lat_at(xm, zs + 0.02)
            lo, hi = sorted((side * (base - 0.035), side * (base + 0.012)))
            prism(dark, [(y0 - 0.12, zs + 0.004), (y0 + 0.05, zs + 0.004), (y0 + 0.03, zs + 0.03),
                         (y0 - 0.10, zs + 0.10)], "X", lo, hi)
            lo, hi = sorted((side * (base + 0.005), side * (base + 0.07)))
            prism(dark, [(y0 - 0.045, zs + 0.035), (y0 + 0.0, zs + 0.035), (y0 + 0.005, z0 - 0.02),
                         (y0 - 0.03, z0 - 0.01)], "X", lo, hi)
            yc, zc = y0 - 0.005, z0 + 0.01
            mirror_pod(cap, side, base + 0.05, base + 0.22, yc, zc, 0.095, 0.058)
            if sol:
                g = [(base + 0.075, zc - 0.036), (base + 0.155, zc - 0.036), (base + 0.172, zc - 0.018),
                     (base + 0.172, zc + 0.030), (base + 0.150, zc + 0.044), (base + 0.075, zc + 0.044)]
                g = [(side * u, v) for u, v in g]
                prism(sol["Chrome"], g if side > 0 else list(reversed(g)), "Y", yc + 0.030, yc + 0.044)
        return
    for side in (1, -1):
        base = body_lat_at(xm, zs + 0.02)
        lo, hi = sorted((side * (base - 0.03), side * (base + 0.04)))
        prism(bm, sail, "X", lo, hi)
        lo, hi = sorted((side * (base + 0.02), side * (base + 0.21)))
        prism(bm, housing, "X", lo, hi)


def handle_spots():
    """x of each door handle: just ahead of every door line except the first (the front door's
    leading edge); a short line (zlo set) is a rear door's back edge over the arch. A spec can
    list HANDLES explicitly (e.g. a 2-door with a fuel-flap line)."""
    if HANDLES is not None:  # noqa: F821
        return list(HANDLES)  # noqa: F821
    xs = sorted(xc for xc, _ in DOOR_LINES)  # noqa: F821
    return [xc - 0.20 for xc in xs[1:]]


def build_door_lines(shl_trim, sol=None):
    for side in (1, -1):
        for xc, zlo in DOOR_LINES:  # noqa: F821
            lo = (lambda x: bottom_z(x) + 0.07) if zlo is None else (lambda x, z=zlo: z)
            side_strip(shl_trim, [xc - 0.002, xc + 0.002], lo, lambda x: shoulder_z(x) - 0.01, side, d=0.0015)
        if sol is None or not HANDLE_STYLE:  # noqa: F821
            continue
        for xh in handle_spots():
            zh = shoulder_z(xh) - 0.09
            # dark finger recess under the grip, then the grip itself (body colour or chrome)
            side_pad(sol["Trim"], xh - 0.11, xh + 0.11, zh - 0.032, zh + 0.006, side, out=0.003, nx=8, nz=4)
            part = "Chrome" if HANDLE_STYLE == "chrome" else "Mirrors"  # noqa: F821
            side_pad(sol[part], xh - 0.13, xh + 0.13, zh - 0.004, zh + 0.026, side, out=0.014, nx=10, nz=5)
    if BPILLAR:  # noqa: F821
        band(shl_trim, *BPILLAR, SIDE_R, d=0.003)  # noqa: F821
        band(shl_trim, *BPILLAR, SIDE_L, d=0.003)  # noqa: F821


def _ring_torus(bm, centre, axis_tilt, r_major, r_minor, seg=24, sides=8):
    """Steering wheel rim: torus in the car's X-normal plane tilted back by axis_tilt (rad)."""
    cx, cy, cz = centre
    rows = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        row = []
        for k in range(sides):
            b = 2 * math.pi * k / sides
            rr = r_major + r_minor * math.cos(b)
            u, v, w = rr * math.cos(a), rr * math.sin(a), r_minor * math.sin(b)
            # wheel plane spans (x, z) with normal along y, then tilt about x
            y = w * math.cos(axis_tilt) - v * math.sin(axis_tilt)
            z = w * math.sin(axis_tilt) + v * math.cos(axis_tilt)
            row.append(bm.verts.new((cx + u, cy + y, cz + z)))
        rows.append(row)
    for i in range(seg):
        a, b = rows[i], rows[(i + 1) % seg]
        for k in range(sides):
            kn = (k + 1) % sides
            bm.faces.new((a[k], a[kn], b[kn], b[k]))


def _seat(bm, xc, lat0, lat1, floor, back_x, cushion=0.50, back_h=0.62, rake=0.20, head=True, ins=None, bol=0.085):
    """v16 sports seat as (y, z) side profiles extruded across: a centre cushion and backrest with
    raised side bolsters (real relief, the bolsters stand 4-6 cm proud), a contrast centre insert
    (ins), a base, and a two-post headrest. xc = cushion front edge (m from nose)."""
    ins = ins or bm
    y0, yb, zc = y_of(xc), y_of(back_x), floor + 0.30
    # v16.1: keep the backrest and headrest under the roof lining (rear headrests poked through fastback glass)
    back_h = min(back_h, top_z(back_x + rake + 0.11) - 0.09 - zc)
    w = lat1 - lat0
    bol = min(bol, 0.2 * w)
    cush = [(y0, zc - 0.06), (y0 + cushion, zc - 0.10), (y0 + cushion, zc - 0.02), (y0 + 0.06, zc + 0.03), (y0, zc + 0.02)]
    cbol = [(y0 + 0.02, zc - 0.06), (y0 + cushion, zc - 0.10), (y0 + cushion, zc + 0.03), (y0 + 0.08, zc + 0.08), (y0 + 0.02, zc + 0.06)]
    back = [(yb - 0.02, zc - 0.06), (yb + 0.11, zc - 0.06), (yb + 0.11 + rake, zc + back_h),
            (yb + rake - 0.01, zc + back_h), (yb + 0.02, zc + 0.10)]
    bbol = [(yb - 0.07, zc - 0.04), (yb + 0.11, zc - 0.06), (yb + 0.11 + rake * 0.8, zc + back_h * 0.8),
            (yb + rake * 0.8 - 0.06, zc + back_h * 0.8), (yb - 0.04, zc + 0.12)]
    prism(bm, cush, "X", lat0 + bol, lat1 - bol)
    prism(bm, back, "X", lat0 + bol, lat1 - bol)
    for a, b in ((lat0, lat0 + bol), (lat1 - bol, lat1)):
        prism(bm, cbol, "X", a, b)
        prism(bm, bbol, "X", a, b)
    # centre insert: a thin panel just proud of the cushion top and the backrest face
    prism(ins, [(y0 + 0.08, zc + 0.032), (y0 + cushion - 0.06, zc - 0.012), (y0 + cushion - 0.06, zc - 0.002), (y0 + 0.08, zc + 0.042)],
          "X", lat0 + bol + 0.02, lat1 - bol - 0.02)
    t0, t1 = 0.12, 0.85
    prism(ins, [(yb + 0.02 + rake * t0 - 0.012, zc + 0.10 + (back_h - 0.10) * t0), (yb + 0.02 + rake * t1 - 0.012, zc + 0.10 + (back_h - 0.10) * t1),
                (yb + 0.02 + rake * t1 - 0.002, zc + 0.10 + (back_h - 0.10) * t1), (yb + 0.02 + rake * t0 - 0.002, zc + 0.10 + (back_h - 0.10) * t0)],
          "X", lat0 + bol + 0.02, lat1 - bol - 0.02)
    box(bm, (w * 0.7, cushion * 0.7, zc - 0.10 - floor), (0.5 * (lat0 + lat1), y0 + cushion * 0.5, 0.5 * (floor + zc - 0.10)))
    if head:
        ytop = yb + rake * 1.18
        hz = zc + back_h + 0.06
        room = top_z(back_x + rake * 1.18 + 0.06) - 0.08 - 0.20
        hz = min(hz, room)
        head = hz > zc + back_h - 0.12
    if head:
        prism(bm, [(ytop - 0.02, hz), (ytop + 0.08, hz - 0.01), (ytop + 0.11, hz + 0.08), (ytop + 0.08, hz + 0.19),
                   (ytop + 0.00, hz + 0.20), (ytop - 0.04, hz + 0.12)], "X", lat0 + 0.2 * w, lat1 - 0.2 * w)
        for s in (0.34, 0.66):
            box(bm, (0.012, 0.012, 0.07), (lat0 + s * w, ytop + 0.04, hz - 0.03))


def _belt_lat(x):
    """Inner face of the door at the belt line (window sill), metres off the centreline."""
    return dense_half(x)[JB][0]


def build_interior(bm, tb=None, sb=None, rb=None):
    """v16 cabin, built to be seen through open windows: bolstered seats with contrast inserts, a
    layered dash with vents, instrument and centre screens, three-spoke wheel, console with
    selector and armrest, door cards with armrests and speakers, carpet, pedals, mirror and visors.
    bm: Interior (dark), tb: InteriorTrim (satin metal), sb: Screens (gloss black), rb: seat inserts."""
    tb, sb, rb = tb or bm, sb or bm, rb or bm
    xw = WINDSCREEN[0]  # noqa: F821
    floor = SILL + 0.06  # noqa: F821
    x_front = xw + 0.78  # cushion front edge; hip point ~1.0 m behind the windscreen base
    hw = half_width(x_front + 0.3)
    seat_w = min(0.54, 0.60 * hw)
    lat_s = 0.36 * min(1.0, hw / 0.85)
    for side in (1, -1):
        lo, hi = sorted((side * lat_s - seat_w / 2, side * lat_s + seat_w / 2))
        _seat(bm, x_front, lo, hi, floor, x_front + 0.52, ins=rb)
    # rear bench, if the cabin is long enough for one (coupes get a short one)
    x_rear = xw + 1.68
    if REAR_SEATS and top_z(x_rear + 0.45) - shoulder_z(x_rear + 0.45) > 0.22:  # noqa: F821
        hr = half_width(x_rear + 0.3)
        for side in (1, -1):  # two shaped outer places and a flat centre
            lo, hi = sorted((side * 0.30 * hr, side * 0.80 * hr))
            _seat(bm, x_rear, lo, hi, floor, x_rear + 0.50, cushion=0.46, back_h=0.54, rake=0.16, head=True, ins=rb, bol=0.06)
        _seat(bm, x_rear + 0.01, -0.30 * hr, 0.30 * hr, floor, x_rear + 0.51, cushion=0.45, back_h=0.48, rake=0.16, head=False, ins=bm, bol=0.0)
    # carpet from the firewall to the rear seat
    xc0, xc1 = xw - 0.05, x_rear + 0.5
    box(bm, (1.7 * hw, y_of(xc1) - y_of(xc0), 0.03), (0.0, 0.5 * (y_of(xc0) + y_of(xc1)), floor - 0.015))

    # dash: upper pad wedge under the windscreen base, a lower dash below it, a metal strip between
    xd = xw + 0.12
    zt = shoulder_z(xd + 0.20)
    dlat = 0.92 * half_width(xd + 0.2)
    prism(bm, [(y_of(xd), zt - 0.02), (y_of(xd + 0.50), zt - 0.04), (y_of(xd + 0.60), zt - 0.12),
               (y_of(xd + 0.58), zt - 0.20), (y_of(xd), zt - 0.20)], "X", -dlat, dlat)
    prism(bm, [(y_of(xd), zt - 0.20), (y_of(xd + 0.52), zt - 0.21), (y_of(xd + 0.46), zt - 0.34),
               (y_of(xd + 0.30), zt - 0.46), (y_of(xd), zt - 0.46)], "X", -dlat + 0.02, dlat - 0.02)
    yf = y_of(xd + 0.585)  # rear face of the upper pad
    box(tb, (2 * dlat - 0.10, 0.012, 0.018), (0.0, yf + 0.004, zt - 0.205))
    lat_d = (1 if LHD else -1) * lat_s  # noqa: F821
    # air vents: satin bezel with a dark louvred centre, two in the middle and one at each end
    for vx in (-dlat + 0.13, -0.10, 0.10, dlat - 0.13):
        box(tb, (0.15, 0.014, 0.065), (vx, yf + 0.006, zt - 0.150))
        box(sb, (0.13, 0.016, 0.047), (vx, yf + 0.008, zt - 0.150))
        for k in (-1, 0, 1):
            box(tb, (0.13, 0.018, 0.004), (vx, yf + 0.009, zt - 0.150 + k * 0.014))
    # instrument display under a hood behind the wheel, and a centre touchscreen on the dash top
    prism(bm, [(y_of(xd + 0.36), zt - 0.04), (y_of(xd + 0.52), zt - 0.05), (y_of(xd + 0.50), zt + 0.035),
               (y_of(xd + 0.40), zt + 0.045)], "X", lat_d - 0.20, lat_d + 0.20)
    prism(sb, [(y_of(xd + 0.505), zt - 0.04), (y_of(xd + 0.515), zt - 0.04), (y_of(xd + 0.505), zt + 0.03), (y_of(xd + 0.495), zt + 0.03)],
          "X", lat_d - 0.17, lat_d + 0.17)
    cs = 0.30 * (1 if LHD else -1) * 0.12  # noqa: F821  screen leans a little to the driver
    ys = y_of(xd + 0.47)
    prism(tb, [(ys - 0.02, zt - 0.05), (ys + 0.012, zt - 0.05), (ys + 0.02, zt + 0.11), (ys - 0.012, zt + 0.11)], "X", cs - 0.145, cs + 0.145)
    prism(sb, [(ys + 0.012, zt - 0.04), (ys + 0.018, zt - 0.04), (ys + 0.026, zt + 0.10), (ys + 0.020, zt + 0.10)], "X", cs - 0.135, cs + 0.135)
    # three-spoke steering wheel, column shroud, stalks
    wc = (lat_d, y_of(xd + 0.76), zt - 0.10)
    _ring_torus(bm, wc, math.radians(-22), 0.175, 0.018)
    ty = math.tan(math.radians(22))
    for dx, dz, sx, sz in ((-0.09, 0.0, 0.16, 0.03), (0.09, 0.0, 0.16, 0.03), (0.0, -0.09, 0.035, 0.15)):
        box(bm, (sx, 0.025, sz), (lat_d + dx, wc[1] - dz * ty, wc[2] + dz))
    box(bm, (0.11, 0.07, 0.09), (lat_d, wc[1] - 0.02, wc[2]))  # airbag hub
    cylinder(tb, 0.022, 0.012, "Y", (lat_d, wc[1] + 0.018, wc[2]), segments=12)  # badge
    prism(bm, [(wc[1] - 0.04, wc[2] - 0.05), (wc[1] - 0.04, wc[2] + 0.04), (y_of(xd + 0.50), zt - 0.10),
               (y_of(xd + 0.50), zt - 0.24)], "X", lat_d - 0.05, lat_d + 0.05)
    for s in (1, -1):
        box(bm, (0.12, 0.015, 0.015), (lat_d + s * 0.10, wc[1] - 0.09, wc[2] + 0.02))
    # pedals
    for k, (pw, ph) in enumerate(((0.07, 0.09), (0.05, 0.11))):
        px = lat_d + (1 if LHD else -1) * (0.04 - 0.12 * k)  # noqa: F821
        box(tb, (pw, 0.02, ph), (px, y_of(xw + 0.05), floor + 0.14))

    # centre console from the dash to behind the front seats, selector, cupholders, armrest
    xa, xe = xd + 0.40, x_front + 0.55
    prism(bm, [(y_of(xa), floor), (y_of(xa), zt - 0.30), (y_of(xd + 0.75), floor + 0.30),
               (y_of(xe), floor + 0.26), (y_of(xe), floor)], "X", -0.11, 0.11)
    box(sb, (0.16, 0.012, 0.07), (0.0, y_of(xa + 0.05) + 0.02, zt - 0.34))  # climate panel
    zc_top = floor + 0.29
    box(tb, (0.12, 0.20, 0.012), (0.0, y_of(xd + 0.85), zc_top))  # selector plate
    box(bm, (0.035, 0.05, 0.08), (0.0, y_of(xd + 0.85), zc_top + 0.04))  # selector
    for s in (-0.045, 0.045):
        cylinder(sb, 0.036, 0.006, "Z", (s, y_of(xd + 1.05), floor + 0.282), segments=14)  # cupholders
    prism(bm, [(y_of(x_front + 0.05), floor + 0.30), (y_of(xe), floor + 0.28), (y_of(xe), floor + 0.36), (y_of(x_front + 0.08), floor + 0.37)],
          "X", -0.095, 0.095)  # armrest lid

    # door cards on the inside of each side window's door
    zfl = floor + 0.04
    for wi, (x0, x1) in enumerate(SIDE_GLASS):  # noqa: F821
        xs, xe2 = x0 - 0.04, x1 + 0.02
        zb = min(dense_half(xs)[JB][1], dense_half(xe2)[JB][1]) - 0.015
        for side in (1, -1):
            li = min(_belt_lat(xs), _belt_lat(xe2), _belt_lat(0.5 * (xs + xe2))) - 0.035
            lo, hi = sorted((side * li, side * (li - 0.03)))
            prism(bm, [(y_of(xs), zfl), (y_of(xe2), zfl), (y_of(xe2), zb), (y_of(xs), zb)], "X", lo, hi)
            box(tb, (0.012, y_of(xe2) - y_of(xs) - 0.04, 0.012), (side * (li - 0.035), 0.5 * (y_of(xs) + y_of(xe2)), zb - 0.01))
            ar0, ar1 = xs + 0.25 * (xe2 - xs), xe2 - 0.05
            za = floor + 0.40
            lo2, hi2 = sorted((side * (li - 0.03), side * (li - 0.10)))
            prism(bm, [(y_of(ar0), za - 0.03), (y_of(ar1), za - 0.05), (y_of(ar1), za + 0.02), (y_of(ar0), za + 0.03)], "X", lo2, hi2)
            lo3, hi3 = sorted((side * (li - 0.03), side * (li - 0.036)))
            prism(rb, [(y_of(ar0), za + 0.05), (y_of(ar1 - 0.05), za + 0.04), (y_of(ar1 - 0.05), zb - 0.05), (y_of(ar0), zb - 0.05)],
                  "X", lo3, hi3)  # insert above the armrest
            box(tb, (0.025, 0.12, 0.018), (side * (li - 0.06), y_of(xs + 0.12), za + 0.12))  # door pull
            cylinder(sb, 0.065, 0.012, "X", (side * (li - 0.034), y_of(xs + 0.18), floor + 0.18), segments=16)  # speaker
            if wi == 0 and side * lat_d > 0:
                box(sb, (0.05, 0.12, 0.012), (side * (li - 0.08), y_of(ar0 + 0.08), za + 0.035))  # window switches

    # rear-view mirror and sun visors under the header
    xh = WINDSCREEN[1] + 0.06  # noqa: F821
    zh = top_z(xh) - 0.06
    box(bm, (0.24, 0.03, 0.07), (0.0, y_of(xh), zh - 0.05))
    box(sb, (0.22, 0.004, 0.055), (0.0, y_of(xh) + 0.017, zh - 0.05))
    box(bm, (0.02, 0.02, 0.05), (0.0, y_of(xh) - 0.01, zh))
    for s in (1, -1):
        box(bm, (0.36, 0.16, 0.012), (s * 0.30 * half_width(xh), y_of(xh + 0.08), zh + 0.015))


def report(objs):
    tris = 0
    lo, hi = [1e9] * 3, [-1e9] * 3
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
        "car": NAME,  # noqa: F821
        "status": "NOT FOR IMPORT (awaiting visual and integration approval)",
        "triangles_lod0": tris,
        "lod0_budget": 60000,
        "bounds_m": {"min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi]},
        "target_studs": {"length": round(STUDS * L, 3), "body_width": round(STUDS * W, 3),  # noqa: F821
                         "height": round(STUDS * H, 3), "wheelbase": round(STUDS * WB, 3),  # noqa: F821
                         "track_f": round(STUDS * TRACK_F, 3), "track_r": round(STUDS * TRACK_R, 3),  # noqa: F821
                         "tyre_dia": round(STUDS * 2 * TYRE_R, 3), "tyre_w": round(STUDS * TYRE_W, 3)},  # noqa: F821
        "wheel_centres_roblox_studs": {k: roblox(v) for k, v in wheel_centres().items()},
        "parts": sorted(o.name for o in objs),
    }


PART_NAMES = ("Headlights", "Taillights", "Trim", "Chrome", "Spoiler", "GrilleMesh", "Accents", "Mirrors")


def part_materials():
    return {"Headlights": LAMP, "Taillights": TAIL, "Trim": TRIM, "Chrome": CHROME, "Spoiler": TRIM,  # noqa: F821
            "GrilleMesh": TRIM, "Accents": ACCENT_RED if ACCENT_IS_RED else TRIM,  # noqa: F821
            "Mirrors": PAINT}  # noqa: F821


def run(build_front, build_rear, build_extra=None, out_dir=None):
    """Build the whole car. Fascia builders get (sol, shl): dicts of bmesh per part name; solids
    (closed) get recalculated normals, shells (open) must be wound outward."""
    clear()
    body = link("Body", build_body(), PAINT)  # noqa: F821
    cut_arches(body)
    open_windows(body)
    shade_smooth(body, SMOOTH_ANGLE)  # noqa: F821
    mark_char_line(body)
    link("Glass", build_glass(), GLASS, recalc=False, smooth=True)  # noqa: F821

    tyres, rims, discs, cals = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    for c in wheel_centres().values():
        s = 1 if c[0] > 0 else -1
        add_tyre(tyres, c)
        add_rim_solids(rims, c, s)
        add_brake(discs, cals, c, s)
    bmesh.ops.recalc_face_normals(rims, faces=rims.faces[:])
    for c in wheel_centres().values():
        add_rim_shells(rims, c, 1 if c[0] > 0 else -1)
    link("Wheels", tyres, TYRE, smooth=True)  # noqa: F821
    link("Rims", rims, RIM, recalc=False)  # noqa: F821
    link("Brakes", discs, CHROME)  # noqa: F821
    link("Calipers", cals, RED)  # noqa: F821

    sol = {n: bmesh.new() for n in PART_NAMES}
    shl = {n: bmesh.new() for n in PART_NAMES}
    build_mirrors(sol["Mirrors"], sol)
    build_door_lines(shl["Trim"], sol)
    build_window_trim(shl["Chrome" if DLO_STYLE == "chrome" else "Trim"], shl["Trim"])  # noqa: F821
    build_details(sol, shl)
    build_panel_details(sol, shl)
    build_front(sol, shl)
    build_rear(sol, shl)
    if build_extra:
        build_extra(sol, shl)
    add_arch_liners(shl["Trim"])
    mats = part_materials()
    for name in PART_NAMES:
        a = link(name, sol[name], mats[name]) if len(sol[name].faces) else None
        b = link(name + "_shell", shl[name], mats[name], recalc=False) if len(shl[name].faces) else None
        if a and b:
            join(a, [b])
        elif b:
            b.name = name
    it, ln, tb, sb, rb = (bmesh.new() for _ in range(5))
    build_interior(it, tb, sb, rb if ACCENT_IS_RED else it)  # noqa: F821  v16: red cars get red seat and door inserts
    build_lining(ln)
    join(link("Interior", it, INTERIOR), [link("Interior_lining", ln, INTERIOR, recalc=False)])  # noqa: F821
    link("InteriorTrim", tb, INT_TRIM)  # noqa: F821
    link("Screens", sb, SCREEN)  # noqa: F821
    if len(rb.faces):
        acc = bpy.data.objects.get("Accents")
        ins = link("SeatInserts", rb, ACCENT_RED)  # noqa: F821
        if acc:
            join(acc, [ins])
        else:
            ins.name = "Accents"
    else:
        rb.free()

    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    out_dir = out_dir or os.path.dirname(os.path.abspath(__file__))
    os.makedirs(os.path.join(out_dir, "previews"), exist_ok=True)
    with open(os.path.join(out_dir, "previews", f"{NAME}_report.json"), "w", encoding="utf-8") as fh:  # noqa: F821
        json.dump(report(objs), fh, indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, f"{NAME}.blend"))  # noqa: F821
