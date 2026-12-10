"""Akura TLS A-Spec v4 (Abdur, 2026-12-10): TLS v3 moved onto carkit_abdur.py, with the v2 kit shape
features (rounded nose and tail, fender haunches, lower-door character line). NOT FOR IMPORT yet.

Reference: 2024 Acura TLX A-Spec SH-AWD, art/reference/cars/TLS.webp. Same dimensions as v3:
length 4.943 m, width 1.910, height 1.4325, wheelbase 2.870, track 1.6255 / 1.6408, tyres 255/40 R19.
Signature features: frameless Diamond Pentagon grille with a radial pattern, Jewel Eye lamps with the
Chicane DRL, A-Spec corner intakes, angular wrap taillights, black lip spoiler, two round exhausts,
Shark Gray split five-spoke wheels.

Render: blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- tls_v4_abdur.py
"""

import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "carkit_abdur.py")
kit = {"__name__": "carkit", "__file__": KIT}
exec(compile(open(KIT, encoding="utf-8").read(), KIT, "exec"), kit)

L = 4.943
SPEC = {
    "NAME": "TLS_v4",
    "L": L, "W": 1.910, "H": 1.4325, "WB": 2.870, "FRONT_OH": 1.073,
    "TRACK_F": 1.6255, "TRACK_R": 1.6408, "TYRE_R": 0.6865 / 2, "TYRE_W": 0.255, "RIM_R": 0.4826 / 2,
    "SIDE_TOP": [  # v5: median-smoothed from the reference trace, wing/bumper spikes removed by hand
        (0.00, 0.710), (0.06, 0.735), (0.18, 0.790), (0.35, 0.871), (0.60, 0.932), (0.85, 0.977), (1.10, 0.992),
        (1.35, 1.007), (1.60, 1.052), (1.85, 1.202), (2.10, 1.322), (2.35, 1.397), (2.60, 1.427), (2.85, 1.442),
        (3.10, 1.442), (3.35, 1.427), (3.60, 1.367), (3.85, 1.307), (4.10, 1.232), (4.35, 1.127), (4.60, 1.097),
        (4.69, 1.097), (4.84, 1.070), (L, 1.040),
    ],
    "PLAN_REAR": [(1.0, 1.0), (3.6, 1.0), (4.3, 0.94), (L, 0.88)],
    "NOSE_K": 0.80, "SILL": 0.17, "NOSE_LIFT": 0.07, "TAIL_LIFT": 0.13,
    "BELT": (0.97, 0.07, 1.95, 2.0),
    "WINDSCREEN": (1.51, 2.42), "REAR_GLASS": (3.47, 4.06),
    "SIDE_GLASS": ((1.70, 2.68), (2.76, 3.73)), "BPILLAR": (2.68, 2.76),
    "DOOR_LINES": ((1.58, None), (2.72, None), (3.62, 0.60)),
    "MIRROR_X": 1.68,
    "PAINT_RGB": (0.86, 0.87, 0.89),
    "RIM_RGB": (0.06, 0.06, 0.07), "RIM_SPOKES": 10, "RIM_PAIR": (0.0,), "RIM_STYLE": "spoke",  # v11 A-Spec dark 10-spoke
    "HOOD_CREASES": ((0.24, 0.42, 0.011),), "SKIRT": "black",  # v13 hood creases, sill trim
    # v4 sides (2026-12-10)
    "CHAR_LINE": 0.75, "HANDLE_STYLE": "chrome",

    # v2 shape: long rounded nose, haunches over both axles, the TLX's lower-door crease
    "NOSE_R": 0.22, "TAIL_R": 0.15, "FENDER": 0.035, "SCOOP": 0.04, "SCOOP_X": 2.9,
    # v5 hard surface (2026-12-10): crisp shoulder plus the TLX lower-door crease
    "HARD": (2, 3, 7), "SMOOTH_ANGLE": 25.0, "ROCKER": 0.96, "FLOOR": 0.84, "NOSE_R": 0.12, "TAIL_R": 0.09, "DLO_STYLE": "black", "MIRROR_BLACK": True, "NOSE_CAPW": 0.92, "NOSE_CAPH": 0.93,
    "SHOULDER_IN": 0.94,
}
kit["configure"](SPEC)
k = kit


