"""Hondo Civix Type-RS v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Honda Civic Type R (FL5), art/reference/cars/CivixR.webp.
Real size, 4 studs per metre: length 4.595 m (18.38 studs), width 1.890 m (7.56), height 1.405 m (5.62),
wheelbase 2.735 m (10.94), track F/R 1.620 / 1.615 m, front overhang 0.955 m, rear 0.905 m,
tyres 265/30 R19 (0.642 m dia), wheels 19 x 9.5 in, 10-spoke matte black, red calipers.
Signature features: 5-door liftback roof, big wing on stalks, hood vent, honeycomb lower grille,
slim headlights, C-shaped taillights, triple centre exhaust, red front lip, side skirts.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- civix_r_v1_abdur.py
"""

import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.595
SPEC = {
    "NAME": "CivixR_v1",
    "L": L, "W": 1.890, "H": 1.405, "WB": 2.735, "FRONT_OH": 0.955,
    "TRACK_F": 1.620, "TRACK_R": 1.615, "TYRE_R": 0.6416 / 2, "TYRE_W": 0.265, "RIM_R": 0.4826 / 2,
    # side profile, hand-sculpted from the sheet: low nose, steep screen from x~1.55, roof apex
    # ~2.6, long sloping liftback to the hatch top (~4.05), steeper hatch glass, short tail panel
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.700), (0.06, 0.718), (0.18, 0.758), (0.35, 0.808), (0.60, 0.868), (0.85, 0.898), (1.10, 0.928),
        (1.35, 0.943), (1.60, 1.093), (1.85, 1.227), (2.10, 1.347), (2.35, 1.377), (2.60, 1.392), (2.85, 1.392),
        (3.10, 1.392), (3.35, 1.362), (3.60, 1.377), (3.85, 1.242), (4.10, 1.167), (4.34, 1.100), (4.50, 1.060),
        (L, 1.000),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.4, 1.0), (4.1, 0.95), (L, 0.86)],
    "NOSE_K": 0.82, "SILL": 0.15, "NOSE_LIFT": 0.06, "TAIL_LIFT": 0.12,
    "BELT": (0.93, 0.10, 1.55, 2.5),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.62, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.08, "TAIL_R": 0.06, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93, "FENDER": 0.05, "FENDER_RUN": 0.45, "SCOOP": 0.05, "SCOOP_X": 2.4, "SHOULDER_IN": 0.95,
    # v5 hard surface: crisp rocker, character line and fender-top creases, flat flanks, square ends
    "HARD": (2, 5, 7), "SMOOTH_ANGLE": 24.0, "WAIST": 0.50, "ROCKER": 0.965, "FLOOR": 0.86,
    "WINDSCREEN": (1.37, 2.20), "REAR_GLASS": (3.56, 4.26),
    "SIDE_GLASS": ((1.56, 2.65), (2.73, 3.82)), "BPILLAR": (2.65, 2.73),
    "DOOR_LINES": ((1.44, None), (2.69, None), (3.40, 0.60)),
    "MIRROR_X": 1.54,
    "PAINT_RGB": (0.90, 0.90, 0.92),  # Championship White
    "RIM_RGB": (0.045, 0.045, 0.05), "RIM_SPOKES": 10, "RIM_PAIR": (0.0,), "RIM_STYLE": "spoke", "RIM_DISH": 0.05, "MIRROR_BLACK": True,
    "HOOD_CREASES": ((0.48, 0.58, 0.010),), "SKIRT": None,  # v13 hood creases, sill trim
    "ACCENT_IS_RED": True,
}
kit["configure"](SPEC)
k = kit  # short alias for the builders


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.60) - 0.012
    # v5 FL5 headlights: angular housing whose inner end points down at the grille, twin LED
    # projectors, a light-guide DRL along the upper edge; the unit wraps back over the fender
    housing = [(0.27, 0.606), (0.40, 0.634), (hw_f, 0.630), (hw_f, 0.574), (0.44, 0.568), (0.31, 0.578)]
    k["lamp_unit"](sol, housing, 0.0, lenses=((0.50, 0.598, 0.021), (0.585, 0.599, 0.021)),
                   drl=([(0.29, 0.605), (0.40, 0.628), (hw_f - 0.01, 0.625), (hw_f - 0.01, 0.618), (0.40, 0.621),
                         (0.30, 0.599)],))
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]  # v11: one unit round the corner
    W(TR, 0.40, 0.40, lambda t: 0.574 + 0.10 * t, lambda t: 0.630 + 0.09 * t, d=0.007, front=True)
    W(HL, 0.40, 0.38, lambda t: 0.618 + 0.09 * t, lambda t: 0.625 + 0.09 * t, d=0.012, front=True)
    # black upper grille band joining the lamps, badge in its centre
    k["on_face"](sol["Trim"], [(-0.29, 0.608), (0.29, 0.608), (0.27, 0.580), (-0.27, 0.580)], 0.0, 0.007, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.032, 0.584), (0.032, 0.584), (0.032, 0.604), (-0.032, 0.604)], 0.0, 0.013,
                 mirror=False)
    # the huge black lower grille (honeycomb), nearly the full width of the bumper
    grille = [(-0.42, 0.530), (0.42, 0.530), (0.48, 0.44), (0.41, 0.255), (-0.41, 0.255), (-0.48, 0.44)]
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.042, 0.016, 0.016, kind="hex")
    k["on_face"](sol["Accents"], [(0.03, 0.47), (0.09, 0.47), (0.09, 0.49), (0.03, 0.49)], 0.0, 0.022, mirror=False)  # red badge
    # outer corner vents, each with three vertical fins
    k["on_face"](sol["Trim"], [(0.53, 0.505), (0.65, 0.525), (0.67, 0.300), (0.57, 0.265), (0.51, 0.33)], 0.0, 0.007)
    for side in (1, -1):
        for lat in (0.56, 0.595, 0.63):
            k["plate"](sol["Trim"], [(side * lat - 0.005, 0.285), (side * lat + 0.005, 0.285), (side * lat + 0.005, 0.505),
                                     (side * lat - 0.005, 0.505)], 0.0, 0.0, 0.032)
    # black splitter with the red stripe along its lip
    k["on_face"](sol["Trim"], [(-0.70, 0.205), (0.70, 0.205), (0.66, 0.245), (-0.66, 0.245)], 0.0, 0.014, mirror=False)
    k["on_face"](sol["Accents"], [(-0.69, 0.196), (0.69, 0.196), (0.69, 0.208), (-0.69, 0.208)], 0.0, 0.020,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.88) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.42)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.921
    # v6 FL5 lamps: thin wrap units, a red C (top line, outer leg, lower line) set in smoked lens
    W(TR, 0.36, 0.28, lambda t: T - 0.076 + 0.020 * t, lambda t: T - 0.002 * t, d=0.006)
    W(TL, 0.38, 0.24, lambda t: T - 0.022, lambda t: T - 0.011, d=0.011)
    W(TL, 0.48, 0.18, lambda t: T - 0.064 + 0.015 * t, lambda t: T - 0.053 + 0.015 * t, d=0.011)
    k["on_face"](sol["Taillights"], [(0.38, T - 0.064), (0.392, T - 0.064), (0.392, T - 0.011), (0.38, T - 0.011)],
                 L_, 0.013)
    k["trunk_lid"](sol["Trim"], 0.35, 0.575, deck=False)
    k["on_face"](sol["Taillights"], [(0.62, 0.400), (r_out, 0.400), (r_out, 0.418), (0.62, 0.418)], L_, 0.006)
    # plate recess and plate on the tail panel, hatch badge
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    # diffuser with fins and the triple centre exhaust
    k["on_face"](sol["Trim"], [(-0.62, 0.272), (0.62, 0.272), (0.62, 0.40), (-0.62, 0.40)], L_, 0.015, mirror=False)
    for lat in (-0.42, -0.30, 0.30, 0.42):
        k["plate"](sol["Trim"], [(lat - 0.006, 0.272), (lat + 0.006, 0.272), (lat + 0.006, 0.38), (lat - 0.006, 0.38)],
                   k["L"], 0.0, 0.05)
    for lat, r in ((-0.115, 0.045), (0.0, 0.036), (0.115, 0.045)):
        k["cylinder"](sol["Chrome"], r, 0.07, "Y", (lat, k["end_y"](k["L"], lat, 0.33) - 0.02, 0.33), segments=28)
        k["cylinder"](sol["Trim"], r - 0.010, 0.012, "Y", (lat, k["end_y"](k["L"], lat, 0.33) + 0.012, 0.33), segments=28)
    # big wing: airfoil, end plates, two stalks rising from the hatch
    y = k["y_of"]
    k["prism"](sol["Spoiler"], [(y(4.28), 1.300), (y(4.56), 1.325), (y(4.57), 1.312), (y(4.30), 1.288)], "X", -0.66,
               0.66)
    for side in (1, -1):
        lo, hi = sorted((side * 0.66, side * 0.672))
        k["prism"](sol["Spoiler"], [(y(4.26), 1.25), (y(4.58), 1.27), (y(4.58), 1.35), (y(4.32), 1.34)], "X", lo, hi)
        za, zb = k["top_surface_z"](4.20, 0.33), k["top_surface_z"](4.32, 0.33)
        lo, hi = sorted((side * 0.32, side * 0.345))
        k["prism"](sol["Spoiler"], [(y(4.20), za - 0.01), (y(4.32), zb - 0.01), (y(4.44), 1.30), (y(4.36), 1.30)], "X",
                   lo, hi)


