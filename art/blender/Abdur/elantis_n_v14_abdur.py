"""Hyundra Elantis N v14 (Abdur, 2026-12-10), rebuilt on carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Hyundai Elantra N, art/reference/cars/ElantisN.webp (+ art/reference/ElantisN/*).
Abdur's locked targets: 18.705 x 7.305 x 5.659 studs, wheelbase 10.881 studs, 4 studs per metre,
nose -Y, Z up, origin on the ground midway between the axles.
  -> length 4.676 m, width 1.826 m, height 1.415 m, wheelbase 2.720 m; front overhang 0.90 m,
     track F/R 1.580 / 1.590 m, tyres 245/35 R19 (0.654 m dia), black wheels, red calipers.
Signature features: four-door coupe roofline, slim lamps joined by a black band, huge black lower
grille with a parametric jewel pattern, black corner wings, red lip / skirt / diffuser lines,
full-width rear light bar with angular corner units, big trunk wing, twin large round exhausts.
Supersedes build_elantis_n_v13.py (v13 stays for comparison).

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- elantis_n_v14_abdur.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.676
SPEC = {
    "NAME": "ElantisN_v14",
    "L": L, "W": 1.826, "H": 1.415, "WB": 2.720, "FRONT_OH": 0.90,
    "TRACK_F": 1.580, "TRACK_R": 1.590, "TYRE_R": 0.654 / 2, "TYRE_W": 0.245, "RIM_R": 0.4826 / 2,
    "SIDE_TOP": [
        (0.00, 0.62), (0.05, 0.69), (0.18, 0.75), (0.45, 0.79), (0.85, 0.83), (1.25, 0.87), (1.55, 0.92),
        (1.78, 1.00), (2.05, 1.17), (2.35, 1.31), (2.65, 1.39), (2.95, 1.415), (3.25, 1.40), (3.55, 1.33),
        (3.85, 1.21), (4.10, 1.11), (4.35, 1.05), (4.52, 1.03), (L - 0.03, 1.00), (L, 0.97),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.6, 1.0), (4.25, 0.95), (L, 0.88)],
    "NOSE_K": 0.64, "SILL": 0.15, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.13,
    "BELT": (0.93, 0.08, 1.80, 2.0),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.70, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.20, "TAIL_R": 0.12, "FENDER": 0.035, "SCOOP": 0.06, "SCOOP_X": 2.6, "SHOULDER_IN": 0.95,
    "WINDSCREEN": (1.82, 2.65), "REAR_GLASS": (3.50, 4.15),
    "SIDE_GLASS": ((2.00, 2.88), (2.96, 3.72)), "BPILLAR": (2.88, 2.96),
    "DOOR_LINES": ((1.86, None), (2.92, None), (3.40, 0.65)),
    "MIRROR_X": 1.98,
    "PAINT_RGB": (0.55, 0.56, 0.58),  # Cyber grey
    "RIM_RGB": (0.04, 0.04, 0.045), "RIM_SPOKES": 6, "RIM_PAIR": (0.0,), "RIM_STYLE": "y", "RIM_FORK": 0.17,
    "ACCENT_IS_RED": True,
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    hw_f = k["body_lat_at"](0.0, 0.560) - 0.01
    # slim lamps joined across the nose by a black band
    k["on_face"](sol["Trim"], [(0.22, 0.585), (hw_f, 0.582), (hw_f, 0.540), (0.30, 0.545)], 0.0, 0.008)
    k["on_face"](sol["Trim"], [(-0.22, 0.585), (0.22, 0.585), (0.22, 0.570), (-0.22, 0.570)], 0.0, 0.008, mirror=False)
    k["on_face"](sol["Headlights"], [(0.28, 0.574), (hw_f - 0.01, 0.572), (hw_f - 0.01, 0.562), (0.30, 0.564)], 0.0,
                 0.014)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.40, 8), lambda x: 0.540 + 0.13 * x / 0.40,
                        lambda x: 0.582 + 0.13 * x / 0.40, side)
        k["side_strip"](shl["Headlights"], k["linspace"](0.01, 0.38, 8), lambda x: 0.562 + 0.13 * x / 0.40,
                        lambda x: 0.572 + 0.13 * x / 0.40, side, d=0.007)
    # huge black lower grille with the parametric jewel pattern, N badge, black corner wings
    grille = [(-0.46, 0.51), (0.46, 0.51), (0.50, 0.43), (0.42, 0.255), (-0.42, 0.255), (-0.50, 0.43)]
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.044, 0.018, 0.016, kind="diamond", centre=(0.0, 0.40))
    k["on_face"](sol["Chrome"], [(-0.035, 0.525), (0.035, 0.525), (0.035, 0.548), (-0.035, 0.548)], 0.0, 0.012,
                 mirror=False)
    k["on_face"](sol["Trim"], [(0.51, 0.52), (0.55, 0.53), (0.55, 0.30), (0.52, 0.42)], 0.0, 0.008)
    k["on_face"](sol["Accents"], [(-0.53, 0.215), (0.53, 0.215), (0.51, 0.232), (-0.51, 0.232)], 0.0, 0.04,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    y = k["y_of"]
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    # full-width light bar and angular corner units
    k["on_face"](sol["Taillights"], [(-hw_t, 0.862), (hw_t, 0.862), (hw_t, 0.874), (-hw_t, 0.874)], L_, 0.010,
                 mirror=False)
    k["on_face"](sol["Taillights"], [(0.45, 0.895), (hw_t, 0.905), (hw_t, 0.800), (hw_t - 0.05, 0.800),
                                     (hw_t - 0.05, 0.858), (0.50, 0.858)], L_, 0.012)
    for side in (1, -1):
        k["side_strip"](shl["Taillights"], k["linspace"](L_ - 0.24, L_ - 0.005, 7), lambda x: 0.858,
                        lambda x: 0.905, side)
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    # big N wing on the trunk: airfoil, end plates, two pedestals
    zw = k["top_surface_z"](L_ - 0.14, 0.0) + 0.16
    k["prism"](sol["Spoiler"], [(y(L_ - 0.30), zw), (y(L_ - 0.02), zw + 0.03), (y(L_ - 0.02), zw + 0.015),
                                (y(L_ - 0.28), zw - 0.015)], "X", -0.64, 0.64)
    for side in (1, -1):
        lo, hi = sorted((side * 0.64, side * 0.652))
        k["prism"](sol["Spoiler"], [(y(L_ - 0.31), zw - 0.04), (y(L_ - 0.01), zw - 0.03), (y(L_ - 0.01), zw + 0.06),
                                    (y(L_ - 0.25), zw + 0.05)], "X", lo, hi)
        za, zb = k["top_surface_z"](L_ - 0.24, 0.38), k["top_surface_z"](L_ - 0.10, 0.38)
        lo, hi = sorted((side * 0.37, side * 0.39))
        k["prism"](sol["Spoiler"], [(y(L_ - 0.24), za - 0.01), (y(L_ - 0.10), zb - 0.01), (y(L_ - 0.10), zw + 0.015),
                                    (y(L_ - 0.22), zw)], "X", lo, hi)
    # diffuser with a red line, twin large round exhausts
    k["on_face"](sol["Trim"], [(-0.64, 0.282), (0.64, 0.282), (0.64, 0.41), (-0.64, 0.41)], L_, 0.012, mirror=False)
    k["on_face"](sol["Accents"], [(-0.64, 0.282), (0.64, 0.282), (0.64, 0.292), (-0.64, 0.292)], L_, 0.016,
                 mirror=False)
    for side in (1, -1):
        k["cylinder"](sol["Chrome"], 0.056, 0.07, "Y", (side * 0.52, k["end_y"](k["L"], side * 0.52, 0.345) + 0.025, 0.345), segments=32)
        k["cylinder"](sol["Trim"], 0.045, 0.012, "Y", (side * 0.52, k["end_y"](k["L"], side * 0.52, 0.345) + 0.058, 0.345), segments=32)


def build_extra(sol, shl):
    # black side skirts with the red N line
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](1.30, 3.22, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.07, side, d=0.006)
        k["side_strip"](shl["Accents"], k["linspace"](1.30, 3.22, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.018, side, d=0.008)


kit["run"](build_front, build_rear, build_extra)