def build_front(sol, shl):
    grille, chrome = sol["GrilleMesh"], sol["Chrome"]
    pent = [(-0.31, 0.640), (0.31, 0.640), (0.37, 0.55), (0.20, 0.30), (-0.20, 0.30), (-0.37, 0.55)]
    k["on_face"](grille, pent, 0.0, 0.006, mirror=False)

    def inside(px, pz):
        hit = False
        for (x0, z0), (x1, z1) in zip(pent, pent[1:] + pent[:1]):
            if (z0 > pz) != (z1 > pz) and px < x0 + (x1 - x0) * (pz - z0) / (z1 - z0):
                hit = not hit
        return hit

    cz0, step = 0.49, 0.052
    for iz in range(-6, 7):
        for ix in range(-8, 9):
            px = ix * step + (step / 2 if iz % 2 else 0.0)
            pz = cz0 + iz * step * 0.62
            if math.hypot(px, pz - cz0) < 0.085 or not inside(px, pz):
                continue
            ang = math.atan2(pz - cz0, px)  # every diamond points at the badge
            ca, sa = math.cos(ang), math.sin(ang)
            dia = [(px + 0.020 * ca, pz + 0.020 * sa), (px - 0.010 * sa, pz + 0.010 * ca),
                   (px - 0.020 * ca, pz - 0.020 * sa), (px + 0.010 * sa, pz - 0.010 * ca)]
            if all(inside(u, v) for u, v in dia):
                k["plate"](grille, dia, 0.0, -0.004, 0.016)
    k["on_face"](chrome, [(0.0, 0.555), (0.055, 0.535), (0.042, 0.46), (0.0, 0.435), (-0.042, 0.46),
                          (-0.055, 0.535)], 0.0, 0.020, mirror=False)
    # v11 Jewel Eye lamps: smoked units wrapping round into the fenders, four square LED jewels over
    # the hooked chevron DRL
    W, HL, TR = k["wrap_band"], shl["Headlights"], shl["Trim"]
    hw_f = k["body_lat_at"](0.0, 0.60) - 0.01
    W(TR, 0.36, 0.44, lambda t: 0.588 + 0.11 * t, lambda t: 0.642 + 0.11 * t, d=0.006, front=True)
    W(HL, 0.51, 0.40, lambda t: 0.605 + 0.11 * t, lambda t: 0.612 + 0.11 * t, d=0.011, front=True)
    drl = [(0.40, 0.598), (0.48, 0.598), (0.51, 0.605), (0.53, 0.605), (0.53, 0.612),
           (0.505, 0.612), (0.475, 0.605), (0.40, 0.605)]
    k["on_face"](sol["Headlights"], drl, 0.0, 0.014)
    for i in range(4):
        u = 0.40 + i * 0.044
        k["on_face"](sol["Chrome"], [(u - 0.003, 0.614), (u + 0.033, 0.614), (u + 0.033, 0.636), (u - 0.003, 0.636)],
                     0.0, 0.011)
        k["on_face"](sol["Headlights"], [(u, 0.617), (u + 0.030, 0.617), (u + 0.030, 0.633), (u, 0.633)], 0.0, 0.014)
    # A-Spec: big black corner intakes wrapping round the corners, and the lower lip
    k["on_face"](sol["Trim"], [(0.36, 0.50), (0.60, 0.53), (0.60, 0.29), (0.46, 0.26), (0.33, 0.34)], 0.0, 0.006)
    for side in (1, -1):
        k["side_strip"](shl["Trim"], k["linspace"](0.01, 0.20, 6), lambda x: 0.29 + 0.08 * x / 0.20,
                        lambda x: 0.53 - 0.10 * x / 0.20, side, d=0.006)
    k["on_face"](sol["Accents"], [(-0.52, 0.255), (0.52, 0.255), (0.49, 0.272), (-0.49, 0.272)], 0.0, 0.030,
                 mirror=False)


def build_rear(sol, shl):
    L_ = k["L"]
    hw_t = k["body_lat_at"](L_, 0.88) - 0.012
    W, TL, TR = k["wrap_band"], shl["Taillights"], shl["Trim"]
    k["rear_valance"](TR, 0.46)  # v12 black lower valance wrapping to the rear arches
    r_out = k["body_lat_at"](L_, 0.45) - 0.02
    T = 0.935
    # v6 TLX Chicane lamps: slim wrap units, a top light line kinking down into a lower bar
    W(TR, 0.34, 0.34, lambda t: T - 0.092 + 0.040 * t, lambda t: T - 0.003 * t, d=0.006)
    W(TL, 0.35, 0.30, lambda t: T - 0.022, lambda t: T - 0.012, d=0.011)
    W(TL, 0.47, 0.16, lambda t: T - 0.070 + 0.030 * t, lambda t: T - 0.058 + 0.030 * t, d=0.011)
    k["on_face"](sol["Taillights"], [(0.40, T - 0.022), (0.416, T - 0.022), (0.486, T - 0.060), (0.47, T - 0.060)],
                 L_, 0.013)
    k["trunk_lid"](sol["Trim"], 0.33, 0.575, bm_deck=TR)
    k["on_face"](sol["Taillights"], [(0.62, 0.457), (r_out, 0.457), (r_out, 0.475), (0.62, 0.475)], L_, 0.006)
    trim, chrome = sol["Trim"], sol["Chrome"]
    k["on_face"](trim, [(-0.175, 0.600), (0.175, 0.600), (0.175, 0.770), (-0.175, 0.770)], L_, 0.004, mirror=False)
    k["on_face"](chrome, [(-0.155, 0.615), (0.155, 0.615), (0.155, 0.755), (-0.155, 0.755)], L_, 0.008,
                 mirror=False)
    k["on_face"](chrome, [(0.0, 0.860), (0.045, 0.845), (0.035, 0.800), (0.0, 0.785), (-0.035, 0.800),
                          (-0.045, 0.845)], L_, 0.010, mirror=False)
    # diffuser with four fins, two round exhaust finishers (A-Spec, not Type S quads)
    k["on_face"](trim, [(-0.62, 0.302), (0.62, 0.302), (0.62, 0.44), (-0.62, 0.44)], L_, 0.012, mirror=False)
    for lat in (-0.24, -0.08, 0.08, 0.24):
        k["plate"](trim, [(lat - 0.006, 0.302), (lat + 0.006, 0.302), (lat + 0.006, 0.40), (lat - 0.006, 0.40)],
                   L_, 0.0, 0.045)
    for side in (1, -1):
        y = k["end_y"](L_, side * 0.50, 0.37)
        k["cylinder"](chrome, 0.050, 0.07, "Y", (side * 0.50, y + 0.020, 0.37), segments=28)
        k["cylinder"](trim, 0.038, 0.012, "Y", (side * 0.50, y + 0.053, 0.37), segments=28)
    k["deck_lip"](sol["Spoiler"], depth=0.10, lat=0.60, rise=0.030)


kit["run"](build_front, build_rear)
