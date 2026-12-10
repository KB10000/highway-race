"""Mersedez C3 v1 (Abdur, 2026-12-10), built with carkit_abdur.py. NOT FOR IMPORT yet.

Reference: Mercedes-Benz C300 (W206), art/reference/cars/MercC3.webp.
Real size, 4 studs per metre: length 4.751 m (19.00 studs), width 1.820 m (7.28), height 1.437 m (5.75),
wheelbase 2.865 m (11.46), track F/R 1.587 / 1.605 m, front overhang 0.83 m, rear 1.06 m,
tyres 225/45 R18 (0.660 m dia), multi-spoke silver wheels.
Signature features: cab-rearward RWD stance (short front overhang, long hood, long rear overhang),
star-pattern grille with a big central star, slim angular headlights, two-piece wrap taillights,
chrome window line, trapezoid exhaust trims.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- merc_c3_v1_abdur.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.751
SPEC = {
    "NAME": "MercC3_v1",
    "L": L, "W": 1.820, "H": 1.437, "WB": 2.865, "FRONT_OH": 0.83,
    "TRACK_F": 1.587, "TRACK_R": 1.605, "TYRE_R": 0.6597 / 2, "TYRE_W": 0.225, "RIM_R": 0.4572 / 2,
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.715), (0.06, 0.745), (0.18, 0.804), (0.35, 0.849), (0.60, 0.908), (0.85, 0.953), (1.10, 0.968),
        (1.35, 0.998), (1.60, 1.028), (1.85, 1.177), (2.10, 1.326), (2.35, 1.400), (2.60, 1.430), (2.85, 1.430),
        (3.10, 1.430), (3.35, 1.415), (3.60, 1.355), (3.85, 1.251), (4.10, 1.117), (4.35, 1.043), (4.50, 1.028),
        (4.65, 1.000), (L, 0.970),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.7, 1.0), (4.35, 0.95), (L, 0.88)],
    "NOSE_K": 0.76, "SILL": 0.17, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.12,
    "BELT": (0.93, 0.08, 1.85, 2.0),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.0, "HANDLE_STYLE": "chrome",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.24, "TAIL_R": 0.16, "FENDER": 0.025, "SCOOP": 0.02, "SHOULDER_IN": 0.93, "WAIST": 0.60,
    # v5 hard surface (2026-12-10): soft sensual surfaces; only the upper shoulder line is a real edge
    "HARD": (7,), "SMOOTH_ANGLE": 30.0, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93,
    "WINDSCREEN": (1.55, 2.40), "REAR_GLASS": (3.50, 4.00),
    "SIDE_GLASS": ((1.74, 2.71), (2.79, 3.76)), "BPILLAR": (2.71, 2.79),
    "DOOR_LINES": ((1.62, None), (2.75, None), (3.72, 0.72)),
    "MIRROR_X": 1.72,
    "PAINT_RGB": (0.72, 0.74, 0.77),  # silver
    "RIM_RGB": (0.58, 0.59, 0.61), "RIM_SPOKES": 10, "RIM_PAIR": (-0.06, 0.06), "RIM_STYLE": "split",  # v12 AMG multi-spoke
    "HOOD_CREASES": ((0.30, 0.46, 0.010),), "SKIRT": "chrome",  # v13 power-dome creases, chrome sill strip
    "CALIPER_RGB": (0.30, 0.30, 0.32),
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.640) - 0.01
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    # v10 W206 lamps: slim angular smoked units wrapping round into the fenders, a DRL eyebrow along
    # the top, two projectors, a short lower accent
    W(TR, 0.40, 0.44, lambda t: 0.600 + 0.11 * t, lambda t: 0.666 + 0.11 * t, d=0.006, front=True)
    W(HL, 0.42, 0.40, lambda t: 0.650 + 0.11 * t, lambda t: 0.659 + 0.11 * t, d=0.011, front=True)
    W(HL, 0.47, 0.22, lambda t: 0.606 + 0.11 * t, lambda t: 0.612 + 0.11 * t, d=0.011, front=True)
    k["lamp_unit"](sol, None, 0.0, lenses=((0.52, 0.626, 0.021), (0.60, 0.628, 0.021)))  # v5 projectors
    # star-pattern grille: dark panel, chrome dots, horizontal chrome bar, big central star
    grille = [(-0.34, 0.660), (0.34, 0.660), (0.39, 0.53), (0.37, 0.40), (0.32, 0.36), (-0.32, 0.36), (-0.37, 0.40),
              (-0.39, 0.53)]
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.006, mirror=False)
    k["pattern_in"](sol["Chrome"], grille, 0.0, 0.032, 0.008, 0.012, kind="hex", centre=(0.0, 0.475))
    k["on_face"](sol["Chrome"], [(-0.38, 0.468), (0.38, 0.468), (0.38, 0.482), (-0.38, 0.482)], 0.0, 0.016,
                 mirror=False)
    k["cylinder"](sol["Chrome"], 0.085, 0.02, "Y", (0.0, k["end_y"](0.0, 0.0, 0.475) - 0.02, 0.475), segments=36)
    for i in range(3):  # the three-pointed star, dark on the chrome disc
        import math

        a = math.pi / 2 + 2 * math.pi * i / 3
        ca, sa = math.cos(a), math.sin(a)
        poly = [(0.0 - 0.012 * sa, 0.475 + 0.012 * ca), (0.075 * ca, 0.475 + 0.075 * sa), (0.0 + 0.012 * sa,
                                                                                            0.475 - 0.012 * ca)]
        k["plate"](sol["Trim"], poly, 0.0, -0.029, 0.034)
    # lower intake with chrome trim, corner vents
    k["on_face"](sol["Trim"], [(-0.45, 0.31), (0.45, 0.31), (0.40, 0.245), (-0.40, 0.245)], 0.0, 0.006, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.40, 0.250), (0.40, 0.250), (0.40, 0.258), (-0.40, 0.258)], 0.0, 0.012,
                 mirror=False)
    k["on_face"](sol["Trim"], [(0.47, 0.42), (0.55, 0.45), (0.55, 0.31), (0.47, 0.31)], 0.0, 0.006)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.42)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.927
    # v6 W206 two-piece lamps: smoked units running onto the lid, twin horizontal light blades
    W(TR, 0.30, 0.32, lambda t: T - 0.092 + 0.038 * t, lambda t: T - 0.003 * t, d=0.006)
    W(TL, 0.33, 0.28, lambda t: T - 0.032, lambda t: T - 0.019, d=0.011)
    W(TL, 0.40, 0.22, lambda t: T - 0.072 + 0.030 * t, lambda t: T - 0.060 + 0.030 * t, d=0.011)
    k["trunk_lid"](sol["Trim"], 0.50, 0.575, lat_deck=0.52, bm_deck=TR)
    k["on_face"](sol["Taillights"], [(0.62, 0.430), (r_out, 0.430), (r_out, 0.448), (0.62, 0.448)], L_, 0.006)
    # trunk lid: plate recess, plate, star badge
    k["on_face"](sol["Trim"], [(-0.175, 0.60), (0.175, 0.60), (0.175, 0.77), (-0.175, 0.77)], L_, 0.004, mirror=False)
    k["on_face"](sol["Chrome"], [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    k["cylinder"](sol["Chrome"], 0.045, 0.014, "Y", (0.0, k["end_y"](k["L"], 0.0, 0.815) + 0.006, 0.815), segments=28)
    # bumper: black diffuser and two trapezoid chrome exhaust trims
    k["on_face"](sol["Trim"], [(-0.60, 0.282), (0.60, 0.282), (0.60, 0.40), (-0.60, 0.40)], L_, 0.012, mirror=False)
    k["on_face"](sol["Chrome"], [(0.40, 0.315), (0.60, 0.315), (0.585, 0.375), (0.415, 0.375)], L_, 0.020)
    k["on_face"](sol["Trim"], [(0.42, 0.325), (0.58, 0.325), (0.57, 0.365), (0.43, 0.365)], L_, 0.022)


def build_extra(sol, shl):
    # chrome window line along the glass base
    for side in (1, -1):
        k["side_strip"](shl["Chrome"], k["linspace"](2.02, 3.86, 14), lambda x: k["shoulder_z"](x) + 0.012,
                        lambda x: k["shoulder_z"](x) + 0.028, side, d=0.005)


kit["run"](build_front, build_rear, build_extra)
