"""HAVOC X-02 'siege interceptor' (Project EXOTIC, Abdur 2026-12-13). Original fictional design.

Low angular armoured sport-utility interceptor, dark gunmetal with burnt-orange optics: broad
faceted prow, three-part armoured bumper, inset rectangular apertures with angled amber DRLs,
slotted belly plate, squared fender armour round rounded arches, chunky sill plates, recessed hinges,
narrow armoured greenhouse, twin shoulder module bays with hinged lids, stepped tail with a wide red
light strip, rear heat vents and a heat strip. Fictional energy emitter turret (yaw base + pitch
cradle, three glow rings: no real weapon parts), two nose emitters. Shape data: geometry.json "HAVOC".
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import exotic_kit_abdur as ex  # noqa: E402

ex.reset()
kit = ex.load_kit()
k = kit
G = ex.GEO["HAVOC"]
M = G["modules"]
kit["configure"](ex.make_spec("HAVOC", "HavocX02", kit, {
    "NOSE_R": 0.10, "NOSE_CAPW": 0.88, "NOSE_CAPH": 0.86, "NOSE_ZC": 0.50, "TAIL_R": 0.06, "TAIL_CAPH": 0.92,
    "NOSE_LIFT": 0.10, "TAIL_LIFT": 0.14, "WAIST": 0.50, "ROCKER": 0.96, "FLOOR": 0.88, "SHOULDER_IN": 0.96,
    "HARD": (2, 4, 7, 8), "SMOOTH_ANGLE": 20.0, "CHAR_LINE": 0.0, "TUMBLE_BASE": 0.84, "TUMBLE_RAIL": 0.74,
    "HOOD_CREASES": ((0.22, 0.30, 0.014), (0.55, 0.62, 0.010)), "CREASE_W": 0.05,
    "RIM_STYLE": "spoke", "RIM_SPOKES": 5, "RIM_RGB": (0.08, 0.085, 0.09), "RIM_DISH": 0.05, "LUG_NUTS": 6,
    "CALIPER_RGB": (0.85, 0.35, 0.06), "DLO_STYLE": "black", "HANDLE_STYLE": None, "MIRROR_BLACK": True,
    "ROOF_BLACK": True, "ARCH_SKIN": 0.12, "W_TRIM": 0.988,
}))
ACC = ex.new_mat("AccentOrange", ex.srgb(G["accent"]), 0.0, 0.35)
ARMOR = ex.new_mat("Armor", (0.030, 0.034, 0.036), 0.55, 0.42)
DARKMETAL = ex.new_mat("DarkMetal", (0.04, 0.045, 0.05), 0.9, 0.38)
GLOWB = ex.new_mat("GlowBlue", (0.15, 0.55, 1.0), 0.0, 0.3)
L = k["L"]


def build_front(sol, shl):
    TR = shl["Trim"]
    # three-part armoured bumper: a centre ram plate and two corner blocks, chamfered, standing proud
    k["on_face"](sol["Accents"], [(-0.42, 0.26), (0.42, 0.26), (0.46, 0.36), (0.40, 0.46), (-0.40, 0.46), (-0.46, 0.36)],
                 0.0, 0.06, mirror=False)
    k["on_face"](sol["Accents"], [(0.50, 0.28), (0.74, 0.30), (0.76, 0.44), (0.52, 0.46)], 0.0, 0.05)
    # inset rectangular apertures with angled amber DRL blades
    k["on_face"](sol["Trim"], [(0.42, 0.56), (0.74, 0.57), (0.74, 0.68), (0.44, 0.67)], 0.0, 0.004)
    k["on_face"](sol["Headlights"], [(0.47, 0.585), (0.70, 0.60), (0.70, 0.615), (0.47, 0.60)], 0.0, 0.014)
    k["on_face"](sol["Headlights"], [(0.48, 0.63), (0.66, 0.65), (0.66, 0.66), (0.48, 0.645)], 0.0, 0.014)
    # central intake with horizontal armour slats
    k["on_face"](sol["GrilleMesh"], [(-0.34, 0.50), (0.34, 0.50), (0.30, 0.68), (-0.30, 0.68)], 0.0, 0.006, mirror=False)
    for z in (0.53, 0.57, 0.61, 0.65):
        k["on_face"](sol["Accents"], [(-0.32, z), (0.32, z), (0.32, z + 0.012), (-0.32, z + 0.012)], 0.0, 0.02, mirror=False)
    k["wrap_band"](TR, 0.0, 0.50, lambda t: 0.24, lambda t: 0.27 + 0.02 * t, d=0.006, front=True)


def build_rear(sol, shl):
    TL, TR = shl["Taillights"], shl["Trim"]
    zt = k["top_z"](L)
    # stepped tail: a dark step band, the wide red light strip above it
    k["wrap_band"](TR, 0.0, 0.22, lambda t: zt - 0.20, lambda t: zt - 0.12, d=0.008)
    k["wrap_band"](TL, 0.0, 0.18, lambda t: zt - 0.165, lambda t: zt - 0.14, d=0.014)
    k["on_face"](sol["Accents"], [(-0.80, 0.30), (0.80, 0.30), (0.78, 0.48), (-0.78, 0.48)], L, 0.05, mirror=False)
    k["on_face"](sol["Trim"], [(-0.20, 0.52), (0.20, 0.52), (0.20, 0.64), (-0.20, 0.64)], L, 0.006, mirror=False)


def armour_arch(bm, x_axle, s):
    """Squared fender armour round a rounded arch: a top bar and two legs, 18 mm proud."""
    ra = k["TYRE_R"] + 0.07
    zc = k["WHEEL_Z"]
    k["side_pad"](bm, x_axle - ra - 0.08, x_axle + ra + 0.08, zc + ra - 0.02, zc + ra + 0.09, s, out=0.022, nx=10, nz=3,
                  round_ends=False)
    for xa, xb in ((x_axle - ra - 0.08, x_axle - ra + 0.02), (x_axle + ra - 0.02, x_axle + ra + 0.08)):
        k["side_pad"](bm, xa, xb, k["SILL"] + 0.08, zc + ra - 0.02, s, out=0.022, nx=3, nz=6, round_ends=False)


def build_extra(sol, shl):
    y = k["y_of"]
    arm = bmesh.new()
    for s in (1, -1):
        for xa in (k["X_FRONT"], k["X_REAR"]):
            armour_arch(arm, xa, s)
        # chunky sill plate between the arches, recessed hinge blocks on the door's leading edge
        k["side_pad"](arm, k["X_FRONT"] + 0.55, k["X_REAR"] - 0.55, k["SILL"] + 0.06, k["SILL"] + 0.20, s, out=0.03,
                      nx=12, nz=3, round_ends=False)
        for z in (0.62, 0.86):
            k["side_pad"](sol["Trim"], k["WINDSCREEN"][0] + 0.12, k["WINDSCREEN"][0] + 0.20, z, z + 0.07, s, out=0.004,
                          nx=3, nz=3, round_ends=False)
    # slotted belly plate under the nose
    yb0, yb1 = y(0.20), y(k["X_FRONT"] - 0.30)
    k["box"](arm, (1.20, yb1 - yb0, 0.025), (0.0, 0.5 * (yb0 + yb1), k["SILL"] + 0.07))
    for i in range(5):
        k["box"](sol["Trim"], (0.9, 0.02, 0.006), (0.0, yb0 + 0.06 + 0.09 * i, k["SILL"] + 0.057))
    k["link"]("ArmorPlates", arm, ARMOR)
    # rear heat vents on the deck + colour-changing heat strip
    vents, heat = bmesh.new(), bmesh.new()
    xv = k["REAR_GLASS"][1] + 0.08
    for i in range(6):
        k["top_patch"](vents, xv + 0.03 * i, xv + 0.03 * i + 0.012, -0.45, 0.45, d=0.006, nx=2, nl=8)
    k["top_patch"](heat, xv + 0.20, xv + 0.215, -0.50, 0.50, d=0.008, nx=2, nl=10)
    k["link"]("HeatVents", vents, k["TRIM"], recalc=False)
    k["link"]("HeatStrip", heat, ACC, recalc=False)

    # ---- turret: yaw base (pivot u=.55, z=1.45) and pitch cradle; stowed top z=1.67
    ty, tz = ex.u2y(k, M["turretU"]), M["turretPivotZ"]
    zr = k["top_surface_z"](M["turretU"] * L, 0.0)
    base = bmesh.new()
    ex.frustum(base, (0.0, ty, 0.5 * (zr - 0.01 + tz + 0.06)), "Z", M["turretRadius"], M["turretRadius"] * 0.88,
               tz + 0.06 - zr + 0.01, n=12, phase=0.0)
    for s in (1, -1):  # yoke cheeks that carry the pitch trunnion
        k["box"](base, (0.05, 0.22, 0.12), (s * 0.17, ty, tz + 0.10))
    ex.module(k, "TurretYaw", base, ARMOR, (0.0, ty, tz), limits={"yaw_deg": [-170, 170], "slew_deg_s": 180})
    pit, rings = bmesh.new(), bmesh.new()
    pz = tz + 0.12
    # compact faceted emitter body: chamfered box section lofted forward, three glow rings at the muzzle
    sec = lambda yy, w, h: [(-w, yy, pz - h), (w, yy, pz - h), (w + 0.02, yy, pz), (w, yy, pz + h), (-w, yy, pz + h),  # noqa: E731
                            (-w - 0.02, yy, pz)]
    ex.loft(pit, [sec(ty + 0.20, 0.11, 0.08), sec(ty - 0.05, 0.12, 0.09), sec(ty - 0.30, 0.085, 0.065),
                  sec(ty - 0.42, 0.065, 0.05)])
    for i in range(3):
        ex.annulus(rings, (0.0, ty - 0.33 - 0.035 * i, pz), "Y", 0.040, 0.062 - 0.004 * i, 0.012, n=20)
    k["cylinder"](rings, 0.032, 0.02, "Y", (0.0, ty - 0.435, pz), segments=16)
    ex.module(k, "TurretPitch", pit, ARMOR, (0.0, ty, pz), limits={"pitch_deg": [-4, 32], "slew_deg_s": 90})
    ex.module(k, "TurretRings", rings, GLOWB, (0.0, ty, pz), parent="TurretPitch")
    ex.attach("TurretYaw", (0.0, ty, tz), (0, 0, 1))
    ex.attach("TurretPitch", (0.0, ty, pz), (1, 0, 0), follows="TurretYaw")
    ex.attach("RayMuzzle", (0.0, ty - 0.45, pz), (0, -1, 0), follows="TurretPitch")
    # ---- nose emitters (u=.08, |x|=.55, z=.72)
    em, lens = bmesh.new(), bmesh.new()
    xe = M["laserU"] * L
    for s, nm in ((1, "L"), (-1, "R")):
        lat = M["laserAbsX"]
        ye = k["end_y"](0.0, lat, M["laserZ"])
        ex.frustum(em, (s * lat, ye - 0.01, M["laserZ"]), "Y", 0.055, 0.045, 0.08, n=6)
        k["cylinder"](lens, 0.03, 0.012, "Y", (s * lat, ye - 0.052, M["laserZ"]), segments=16)
        ex.attach(f"Laser{nm}", (s * lat, ye - 0.06, M["laserZ"]), (0, -1, 0))
    k["link"]("LaserHousings", em, DARKMETAL)
    k["link"]("LaserLenses", lens, GLOWB)
    # ---- shoulder missile bays (u=.80, |x|=.69, z=1.02): hinged armour lids over fictional glowing capsules
    caps = bmesh.new()
    xm = M["missilePodU"] * L
    for s, nm in ((1, "L"), (-1, "R")):
        lat = M["missilePodAbsX"]
        zs = k["top_surface_z"](xm, lat)
        for i in range(3):
            k["cylinder"](caps, 0.035, 0.30, "Y", (s * (lat - 0.08 + 0.08 * i), y(xm), zs - 0.035), segments=12)
        lid = bmesh.new()
        lo, hi = sorted((s * (lat - 0.15), s * (lat + 0.15)))
        k["top_patch"](lid, xm - 0.20, xm + 0.20, lo, hi, d=0.012, nx=6, nl=5)
        hinge = (s * (lat - 0.15), y(xm), k["top_surface_z"](xm, lat - 0.15) + 0.012)
        ex.module(k, f"MissileLid{nm}", lid, ARMOR, hinge, deploy=(0.0, -70.0 * s, 0.0), anim=0.35, recalc=False,
                  limits={"open_deg": 70})
        ex.attach(f"Missile{nm}", (s * lat, y(xm) - 0.16, zs + 0.02), (0, -0.2, 0.98))
        k["top_line"](shl["Trim"], [(xm - 0.21, s * (lat - 0.16)), (xm + 0.21, s * (lat - 0.16))], w=0.006, d=0.004, mirror=False)
        k["top_line"](shl["Trim"], [(xm - 0.21, s * (lat + 0.16)), (xm + 0.21, s * (lat + 0.16))], w=0.006, d=0.004, mirror=False)
    k["link"]("MissileCapsules", caps, ACC)
    ex.future_dress(k, ACC, front=(0.40, 0.700, 0.712), sill=False)
    ex.cabin_extras(k, ACC, "cage")
    ex.write_attach(k)


kit["run"](build_front, build_rear, build_extra)
