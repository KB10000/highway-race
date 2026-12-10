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


def z_crease(x, pts):
    """Elantra N's signature side: the lower door fold (point 3, a HARD crease) starts low behind
    the front wheel and climbs rearward until it nearly meets the shoulder line over the rear door,
    with the flank between them pushed in, so the side reads as a sharp Z of three facets."""
    ss = kit["smoothstep"]
    r = ss((x - 1.45) / 2.45) * (1.0 - ss((x - 3.95) / 0.35))
    if r <= 0.0:
        return pts
    pts = list(pts)
    (x3, z3), (x4, z4), (x5, z5) = pts[3], pts[4], pts[5]
    nz3 = z3 + r * 0.82 * (z5 - 0.05 - z3)
    nz4 = nz3 + 0.45 * (z5 - nz3)  # the widest point rides between the two folds
    dig = 0.030 * r  # concave facet under the rising fold
    pts[3] = (x3 * (1.0 - dig), nz3)
    pts[4] = (x4 * (1.0 - 0.4 * dig), max(z4 + r * (nz4 - z4), nz3 + 0.02))
    return pts


SPEC = {
    "SECTION_FN": z_crease,
    "NAME": "ElantisN_v14",
    "L": L, "W": 1.826, "H": 1.415, "WB": 2.720, "FRONT_OH": 0.90,
    "TRACK_F": 1.580, "TRACK_R": 1.590, "TYRE_R": 0.654 / 2, "TYRE_W": 0.245, "RIM_R": 0.4826 / 2,
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.650), (0.06, 0.680), (0.18, 0.725), (0.35, 0.778), (0.60, 0.863), (0.85, 0.919), (1.10, 0.962),
        (1.35, 1.004), (1.60, 1.146), (1.85, 1.273), (2.10, 1.372), (2.35, 1.414), (2.60, 1.414), (2.85, 1.414),
        (3.10, 1.400), (3.35, 1.386), (3.60, 1.301), (3.85, 1.216), (4.10, 1.132), (4.35, 1.103), (4.43, 1.095),
        (4.58, 1.080), (L, 1.040),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.6, 1.0), (4.25, 0.95), (L, 0.88)],
    "NOSE_K": 0.80, "SILL": 0.15, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.13,
    "BELT": (0.93, 0.08, 1.80, 2.0),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.70, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.20, "TAIL_R": 0.12, "FENDER": 0.035, "SCOOP": 0.06, "SCOOP_X": 2.6, "SHOULDER_IN": 0.95,
    # v5 hard surface (2026-12-10): the Elantra Z crease: lower and upper door folds converging (SECTION_FN below)
    "HARD": (2, 3, 5, 7), "SMOOTH_ANGLE": 22.0, "ROCKER": 0.965, "FLOOR": 0.85, "NOSE_R": 0.09, "TAIL_R": 0.07, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93,
    "WINDSCREEN": (1.27, 2.32), "REAR_GLASS": (3.38, 4.03),
    "SIDE_GLASS": ((1.46, 2.51), (2.59, 3.64)), "BPILLAR": (2.51, 2.59),
    "DOOR_LINES": ((1.34, None), (2.55, None), (3.40, 0.65)),
    "MIRROR_X": 1.44,
    "PAINT_RGB": (0.55, 0.56, 0.58),  # Cyber grey
    "RIM_RGB": (0.04, 0.04, 0.045), "RIM_SPOKES": 6, "RIM_PAIR": (0.0,), "RIM_STYLE": "y", "RIM_FORK": 0.17,
    "HOOD_CREASES": ((0.28, 0.44, 0.012),), "SKIRT": None,  # v13 hood creases, sill trim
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
    # v9 CN7 N face: almost all black. A full-width black band carries the lamps, a huge jewel
    # grille fills the bumper, black blades fill the corners (a body-colour fang between them),
    # red lip underneath
    k["on_face"](sol["Trim"], [(-hw_f, 0.540), (hw_f, 0.540), (hw_f, 0.590), (-hw_f, 0.592)], 0.0, 0.008,
                 mirror=False)
    grille = [(-0.56, 0.528), (0.56, 0.528), (0.47, 0.30), (0.38, 0.245), (-0.38, 0.245), (-0.47, 0.30)]
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.044, 0.018, 0.016, kind="diamond", centre=(0.0, 0.40))
    k["on_face"](sol["Chrome"], [(-0.035, 0.500), (0.035, 0.500), (0.035, 0.520), (-0.035, 0.520)], 0.0, 0.012,
                 mirror=False)
    hw_c = k["body_lat_at"](0.0, 0.40) - 0.02
    k["on_face"](sol["Trim"], [(0.62, 0.528), (hw_c, 0.528), (hw_c, 0.27), (0.53, 0.255)], 0.0, 0.008)
    for side in (1, -1):  # blades wrap round the corner onto the flanks
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.22, 6), lambda x: 0.27 + 0.10 * x / 0.22,
                        lambda x: 0.528 - 0.12 * x / 0.22, side, d=0.006)
    k["on_face"](sol["Accents"], [(-0.62, 0.215), (0.62, 0.215), (0.60, 0.232), (-0.60, 0.232)], 0.0, 0.04,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    y = k["y_of"]
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.44)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.963
    # v6 CN7 lamps: full-width light bar plus angular H-corner units that wrap the flanks
    k["on_face"](sol["Taillights"], [(-0.46, 0.856), (0.46, 0.856), (0.46, 0.876), (-0.46, 0.876)], L_, 0.012,
                 mirror=False)
    W(TR, 0.45, 0.32, lambda t: T - 0.200 + 0.120 * t, lambda t: T - 0.004 * t, d=0.006)
    W(TL, 0.46, 0.28, lambda t: 0.856 + 0.010 * t, lambda t: 0.876 + 0.010 * t, d=0.011)
    W(TL, 0.52, 0.20, lambda t: T - 0.030, lambda t: T - 0.018, d=0.011)
    k["on_face"](sol["Taillights"], [(0.52, T - 0.190), (0.534, T - 0.190), (0.534, T - 0.018), (0.52, T - 0.018)],
                 L_, 0.013)
    k["trunk_lid"](sol["Trim"], 0.44, 0.575, lat_deck=0.48, bm_deck=TR)
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    # big N wing on the trunk: airfoil, end plates, two pedestals
    zw = k["top_surface_z"](L_ - 0.14, 0.0) + 0.075  # v9: low wing, as on the real N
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
