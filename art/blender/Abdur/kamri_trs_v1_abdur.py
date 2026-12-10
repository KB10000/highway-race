"""Toyoda Kamri TRS v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Toyota Camry TRD, art/reference/cars/KamriTRS.webp.
Real size, 4 studs per metre: length 4.885 m (19.54 studs), width 1.840 m (7.36), height 1.445 m (5.78),
wheelbase 2.825 m (11.30), front overhang ~1.00 m, tyres 235/40 R19 (0.671 m dia), gloss black
multi-spoke wheels, red calipers.
Signature features: aggressive TRD fascia (wide lower mesh grille, corner fang intakes, thin upper
slot), red accent lip and side-skirt lines, black contrast roof, pedestal wing on the deck,
wrap taillights, dual exhaust tips each side.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- kamri_trs_v1_abdur.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.885
SPEC = {
    "NAME": "KamriTRS_v1",
    "L": L, "W": 1.840, "H": 1.445, "WB": 2.825, "FRONT_OH": 1.00,
    "TRACK_F": 1.590, "TRACK_R": 1.600, "TYRE_R": 0.6706 / 2, "TYRE_W": 0.235, "RIM_R": 0.4826 / 2,
    "SIDE_TOP": [
        (0.00, 0.62), (0.05, 0.70), (0.18, 0.76), (0.45, 0.80), (0.85, 0.84), (1.25, 0.88), (1.60, 0.93),
        (1.85, 1.00), (2.10, 1.15), (2.40, 1.32), (2.70, 1.41), (3.00, 1.445), (3.30, 1.44), (3.60, 1.39),
        (3.85, 1.30), (4.10, 1.15), (4.35, 1.07), (4.60, 1.04), (4.78, 1.02), (L - 0.03, 0.99), (L, 0.96),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.7, 1.0), (4.4, 0.95), (L, 0.88)],
    "NOSE_K": 0.62, "SILL": 0.15, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.13,
    "BELT": (0.95, 0.07, 1.90, 2.0),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.66, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.22, "TAIL_R": 0.14, "FENDER": 0.03, "SCOOP": 0.04, "SCOOP_X": 3.2, "WAIST": 0.50,
    "WINDSCREEN": (1.92, 2.74), "REAR_GLASS": (3.66, 4.18),
    "SIDE_GLASS": ((2.10, 3.02), (3.10, 3.90)), "BPILLAR": (3.02, 3.10),
    "DOOR_LINES": ((1.96, None), (3.06, None), (3.62, 0.68)),
    "MIRROR_X": 2.10,
    "PAINT_RGB": (0.92, 0.92, 0.93),  # wind chill pearl
    "RIM_RGB": (0.03, 0.03, 0.035), "RIM_SPOKES": 6, "RIM_PAIR": (0.0,), "RIM_STYLE": "spoke", "RIM_DISH": 0.045,
    "ACCENT_IS_RED": True,
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.560) - 0.01
    # sharp swept headlights
    k["on_face"](sol["Trim"], [(0.30, 0.572), (hw_f, 0.570), (hw_f, 0.535), (0.36, 0.530)], 0.0, 0.008)
    k["on_face"](sol["Headlights"], [(0.32, 0.565), (hw_f - 0.01, 0.563), (hw_f - 0.01, 0.555), (0.32, 0.558)], 0.0,
                 0.014)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.40, 8), lambda x: 0.535 + 0.13 * x / 0.40,
                        lambda x: 0.570 + 0.13 * x / 0.40, side)
        k["side_strip"](shl["Headlights"], k["linspace"](0.01, 0.38, 8), lambda x: 0.555 + 0.13 * x / 0.40,
                        lambda x: 0.563 + 0.13 * x / 0.40, side, d=0.007)
    # thin upper slot with the badge, wide lower mesh grille, corner fang intakes
    k["on_face"](sol["Trim"], [(-0.26, 0.565), (0.26, 0.565), (0.22, 0.535), (-0.22, 0.535)], 0.0, 0.006, mirror=False)
    k["cylinder"](sol["Chrome"], 0.035, 0.012, "Y", (0.0, k["end_y"](0.0, 0.0, 0.55) - 0.012, 0.55), segments=28)
    lower = [(-0.42, 0.505), (0.42, 0.505), (0.35, 0.255), (-0.35, 0.255)]
    k["on_face"](sol["GrilleMesh"], lower, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], lower, 0.0, 0.042, 0.016, 0.016, kind="hex")
    k["on_face"](sol["Trim"], [(0.45, 0.52), (0.54, 0.47), (0.53, 0.28), (0.47, 0.28), (0.43, 0.40)], 0.0, 0.006)
    k["on_face"](sol["Accents"], [(-0.52, 0.215), (0.52, 0.215), (0.50, 0.232), (-0.50, 0.232)], 0.0, 0.04,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    y = k["y_of"]
    hw_t = k["body_lat_at"](L_, 0.88) - 0.012
    k["on_face"](sol["Taillights"], [(0.40, 0.900), (hw_t, 0.910), (hw_t, 0.850), (0.55, 0.845), (0.44, 0.870)], L_,
                 0.010)
    for side in (1, -1):
        k["side_strip"](shl["Taillights"], k["linspace"](L_ - 0.26, L_ - 0.005, 7), lambda x: 0.852,
                        lambda x: 0.910, side)
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    k["cylinder"](sol["Chrome"], 0.035, 0.012, "Y", (0.0, k["end_y"](k["L"], 0.0, 0.82) + 0.006, 0.82), segments=28)
    # pedestal wing on the deck
    zw = k["top_surface_z"](L_ - 0.12, 0.0) + 0.11
    k["prism"](sol["Spoiler"], [(y(L_ - 0.24), zw), (y(L_ - 0.02), zw + 0.02), (y(L_ - 0.02), zw + 0.008),
                                (y(L_ - 0.22), zw - 0.012)], "X", -0.62, 0.62)
    for side in (1, -1):
        za, zb = k["top_surface_z"](L_ - 0.20, 0.40), k["top_surface_z"](L_ - 0.08, 0.40)
        lo, hi = sorted((side * 0.39, side * 0.41))
        k["prism"](sol["Spoiler"], [(y(L_ - 0.20), za - 0.01), (y(L_ - 0.08), zb - 0.01), (y(L_ - 0.08), zw + 0.01),
                                    (y(L_ - 0.18), zw)], "X", lo, hi)
    # diffuser with a red line, dual tips each side
    k["on_face"](sol["Trim"], [(-0.64, 0.282), (0.64, 0.282), (0.64, 0.40), (-0.64, 0.40)], L_, 0.012, mirror=False)
    k["on_face"](sol["Accents"], [(-0.64, 0.282), (0.64, 0.282), (0.64, 0.292), (-0.64, 0.292)], L_, 0.016,
                 mirror=False)
    for side in (1, -1):
        for lat in (0.46, 0.565):
            k["cylinder"](sol["Chrome"], 0.042, 0.07, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.34) + 0.025, 0.34), segments=28)
            k["cylinder"](sol["Trim"], 0.032, 0.012, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.34) + 0.058, 0.34), segments=28)


def build_extra(sol, shl):
    # black contrast roof, side skirts with a red line
    k["top_patch"](shl["Trim"], 2.78, 3.62, -0.52, 0.52, d=0.004, nx=12, nl=10)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](1.42, 3.40, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.07, side, d=0.006)
        k["side_strip"](shl["Accents"], k["linspace"](1.42, 3.40, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.018, side, d=0.008)


kit["run"](build_front, build_rear, build_extra)
