"""Project EXOTIC shared layer over carkit_abdur.py (Abdur, 2026-12-13).

Four original fictional vehicles (AETHER X-01, HAVOC X-02, NULL X-03, CHRONOS X-04). The body is
driven by the brief's own shape data (art/reference/Abdur/Exotic_Production/geometry.json), not by
real-car presets:
  * stations [u, halfWidth, shoulderZ, centerDeckZ] -> the kit's half_width / shoulder_z / top_z,
    each a shape-preserving monotone cubic (Fritsch-Carlson PCHIP) along the car, so no overshoot
  * roof [u, halfWidth, crownZ] -> the centreline crown over the cabin and the roof-rail width
    (SECTION_FN narrows the greenhouse to the roof half-width)
  * wheel centres, tyre sizes, tracks from the brief's formulas (derived_geometry.json)
Ability modules (wings, lift pods, thrusters, turret, emitters, pods, cores, coils) are separate
objects whose ORIGIN IS THE PIVOT, with their animation limits stored as custom properties:
  rest_euler_deg, deploy_euler_deg, deploy_offset_m, anim_s, limits (json string).
Attachments (semantic names from the brief) are collected in ATTACH and written to
previews/<NAME>_attach.json (Blender metres, direction unit vectors).
Blender: 1 unit = 1 m, nose -Y, Z up, physical left +X (the kit's LHD driver side).
"""

import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
GEO_PATH = os.path.join(REPO, "art", "reference", "Abdur", "Exotic_Production", "geometry.json")
GEO = json.load(open(GEO_PATH, encoding="utf-8"))["cars"]
KIT_PATH = os.path.join(HERE, "carkit_abdur.py")

ATTACH = {}
MODULES = []


def load_kit():
    kit = {"__name__": "carkit", "__file__": KIT_PATH}
    exec(compile(open(KIT_PATH, encoding="utf-8").read(), KIT_PATH, "exec"), kit)
    return kit