def build_extra(sol, shl):
    # v8 FL5 hood vent: a painted hump rising out of the hood, open at the front in a black,
    # forward-facing mouth with vertical fins
    y, ts, ss = k["y_of"], k["top_surface_z"], k["smoothstep"]
    xa, xb, half, hmax = 0.56, 0.90, 0.17, 0.032

    def hump(x, lt):
        return hmax * (1 - ss((x - xa) / (xb - xa))) * math.cos(0.5 * math.pi * min(1.0, abs(lt) / half)) ** 0.6

    xs, ls = k["linspace"](xa, xb, 10), k["linspace"](-half, half, 13)
    grid = [[shl["Mirrors"].verts.new((lt, y(x), ts(x, lt) + 0.002 + hump(x, lt))) for lt in ls] for x in xs]
    for i in range(len(xs) - 1):
        for j in range(len(ls) - 1):
            shl["Mirrors"].faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    mouth = [shl["Trim"].verts.new((lt, y(xa) - 0.001, ts(xa, lt) + 0.002)) for lt in ls]
    lip = [shl["Trim"].verts.new((lt, y(xa) - 0.001, ts(xa, lt) + 0.002 + hump(xa, lt))) for lt in ls]
    for j in range(len(ls) - 1):
        shl["Trim"].faces.new((mouth[j], mouth[j + 1], lip[j + 1], lip[j]))  # faces forward
    for lt in (-0.09, -0.03, 0.03, 0.09):  # fins in the mouth
        z0 = ts(xa, lt)
        k["prism"](sol["Trim"], [(y(xa) - 0.004, z0), (y(xa) + 0.05, z0), (y(xa) + 0.05, z0 + 0.02),
                                 (y(xa) - 0.004, z0 + hump(xa, lt) - 0.002)], "X", lt - 0.004, lt + 0.004)
    # side skirts
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](1.35, 3.30, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.07, side, d=0.006)


kit["run"](build_front, build_rear, build_extra)
