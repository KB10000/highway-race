"""AETHER X-01 'skybreaker' (Project EXOTIC, Abdur 2026-12-13). Original fictional design.

Silver-white swept-wing hypercar: pointed low central nose, thin wedge splitter, bifurcated boomerang
headlights over dark recesses, side air tunnels behind the doors, narrow teardrop cabin, deep
diffuser, twin faceted rear thruster housings, wings folded into rear shoulder pockets (separate
pivoted parts), four recessed lift pods under the floor. Shape data: geometry.json "AETHER".
Render: blender-launcher.exe -b --factory-startup --python render_car_abdur.py -- exotic_aether_abdur.py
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
G = ex.GEO["AETHER"]
M = G["modules"]
kit["configure"](ex.make_spec("AETHER", "AetherX01", kit, {
    "NOSE_R": 0.20, "NOSE_CAPW": 0.80, "NOSE_CAPH": 0.70, "NOSE_ZC": 0.45, "TAIL_R": 0.10, "TAIL_CAPH": 0.90,
    "NOSE_LIFT": 0.05, "TAIL_LIFT": 0.10, "WAIST": 0.45, "ROCKER": 0.90, "FLOOR": 0.80, "SHOULDER_IN": 0.93,
    "HARD": (2, 5, 7), "SMOOTH_ANGLE": 22.0, "ROOF_BLACK": True, "W_TRIM": 0.985, "CHAR_LINE": 0.0, "SCOOP": 0.05, "SCOOP_X": 2.9,
    "HOOD_CREASES": ((0.30, 0.42, 0.010),), "TUMBLE_BASE": 0.86,
    "RIM_STYLE": "y", "RIM_SPOKES": 5, "RIM_FORK": 0.22, "RIM_RGB": (0.62, 0.64, 0.67),
    "CALIPER_RGB": (0.10, 0.55, 0.75), "DLO_STYLE": "black", "HANDLE_STYLE": None, "MIRROR_BLACK": True,
}))
ACC = ex.new_mat("AccentCyan", ex.srgb(G["accent"]), 0.0, 0.3)
CERAMIC = ex.new_mat("Ceramic", (0.55, 0.56, 0.57), 0.0, 0.45)
DARKMETAL = ex.new_mat("DarkMetal", (0.05, 0.055, 0.06), 0.9, 0.35)
CARBON = ex.new_mat("Carbon", (0.025, 0.026, 0.03), 0.1, 0.35)
L = k["L"]


def build_front(sol, shl):
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    # bifurcated boomerang signature: an upper stroke and a lower stroke diverging from the inner end
    W(TR, 0.20, 0.42, lambda t: 0.255 + 0.05 * t, lambda t: 0.345 + 0.07 * t, d=0.005, front=True)  # dark recess
    W(HL, 0.22, 0.40, lambda t: 0.322 + 0.065 * t, lambda t: 0.338 + 0.07 * t, d=0.010, front=True)
    W(HL, 0.22, 0.30, lambda t: 0.300 - 0.02 * t, lambda t: 0.314 - 0.015 * t, d=0.010, front=True)
    # pointed central nose: dark centre intake + carbon thin wedge splitter standing proud
    k["on_face"](sol["GrilleMesh"], [(-0.16, 0.20), (0.16, 0.20), (0.10, 0.27), (-0.10, 0.27)], 0.0, 0.008, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], [(-0.15, 0.205), (0.15, 0.205), (0.095, 0.262), (-0.095, 0.262)], 0.0, 0.026, 0.009, 0.014)
    k["on_face"](sol["Accents"], [(-0.56, 0.13), (0.56, 0.13), (0.50, 0.15), (-0.50, 0.15)], 0.0, 0.07, mirror=False)
    for s in (1, -1):  # outboard intakes under the lamps, with a vertical carbon blade
        k["on_face"](sol["Trim"], [(0.30, 0.17), (0.50, 0.20), (0.50, 0.26), (0.32, 0.25)], 0.0, 0.005)
    k["on_face"](sol["Accents"], [(0.40, 0.17), (0.415, 0.17), (0.415, 0.255), (0.40, 0.255)], 0.0, 0.02)


def build_rear(sol, shl):
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    zt = k["top_z"](L)
    W(TR, 0.0, 0.30, lambda t: zt - 0.10, lambda t: zt - 0.05, d=0.005)
    W(TL, 0.05, 0.26, lambda t: zt - 0.085 + 0.01 * t, lambda t: zt - 0.068 + 0.01 * t, d=0.010)  # one thin light blade
    # deep diffuser: dark surround with vertical strakes
    k["on_face"](sol["Trim"], [(-0.74, 0.14), (0.74, 0.14), (0.66, 0.30), (-0.66, 0.30)], L, 0.010, mirror=False)
    for lat in (-0.42, -0.21, 0.0, 0.21, 0.42):
        k["on_face"](sol["Accents"], [(lat - 0.008, 0.14), (lat + 0.008, 0.14), (lat + 0.008, 0.28), (lat - 0.008, 0.28)], L, 0.09,
                     mirror=False)
    k["deck_lip"](sol["Spoiler"], depth=0.12, lat=0.70, rise=0.03)


def build_extra(sol, shl):
    y = k["y_of"]
    # side air tunnels behind the doors: dark recess with a ceramic splitter vane
    x0, x1 = k["SIDE_GLASS"][0][1] + 0.08, k["X_REAR"] - k["TYRE_R"] - 0.10
    for s in (1, -1):
        k["side_pad"](sol["Trim"], x0, x1, 0.30, 0.50, s, out=0.002, nx=10, nz=5, round_ends=False)
        k["side_pad"](sol["Accents"], x0 + 0.04, x1 - 0.02, 0.385, 0.405, s, out=0.018, nx=8, nz=3)
    # ---- wings: root pivot at u=.63, |x|=.79, z=.61; stowed along the rear shoulder pocket
    span = M["deployedSpan"] / 2 - M["wingHingeAbsX"]
    hy, hz = ex.u2y(k, M["wingHingeU"]), M["wingHingeZ"]
    for s, nm in ((1, "L"), (-1, "R")):
        piv = (s * M["wingHingeAbsX"], hy, hz)
        rest = (0.0, 0.0, 90.0 * s)
        dep = (0.0, -8.0 * s, 0.0)
        for part, mat, build in (("Wing", k["PAINT"], lambda: ex.wing_bm(span, M["wingChord"], 0.30, 0.38, 0.05, 0.02, s, root_off=0.26)),
                                 ("WingTip", ACC, None)):
            if build:
                bm = build()
            else:  # tip marker + landing light: a short neon bar on the tip's leading edge
                bm = bmesh.new()
                k["box"](bm, (0.02, 0.16, 0.012), (s * (span + 0.012), 0.38 + 0.10, 0.0))
            bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(rest[2]), 4, "Z"), verts=bm.verts[:])
            bmesh.ops.translate(bm, vec=piv, verts=bm.verts[:])
            ex.module(k, f"{part}{nm}", bm, mat, piv, rest=rest, deploy=dep, anim=0.8,
                      limits={"deploy_s": 0.8, "cover_first_s": 0.25, "span_m": M["deployedSpan"], "dihedral_deg": 8},
                      parent=None if part == "Wing" else f"Wing{nm}")
        ex.attach(f"Wing{nm}", piv, (s, 0, 0))
        ex.attach(f"WingTip{nm}", (s * M["deployedSpan"] / 2, hy + 0.48, hz + span * math.sin(math.radians(8))), (0, -1, 0),
                  follows=f"Wing{nm}")
        # hinge cover: a body-colour panel over the pocket that slides back first
        cv = bmesh.new()
        xa, xb = M["wingHingeU"] * L + 0.02, M["wingHingeU"] * L + 0.66
        lo, hi = sorted((s * 0.42, s * 0.80))
        k["top_patch"](cv, xa, xb, lo, hi, d=0.006, nx=10, nl=6)
        ex.module(k, f"WingCover{nm}", cv, k["PAINT"], (s * 0.61, y(xa), k["top_surface_z"](xa, 0.61) + 0.006),
                  offset=(0, 0.16, 0.012), anim=0.25, recalc=False)
        k["top_line"](shl["Trim"], [(xa - 0.01, s * 0.41), (xb + 0.01, s * 0.41)], w=0.006, d=0.003, mirror=False)
    # ---- rear thrusters: faceted bevelled housings with luminous cores
    th, core = bmesh.new(), bmesh.new()
    ty, tz = ex.u2y(k, M["rearThrusterU"]), M["rearThrusterZ"]
    ye = k["end_y"](L, M["rearThrusterAbsX"], tz)
    for s, nm in ((1, "L"), (-1, "R")):
        c = (s * M["rearThrusterAbsX"], 0.5 * (ty + ye), tz)
        ex.frustum(th, c, "Y", 0.115, 0.13, ye - ty + 0.03, n=8)
        ex.annulus(th, (c[0], ye + 0.02, tz), "Y", 0.085, 0.135, 0.02, n=8)
        k["cylinder"](core, 0.08, 0.02, "Y", (c[0], ye + 0.012, tz), segments=24)
        ex.attach(f"Thruster{nm}", (c[0], ye + 0.03, tz), (0, 1, 0))
    k["link"]("Thrusters", th, DARKMETAL)
    k["link"]("ThrusterCores", core, ACC)
    # ---- lift pods: recessed ceramic heat shields under the floor, inboard of each wheel well
    pods, glow = bmesh.new(), bmesh.new()
    zf = k["SILL"] - 0.005
    for u, fr in zip(M["liftPodU"], ("F", "R")):
        for s, nm in ((1, "L"), (-1, "R")):
            c = (s * 0.50, ex.u2y(k, u), zf)
            ex.annulus(pods, c, "Z", 0.10, 0.16, 0.03, n=24)
            k["cylinder"](glow, 0.10, 0.012, "Z", (c[0], c[1], zf - 0.008), segments=20)
            ex.attach(f"Lift{fr}{nm}", (c[0], c[1], zf - 0.02), (0, 0, -1))
    k["link"]("LiftPods", pods, CERAMIC)
    k["link"]("LiftGlow", glow, ACC)
    ex.future_dress(k, ACC, front=(0.22, 0.326, 0.336))
    ex.cabin_extras(k, ACC, "yoke")
    ex.write_attach(k)


kit["run"](build_front, build_rear, build_extra)