def srgb(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def tyre(t):
    """(width m, diameter m) of [w_mm, aspect, rim_in] by the brief's formula."""
    w, a, r = t
    return w / 1000, r * 0.0254 + 2 * w * a / 100000


def pchip_fn(pts):
    """Shape-preserving piecewise cubic through (x, y) knots (Fritsch-Carlson)."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    n = len(xs)
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for k in range(1, n - 1):
        if d[k - 1] * d[k] <= 0:
            m[k] = 0.0
        else:
            w1, w2 = 2 * h[k] + h[k - 1], h[k] + 2 * h[k - 1]
            m[k] = (w1 + w2) / (w1 / d[k - 1] + w2 / d[k])

    def f(x):
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = 0
        while xs[i + 1] < x:
            i += 1
        t = (x - xs[i]) / h[i]
        t2, t3 = t * t, t * t * t
        return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
                + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])

    return f


def make_spec(car, name, kit, extra):
    """SPEC for the kit from geometry.json; `extra` holds per-car styling keys (and may override)."""
    g = GEO[car]
    L, W, H, B, FO = g["length"], g["width"], g["height"], g["wheelbase"], g["frontOverhang"]
    st, rf = g["stations"], g["roof"]
    wf, df = tyre(g["frontTire"])
    wr, dr = tyre(g["rearTire"])
    char = extra.get("CHAR_LINE", 0.0)
    wscale = (1 / 1.014 if char else 1 / 0.99) * extra.get("W_TRIM", 1.0)  # widest section point 1.014 / 0.99 x hw
    hw_f = pchip_fn([(u * L, hw * wscale) for u, hw, _, _ in st])
    sh_f = pchip_fn([(u * L, s) for u, _, s, _ in st])
    dk_f = pchip_fn([(u * L, dk) for u, _, _, dk in st])
    rc_f = pchip_fn([(u * L, c) for u, _, c in rf])
    rw_f = pchip_fn([(u * L, w) for u, w, _ in rf])
    r0, r1 = rf[0][0] * L, rf[-1][0] * L

    def top_z(x):
        z = dk_f(x)
        if r0 <= x <= r1:
            z = max(z, rc_f(x))
        return min(z, H)

    def half_width(x):
        return hw_f(x)

    def shoulder_z(x):
        return sh_f(x)

    R = max(df, dr) / 2
    zf = 2 * R + extra.get("ARCH_SKIN", 0.10)  # fender crown over the tyre: the arch cut must leave a skin
    axles = (FO, FO + B)
    inner = min(g["frontTrack"] - wf, g["rearTrack"] - wr) / 2 - 0.08
    sm = kit["smoothstep"]

    def arch_lift(x, pts):
        """Wheel-arch blisters: the brief's seed shoulders sit below the tyre tops, so the outer
        section (outboard of the tyre's inner face) is raised to the fender crown over each axle and
        blended out over 0.35 m; the hood / deck between the fenders keeps its seed height."""
        wa = max(sm((R + 0.35 - abs(x - a)) / 0.35) for a in axles)
        if wa <= 0:
            return pts
        out = list(pts)
        for i in range(4, len(out)):
            px, pz = out[i]
            wl = sm((px - inner) / 0.14)
            if wl > 0 and pz < zf:
                out[i] = (px, pz + (zf - pz) * wa * wl)
        return out

    def roof_section(x, pts):
        """Narrow the greenhouse to the roof half-width (blend by the kit's greenhouse weight)."""
        pts = arch_lift(x, pts)
        if not (r0 < x < r1):
            user = extra.get("SECTION_FN2")
            return user(x, pts) if user else pts
        gw = kit["greenhouse"](x)
        if gw <= 0:
            user = extra.get("SECTION_FN2")
            return user(x, pts) if user else pts
        rw = rw_f(x)
        out = list(pts)
        for i, k in ((8, 1.12), (9, 1.0), (10, 0.55)):
            px, pz = out[i]
            out[i] = (px + (min(px, k * rw) - px) * gw, pz)
        user = extra.get("SECTION_FN2")
        return user(x, out) if user else out

    # glass from the roof knots: windscreen = first rising knot, rear glass = last falling knot
    ws = (r0 + 0.06, rf[1][0] * L + 0.03)
    rg = (rf[-2][0] * L + 0.02, r1 - 0.05)
    side = ((ws[0] + 0.28, rg[0] + 0.12),)
    spec = {
        "NAME": name, "L": L, "W": W, "H": H, "WB": B, "FRONT_OH": FO,
        "TRACK_F": g["frontTrack"], "TRACK_R": g["rearTrack"],
        "TYRE_R": max(df, dr) / 2, "TYRE_W": wf, "TYRE_W_REAR": wr, "RIM_R": g["frontTire"][2] * 0.0254 / 2,
        "SIDE_TOP": [(x, top_z(x)) for x in [L * i / 120 for i in range(121)]],
        "PLAN_REAR": [(1.0, 1.0), (L, 1.0)], "NOSE_K": 1.0, "NOSE_RUN": 0.3, "TAIL_ROUND": 0.01,
        "SILL": g["clearance"], "FENDER": 0.0,
        "BELT": (sh_f(0.5 * L), 0.0, 1.0, 1.0),
        "WINDSCREEN": ws, "REAR_GLASS": rg, "SIDE_GLASS": side, "BPILLAR": None,
        "DOOR_LINES": ((ws[0] + 0.10, None), (side[0][1] + 0.06, None)),
        "MIRROR_X": ws[0] + 0.16, "REAR_SEATS": False, "LHD": True,
        "PAINT_RGB": srgb(g["paint"]), "SECTION_FN": roof_section,
        "top_z": top_z, "half_width": half_width, "shoulder_z": shoulder_z,
        "FRONT_SEAM": False, "REAR_SEAM": False, "MARKERS": False, "FUEL_DOOR": False, "ANTENNA": False,
    }
    def cut_arches(body_obj):
        """Outboard-only wheel openings. These bodies are lower than the tyre tops between the
        fenders, so the kit's full-width cutter (2.6 m long) would punch holes through the hood and
        deck. One cutter object per axle = two short cylinders, each from the tyre's inner face
        (minus 5 cm) outward; same check-and-retry as the kit."""
        done = set()
        for _, (cx, cy, cz) in kit["wheel_centres"]().items():
            key = (round(cy, 4), round(cz, 4))
            if key in done:
                continue
            done.add(key)
            tw = kit["tyre_w"](cy)
            x_in = abs(cx) - tw / 2 - 0.05
            for radius, segs, solver in ((R + 0.045, 48, "EXACT"), (R + 0.048, 47, "EXACT"), (R + 0.045, 48, "FLOAT")):
                before = body_obj.data.copy()
                n0 = len(before.polygons)
                cut = bmesh.new()
                for s in (1, -1):
                    kit["cylinder"](cut, radius, 1.4 - x_in, "X", (s * 0.5 * (x_in + 1.4), cy, cz), segments=segs)
                me = bpy.data.meshes.new("ArchCut")
                cut.to_mesh(me)
                cut.free()
                tool = bpy.data.objects.new("ArchCut", me)
                bpy.context.collection.objects.link(tool)
                bpy.context.view_layer.objects.active = body_obj
                mod = body_obj.modifiers.new("Arch", "BOOLEAN")
                mod.operation, mod.object, mod.solver = "DIFFERENCE", tool, solver
                bpy.ops.object.modifier_apply(modifier=mod.name)
                bpy.data.objects.remove(tool, do_unlink=True)
                bpy.data.meshes.remove(me)
                if len(body_obj.data.polygons) > 0.8 * n0:
                    bpy.data.meshes.remove(before)
                    break
                bad = body_obj.data
                body_obj.data = before
                bpy.data.meshes.remove(bad)

    spec["cut_arches"] = cut_arches
    spec.update({k: v for k, v in extra.items() if k != "SECTION_FN2"})
    return spec


def u2x(kit, u):
    return u * kit["L"]


def u2y(kit, u):
    return kit["y_of"](u * kit["L"])


# ---------------------------------------------------------------- objects
def new_mat(name, rgb, metal=0.0, rough=0.5, alpha=1.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, alpha)
    m.metallic, m.roughness = metal, rough
    return m


def module(kit, name, bm, material, pivot, rest=(0, 0, 0), deploy=None, offset=(0, 0, 0), anim=0.8, limits=None,
           parent=None, recalc=True):
    """Link bm (built in car space) as an object whose origin is `pivot`; rest/deploy are XYZ euler
    degrees about the pivot. The mesh is built in its REST pose by the caller."""
    ob = kit["link"](name, bm, material, recalc=recalc)
    pv = Vector(pivot)
    ob.data.transform(Matrix.Translation(-pv))
    ob.location = pv
    # store the rest pose as the object's own rotation: un-rotate the mesh, rotate the object
    from mathutils import Euler
    r = Euler([math.radians(a) for a in rest], "XYZ").to_matrix().to_4x4()
    ob.data.transform(r.inverted())
    ob.rotation_euler = Euler([math.radians(a) for a in rest], "XYZ")
    ob["pivot_m"] = list(pivot)
    ob["rest_euler_deg"] = list(rest)
    ob["deploy_euler_deg"] = list(deploy if deploy is not None else rest)
    ob["deploy_offset_m"] = list(offset)
    ob["anim_s"] = anim
    ob["limits"] = json.dumps(limits or {})
    if parent is not None:
        ob["follows"] = parent
    kit["shade_smooth"](ob, 35.0)
    MODULES.append(name)
    return ob


def attach(name, pos, direction=(0, 0, -1), follows=None):
    ATTACH[name] = {"pos_m": [round(c, 4) for c in pos], "dir": [round(c, 4) for c in direction], "follows": follows}


def set_state(t):
    """0 = rest (stowed), 1 = deployed. Follower parts take their leader's pose."""
    from mathutils import Euler
    obs = {n: bpy.data.objects.get(n) for n in MODULES}
    for n, ob in obs.items():
        if ob is None or ob.get("follows"):
            continue
        r0, r1 = Vector(ob["rest_euler_deg"]), Vector(ob["deploy_euler_deg"])
        e = r0 + (r1 - r0) * t
        ob.rotation_euler = Euler([math.radians(a) for a in e], "XYZ")
        ob.location = Vector(ob["pivot_m"]) + Vector(ob["deploy_offset_m"]) * t
    for n, ob in obs.items():
        if ob is not None and ob.get("follows") and obs.get(ob["follows"]):
            ld = obs[ob["follows"]]
            ob.rotation_euler = ld.rotation_euler.copy()
            ob.location = Vector(ob["pivot_m"]) + (ld.location - Vector(ld["pivot_m"]))


# ---------------------------------------------------------------- primitives
def loft(bm, sections, cap=True):
    """Closed loft through equal-length vertex loops (list of lists of (x, y, z))."""
    rings = [[bm.verts.new(p) for p in s] for s in sections]
    n = len(sections[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return rings


def ngon_ring(c, axis, r, n, phase=0.0):
    """Loop of n points of radius r round centre c in the plane normal to axis 'X'|'Y'|'Z'."""
    out = []
    for i in range(n):
        a = phase + 2 * math.pi * i / n
        ca, sa = r * math.cos(a), r * math.sin(a)
        if axis == "Y":
            out.append((c[0] + ca, c[1], c[2] + sa))
        elif axis == "X":
            out.append((c[0], c[1] + ca, c[2] + sa))
        else:
            out.append((c[0] + ca, c[1] + sa, c[2]))
    return out


def tube(bm, c0, c1, r, n=12):
    """Closed cylinder between two points (any direction)."""
    a, b = Vector(c0), Vector(c1)
    ax = (b - a).normalized()
    t = ax.orthogonal().normalized()
    u = ax.cross(t)
    ring = lambda c: [tuple(c + r * (math.cos(2 * math.pi * i / n) * t + math.sin(2 * math.pi * i / n) * u))  # noqa: E731
                      for i in range(n)]
    loft(bm, [ring(a), ring(b)])


def annulus(bm, c, axis, r_in, r_out, depth, n=32, segments=None, gap=0.0):
    """Ring (optionally cut into `segments` pieces with angular `gap` radians) of given depth along axis."""
    pieces = [(0.0, 2 * math.pi)] if not segments else [
        (2 * math.pi * k / segments + gap / 2, 2 * math.pi * (k + 1) / segments - gap / 2) for k in range(segments)]
    off = {"X": Vector((depth / 2, 0, 0)), "Y": Vector((0, depth / 2, 0)), "Z": Vector((0, 0, depth / 2))}[axis]
    cv = Vector(c)

    def pt(r, a, s):
        ca, sa = r * math.cos(a), r * math.sin(a)
        v = {"X": Vector((0, ca, sa)), "Y": Vector((ca, 0, sa)), "Z": Vector((ca, sa, 0))}[axis]
        return tuple(cv + v + off * s)

    for a0, a1 in pieces:
        k = max(2, int(n * (a1 - a0) / (2 * math.pi)) + 1)
        angs = [a0 + (a1 - a0) * i / (k - 1) for i in range(k)]
        if not segments:
            angs = angs[:-1]
        loops = [[pt(r, a, s) for a in angs] for r, s in ((r_out, 1), (r_out, -1), (r_in, -1), (r_in, 1))]
        V = [[bm.verts.new(p) for p in lp] for lp in loops]
        m = len(angs)
        rng = range(m) if not segments else range(m - 1)
        for i in rng:
            j = (i + 1) % m
            for q in range(4):
                a, b = V[q], V[(q + 1) % 4]
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if segments:
            bm.faces.new([V[q][0] for q in range(4)])
            bm.faces.new([V[q][m - 1] for q in reversed(range(4))])


def wing_bm(span, root_c, tip_c, sweep, t_root, t_tip, side, root_off=0.0, arm_c=0.14):
    """Swept tapered wing: root at the origin, span along side*X, chord from leading edge rearward
    (+Y). Six-point faceted airfoil; tip has a raked closing face. root_off > 0: a narrow hinge arm
    (chord arm_c) carries the panel out to root_off, so the deployed panel clears the tyre."""
    bm = bmesh.new()

    def sec(x, le, c, t):
        return [(side * x, le, 0.0), (side * x, le + 0.18 * c, 0.55 * t), (side * x, le + 0.55 * c, 0.5 * t),
                (side * x, le + c, 0.08 * t), (side * x, le + 0.55 * c, -0.35 * t), (side * x, le + 0.18 * c, -0.4 * t)]

    run = span - root_off
    secs = [sec(root_off + run * f, sweep * f, root_c + (tip_c - root_c) * f, t_root + (t_tip - t_root) * f)
            for f in (0.0, 0.35, 0.7, 1.0)]
    if root_off > 0:
        secs = [sec(0.0, 0.0, arm_c, t_root * 1.2), sec(root_off - 0.02, 0.0, arm_c, t_root * 1.2)] + secs
    rings = loft(bm, secs if side > 0 else [list(reversed(s)) for s in secs])
    return bm


def frustum(bm, c, axis, r0, r1, depth, n=8, phase=math.pi / 8):
    """Faceted ring housing (n-gon) along axis from c-depth/2 (r0) to c+depth/2 (r1)."""
    cv = Vector(c)
    d = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}[axis] * depth / 2
    loft(bm, [ngon_ring(tuple(cv - d), axis, r0, n, phase), ngon_ring(tuple(cv + d), axis, r1, n, phase)])


def write_attach(kit):
    path = os.path.join(HERE, "previews", f"{kit['NAME']}_attach.json")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    mods = {}
    for n in MODULES:
        ob = bpy.data.objects.get(n)
        if ob is None:
            continue
        mods[n] = {k: (json.loads(ob[k]) if k == "limits" else (list(ob[k]) if hasattr(ob[k], "__len__") and not isinstance(ob[k], str) else ob[k]))
                   for k in ("pivot_m", "rest_euler_deg", "deploy_euler_deg", "deploy_offset_m", "anim_s", "limits")}
        if ob.get("follows"):
            mods[n]["follows"] = ob["follows"]
    wc = {}
    for k, (x, y, z) in kit["wheel_centres"]().items():
        # the kit names wheels by sign of x; the brief: physical left is +X
        wc[("front" if y < 0 else "rear") + ("L" if x > 0 else "R")] = [round(x, 4), round(y, 4), round(z, 4)]
    with open(path, "w", encoding="utf-8") as fh:
        json.dump({"car": kit["NAME"], "attachments": ATTACH, "modules": mods, "wheel_centres_m": wc,
                   "seat_driver_m": SEAT.get("driver"), "notes": "Blender metres, origin ground midway between axles"},
                  fh, indent=1)


SEAT = {}


def cabin_extras(kit, accent_mat, style):
    """Per-car cockpit additions on top of the kit's v16 cabin (two seats, dash, wheel, console):
    a wide centre drive display and an instrument strip in the accent colour (UI text is drawn in
    game by SurfaceGui; these are the lit screen surfaces), plus style pieces."""
    k = kit
    xw = k["WINDSCREEN"][0]
    xd = xw + 0.12
    zt = k["shoulder_z"](xd + 0.20)
    y = k["y_of"]
    lat_d = 0.36 * min(1.0, k["half_width"](xw + 1.08) / 0.85)
    SEAT["driver"] = [round(lat_d, 3), round(y(xw + 1.08), 3), round(k["SILL"] + 0.06 + 0.30, 3)]
    glow = bmesh.new()
    trim = bmesh.new()
    k["box"](glow, (0.30, 0.006, 0.010), (lat_d, y(xd + 0.508), zt - 0.045))  # instrument light strip
    k["box"](glow, (0.24, 0.006, 0.006), (0.0, y(xd + 0.47) + 0.03, zt + 0.115))  # centre display top edge
    if style == "yoke":  # AETHER: aircraft-inspired yoke grips over the wheel rim
        wc = (lat_d, y(xd + 0.76) - 0.02, zt - 0.10)
        for s in (-1, 1):
            tube(trim, (wc[0] + s * 0.17, wc[1], wc[2] - 0.07), (wc[0] + s * 0.20, wc[1], wc[2] + 0.08), 0.022, 10)
        k["box"](trim, (0.42, 0.03, 0.03), (wc[0], wc[1], wc[2] - 0.075))
    elif style == "cage":  # HAVOC: roll-cage hoop behind the seats and A-pillar tubes kept off the sightline
        xb = xw + 1.62
        hw = k["half_width"](xb) * 0.70
        zr = k["top_z"](xb) - 0.10
        zf = k["SILL"] + 0.08
        for s in (-1, 1):
            tube(trim, (s * hw, y(xb), zf), (s * hw * 0.92, y(xb), zr), 0.022, 10)
            tube(trim, (s * hw * 0.92, y(xb), zr), (s * hw * 0.85, y(xw + 0.45), zt + 0.05), 0.02, 10)
        tube(trim, (-hw * 0.92, y(xb), zr), (hw * 0.92, y(xb), zr), 0.022, 10)
        for i in range(5):  # tactical mode selector + directional status LEDs
            k["box"](glow, (0.018, 0.008, 0.012), (-0.08 + 0.04 * i, y(xd + 0.585), zt - 0.24))
    elif style == "dial":  # CHRONOS: brushed-brass rotary selector and analogue-style clock ring
        k["cylinder"](trim, 0.045, 0.03, "Z", (0.0, y(xd + 0.92), k["SILL"] + 0.06 + 0.31), segments=24)
        annulus(trim, (0.0, y(xd + 0.585) + 0.004, zt - 0.10), "Y", 0.05, 0.062, 0.01, n=32)
        annulus(glow, (0.0, y(xd + 0.585) + 0.006, zt - 0.10), "Y", 0.036, 0.045, 0.006, n=24, segments=12, gap=0.12)
    elif style == "hud":  # NULL: HUD combiner strip at the windscreen base, centre speed display
        k["box"](glow, (0.36, 0.004, 0.05), (lat_d, y(xw + 0.10), zt + 0.03))
    k["link"]("CabinGlow", glow, accent_mat)
    if len(trim.faces):
        k["link"]("CabinTrim", trim, k["INT_TRIM"])
    else:
        trim.free()


def reset():
    """Call at the top of each car script: the batch builds several cars in one Blender process."""
    ATTACH.clear()
    MODULES.clear()
    SEAT.clear()


def future_dress(kit, glow_mat, front=None, rear=None, sill=True, hubs=True):
    """Futuristic dressing (Abdur 2026-12-13: "make it look more futuristic"), one glow mesh:
    front / rear: (half_lat, z0, z1) full-width light bar on the nose / tail face linking the lamps;
    sill: a thin light blade along each rocker between the arches; hubs: a lit ring round each hub."""
    k = kit
    bm = bmesh.new()
    if front:
        hl, z0, z1 = front
        k["on_face"](bm, [(-hl, z0), (hl, z0), (hl, z1), (-hl, z1)], 0.0, 0.014, mirror=False)
    if rear:
        hl, z0, z1 = rear
        k["on_face"](bm, [(-hl, z0), (hl, z0), (hl, z1), (-hl, z1)], k["L"], 0.014, mirror=False)
    if sill:
        R = k["TYRE_R"]
        xa, xb = k["X_FRONT"] + R + 0.16, k["X_REAR"] - R - 0.16
        for s in (1, -1):
            z = k["SILL"] + 0.07
            k["side_pad"](bm, xa, xb, z, z + 0.014, s, out=0.012, nx=12, nz=2, round_ends=True)
    if hubs:
        for _, c in k["wheel_centres"]().items():
            s = 1 if c[0] > 0 else -1
            face = k["rim_face"](c, s)
            annulus(bm, (face - s * 0.02, c[1], c[2]), "X", 0.085, 0.10, 0.012, n=24)
    k["link"]("FutureGlow", bm, glow_mat)
