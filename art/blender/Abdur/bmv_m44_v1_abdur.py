"""BMV M44 Gran v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: BMW M440i Gran Coupe, art/reference/cars/BmvM44.webp.
Real size, 4 studs per metre: length 4.783 m (19.13 studs), width 1.852 m (7.41), height 1.442 m (5.77),
wheelbase 2.856 m (11.42), track F/R 1.582 / 1.604 m, front overhang ~0.83 m,
tyres 245/40 R19 (0.679 m dia), multi-spoke dark wheels, blue M calipers.
Signature features: huge vertical kidney grilles reaching low into the bumper, slim headlights with an
L-shaped DRL, four-door fastback roof, slim L-shaped taillights, roundel badges, quad exhausts.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- bmv_m44_v1_abdur.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.783
SPEC = {
    "NAME": "BmvM44_v1",
    "L": L, "W": 1.852, "H": 1.442, "WB": 2.856, "FRONT_OH": 0.83,
    "TRACK_F": 1.582, "TRACK_R": 1.604, "TYRE_R": 0.6786 / 2, "TYRE_W": 0.255, "RIM_R": 0.4826 / 2,
    "SIDE_TOP": [
        (0.00, 0.64), (0.05, 0.71), (0.18, 0.77), (0.45, 0.81), (0.85, 0.85), (1.25, 0.89), (1.60, 0.94),
        (1.85, 1.01), (2.10, 1.16), (2.40, 1.32), (2.70, 1.41), (3.00, 1.442), (3.30, 1.43), (3.65, 1.36),
        (3.95, 1.24), (4.20, 1.12), (4.45, 1.05), (4.62, 1.03), (L - 0.03, 1.00), (L, 0.97),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.7, 1.0), (4.35, 0.95), (L, 0.88)],
    "NOSE_K": 0.66, "SILL": 0.15, "NOSE_LIFT": 0.08, "TAIL_LIFT": 0.13,
    "BELT": (0.94, 0.07, 1.85, 2.2),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.72, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.20, "TAIL_R": 0.14, "FENDER": 0.045, "SCOOP": 0.035, "SCOOP_X": 2.3, "SHOULDER_IN": 0.945,
    "WINDSCREEN": (1.88, 2.72), "REAR_GLASS": (3.62, 4.40),
    "SIDE_GLASS": ((2.05, 2.98), (3.06, 3.88)), "BPILLAR": (2.98, 3.06),
    "DOOR_LINES": ((1.92, None), (3.02, None), (3.55, 0.72)),
    "MIRROR_X": 2.05,
    "PAINT_RGB": (0.10, 0.15, 0.30),  # Tanzanite blue
    "RIM_RGB": (0.16, 0.17, 0.18), "RIM_SPOKES": 10, "RIM_PAIR": (0.0,), "RIM_STYLE": "mesh",
    "CALIPER_RGB": (0.10, 0.25, 0.75),
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.575) - 0.01
    # slim headlights with an L-shaped DRL, wrapping back
    k["on_face"](sol["Trim"], [(0.30, 0.590), (hw_f, 0.585), (hw_f, 0.548), (0.32, 0.545)], 0.0, 0.008)
    k["on_face"](sol["Headlights"], [(0.33, 0.580), (hw_f - 0.01, 0.578), (hw_f - 0.01, 0.570), (0.33, 0.572)], 0.0,
                 0.014)
    k["on_face"](sol["Headlights"], [(0.33, 0.552), (0.342, 0.552), (0.342, 0.572), (0.33, 0.572)], 0.0, 0.014)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.38, 8), lambda x: 0.548 + 0.12 * x / 0.38,
                        lambda x: 0.585 + 0.12 * x / 0.38, side)
        k["side_strip"](shl["Headlights"], k["linspace"](0.01, 0.36, 8), lambda x: 0.570 + 0.12 * x / 0.38,
                        lambda x: 0.578 + 0.12 * x / 0.38, side, d=0.007)
    # the big vertical kidneys: chrome frame, dark insert, vertical slats
    frame = [(0.012, 0.590), (0.245, 0.590), (0.275, 0.560), (0.275, 0.265), (0.245, 0.235), (0.012, 0.235),
             (0.004, 0.265), (0.004, 0.560)]
    inner = [(0.024, 0.578), (0.238, 0.578), (0.262, 0.555), (0.262, 0.270), (0.238, 0.248), (0.024, 0.248),
             (0.017, 0.270), (0.017, 0.555)]
    k["on_face"](sol["Chrome"], frame, 0.0, 0.010)
    k["on_face"](sol["GrilleMesh"], inner, 0.0, 0.014)
    for side in (1, -1):
        for i in range(9):
            u = 0.040 + i * 0.025
            k["plate"](sol["GrilleMesh"], [(side * u - 0.004, 0.255), (side * u + 0.004, 0.255),
                                           (side * u + 0.004, 0.572), (side * u - 0.004, 0.572)], 0.0, -0.010, 0.026)
    k["cylinder"](sol["Chrome"], 0.035, 0.012, "Y", (0.0, k["end_y"](0.0, 0.0, 0.655) - 0.006, 0.655), segments=28)  # roundel on the hood edge
    # big corner intakes and lip
    k["on_face"](sol["Trim"], [(0.40, 0.47), (0.55, 0.49), (0.55, 0.29), (0.42, 0.27), (0.30, 0.30), (0.30, 0.36)],
                 0.0, 0.006)
    k["on_face"](sol["Accents"], [(-0.52, 0.245), (0.52, 0.245), (0.49, 0.262), (-0.49, 0.262)], 0.0, 0.03,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    # slim L-shaped taillights wrapping the corners
    k["on_face"](sol["Taillights"], [(0.36, 0.885), (hw_t, 0.895), (hw_t, 0.835), (hw_t - 0.05, 0.835),
                                     (hw_t - 0.05, 0.865), (0.40, 0.865)], L_, 0.010)
    for side in (1, -1):
        k["side_strip"](shl["Taillights"], k["linspace"](L_ - 0.26, L_ - 0.005, 7), lambda x: 0.855,
                        lambda x: 0.895, side)
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    k["cylinder"](sol["Chrome"], 0.04, 0.012, "Y", (0.0, k["end_y"](k["L"], 0.0, 0.82) + 0.006, 0.82), segments=28)
    k["deck_lip"](sol["Spoiler"], depth=0.08, lat=0.55, rise=0.02)
    k["on_face"](sol["Trim"], [(-0.66, 0.282), (0.66, 0.282), (0.66, 0.40), (-0.66, 0.40)], L_, 0.012, mirror=False)
    for side in (1, -1):
        for lat in (0.47, 0.575):
            k["cylinder"](sol["Chrome"], 0.044, 0.07, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.335) + 0.025, 0.335), segments=28)
            k["cylinder"](sol["Trim"], 0.034, 0.012, "Y", (side * lat, k["end_y"](k["L"], side * lat, 0.335) + 0.058, 0.335), segments=28)


kit["run"](build_front, build_rear)
