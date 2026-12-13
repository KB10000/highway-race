"""CHRONOS X-04 'rewind roadster' (Project EXOTIC, Abdur 2026-12-13). Original fictional design.

Premium retro-futurist deep-teal GT coupe with brushed champagne-brass edges and timepiece motifs:
long sculpted bonnet, two inset circular / slit composite headlights, deep central front recess with
fine horizontal fins, flowing roof with a sharp shoulder and squared rear deck, a strong sharp
character line, brass segmented trim at the edges only, a recessed segmented annular reactor in the
tail (see the report: the brief's u=.87 centre lies 0.6 m inside the shell, so it sits at that
height in the tail face), round segmented rear lamps, dark diffuser, flush animated side coil
housings at u=.66, 19-inch five split-spoke rims with gold pinstripes. Shape data: "CHRONOS".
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
G = ex.GEO["CHRONOS"]
M = G["modules"]
kit["configure"](ex.make_spec("CHRONOS", "ChronosX04", kit, {
    "NOSE_R": 0.16, "NOSE_CAPW": 0.86, "NOSE_CAPH": 0.80, "NOSE_ZC": 0.45, "TAIL_R": 0.05, "TAIL_CAPH": 0.94,
    "NOSE_LIFT": 0.06, "TAIL_LIFT": 0.12, "WAIST": 0.50, "ROCKER": 0.93, "FLOOR": 0.82, "SHOULDER_IN": 0.95,
    "HARD": (5, 7), "SMOOTH_ANGLE": 26.0, "CHAR_LINE": 0.70, "TUMBLE_BASE": 0.86,
    "HOOD_CREASES": ((0.26, 0.36, 0.010),),
    "RIM_STYLE": "split", "RIM_SPOKES": 5, "RIM_PAIR": (-0.10, 0.10), "RIM_RGB": (0.10, 0.10, 0.11),
    "CALIPER_RGB": (0.72, 0.52, 0.22), "DLO_STYLE": "chrome", "HANDLE_STYLE": "chrome", "MIRROR_CHROME": True,
    "ARCH_SKIN": 0.10,
}))
BRASS = ex.new_mat("Brass", (0.62, 0.45, 0.22), 0.95, 0.35)
k["CHROME"] = BRASS  # brushed champagne brass replaces chrome on this car (edges, DLO, handles)
ACC = ex.new_mat("AccentGold", ex.srgb(G["accent"]), 0.0, 0.3)
L = k["L"]


def build_front(sol, shl):
    TR = shl["Trim"]
    # two inset composite headlights each side: a round projector + a slit DRL, in a dark recess
    k["lamp_unit"](sol, [(0.50, 0.50), (0.76, 0.51), (0.76, 0.60), (0.50, 0.61)], 0.0,
                   lenses=((0.57, 0.555, 0.038), (0.67, 0.555, 0.034)),
                   drl=([(0.51, 0.592), (0.74, 0.586), (0.74, 0.595), (0.51, 0.601)],))
    # deep central recess with fine horizontal brass fins
    out = [(-0.40, 0.30), (0.40, 0.30), (0.44, 0.40), (0.40, 0.52), (-0.40, 0.52), (-0.44, 0.40)]
    k["on_face"](sol["GrilleMesh"], out, 0.0, 0.004, mirror=False)
    for i in range(7):
        z = 0.32 + 0.028 * i
        k["on_face"](sol["Chrome"], [(-0.39, z), (0.39, z), (0.39, z + 0.006), (-0.39, z + 0.006)], 0.0, 0.012, mirror=False)
    k["face_line"](sol["Chrome"], out + out[:1], 0.0, w=0.008) if "face_line" in k else None
    k["on_face"](sol["Trim"], [(0.48, 0.26), (0.66, 0.27), (0.64, 0.32), (0.48, 0.32)], 0.0, 0.004)


def build_rear(sol, shl):
    TR = shl["Trim"]
    zt = k["top_z"](L)
    k["trunk_lid"](sol["Trim"], 0.45, 0.58, deck=False)
    # round segmented rear lamps at the corners, mirroring instrument markings
    lat_l, z_l = 0.66, zt - 0.14
    for s in (1, -1):
        cx = s * lat_l
        ye = k["end_y"](L, cx, z_l)
        ex.annulus(TAIL_BM, (cx, ye + 0.006, z_l), "Y", 0.055, 0.085, 0.012, n=36, segments=12, gap=0.09)
        ex.annulus(sol["Chrome"], (cx, ye + 0.002, z_l), "Y", 0.085, 0.095, 0.014, n=36)
    k["on_face"](sol["Trim"], [(-0.70, 0.18), (0.70, 0.18), (0.64, 0.34), (-0.64, 0.34)], L, 0.010, mirror=False)
    k["deck_lip"](sol["Spoiler"], depth=0.08, lat=0.62, rise=0.015)


TAIL_BM = bmesh.new()


def build_extra(sol, shl):
    y = k["y_of"]
    # ---- ChronoCore: recessed segmented annular reactor at z=.57, diameter .46, in the tail face
    zc, rc = M["ringZ"], M["ringDiameter"] / 2
    ye = k["end_y"](L, 0.0, zc)
    rec, bez, seg = bmesh.new(), bmesh.new(), bmesh.new()
    k["cylinder"](rec, rc + 0.01, 0.06, "Y", (0.0, ye - 0.065, zc), segments=40)  # dark recess backing
    ex.annulus(bez, (0.0, ye + 0.004, zc), "Y", rc, rc + 0.035, 0.02, n=48)
    ex.annulus(seg, (0.0, ye - 0.025, zc), "Y", rc * 0.55, rc * 0.90, 0.015, n=48, segments=12, gap=0.10)
    k["cylinder"](seg, rc * 0.22, 0.012, "Y", (0.0, ye - 0.02, zc), segments=24)
    k["link"]("ChronoRecess", rec, k["TRIM"])
    k["link"]("ChronoBezel", bez, BRASS)
    ex.module(k, "ChronoCore", seg, ACC, (0.0, ye - 0.025, zc), deploy=(0.0, 360.0, 0.0), anim=0.6,
              limits={"spin": "client-only, cosmetic"})
    ex.attach("ChronoCore", (0.0, ye, zc), (0, 1, 0))
    # ---- side coil housings (u=.66, |x|=.88, flush): brass frame with animated gold segments
    xc = M["sideCoilU"] * L
    for s, nm in ((1, "L"), (-1, "R")):
        z0, z1 = k["SILL"] + 0.16, k["shoulder_z"](xc) - 0.14
        k["side_pad"](sol["Trim"], xc - 0.16, xc + 0.16, z0, z1, s, out=0.002, nx=6, nz=6, round_ends=False)
        k["side_pad"](sol["Chrome"], xc - 0.17, xc - 0.15, z0, z1, s, out=0.006, nx=2, nz=6, round_ends=False)
        k["side_pad"](sol["Chrome"], xc + 0.15, xc + 0.17, z0, z1, s, out=0.006, nx=2, nz=6, round_ends=False)
        coil = bmesh.new()
        for i in range(6):
            za = z0 + 0.02 + (z1 - z0 - 0.04) * i / 6
            k["side_pad"](coil, xc - 0.13, xc + 0.13, za + 0.006, za + (z1 - z0 - 0.04) / 6 - 0.006, s, out=0.006, nx=4,
                          nz=2, round_ends=False)
        lat = k["body_lat_at"](xc, 0.5 * (z0 + z1))
        ex.module(k, f"ChronoCoil{nm}", coil, ACC, (s * lat, y(xc), 0.5 * (z0 + z1)), limits={"glow": "client-only"})
        ex.attach(f"ChronoCoil{nm}", (s * lat, y(xc), 0.5 * (z0 + z1)), (s, 0, 0))
    # gold pinstripe along the character line
    k["side_line"](sol["Chrome"], k["X_FRONT"] + 0.45, k["shoulder_z"](k["X_FRONT"] + 0.45) - 0.07,
                   k["X_REAR"] - 0.45, k["shoulder_z"](k["X_REAR"] - 0.45) - 0.07, 1, w=0.005, d=0.002, n=24)
    k["side_line"](sol["Chrome"], k["X_FRONT"] + 0.45, k["shoulder_z"](k["X_FRONT"] + 0.45) - 0.07,
                   k["X_REAR"] - 0.45, k["shoulder_z"](k["X_REAR"] - 0.45) - 0.07, -1, w=0.005, d=0.002, n=24)
    k["link"]("RearLampRings", TAIL_BM, k["TAIL"])
    ex.future_dress(k, ACC, front=(0.50, 0.590, 0.597))
    ex.cabin_extras(k, ACC, "dial")
    ex.write_attach(k)


kit["run"](build_front, build_rear, build_extra)
