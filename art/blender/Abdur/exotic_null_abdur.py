"""NULL X-03 'dimensional velocity prototype' (Project EXOTIC, Abdur 2026-12-13). Original fictional design.

Obsidian / violet speed wedge: needle nose with a skinny centre split, slashed headlights along the
fender edges, fenders higher than the centre hood, ultra-low central canopy, recessed waist, a
single centred glowing core behind the cabin under a dark glass cowl, twin narrow tapered rear fins,
flush segmented phase-ring bands at u=.32 / .69, turbine-bladed 21-inch rims on staggered tyres.
Shape data: geometry.json "NULL".
"""

import math
import os
import sys

import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import exotic_kit_abdur as ex  # noqa: E402

ex.reset()
kit = ex.load_kit()
k = kit
G = ex.GEO["NULL"]
M = G["modules"]
kit["configure"](ex.make_spec("NULL", "NullX03", kit, {
    "NOSE_R": 0.24, "NOSE_CAPW": 0.70, "NOSE_CAPH": 0.62, "NOSE_ZC": 0.45, "TAIL_R": 0.08, "TAIL_CAPH": 0.92,
    "NOSE_LIFT": 0.03, "TAIL_LIFT": 0.10, "WAIST": 0.42, "ROCKER": 0.90, "FLOOR": 0.80, "SHOULDER_IN": 0.95,
    "HARD": (2, 5, 7), "SMOOTH_ANGLE": 20.0, "ROOF_BLACK": True, "CHAR_LINE": 0.85, "SCOOP": 0.09, "SCOOP_X": 2.55,
    "TUMBLE_BASE": 0.80, "HOOD_CREASES": ((0.18, 0.22, 0.012),),
    "RIM_STYLE": "spoke", "RIM_SPOKES": 12, "RIM_RGB": (0.03, 0.03, 0.035), "RIM_DISH": 0.06, "LUG_NUTS": 5,
    "CALIPER_RGB": (0.35, 0.15, 0.80), "DLO_STYLE": "black", "HANDLE_STYLE": None, "MIRROR_BLACK": True,
    "ARCH_SKIN": 0.09,
}))
ACC = ex.new_mat("AccentViolet", ex.srgb(G["accent"]), 0.0, 0.3)
CARBON = ex.new_mat("Carbon", (0.02, 0.02, 0.026), 0.1, 0.35)
L = k["L"]


def build_front(sol, shl):
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    # slashed headlights: thin blades running from the face back along the fender edges
    W(TR, 0.17, 0.34, lambda t: 0.235 + 0.06 * t, lambda t: 0.262 + 0.065 * t, d=0.005, front=True)
    W(HL, 0.19, 0.32, lambda t: 0.246 + 0.06 * t, lambda t: 0.254 + 0.062 * t, d=0.010, front=True)
    # skinny centre split and a low splitter within the envelope
    k["on_face"](sol["GrilleMesh"], [(-0.025, 0.12), (0.025, 0.12), (0.015, 0.25), (-0.015, 0.25)], 0.0, 0.006, mirror=False)
    k["on_face"](sol["Trim"], [(0.05, 0.11), (0.30, 0.12), (0.28, 0.16), (0.06, 0.17)], 0.0, 0.005)
    k["on_face"](CARB_BM, [(-0.36, 0.088), (0.36, 0.088), (0.32, 0.105), (-0.32, 0.105)], 0.0, 0.05, mirror=False)


def build_rear(sol, shl):
    TL, TR = shl["Taillights"], shl["Trim"]
    zt = k["top_z"](L)
    k["wrap_band"](TR, 0.0, 0.40, lambda t: zt - 0.08, lambda t: zt - 0.03, d=0.005)
    k["wrap_band"](TL, 0.12, 0.34, lambda t: zt - 0.06, lambda t: zt - 0.048, d=0.010)  # split light line
    k["on_face"](sol["Trim"], [(-0.60, 0.12), (0.60, 0.12), (0.52, 0.26), (-0.52, 0.26)], L, 0.012, mirror=False)
    for lat in (-0.30, -0.10, 0.10, 0.30):
        k["on_face"](CARB_BM, [(lat - 0.007, 0.12), (lat + 0.007, 0.12), (lat + 0.007, 0.24), (lat - 0.007, 0.24)], L, 0.08,
                     mirror=False)


