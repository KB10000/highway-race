"""Avdi S5 v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Audi S5 Sportback, art/reference/cars/AvdiS5.webp.
Real size, 4 studs per metre: length 4.760 m (19.04 studs), width 1.843 m (7.37), height 1.384 m (5.54),
wheelbase 2.824 m (11.30), track F/R 1.592 / 1.575 m, front overhang ~0.89 m,
tyres 265/30 R20 (0.667 m dia), 20 in multi-spoke wheels, red calipers.
Signature features: five-door fastback (Sportback) roofline with a long rear glass, big hexagonal
Singleframe honeycomb grille with a chrome frame and four rings, sharp angular headlights, corner
intakes with chrome blades, segmented taillights, small lip spoiler, quad round exhausts.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- avdi_s5_v1_abdur.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.760
SPEC = {
    "NAME": "AvdiS5_v1",
    "L": L, "W": 1.843, "H": 1.384, "WB": 2.824, "FRONT_OH": 0.89,
    "TRACK_F": 1.592, "TRACK_R": 1.575, "TYRE_R": 0.667 / 2, "TYRE_W": 0.265, "RIM_R": 0.508 / 2,
    # fastback: roof apex ~2.95, one long slope through the rear glass to a short deck lip
    "SIDE_TOP": [
        (0.00, 0.64), (0.05, 0.70), (0.18, 0.75), (0.45, 0.79), (0.85, 0.83), (1.25, 0.87), (1.55, 0.92),
        (1.78, 1.00), (2.05, 1.17), (2.35, 1.30), (2.65, 1.37), (2.95, 1.384), (3.30, 1.36), (3.65, 1.28),
        (3.95, 1.17), (4.20, 1.07), (4.45, 1.02), (4.62, 1.00), (L - 0.03, 0.98), (L, 0.95),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.6, 1.0), (4.3, 0.95), (L, 0.88)],
    "NOSE_K": 0.64, "SILL": 0.16, "NOSE_LIFT": 0.08, "TAIL_LIFT": 0.12,
    "BELT": (0.93, 0.07, 1.80, 2.2),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.80, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.18, "TAIL_R": 0.14, "FENDER": 0.04, "FENDER_RUN": 0.55, "SCOOP": 0.02, "SHOULDER_IN": 0.955,
    "WINDSCREEN": (1.83, 2.62), "REAR_GLASS": (3.55, 4.36),
    "SIDE_GLASS": ((2.00, 2.92), (3.00, 3.78)), "BPILLAR": (2.92, 3.00),
    "DOOR_LINES": ((1.88, None), (2.96, None), (3.74, 0.72)),
    "MIRROR_X": 2.00,
    "PAINT_RGB": (0.08, 0.16, 0.42),  # Navarra blue
    "RIM_RGB": (0.50, 0.51, 0.53), "RIM_SPOKES": 5, "RIM_PAIR": (-0.10, 0.10), "RIM_STYLE": "y", "RIM_FORK": 0.20,
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.575) - 0.01
    # sharp angular headlights
    k["on_face"](sol["Trim"], [(0.40, 0.588), (hw_f, 0.585), (hw_f, 0.552), (0.46, 0.546)], 0.0, 0.008)
    k["on_face"](sol["Headlights"], [(0.42, 0.580), (hw_f - 0.01, 0.578), (hw_f - 0.01, 0.570), (0.42, 0.573)], 0.0,
                 0.014)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.38, 8), lambda x: 0.552 + 0.12 * x / 0.38,
                        lambda x: 0.585 + 0.12 * x / 0.38, side)
        k["side_strip"](shl["Headlights"], k["linspace"](0.01, 0.36, 8), lambda x: 0.570 + 0.12 * x / 0.38,
                        lambda x: 0.578 + 0.12 * x / 0.38, side, d=0.007)
    # Singleframe grille: chrome frame, honeycomb insert, four rings
    frame = [(-0.31, 0.580), (0.31, 0.580), (0.41, 0.50), (0.41, 0.36), (0.31, 0.245), (-0.31, 0.245), (-0.41, 0.36),
             (-0.41, 0.50)]
    grille = [(-0.295, 0.567), (0.295, 0.567), (0.395, 0.495), (0.395, 0.365), (0.30, 0.258), (-0.30, 0.258),
              (-0.395, 0.365), (-0.395, 0.495)]
    k["on_face"](sol["Chrome"], frame, 0.0, 0.006, mirror=False)
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.010, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.040, 0.015, 0.018, kind="hex")
    for i in range(4):
        cx = -0.054 + i * 0.036
        k["cylinder"](sol["Chrome"], 0.024, 0.01, "Y", (cx, k["end_y"](0.0, cx, 0.535) - 0.022, 0.535), segments=24)
        k["cylinder"](sol["Trim"], 0.018, 0.01, "Y", (cx, k["end_y"](0.0, cx, 0.535) - 0.026, 0.535), segments=24)
    # corner intakes with a chrome blade
    k["on_face"](sol["Trim"], [(0.43, 0.47), (0.54, 0.50), (0.54, 0.29), (0.45, 0.29)], 0.0, 0.006)
    k["on_face"](sol["Chrome"], [(0.45, 0.30), (0.47, 0.30), (0.54, 0.46), (0.52, 0.46)], 0.0, 0.014)
    k["on_face"](sol["Accents"], [(-0.50, 0.245), (0.50, 0.245), (0.47, 0.262), (-0.47, 0.262)], 0.0, 0.03,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    # segmented angular taillights wrapping the corners
    k["on_face"](sol["Taillights"], [(0.40, 0.885), (hw_t, 0.895), (hw_t, 0.850), (0.52, 0.845), (0.44, 0.860)], L_,
                 0.010)
    for side in (1, -1):
        for i in range(4):  # segment lines
            u = 0.50 + i * 0.05
            k["on_face"](sol["Trim"], [(side * u, 0.848), (side * (u + 0.006), 0.848), (side * (u + 0.006), 0.892),
                                       (side * u, 0.892)], L_, 0.012, mirror=False)
        k["side_strip"](shl["Taillights"], k["linspace"](L_ - 0.24, L_ - 0.005, 7), lambda x: 0.850,
                        lambda x: 0.895, side)
    # liftgate: plate recess, plate, four rings
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    for i in range(4):
        cx = -0.045 + i * 0.030
        k["cylinder"](sol["Chrome"], 0.019, 0.01, "Y", (cx, k["end_y"](k["L"], cx, 0.815) + 0.006, 0.815), segments=20)
    k["deck_lip"](sol["Spoiler"], depth=0.08, lat=0.55, rise=0.022)
    # diffuser with a silver strip and quad round exhausts
    k["on_face"](sol["Trim"], [(-0.66, 0.282), (0.66, 0.282), (0.66, 0.40), (-0.66, 0.40)], L_, 0.012, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.38, 0.385), (0.38, 0.385), (0.38, 0.393), (-0.38, 0.393)], L_, 0.016,
                 mirror=False)
    for side in (1, -1):
        for lat in (0.47, 0.585):
            k["cylinder"](sol["Chrome"], 0.042, 0.07, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.335) + 0.025, 0.335), segments=28)
            k["cylinder"](sol["Trim"], 0.032, 0.012, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.335) + 0.058, 0.335), segments=28)


kit["run"](build_front, build_rear)
