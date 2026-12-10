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
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.709), (0.06, 0.737), (0.18, 0.820), (0.35, 0.890), (0.60, 0.959), (0.85, 0.987), (1.10, 1.015),
        (1.35, 1.029), (1.60, 1.126), (1.85, 1.265), (2.10, 1.377), (2.35, 1.418), (2.60, 1.446), (2.85, 1.446),
        (3.10, 1.432), (3.35, 1.418), (3.60, 1.377), (3.85, 1.307), (4.10, 1.224), (4.35, 1.140), (4.53, 1.085),
        (4.68, 1.085), (L, 1.050),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.7, 1.0), (4.35, 0.95), (L, 0.88)],
    "NOSE_K": 0.80, "SILL": 0.15, "NOSE_LIFT": 0.08, "TAIL_LIFT": 0.13,
    "BELT": (0.94, 0.07, 1.85, 2.2),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.72, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.20, "TAIL_R": 0.14, "FENDER": 0.045, "SCOOP": 0.035, "SCOOP_X": 2.3, "SHOULDER_IN": 0.945,
    # v5 hard surface (2026-12-10): razor shoulder crease from headlight to taillight, crisp rocker
    "HARD": (2, 7), "SMOOTH_ANGLE": 25.0, "ROCKER": 0.96, "FLOOR": 0.84, "NOSE_R": 0.10, "TAIL_R": 0.08, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93,
    "WINDSCREEN": (1.47, 2.24), "REAR_GLASS": (3.48, 4.26),
    "SIDE_GLASS": ((1.66, 2.66), (2.74, 3.74)), "BPILLAR": (2.66, 2.74),
    "DOOR_LINES": ((1.54, None), (2.70, None), (3.55, 0.72)),
    "MIRROR_X": 1.64,
    "PAINT_RGB": (0.10, 0.15, 0.30),  # Tanzanite blue
    "RIM_RGB": (0.24, 0.25, 0.27), "RIM_SPOKES": 5, "RIM_PAIR": (-0.13, 0.13), "RIM_STYLE": "split",  # v7 M double-spoke
    "HOOD_CREASES": ((0.20, 0.40, 0.012),), "SKIRT": "black",  # v13 hood creases, sill trim
    "CALIPER_RGB": (0.10, 0.25, 0.75),
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.620) - 0.01
    # v5: lamps sit high, at the hood shut line, as on the real car: slim angular housing whose
    # inner end dips toward the kidneys, twin L-shaped DRL bars, wrapping back over the fender
    k["on_face"](sol["Trim"], [(0.29, 0.620), (hw_f, 0.662), (hw_f, 0.620), (0.36, 0.582), (0.30, 0.585)], 0.0, 0.008)
    k["on_face"](sol["Headlights"], [(0.34, 0.610), (hw_f - 0.02, 0.652), (hw_f - 0.02, 0.644), (0.34, 0.602)], 0.0,
                 0.014)
    k["on_face"](sol["Headlights"], [(0.34, 0.592), (0.352, 0.592), (0.352, 0.608), (0.34, 0.608)], 0.0, 0.014)
    k["on_face"](sol["Headlights"], [(0.45, 0.610), (0.462, 0.616), (0.462, 0.636), (0.45, 0.630)], 0.0, 0.014)
    # v11: the lamps now wrap round the corners as one smoked unit, the upper DRL blade running with them
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    W(TR, 0.40, 0.40, lambda t: 0.608 + 0.07 * t, lambda t: 0.662 + 0.06 * t, d=0.006, front=True)
    W(HL, 0.45, 0.36, lambda t: 0.644 + 0.06 * t, lambda t: 0.652 + 0.06 * t, d=0.011, front=True)
    # the huge vertical kidneys (G26): bumper bottom almost to the hood line, chrome frame, dark
    # insert, vertical slats standing proud
    top, bot = 0.632, 0.215
    frame = [(0.014, top), (0.232, top), (0.262, top - 0.03), (0.272, bot + 0.05), (0.248, bot), (0.014, bot),
             (0.005, bot + 0.04), (0.005, top - 0.03)]
    inner = [(0.026, top - 0.012), (0.225, top - 0.012), (0.250, top - 0.036), (0.259, bot + 0.054),
             (0.240, bot + 0.012), (0.026, bot + 0.012), (0.018, bot + 0.044), (0.018, top - 0.036)]
    k["on_face"](sol["Chrome"], frame, 0.0, 0.012)
    k["on_face"](sol["GrilleMesh"], inner, 0.0, 0.016)
    for side in (1, -1):
        for i in range(9):
            u = 0.040 + i * 0.024
            k["plate"](sol["GrilleMesh"], [(side * u - 0.004, bot + 0.02), (side * u + 0.004, bot + 0.02),
                                           (side * u + 0.004, top - 0.02), (side * u - 0.004, top - 0.02)], 0.0, -0.010, 0.030)
    k["cylinder"](sol["Chrome"], 0.036, 0.012, "Y", (0.0, k["end_y"](0.0, 0.0, 0.715) - 0.006, 0.715), segments=28)  # roundel on the hood edge
    # big corner intakes and lip
    k["on_face"](sol["Trim"], [(0.40, 0.47), (0.55, 0.49), (0.55, 0.29), (0.42, 0.27), (0.30, 0.30), (0.30, 0.36)],
                 0.0, 0.006)
    k["on_face"](sol["Accents"], [(-0.52, 0.245), (0.52, 0.245), (0.49, 0.262), (-0.49, 0.262)], 0.0, 0.03,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.42)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.930
    # v6 G26 lamps: slim smoked L-units wrapping deep into the flanks, 3D red light blades inside
    W(TR, 0.34, 0.36, lambda t: T - 0.100 + 0.045 * t, lambda t: T - 0.004 * t, d=0.006)
    W(TL, 0.37, 0.32, lambda t: T - 0.030 + 0.004 * t, lambda t: T - 0.016, d=0.011)
    W(TL, 0.48, 0.24, lambda t: T - 0.074 + 0.032 * t, lambda t: T - 0.061 + 0.032 * t, d=0.011)
    k["on_face"](sol["Taillights"], [(0.47, T - 0.074), (0.482, T - 0.074), (0.482, T - 0.030), (0.47, T - 0.030)],
                 L_, 0.013)
    k["trunk_lid"](sol["Trim"], 0.33, 0.575, bm_deck=TR)
    k["on_face"](sol["Taillights"], [(r_out - 0.03, 0.40), (r_out - 0.015, 0.40), (r_out - 0.015, 0.50),
                                     (r_out - 0.03, 0.50)], L_, 0.006)  # vertical bumper reflectors
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    k["cylinder"](sol["Chrome"], 0.04, 0.012, "Y", (0.0, k["end_y"](k["L"], 0.0, 0.82) + 0.006, 0.82), segments=28)
    k["deck_lip"](sol["Spoiler"], depth=0.08, lat=0.55, rise=0.02)
    k["on_face"](sol["Trim"], [(-0.66, 0.282), (0.66, 0.282), (0.66, 0.40), (-0.66, 0.40)], L_, 0.012, mirror=False)
    for side in (1, -1):
        # v14 M440i: one trapezoidal chrome finisher each side (wider at the bottom), dark hollow inside
        y0 = k["end_y"](k["L"], side * 0.53, 0.335)
        outer = [(side * 0.455, 0.300), (side * 0.605, 0.300), (side * 0.590, 0.372), (side * 0.470, 0.372)]
        inner = [(side * 0.468, 0.309), (side * 0.592, 0.309), (side * 0.580, 0.363), (side * 0.480, 0.363)]
        k["prism"](sol["Chrome"], [(x, z) for x, z in outer], "Y", y0 - 0.01, y0 + 0.045)
        k["prism"](sol["Trim"], [(x, z) for x, z in inner], "Y", y0 + 0.02, y0 + 0.050)


kit["run"](build_front, build_rear)