CARB_BM = bmesh.new()


def build_extra(sol, shl):
    y = k["y_of"]
    # ---- core (u=.89, z=.43, diameter .38): faceted glowing core in a dark housing ring under a glass cowl
    xc, zc, rc = M["coreU"] * L, M["coreZ"], M["coreDiameter"] / 2
    yc = y(xc)
    core, house, cowl = bmesh.new(), bmesh.new(), bmesh.new()
    res = bmesh.ops.create_icosphere(core, subdivisions=2, radius=rc * 0.78)
    bmesh.ops.translate(core, vec=(0.0, yc, zc), verts=res["verts"])
    zdeck = k["top_surface_z"](xc, 0.0)
    ex.annulus(house, (0.0, yc, zdeck), "Z", rc * 0.98, rc + 0.06, 0.03, n=32)
    for i in range(6):  # segmented containment fins round the core
        a = 2 * math.pi * i / 6
        k["box"](house, (0.02, 0.02, rc * 1.4), (rc * 0.95 * math.cos(a), yc + rc * 0.95 * math.sin(a), zc + 0.04))
    rings = []  # glass cowl: a low dome over the housing
    for f in (0.0, 0.45, 0.8, 1.0):
        r = (rc + 0.04) * math.cos(f * math.pi / 2 * 0.92)
        rings.append(ex.ngon_ring((0.0, yc, zdeck + 0.015 + (zc + rc * 0.82 - zdeck) * math.sin(f * math.pi / 2)), "Z", max(r, 0.03), 24))
    ex.loft(cowl, rings)
    ex.module(k, "PhaseCore", core, ACC, (0.0, yc, zc), anim=0.65, limits={"pulse_hz": [0.5, 2.0]})
    k["link"]("CoreHousing", house, CARBON)
    k["link"]("CoreGlass", cowl, k["GLASS"])
    ex.attach("PhaseCore", (0.0, yc, zc), (0, 1, 0))
    # ---- twin narrow tapered vertical fins (u=.84, |x|=.65)
    fins = bmesh.new()
    xf = M["finU"] * L
    for s in (1, -1):
        lat = M["finAbsX"]
        z0 = k["top_surface_z"](xf, lat) - 0.02
        top = min(G["height"] - 0.10, z0 + 0.30)
        prof = [(y(xf - 0.30), z0), (y(xf + 0.42), z0), (y(xf + 0.40), z0 + 0.06), (y(xf + 0.26), top), (y(xf + 0.12), top)]
        k["prism"](fins, prof, "X", s * lat - 0.012, s * lat + 0.012)
    k["link"]("Fins", fins, k["PAINT"])
    # ---- flush segmented phase-ring bands at u=.32 / .69 (side + over the top, gaps between segments)
    pr = bmesh.new()
    for u in M["phaseRingU"]:
        x = u * L
        for s in (1, -1):
            z_lo, z_hi = k["SILL"] + 0.08, k["shoulder_z"](x) - 0.03
            n = 5
            for i in range(n):
                za = z_lo + (z_hi - z_lo) * i / n + 0.01
                zb = z_lo + (z_hi - z_lo) * (i + 1) / n - 0.01
                k["side_pad"](pr, x - 0.012, x + 0.012, za, zb, s, out=0.003, nx=2, nz=2, round_ends=False)
        ex.attach(f"PhaseRing{int(u * 100)}", (0.0, y(x), 0.4), (0, 0, 1))
    k["link"]("PhaseRings", pr, ACC)
    k["link"]("Splitters", CARB_BM, CARBON)
    zt = k["top_z"](L)
    ex.future_dress(k, ACC, front=(0.17, 0.245, 0.254), rear=(0.12, zt - 0.06, zt - 0.048))
    ex.cabin_extras(k, ACC, "hud")
    ex.write_attach(k)


kit["run"](build_front, build_rear, build_extra)
