"""Hondo Civix Type-RS v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Honda Civic Type R (FL5), art/reference/cars/CivixR.webp.
Real size, 4 studs per metre: length 4.595 m (18.38 studs), width 1.890 m (7.56), height 1.405 m (5.62),
wheelbase 2.735 m (10.94), track F/R 1.620 / 1.615 m, front overhang 0.955 m, rear 0.905 m,
tyres 265/30 R19 (0.642 m dia), wheels 19 x 9.5 in, 10-spoke matte black, red calipers.
Signature features: 5-door liftback roof, big wing on stalks, hood vent, honeycomb lower grille,
slim headlights, C-shaped taillights, triple centre exhaust, red front lip, side skirts.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- civix_r_v1_abdur.py
"""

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
    "SIDE_TOP": [
        (0.00, 0.67), (0.06, 0.74), (0.20, 0.80), (0.50, 0.84), (0.85, 0.88), (1.20, 0.92), (1.45, 0.97),
        (1.65, 1.06), (1.95, 1.22), (2.25, 1.35), (2.60, 1.405), (2.95, 1.40), (3.35, 1.35), (3.75, 1.27),
        (4.05, 1.19), (4.25, 1.12), (4.42, 1.04), (4.52, 0.99), (L, 0.96),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.4, 1.0), (4.1, 0.95), (L, 0.86)],
    "NOSE_K": 0.60, "SILL": 0.15, "NOSE_LIFT": 0.06, "TAIL_LIFT": 0.12,
    "BELT": (0.93, 0.10, 1.55, 2.5),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.62, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.18, "TAIL_R": 0.10, "FENDER": 0.05, "FENDER_RUN": 0.45, "SCOOP": 0.05, "SCOOP_X": 2.4, "SHOULDER_IN": 0.95,
    "WINDSCREEN": (1.60, 2.32), "REAR_GLASS": (3.70, 4.40),
    "SIDE_GLASS": ((1.85, 2.62), (2.70, 3.62)), "BPILLAR": (2.62, 2.70),
    "DOOR_LINES": ((1.70, None), (2.66, None), (3.40, 0.60)),
    "MIRROR_X": 1.78,
    "PAINT_RGB": (0.90, 0.90, 0.92),  # Championship White
    "RIM_RGB": (0.045, 0.045, 0.05), "RIM_SPOKES": 10, "RIM_PAIR": (0.0,), "RIM_STYLE": "spoke", "RIM_DISH": 0.05,
    "ACCENT_IS_RED": True,
}
kit["configure"](SPEC)
k = kit  # short alias for the builders


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.585) - 0.01
    # slim headlights: black housing, bright DRL strip, wrapping back onto the fenders
    k["on_face"](sol["Trim"], [(0.28, 0.600), (hw_f, 0.596), (hw_f, 0.566), (0.34, 0.560)], 0.0, 0.008)
    k["on_face"](sol["Headlights"], [(0.30, 0.590), (hw_f - 0.01, 0.588), (hw_f - 0.01, 0.580), (0.30, 0.583)], 0.0,
                 0.014)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.40, 8), lambda x: 0.566 + 0.10 * x / 0.40,
                        lambda x: 0.596 + 0.11 * x / 0.40, side)
        k["side_strip"](shl["Headlights"], k["linspace"](0.01, 0.38, 8), lambda x: 0.580 + 0.10 * x / 0.40,
                        lambda x: 0.588 + 0.10 * x / 0.40, side, d=0.007)
    # upper slot and badge, big honeycomb lower grille
    k["on_face"](sol["Trim"], [(-0.24, 0.592), (0.24, 0.592), (0.22, 0.568), (-0.22, 0.568)], 0.0, 0.006, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.03, 0.572), (0.03, 0.572), (0.03, 0.588), (-0.03, 0.588)], 0.0, 0.012,
                 mirror=False)
    grille = [(-0.34, 0.535), (0.34, 0.535), (0.40, 0.43), (0.32, 0.255), (-0.32, 0.255), (-0.40, 0.43)]
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.046, 0.017, 0.016, kind="hex")
    # corner intakes with two vertical fins each
    k["on_face"](sol["Trim"], [(0.43, 0.47), (0.52, 0.50), (0.52, 0.28), (0.44, 0.27), (0.40, 0.33)], 0.0, 0.006)
    for side in (1, -1):
        for lat in (0.455, 0.49):
            k["plate"](sol["Trim"], [(side * lat - 0.005, 0.29), (side * lat + 0.005, 0.29), (side * lat + 0.005, 0.47),
                                     (side * lat - 0.005, 0.47)], 0.0, 0.0, 0.03)
    # red front lip
    k["on_face"](sol["Accents"], [(-0.52, 0.215), (0.52, 0.215), (0.50, 0.232), (-0.50, 0.232)], 0.0, 0.04,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.88) - 0.012
    # C-shaped taillights: upper bar plus an outer leg, wrapping onto the sides
    k["on_face"](sol["Taillights"], [(0.40, 0.880), (hw_t, 0.895), (hw_t, 0.865), (0.44, 0.858)], L_, 0.010)
    k["on_face"](sol["Taillights"], [(hw_t - 0.10, 0.866), (hw_t, 0.866), (hw_t, 0.790), (hw_t - 0.06, 0.800)], L_,
                 0.010)
    for side in (1, -1):
        k["side_strip"](shl["Taillights"], k["linspace"](L_ - 0.22, L_ - 0.005, 7), lambda x: 0.830, lambda x: 0.895,
                        side)
    r_out = k["body_lat_at"](L_, 0.42) - 0.02
    k["on_face"](sol["Taillights"], [(0.62, 0.41), (r_out, 0.41), (r_out, 0.43), (0.62, 0.43)], L_, 0.006)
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
        k["cylinder"](sol["Chrome"], r, 0.07, "Y", (lat, k["end_y"](k["L"], lat, 0.33) + 0.03, 0.33), segments=28)
        k["cylinder"](sol["Trim"], r - 0.010, 0.012, "Y", (lat, k["end_y"](k["L"], lat, 0.33) + 0.063, 0.33), segments=28)
    # big wing: airfoil, end plates, two stalks rising from the hatch
    y = k["y_of"]
    k["prism"](sol["Spoiler"], [(y(4.28), 1.300), (y(4.56), 1.325), (y(4.57), 1.312), (y(4.30), 1.288)], "X", -0.66,
               0.66)
    for side in (1, -1):
        lo, hi = sorted((side * 0.66, side * 0.672))
        k["prism"](sol["Spoiler"], [(y(4.26), 1.25), (y(4.60), 1.27), (y(4.60), 1.35), (y(4.32), 1.34)], "X", lo, hi)
        za, zb = k["top_surface_z"](4.20, 0.33), k["top_surface_z"](4.32, 0.33)
        lo, hi = sorted((side * 0.32, side * 0.345))
        k["prism"](sol["Spoiler"], [(y(4.20), za - 0.01), (y(4.32), zb - 0.01), (y(4.44), 1.30), (y(4.36), 1.30)], "X",
                   lo, hi)


def build_extra(sol, shl):
    # hood vent and side skirts
    k["top_patch"](shl["Trim"], 0.50, 0.85, -0.15, 0.15, d=0.006)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](1.35, 3.30, 10), lambda x: k["bottom_z"](x) + 0.005,
                        lambda x: k["bottom_z"](x) + 0.07, side, d=0.006)


kit["run"](build_front, build_rear, build_extra)
