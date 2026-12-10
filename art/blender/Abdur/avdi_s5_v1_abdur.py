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
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.665), (0.06, 0.695), (0.18, 0.745), (0.35, 0.804), (0.60, 0.881), (0.85, 0.919), (1.10, 0.944),
        (1.35, 0.957), (1.60, 1.072), (1.85, 1.200), (2.10, 1.314), (2.35, 1.353), (2.60, 1.378), (2.85, 1.378),
        (3.10, 1.365), (3.35, 1.340), (3.60, 1.289), (3.85, 1.225), (4.10, 1.149), (4.35, 1.059), (4.51, 1.008),
        (4.66, 0.985), (L, 0.950),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.6, 1.0), (4.3, 0.95), (L, 0.88)],
    "NOSE_K": 0.80, "SILL": 0.16, "NOSE_LIFT": 0.08, "TAIL_LIFT": 0.12,
    "BELT": (0.93, 0.07, 1.80, 2.2),
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.80, "HANDLE_STYLE": "body",

    # v2 shape (2026-12-10)
    "NOSE_R": 0.18, "TAIL_R": 0.14, "FENDER": 0.04, "FENDER_RUN": 0.55, "SCOOP": 0.02, "SHOULDER_IN": 0.955,
    # v5 hard surface (2026-12-10): knife-edge tornado line at the shoulder, quattro blisters, flat flanks
    "HARD": (2, 5, 7), "SMOOTH_ANGLE": 24.0, "CHAR_LINE": 0.92, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93, "FENDER": 0.055, "ROCKER": 0.965, "FLOOR": 0.85, "NOSE_R": 0.09, "TAIL_R": 0.07, "DLO_STYLE": "chrome",
    "WINDSCREEN": (1.41, 2.34), "REAR_GLASS": (3.50, 4.31),
    "SIDE_GLASS": ((1.60, 2.64), (2.72, 3.76)), "BPILLAR": (2.64, 2.72),
    "DOOR_LINES": ((1.48, None), (2.68, None), (3.74, 0.72)),
    "MIRROR_X": 1.58,
    "PAINT_RGB": (0.08, 0.16, 0.42),  # Navarra blue
    "RIM_RGB": (0.50, 0.51, 0.53), "RIM_SPOKES": 5, "RIM_PAIR": (-0.12, 0.12), "RIM_STYLE": "split", "RIM_FORK": 0.20, "MIRROR_CHROME": True,
    "HOOD_CREASES": ((0.34, 0.50, 0.008),), "SKIRT": None,  # v13 hood creases, sill trim
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    y0 = k["y_of"](0.0)
    hw_f = k["body_lat_at"](0.0, 0.570) - 0.01
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    # v10 B9.5 S5 lamps: big angular smoked units at the top corners wrapping round over the arch,
    # a stepped LED line along the lower edge, a light guide along the top, matrix modules inside
    W(TR, 0.43, 0.46, lambda t: 0.522 + 0.07 * t, lambda t: 0.612 + 0.045 * t, d=0.006, front=True)
    W(HL, 0.45, 0.42, lambda t: 0.530 + 0.07 * t, lambda t: 0.541 + 0.07 * t, d=0.011, front=True)
    W(HL, 0.50, 0.30, lambda t: 0.596 + 0.045 * t, lambda t: 0.603 + 0.045 * t, d=0.011, front=True)
    k["lamp_unit"](sol, None, 0.0, lenses=((0.52, 0.580, 0.016), (0.575, 0.580, 0.016), (0.63, 0.581, 0.016)))
    # Singleframe grille: chrome frame, honeycomb insert, four rings
    frame = [(-0.30, 0.675), (0.30, 0.675), (0.41, 0.585), (0.41, 0.36), (0.31, 0.245), (-0.31, 0.245), (-0.41, 0.36),
             (-0.41, 0.585)]
    grille = [(-0.285, 0.662), (0.285, 0.662), (0.395, 0.580), (0.395, 0.365), (0.30, 0.258), (-0.30, 0.258),
              (-0.395, 0.365), (-0.395, 0.580)]
    k["on_face"](sol["Chrome"], frame, 0.0, 0.006, mirror=False)
    k["on_face"](sol["GrilleMesh"], grille, 0.0, 0.010, mirror=False)
    k["pattern_in"](sol["GrilleMesh"], grille, 0.0, 0.040, 0.015, 0.018, kind="hex")
    for i in range(4):
        cx = -0.054 + i * 0.036
        k["cylinder"](sol["Chrome"], 0.024, 0.01, "Y", (cx, k["end_y"](0.0, cx, 0.625) - 0.022, 0.625), segments=24)
        k["cylinder"](sol["Trim"], 0.018, 0.01, "Y", (cx, k["end_y"](0.0, cx, 0.625) - 0.026, 0.625), segments=24)
    # corner intakes with a chrome blade
    k["on_face"](sol["Trim"], [(0.43, 0.47), (0.54, 0.50), (0.54, 0.29), (0.45, 0.29)], 0.0, 0.006)
    k["on_face"](sol["Chrome"], [(0.45, 0.30), (0.47, 0.30), (0.54, 0.46), (0.52, 0.46)], 0.0, 0.014)
    k["on_face"](sol["Accents"], [(-0.50, 0.245), (0.50, 0.245), (0.47, 0.262), (-0.47, 0.262)], 0.0, 0.03,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    yr = k["y_of"](L_)
    hw_t = k["body_lat_at"](L_, 0.87) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.42)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.925
    # v6 S5 lamps: thin wrap units, a continuous light guide on top, segmented dynamic bar below
    W(TR, 0.36, 0.32, lambda t: T - 0.082 + 0.030 * t, lambda t: T - 0.004 * t, d=0.006)
    W(TL, 0.38, 0.28, lambda t: T - 0.026, lambda t: T - 0.016, d=0.011)
    W(TL, 0.47, 0.20, lambda t: T - 0.066 + 0.022 * t, lambda t: T - 0.050 + 0.022 * t, d=0.011)
    for i in range(6):  # dark gaps between the dynamic-indicator segments
        u = 0.49 + i * 0.035
        k["on_face"](sol["Trim"], [(u, T - 0.068), (u + 0.006, T - 0.068), (u + 0.006, T - 0.048), (u, T - 0.048)],
                     L_, 0.014)
    k["trunk_lid"](sol["Trim"], 0.35, 0.575, deck=False)
    k["on_face"](sol["Taillights"], [(r_out - 0.03, 0.40), (r_out - 0.015, 0.40), (r_out - 0.015, 0.49),
                                     (r_out - 0.03, 0.49)], L_, 0.006)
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
