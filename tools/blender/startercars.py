"""The 7 starter cars rebuilt from Abdur's reference sheets (art/reference/cars/*.webp), 2026-11-17.

One shared builder plus a per-car spec in real metres taken from each sheet (length, width, height,
wheelbase, overhangs, tyre size) and the car's signature parts: grille shape, headlight / taillight
graphics, rims, calipers, wings, exhausts, accents. Real metres are scaled to the CarConfig collider
(length -> L studs, width -> W studs, heights k * 1.06), so the Body shell, and with it the Hitbox
CarBuilder makes from it, keeps the same footprint as before.

Part contract (CarBuilder / CarDamage / CarLights / Tuning / CarBodyMotion rely on these names):
  Body, Roof, Mirrors (painted with the player's colour), Glass, Headlights, Taillights (Neon),
  Wheels, Rims (stay put under body roll; Rims take the rim cosmetic), Interior (interior cosmetic),
  plus visual-only parts with fixed stock colours: Trim, Chrome, Accents, GrilleMesh, Wing / Spoiler,
  Brakes, Calipers. tools/roblox/SetupCarSkins.luau gives the imported parts their stock colours.

1 unit = 1 stud, front = -Y, up = +Z, origin at the bottom centre (docs/art-pipeline.md).

Run headless (builds, renders art/blender/Abdur/previews/<Id>.png, exports art/export/Nafis/<Id>Car.fbx):
  blender-launcher.exe --background --factory-startup --python tools/blender/startercars.py -- [Id ...] [--noexport]
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
_ns = {"__name__": "cars", "__file__": os.path.join(HERE, "cars.py")}
exec(compile(open(_ns["__file__"], encoding="utf-8").read(), _ns["__file__"], "exec"), _ns)
clear_scene, material, sample, cosine_spacing = _ns["clear_scene"], _ns["material"], _ns["sample"], _ns["cosine_spacing"]
link_mesh, loft, add_box, add_wheel_cylinder = _ns["link_mesh"], _ns["loft"], _ns["add_box"], _ns["add_wheel_cylinder"]
bevel, smooth, cut_arches, stats, select_only = _ns["bevel"], _ns["smooth"], _ns["cut_arches"], _ns["stats"], _ns["select_only"]

# Collider footprints (CarConfig BODY_SIZE): SportSedan 7.1 x 14.5, HotHatch 6.9 x 13, Coupe 7.2 x 15.
FOOT = {"SportSedan": (14.5, 7.1), "HotHatch": (13.0, 6.9), "Coupe": (15.0, 7.2), "Muscle": (16.0, 7.2), "Supercar": (15.5, 7.4), "GT": (16.0, 7.5), "Hypercar": (15.5, 7.4)}
HEIGHT_K = 1.06
GLASS_P = 5.0

BLACK = (0.018, 0.018, 0.02)
CHROME = (0.78, 0.79, 0.82)
RED = (0.75, 0.02, 0.03)
GRILLE = (0.07, 0.07, 0.075)

# ------------------------------------------------------------------ specs (real metres)
# top / bottom: side silhouette of the lower body (x from the front bumper, z from the road).
# belt: the body top under the greenhouse runs from cowl to deck. cabin: the glass profile.
# plan: half-width fraction along x. Front outlines are (x across, z) in metres, right side
# (mirrored); "c" outlines are centred and drawn as given.

def circ(cx, cz, r, n=18):
    return [(cx + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


CARS = {
    "ElantisN": dict(
        foot="SportSedan", L=4.71, W=1.825, H=1.41, WB=2.72, FO=0.90, tyre=0.654, tw=0.245, rim=0.483,
        paint=(0.55, 0.56, 0.58), top=[(0, 0.50), (0.08, 0.64), (0.35, 0.72), (1.0, 0.86), (1.62, 0.96), (3.0, 1.0), (4.18, 1.05), (4.55, 1.03), (4.71, 0.86)],
        bottom=[(0, 0.30), (0.25, 0.17), (4.40, 0.18), (4.71, 0.38)], plan=[(0, 0.72), (0.14, 0.9), (0.6, 0.985), (1.2, 1), (3.6, 1), (4.45, 0.96), (4.71, 0.82)],
        cabin=[(1.62, 0.96), (2.05, 1.22), (2.48, 1.40), (2.95, 1.41), (3.45, 1.35), (3.85, 1.18), (4.18, 1.05)],
        cabin_w=(0.44, 0.355), shoulder=0.25, tuck=0.86, topr=0.9, p=4.6,
        head_housing=[(0.40, 0.655), (0.66, 0.675), (0.88, 0.715), (0.90, 0.672), (0.70, 0.632), (0.45, 0.61)],
        drl=[(0.42, 0.648), (0.88, 0.705), (0.885, 0.69), (0.44, 0.636)],
        projectors=[(0.62, 0.645), (0.74, 0.66)],
        grille_c=[(-0.58, 0.58), (0.58, 0.58), (0.66, 0.40), (0.56, 0.22), (-0.56, 0.22), (-0.66, 0.40)],
        grille_style="diamond", grille_frame="Trim",
        intakes=[[(0.70, 0.52), (0.86, 0.60), (0.88, 0.28), (0.72, 0.22)]],
        lip=[(-0.80, 0.135), (0.80, 0.135), (0.84, 0.165), (-0.84, 0.165)],
        tail_c=[(-0.86, 0.955), (0.86, 0.955), (0.86, 0.935), (-0.86, 0.935)],
        tails=[[(0.50, 0.945), (0.90, 0.955), (0.90, 0.80), (0.82, 0.86)]],
        diffuser=[(-0.62, 0.36), (0.62, 0.36), (0.70, 0.18), (-0.70, 0.18)], diff_accent=True,
        exhaust=dict(style="round", xs=[0.45], z=0.27, r=0.055),
        wing=dict(style="pedestal", x=4.38, h=0.20, chord=0.24, span=0.82),
        skirt_accent=True, arch_trim=False, rims=dict(spokes=5, pair=0.11, color=(0.06, 0.06, 0.065), w=0.05),
        caliper=RED, hood_vents=False, plate=(0.0, 0.42),
    ),
    "CivixR": dict(
        foot="HotHatch", L=4.595, W=1.89, H=1.405, WB=2.735, FO=0.955, tyre=0.642, tw=0.265, rim=0.483,
        paint=(0.88, 0.89, 0.9), top=[(0, 0.50), (0.08, 0.64), (0.35, 0.75), (1.0, 0.89), (1.58, 0.98), (3.0, 1.02), (4.10, 1.07), (4.40, 1.07), (4.595, 0.95)],
        bottom=[(0, 0.26), (0.25, 0.15), (4.30, 0.17), (4.595, 0.40)], plan=[(0, 0.72), (0.14, 0.9), (0.6, 0.99), (1.2, 1), (3.6, 1), (4.35, 0.97), (4.595, 0.86)],
        cabin=[(1.58, 0.98), (2.00, 1.23), (2.42, 1.40), (3.10, 1.405), (3.60, 1.36), (4.05, 1.20), (4.40, 1.07)],
        cabin_w=(0.44, 0.36), shoulder=0.2, tuck=0.84, topr=0.9, p=4.4,
        head_housing=[(0.36, 0.70), (0.88, 0.745), (0.90, 0.70), (0.70, 0.665), (0.40, 0.655)],
        drl=[(0.40, 0.69), (0.88, 0.735), (0.885, 0.722), (0.42, 0.678)],
        projectors=[(0.60, 0.69), (0.72, 0.70)],
        grille_c=[(-0.36, 0.66), (0.36, 0.66), (0.42, 0.56), (0.36, 0.36), (-0.36, 0.36), (-0.42, 0.56)],
        grille_style="hex", grille_frame="Trim",
        intakes=[[(0.50, 0.52), (0.86, 0.60), (0.90, 0.22), (0.56, 0.20), (0.48, 0.30)]], intake_blades=True,
        lip=[(-0.86, 0.12), (0.86, 0.12), (0.90, 0.16), (-0.90, 0.16)],
        tails=[[(0.52, 1.02), (0.90, 1.0), (0.92, 0.86), (0.84, 0.86), (0.82, 0.95), (0.56, 0.975)]],
        tail_c=None,
        diffuser=[(-0.66, 0.40), (0.66, 0.40), (0.76, 0.17), (-0.76, 0.17)], diff_accent=True,
        exhaust=dict(style="triple", xs=[0.0, 0.16], z=0.29, r=0.055),
        wing=dict(style="swan", x=4.30, h=0.33, chord=0.30, span=0.86),
        skirt_accent=True, arch_trim=True, rims=dict(spokes=10, pair=0.0, color=(0.05, 0.05, 0.055), w=0.04),
        caliper=RED, hood_vents=True, plate=(0.0, 0.40),
    ),
    "MercC3": dict(
        foot="SportSedan", L=4.751, W=1.82, H=1.437, WB=2.865, FO=0.83, tyre=0.66, tw=0.225, rim=0.457,
        paint=(0.66, 0.67, 0.69), top=[(0, 0.56), (0.08, 0.69), (0.35, 0.79), (1.0, 0.90), (1.70, 0.99), (3.0, 1.02), (4.20, 1.06), (4.58, 1.04), (4.751, 0.90)],
        bottom=[(0, 0.32), (0.25, 0.20), (4.40, 0.21), (4.751, 0.42)], plan=[(0, 0.74), (0.14, 0.91), (0.6, 0.985), (1.2, 1), (3.6, 1), (4.5, 0.96), (4.751, 0.84)],
        cabin=[(1.70, 0.99), (2.12, 1.25), (2.58, 1.43), (3.05, 1.437), (3.55, 1.38), (3.95, 1.20), (4.20, 1.06)],
        cabin_w=(0.44, 0.36), shoulder=0.3, tuck=0.87, topr=0.88, p=4.0,
        head_housing=[(0.44, 0.70), (0.86, 0.735), (0.89, 0.67), (0.80, 0.63), (0.48, 0.62)],
        drl=[(0.46, 0.688), (0.86, 0.725), (0.87, 0.71), (0.48, 0.676)],
        projectors=[(0.60, 0.665), (0.70, 0.67), (0.80, 0.675)],
        grille_c=[(-0.40, 0.68), (0.40, 0.68), (0.44, 0.62), (0.44, 0.44), (0.38, 0.40), (-0.38, 0.40), (-0.44, 0.44), (-0.44, 0.62)],
        grille_style="dots", grille_frame="Chrome", badge=dict(r=0.11, z=0.55),
        intakes=[[(0.56, 0.40), (0.84, 0.44), (0.86, 0.26), (0.60, 0.24)]],
        lip=[(-0.6, 0.30), (0.6, 0.30), (0.6, 0.285), (-0.6, 0.285)], lip_part="Chrome",
        tails=[[(0.30, 0.95), (0.90, 0.955), (0.92, 0.86), (0.36, 0.89)]], tail_c=None,
        diffuser=[(-0.70, 0.32), (0.70, 0.32), (0.74, 0.22), (-0.74, 0.22)], diff_accent=False,
        exhaust=dict(style="trapezoid", xs=[0.55], z=0.27, r=0.05),
        wing=dict(style="lip", x=4.62, h=0.0, chord=0.10, span=0.70), belt_chrome=True,
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.62, 0.63, 0.66), w=0.035),
        caliper=(0.32, 0.32, 0.34), hood_vents=False, plate=(0.0, 0.30),
    ),
    "TLS": dict(
        foot="SportSedan", L=4.943, W=1.91, H=1.435, WB=2.87, FO=1.073, tyre=0.679, tw=0.245, rim=0.483,
        paint=(0.9, 0.9, 0.91), top=[(0, 0.54), (0.08, 0.68), (0.40, 0.79), (1.1, 0.90), (1.86, 0.99), (3.2, 1.02), (4.36, 1.05), (4.76, 1.03), (4.943, 0.88)],
        bottom=[(0, 0.30), (0.28, 0.17), (4.60, 0.18), (4.943, 0.40)], plan=[(0, 0.72), (0.15, 0.9), (0.65, 0.985), (1.3, 1), (3.8, 1), (4.7, 0.96), (4.943, 0.84)],
        cabin=[(1.86, 0.99), (2.30, 1.24), (2.75, 1.43), (3.30, 1.435), (3.80, 1.36), (4.15, 1.18), (4.36, 1.05)],
        cabin_w=(0.44, 0.355), shoulder=0.25, tuck=0.85, topr=0.9, p=4.4,
        head_housing=[(0.40, 0.72), (0.90, 0.745), (0.92, 0.69), (0.84, 0.665), (0.44, 0.665)],
        drl=[(0.42, 0.738), (0.90, 0.745), (0.90, 0.732), (0.44, 0.726)],
        projectors=[(0.52, 0.695), (0.60, 0.698), (0.68, 0.701), (0.76, 0.704), (0.84, 0.707)],
        grille_c=[(0.0, 0.72), (0.34, 0.69), (0.36, 0.50), (0.0, 0.24), (-0.36, 0.50), (-0.34, 0.69)],
        grille_style="mesh", grille_frame="Chrome", badge=dict(r=0.07, z=0.60),
        intakes=[[(0.62, 0.50), (0.88, 0.58), (0.90, 0.24), (0.70, 0.22), (0.56, 0.34)]],
        lip=[(-0.70, 0.15), (0.70, 0.15), (0.74, 0.18), (-0.74, 0.18)],
        tails=[[(0.40, 0.955), (0.92, 0.96), (0.94, 0.89), (0.80, 0.885), (0.44, 0.93)]], tail_c=None,
        diffuser=[(-0.66, 0.34), (0.66, 0.34), (0.74, 0.18), (-0.74, 0.18)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.48, 0.62], z=0.26, r=0.045),
        wing=dict(style="lip", x=4.80, h=0.0, chord=0.10, span=0.72),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.10, color=(0.05, 0.05, 0.055), w=0.045),
        caliper=RED, hood_vents=False, plate=(0.0, 0.32), belt_chrome=True,
    ),
    "KamriTRS": dict(
        foot="SportSedan", L=4.885, W=1.84, H=1.445, WB=2.825, FO=1.0, tyre=0.67, tw=0.235, rim=0.483,
        paint=(0.9, 0.9, 0.91), top=[(0, 0.52), (0.08, 0.68), (0.40, 0.80), (1.1, 0.90), (1.80, 0.99), (3.2, 1.02), (4.30, 1.06), (4.70, 1.04), (4.885, 0.88)],
        bottom=[(0, 0.24), (0.28, 0.14), (4.55, 0.16), (4.885, 0.38)], plan=[(0, 0.72), (0.15, 0.9), (0.65, 0.985), (1.3, 1), (3.8, 1), (4.62, 0.96), (4.885, 0.84)],
        cabin=[(1.80, 0.99), (2.24, 1.25), (2.70, 1.44), (3.25, 1.445), (3.75, 1.37), (4.10, 1.20), (4.30, 1.06)],
        cabin_w=(0.44, 0.36), shoulder=0.25, tuck=0.85, topr=0.9, p=4.4,
        head_housing=[(0.38, 0.73), (0.66, 0.75), (0.90, 0.80), (0.92, 0.74), (0.70, 0.69), (0.42, 0.68)],
        drl=[(0.40, 0.722), (0.90, 0.79), (0.905, 0.775), (0.42, 0.71)],
        projectors=[(0.60, 0.715), (0.72, 0.73)],
        grille_c=[(-0.30, 0.72), (0.30, 0.72), (0.28, 0.66), (-0.28, 0.66)],
        grille2_c=[(-0.50, 0.60), (0.50, 0.60), (0.70, 0.18), (-0.70, 0.18)],
        grille_style="mesh", grille_frame="Trim",
        intakes=[[(0.74, 0.56), (0.90, 0.64), (0.90, 0.26), (0.80, 0.20)]],
        lip=[(-0.82, 0.12), (0.82, 0.12), (0.86, 0.155), (-0.86, 0.155)],
        tails=[[(0.42, 0.985), (0.93, 0.985), (0.95, 0.88), (0.62, 0.92)]], tail_c=None,
        diffuser=[(-0.68, 0.36), (0.68, 0.36), (0.76, 0.16), (-0.76, 0.16)], diff_accent=True,
        exhaust=dict(style="round", xs=[0.50, 0.62], z=0.25, r=0.045),
        wing=dict(style="pedestal", x=4.62, h=0.09, chord=0.20, span=0.80),
        skirt_accent=True, arch_trim=False, rims=dict(spokes=5, pair=0.10, color=(0.04, 0.04, 0.045), w=0.05),
        caliper=RED, hood_vents=False, plate=(0.0, 0.38),
    ),
    "AvdiS5": dict(
        foot="Coupe", L=4.76, W=1.843, H=1.384, WB=2.824, FO=0.89, tyre=0.667, tw=0.245, rim=0.508,
        paint=(0.05, 0.11, 0.33), top=[(0, 0.54), (0.08, 0.68), (0.38, 0.78), (1.0, 0.89), (1.72, 0.97), (3.0, 1.0), (4.30, 1.04), (4.62, 1.02), (4.76, 0.88)],
        bottom=[(0, 0.30), (0.25, 0.17), (4.45, 0.18), (4.76, 0.40)], plan=[(0, 0.73), (0.14, 0.9), (0.6, 0.985), (1.2, 1), (3.6, 1), (4.5, 0.96), (4.76, 0.84)],
        cabin=[(1.72, 0.97), (2.15, 1.22), (2.60, 1.38), (3.05, 1.384), (3.50, 1.31), (4.00, 1.14), (4.30, 1.04)],
        cabin_w=(0.44, 0.35), shoulder=0.3, tuck=0.86, topr=0.9, p=4.4,
        head_housing=[(0.44, 0.70), (0.86, 0.745), (0.89, 0.68), (0.70, 0.64), (0.48, 0.63)],
        drl=[(0.46, 0.688), (0.86, 0.735), (0.87, 0.72), (0.70, 0.69), (0.48, 0.674)],
        projectors=[(0.62, 0.665), (0.74, 0.675)],
        grille_c=[(-0.38, 0.68), (0.38, 0.68), (0.48, 0.56), (0.46, 0.34), (0.34, 0.24), (-0.34, 0.24), (-0.46, 0.34), (-0.48, 0.56)],
        grille_style="hex", grille_frame="Chrome",
        intakes=[[(0.60, 0.52), (0.86, 0.58), (0.88, 0.26), (0.66, 0.22), (0.56, 0.32)]], intake_frame=True,
        lip=[(-0.70, 0.17), (0.70, 0.17), (0.74, 0.20), (-0.74, 0.20)],
        tails=[[(0.36, 0.935), (0.88, 0.94), (0.91, 0.87), (0.40, 0.885)]], tail_c=None,
        diffuser=[(-0.70, 0.33), (0.70, 0.33), (0.76, 0.18), (-0.76, 0.18)], diff_accent=False,
        exhaust=dict(style="oval", xs=[0.48, 0.64], z=0.26, r=0.05),
        wing=dict(style="lip", x=4.66, h=0.0, chord=0.08, span=0.70), belt_chrome=True,
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.12, color=(0.55, 0.56, 0.6), w=0.045),
        caliper=RED, hood_vents=False, plate=(0.0, 0.42),
    ),
    "BmvM44": dict(
        foot="Coupe", L=4.783, W=1.852, H=1.442, WB=2.856, FO=0.85, tyre=0.679, tw=0.245, rim=0.483,
        paint=(0.06, 0.10, 0.24), top=[(0, 0.56), (0.08, 0.70), (0.36, 0.80), (1.0, 0.91), (1.75, 0.99), (3.0, 1.02), (4.30, 1.05), (4.62, 1.03), (4.783, 0.88)],
        bottom=[(0, 0.30), (0.25, 0.16), (4.45, 0.17), (4.783, 0.40)], plan=[(0, 0.74), (0.14, 0.91), (0.6, 0.985), (1.2, 1), (3.6, 1), (4.5, 0.96), (4.783, 0.84)],
        cabin=[(1.75, 0.99), (2.18, 1.25), (2.62, 1.43), (3.05, 1.442), (3.50, 1.36), (4.00, 1.17), (4.30, 1.05)],
        cabin_w=(0.44, 0.355), shoulder=0.28, tuck=0.86, topr=0.9, p=4.4,
        head_housing=[(0.40, 0.725), (0.86, 0.745), (0.89, 0.68), (0.80, 0.665), (0.44, 0.68)],
        drl=[(0.42, 0.715), (0.86, 0.735), (0.87, 0.705), (0.80, 0.69), (0.80, 0.70), (0.85, 0.722), (0.44, 0.704)],
        projectors=[(0.56, 0.70), (0.68, 0.705)],
        kidneys=[(0.03, 0.72), (0.27, 0.72), (0.31, 0.64), (0.31, 0.26), (0.27, 0.18), (0.03, 0.18)],
        grille_style="slats", grille_frame="Chrome",
        intakes=[[(0.50, 0.50), (0.86, 0.58), (0.88, 0.22), (0.54, 0.20), (0.46, 0.30)]],
        lip=[(-0.80, 0.14), (0.80, 0.14), (0.84, 0.17), (-0.84, 0.17)],
        tails=[[(0.40, 0.93), (0.90, 0.94), (0.92, 0.84), (0.84, 0.84), (0.83, 0.90), (0.42, 0.905)]], tail_c=None,
        diffuser=[(-0.70, 0.34), (0.70, 0.34), (0.78, 0.17), (-0.78, 0.17)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.50, 0.63], z=0.25, r=0.048),
        wing=dict(style="lip", x=4.68, h=0.0, chord=0.10, span=0.72),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.22, 0.22, 0.24), w=0.035),
        caliper=(0.05, 0.22, 0.75), hood_vents=False, plate=(0.0, 0.30),
    ),
}


# Tier 2-4 cars (no sheets): real dimensions and each car's signature look.
CARS.update({
    "NissonZed": dict(  # retro long-hood fastback coupe, teardrop lights, square mouth
        foot="Coupe", L=4.38, W=1.845, H=1.315, WB=2.55, FO=0.88, tyre=0.687, tw=0.255, rim=0.483, coupe=True,
        paint=(0.95, 0.72, 0.04), top=[(0, 0.55), (0.08, 0.68), (0.40, 0.78), (1.1, 0.88), (1.85, 0.94), (3.0, 0.98), (4.05, 1.0), (4.25, 0.99), (4.38, 0.9)],
        bottom=[(0, 0.26), (0.25, 0.15), (4.1, 0.16), (4.38, 0.36)], plan=[], cabin=[(1.85, 0.94), (2.25, 1.15), (2.65, 1.31), (3.0, 1.315), (3.35, 1.25), (3.75, 1.10), (4.05, 1.0)],
        cabin_w=(0.44, 0.35), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.45, 0.66), (0.70, 0.69), (0.88, 0.70), (0.89, 0.62), (0.60, 0.59)],
        drl=[(0.48, 0.665), (0.86, 0.695), (0.865, 0.68), (0.50, 0.652)], projectors=[(0.62, 0.635), (0.76, 0.645)],
        grille_c=[(-0.42, 0.56), (0.42, 0.56), (0.44, 0.28), (-0.44, 0.28)], grille_style="mesh", grille_frame="Trim",
        intakes=[[(0.66, 0.40), (0.86, 0.46), (0.88, 0.24), (0.70, 0.22)]],
        lip=[(-0.80, 0.14), (0.80, 0.14), (0.84, 0.17), (-0.84, 0.17)],
        tail_panel=[(-0.88, 0.93), (0.88, 0.93), (0.88, 0.83), (-0.88, 0.83)],
        tail_c=[(-0.88, 0.895), (0.88, 0.895), (0.88, 0.875), (-0.88, 0.875)],
        tails=[[(0.58, 0.92), (0.90, 0.92), (0.90, 0.84), (0.62, 0.85)]],
        diffuser=[(-0.66, 0.34), (0.66, 0.34), (0.74, 0.17), (-0.74, 0.17)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.36], z=0.25, r=0.055),
        wing=dict(style="lip", x=4.28, h=0.0, chord=0.10, span=0.72),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=6, pair=0.08, color=(0.08, 0.08, 0.09), w=0.045),
        caliper=RED, hood_vents=False, plate=(0.0, 0.42),
    ),
    "Stallion": dict(  # pony car: long hood, short deck, tri-bar tails, shark nose
        foot="Muscle", L=4.81, W=1.916, H=1.40, WB=2.72, FO=0.95, tyre=0.687, tw=0.255, rim=0.483, coupe=True,
        paint=(0.70, 0.04, 0.05), top=[(0, 0.62), (0.08, 0.76), (0.45, 0.84), (1.2, 0.94), (2.0, 1.0), (3.2, 1.02), (4.15, 1.04), (4.65, 1.03), (4.81, 0.9)],
        bottom=[(0, 0.28), (0.25, 0.17), (4.5, 0.18), (4.81, 0.38)], plan=[], cabin=[(2.0, 1.0), (2.4, 1.22), (2.8, 1.39), (3.2, 1.40), (3.55, 1.30), (3.95, 1.13), (4.15, 1.04)],
        cabin_w=(0.44, 0.34), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.50, 0.74), (0.90, 0.77), (0.92, 0.68), (0.55, 0.67)],
        drl=[(0.52, 0.735), (0.89, 0.762), (0.89, 0.75), (0.53, 0.723)], projectors=[(0.62, 0.70), (0.72, 0.705), (0.82, 0.71)],
        grille_c=[(-0.50, 0.72), (0.50, 0.72), (0.56, 0.42), (0.46, 0.30), (-0.46, 0.30), (-0.56, 0.42)], grille_style="hex", grille_frame="Trim",
        intakes=[[(0.66, 0.40), (0.88, 0.46), (0.90, 0.24), (0.70, 0.22)]],
        lip=[(-0.84, 0.15), (0.84, 0.15), (0.88, 0.18), (-0.88, 0.18)],
        tail_panel=[(-0.90, 0.98), (0.90, 0.98), (0.90, 0.78), (-0.90, 0.78)], tail_c=None,
        tails=[[(x - 0.035, 0.96), (x + 0.035, 0.96), (x + 0.035, 0.80), (x - 0.035, 0.80)] for x in (0.56, 0.67, 0.78)],
        diffuser=[(-0.70, 0.34), (0.70, 0.34), (0.78, 0.18), (-0.78, 0.18)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.55, 0.68], z=0.26, r=0.05),
        wing=dict(style="lip", x=4.68, h=0.0, chord=0.12, span=0.80),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.11, color=(0.06, 0.06, 0.065), w=0.05),
        caliper=RED, hood_vents=True, plate=(0.0, 0.30),
    ),
    "AvdiRS3": dict(  # compact super-sedan: huge honeycomb mouth, blade intakes, oval tips
        foot="SportSedan", L=4.54, W=1.851, H=1.41, WB=2.63, FO=0.90, tyre=0.642, tw=0.265, rim=0.483,
        paint=(0.14, 0.45, 0.16), top=[(0, 0.55), (0.08, 0.69), (0.38, 0.79), (1.0, 0.89), (1.62, 0.97), (3.0, 1.0), (4.05, 1.04), (4.40, 1.02), (4.54, 0.9)],
        bottom=[(0, 0.28), (0.25, 0.16), (4.25, 0.17), (4.54, 0.38)], plan=[], cabin=[(1.62, 0.97), (2.02, 1.22), (2.42, 1.40), (2.9, 1.41), (3.4, 1.35), (3.8, 1.17), (4.05, 1.04)],
        cabin_w=(0.44, 0.35), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.46, 0.70), (0.86, 0.75), (0.89, 0.68), (0.70, 0.645), (0.52, 0.63)],
        drl=[(0.48, 0.69), (0.86, 0.738), (0.87, 0.722), (0.70, 0.69), (0.50, 0.676)], projectors=[(0.64, 0.665), (0.76, 0.675)],
        grille_c=[(-0.40, 0.66), (0.40, 0.66), (0.50, 0.54), (0.48, 0.30), (0.36, 0.20), (-0.36, 0.20), (-0.48, 0.30), (-0.50, 0.54)],
        grille_style="hex", grille_frame="Trim",
        intakes=[[(0.58, 0.54), (0.86, 0.60), (0.89, 0.22), (0.62, 0.20), (0.54, 0.30)]], intake_blades=True,
        lip=[(-0.80, 0.15), (0.80, 0.15), (0.84, 0.18), (-0.84, 0.18)],
        tails=[[(0.40, 0.94), (0.88, 0.95), (0.90, 0.86), (0.45, 0.88)]], tail_c=None,
        diffuser=[(-0.70, 0.34), (0.70, 0.34), (0.78, 0.17), (-0.78, 0.17)], diff_accent=False,
        exhaust=dict(style="oval", xs=[0.58], z=0.26, r=0.07),
        wing=dict(style="lip", x=4.44, h=0.0, chord=0.10, span=0.72),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.12, 0.12, 0.13), w=0.04),
        caliper=RED, hood_vents=False, plate=(0.0, 0.42),
    ),
    "Suprema": dict(  # 90s icon: low long nose, wide mouth, round tails, hoop wing
        foot="Coupe", L=4.52, W=1.81, H=1.275, WB=2.55, FO=0.98, tyre=0.66, tw=0.255, rim=0.457, coupe=True,
        paint=(0.95, 0.35, 0.04), top=[(0, 0.50), (0.08, 0.62), (0.45, 0.72), (1.2, 0.84), (2.05, 0.90), (3.2, 0.95), (3.95, 0.98), (4.35, 0.98), (4.52, 0.88)],
        bottom=[(0, 0.24), (0.25, 0.15), (4.2, 0.16), (4.52, 0.36)], plan=[], cabin=[(2.05, 0.90), (2.40, 1.10), (2.75, 1.265), (3.10, 1.275), (3.40, 1.20), (3.75, 1.06), (3.95, 0.98)],
        cabin_w=(0.44, 0.34), shoulder=0.35, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.42, 0.62), (0.86, 0.655), (0.88, 0.575), (0.50, 0.56)],
        drl=[(0.44, 0.616), (0.86, 0.648), (0.865, 0.636), (0.46, 0.605)], projectors=[(0.55, 0.59), (0.66, 0.595), (0.77, 0.60)],
        grille_c=[(-0.52, 0.42), (0.52, 0.42), (0.56, 0.24), (-0.56, 0.24)], grille_style="mesh", grille_frame="Trim",
        intakes=[[(0.66, 0.44), (0.86, 0.48), (0.88, 0.30), (0.70, 0.28)]],
        lip=[(-0.80, 0.14), (0.80, 0.14), (0.84, 0.17), (-0.84, 0.17)],
        tail_panel=[(-0.86, 0.92), (0.86, 0.92), (0.86, 0.77), (-0.86, 0.77)], tail_c=None,
        tails=[circ(0.74, 0.845, 0.062), circ(0.57, 0.845, 0.062)],
        diffuser=[(-0.64, 0.32), (0.64, 0.32), (0.72, 0.16), (-0.72, 0.16)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.55], z=0.25, r=0.06),
        wing=dict(style="hoop", x=4.30, h=0.26, chord=0.22, span=0.84),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.0, color=(0.70, 0.71, 0.74), w=0.07),
        caliper=RED, hood_vents=False, plate=(0.0, 0.30),
    ),
    "MercC63": dict(  # AMG-style sedan: vertical-slat grille, wide arches, quad pipes
        foot="SportSedan", L=4.84, W=1.90, H=1.44, WB=2.875, FO=0.86, tyre=0.69, tw=0.265, rim=0.508,
        paint=(0.30, 0.32, 0.34), top=[(0, 0.56), (0.08, 0.69), (0.35, 0.79), (1.0, 0.90), (1.72, 0.99), (3.0, 1.02), (4.28, 1.06), (4.66, 1.04), (4.84, 0.90)],
        bottom=[(0, 0.30), (0.25, 0.17), (4.45, 0.18), (4.84, 0.40)], plan=[], cabin=[(1.72, 0.99), (2.14, 1.25), (2.60, 1.43), (3.08, 1.44), (3.58, 1.38), (3.98, 1.20), (4.28, 1.06)],
        cabin_w=(0.44, 0.355), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.44, 0.70), (0.86, 0.735), (0.89, 0.67), (0.80, 0.63), (0.48, 0.62)],
        drl=[(0.46, 0.688), (0.86, 0.725), (0.87, 0.71), (0.48, 0.676)], projectors=[(0.60, 0.665), (0.70, 0.67), (0.80, 0.675)],
        grille_c=[(-0.40, 0.68), (0.40, 0.68), (0.44, 0.62), (0.44, 0.40), (0.38, 0.36), (-0.38, 0.36), (-0.44, 0.40), (-0.44, 0.62)],
        grille_style="vslats", grille_frame="Chrome", badge=dict(r=0.10, z=0.55),
        intakes=[[(0.52, 0.42), (0.86, 0.48), (0.88, 0.20), (0.56, 0.18)]], intake_blades=True,
        lip=[(-0.82, 0.15), (0.82, 0.15), (0.86, 0.18), (-0.86, 0.18)],
        tails=[[(0.30, 0.95), (0.90, 0.955), (0.92, 0.86), (0.36, 0.89)]], tail_c=None,
        diffuser=[(-0.72, 0.34), (0.72, 0.34), (0.80, 0.18), (-0.80, 0.18)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.56, 0.69], z=0.25, r=0.05),
        wing=dict(style="lip", x=4.70, h=0.0, chord=0.12, span=0.74),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.05, 0.05, 0.055), w=0.04),
        caliper=(0.85, 0.65, 0.04), hood_vents=False, plate=(0.0, 0.30),
    ),
    "BmvM3": dict(  # M sedan: full-height kidney grille, bronze rims, carbon lip
        foot="SportSedan", L=4.79, W=1.903, H=1.43, WB=2.857, FO=0.85, tyre=0.676, tw=0.275, rim=0.483,
        paint=(0.04, 0.33, 0.22), top=[(0, 0.56), (0.08, 0.70), (0.36, 0.80), (1.0, 0.91), (1.75, 0.99), (3.0, 1.02), (4.20, 1.06), (4.62, 1.04), (4.79, 0.90)],
        bottom=[(0, 0.28), (0.25, 0.16), (4.45, 0.17), (4.79, 0.40)], plan=[], cabin=[(1.75, 0.99), (2.18, 1.25), (2.62, 1.42), (3.08, 1.43), (3.55, 1.37), (3.95, 1.20), (4.20, 1.06)],
        cabin_w=(0.44, 0.355), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.40, 0.725), (0.86, 0.745), (0.89, 0.68), (0.80, 0.665), (0.44, 0.68)],
        drl=[(0.42, 0.715), (0.86, 0.735), (0.87, 0.705), (0.80, 0.69), (0.80, 0.70), (0.85, 0.722), (0.44, 0.704)], projectors=[(0.56, 0.70), (0.68, 0.705)],
        kidneys=[(0.03, 0.72), (0.26, 0.72), (0.30, 0.62), (0.30, 0.20), (0.24, 0.14), (0.03, 0.14)], grille_style="slats", grille_frame="Chrome",
        intakes=[[(0.48, 0.50), (0.86, 0.58), (0.88, 0.20), (0.52, 0.18), (0.44, 0.30)]], intake_blades=True,
        lip=[(-0.82, 0.13), (0.82, 0.13), (0.86, 0.16), (-0.86, 0.16)], lip_part="Trim",
        tails=[[(0.40, 0.93), (0.90, 0.94), (0.92, 0.84), (0.84, 0.84), (0.83, 0.90), (0.42, 0.905)]], tail_c=None,
        diffuser=[(-0.72, 0.34), (0.72, 0.34), (0.80, 0.17), (-0.80, 0.17)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.52, 0.64], z=0.25, r=0.05),
        wing=dict(style="lip", x=4.66, h=0.0, chord=0.12, span=0.74),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.42, 0.32, 0.14), w=0.04),
        caliper=RED, hood_vents=False, plate=(0.0, 0.30),
    ),
    "NissonGTX": dict(  # super coupe: boomerang lights, quad round tails, pedestal wing, quad pipes
        foot="Coupe", L=4.71, W=1.895, H=1.37, WB=2.78, FO=0.96, tyre=0.71, tw=0.285, rim=0.508, coupe=True,
        paint=(0.22, 0.24, 0.27), top=[(0, 0.56), (0.08, 0.70), (0.40, 0.80), (1.1, 0.91), (1.85, 0.99), (3.1, 1.02), (4.20, 1.08), (4.55, 1.07), (4.71, 0.95)],
        bottom=[(0, 0.26), (0.25, 0.15), (4.4, 0.16), (4.71, 0.38)], plan=[], cabin=[(1.85, 0.99), (2.25, 1.22), (2.65, 1.36), (3.0, 1.37), (3.35, 1.30), (3.8, 1.17), (4.20, 1.08)],
        cabin_w=(0.44, 0.35), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.40, 0.72), (0.88, 0.78), (0.90, 0.70), (0.75, 0.66), (0.45, 0.66)],
        drl=[(0.42, 0.715), (0.86, 0.77), (0.87, 0.752), (0.76, 0.70), (0.74, 0.69), (0.84, 0.742), (0.44, 0.70)], projectors=[(0.58, 0.69), (0.68, 0.695)],
        grille_c=[(-0.40, 0.62), (0.40, 0.62), (0.46, 0.34), (0.40, 0.22), (-0.40, 0.22), (-0.46, 0.34)], grille_style="mesh", grille_frame="Chrome",
        intakes=[[(0.56, 0.48), (0.88, 0.56), (0.90, 0.22), (0.60, 0.20), (0.52, 0.30)]], intake_blades=True,
        lip=[(-0.84, 0.13), (0.84, 0.13), (0.88, 0.16), (-0.88, 0.16)], lip_part="Trim",
        tails=[circ(0.76, 0.93, 0.07), circ(0.57, 0.93, 0.07)], tail_c=None,
        diffuser=[(-0.72, 0.36), (0.72, 0.36), (0.80, 0.17), (-0.80, 0.17)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.60, 0.73], z=0.26, r=0.06),
        wing=dict(style="pedestal", x=4.52, h=0.17, chord=0.24, span=0.86),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=6, pair=0.0, color=(0.10, 0.10, 0.11), w=0.06),
        caliper=RED, hood_vents=True, plate=(0.0, 0.32),
    ),
})

# Tier 4-5 supercars (no sheets): real dimensions, mid/rear-engine profiles, signature lights and aero.
LOUVRES = lambda x0, x1, n, half: [("Trim", [(-half, x0 + (x1 - x0) * i / n), (half, x0 + (x1 - x0) * i / n), (half, x0 + (x1 - x0) * i / n + 0.025), (-half, x0 + (x1 - x0) * i / n + 0.025)]) for i in range(n)]
CARS.update({
    "Porshe991": dict(  # rear-engine icon: round eyes, sloping roof to the tail, light bar, ducktail
        foot="Coupe", L=4.50, W=1.852, H=1.295, WB=2.45, FO=0.93, tyre=0.69, tw=0.28, rim=0.508, coupe=True,
        paint=(0.12, 0.55, 0.72), top=[(0, 0.50), (0.08, 0.60), (0.40, 0.68), (1.0, 0.80), (1.40, 0.88), (2.8, 0.95), (4.25, 0.98), (4.40, 0.98), (4.50, 0.88)],
        bottom=[(0, 0.26), (0.25, 0.14), (4.2, 0.15), (4.50, 0.36)], plan=[], cabin=[(1.40, 0.88), (1.80, 1.10), (2.15, 1.29), (2.55, 1.295), (3.0, 1.22), (3.7, 1.06), (4.25, 0.98)],
        cabin_w=(0.44, 0.34), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=circ(0.64, 0.63, 0.11), drl=[(0.55, 0.632), (0.73, 0.632), (0.73, 0.626), (0.55, 0.626)],
        projectors=[(0.60, 0.665), (0.68, 0.665), (0.60, 0.595), (0.68, 0.595)],
        grille_c=[(-0.40, 0.38), (0.40, 0.38), (0.42, 0.24), (-0.42, 0.24)], grille_style="mesh", grille_frame="Trim",
        intakes=[[(0.56, 0.40), (0.86, 0.44), (0.86, 0.26), (0.60, 0.24)]],
        lip=[(-0.80, 0.13), (0.80, 0.13), (0.84, 0.16), (-0.84, 0.16)],
        tail_c=[(-0.86, 0.90), (0.86, 0.90), (0.86, 0.878), (-0.86, 0.878)],
        tails=[[(0.62, 0.905), (0.89, 0.905), (0.90, 0.85), (0.66, 0.86)]],
        top_decals=LOUVRES(3.80, 4.15, 6, 0.32),
        diffuser=[(-0.66, 0.34), (0.66, 0.34), (0.74, 0.16), (-0.74, 0.16)], diff_accent=False,
        exhaust=dict(style="oval", xs=[0.14], z=0.25, r=0.055),
        wing=dict(style="lip", x=4.36, h=0.0, chord=0.20, span=0.78),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.10, color=(0.66, 0.67, 0.70), w=0.045),
        caliper=RED, hood_vents=False, plate=(0.0, 0.42),
    ),
    "CorvettZR1": dict(  # mid-engine: sharp nose, huge side intakes, glass engine bay, centre quad pipes
        foot="Supercar", L=4.685, W=2.025, H=1.235, WB=2.72, FO=1.00, tyre=0.69, tw=0.31, rim=0.533, coupe=True, two_seat=True,
        paint=(0.05, 0.33, 0.85), top=[(0, 0.48), (0.08, 0.58), (0.40, 0.66), (0.9, 0.74), (1.30, 0.80), (2.4, 0.90), (3.30, 1.02), (4.40, 1.05), (4.685, 0.95)],
        bottom=[(0, 0.24), (0.25, 0.13), (4.4, 0.14), (4.685, 0.36)], plan=[], cabin=[(1.30, 0.80), (1.65, 1.02), (2.05, 1.22), (2.45, 1.235), (2.80, 1.18), (3.10, 1.10), (3.30, 1.02)],
        cabin_w=(0.44, 0.32), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.50, 0.60), (0.92, 0.66), (0.94, 0.60), (0.80, 0.56), (0.56, 0.56)],
        drl=[(0.52, 0.598), (0.92, 0.655), (0.925, 0.643), (0.54, 0.588)], projectors=[(0.66, 0.585), (0.76, 0.595)],
        grille_c=[(-0.30, 0.36), (0.30, 0.36), (0.34, 0.22), (-0.34, 0.22)], grille_style="hex", grille_frame="Trim",
        intakes=[[(0.46, 0.50), (0.92, 0.56), (0.94, 0.20), (0.50, 0.18), (0.40, 0.30)]], intake_blades=True,
        lip=[(-0.88, 0.11), (0.88, 0.11), (0.92, 0.14), (-0.92, 0.14)], lip_part="Trim",
        side_decals=[("Trim", [(2.85, 0.45), (3.40, 0.86), (3.55, 0.86), (3.55, 0.32), (2.95, 0.34)])],
        top_decals=LOUVRES(3.55, 4.10, 7, 0.36),
        tails=[[(0.40, 0.98), (0.92, 1.00), (0.94, 0.90), (0.80, 0.92), (0.45, 0.94)]], tail_c=None,
        diffuser=[(-0.76, 0.36), (0.76, 0.36), (0.84, 0.15), (-0.84, 0.15)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.07, 0.20], z=0.30, r=0.05),
        wing=dict(style="pedestal", x=4.50, h=0.12, chord=0.26, span=0.86),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.08, 0.08, 0.09), w=0.035),
        caliper=(0.95, 0.75, 0.05), hood_vents=True, plate=(0.0, 0.30),
    ),
    "AvdiR8": dict(  # mid-engine V10: wide honeycomb mouth, contrast side blades, slim light bars
        foot="Supercar", L=4.43, W=1.94, H=1.24, WB=2.65, FO=0.90, tyre=0.69, tw=0.30, rim=0.508, coupe=True, two_seat=True,
        paint=(0.58, 0.60, 0.63), top=[(0, 0.50), (0.08, 0.60), (0.40, 0.68), (0.9, 0.76), (1.25, 0.82), (2.3, 0.92), (3.25, 1.05), (4.20, 1.06), (4.43, 0.95)],
        bottom=[(0, 0.26), (0.25, 0.14), (4.15, 0.15), (4.43, 0.36)], plan=[], cabin=[(1.25, 0.82), (1.60, 1.03), (2.0, 1.22), (2.4, 1.24), (2.75, 1.18), (3.05, 1.10), (3.25, 1.05)],
        cabin_w=(0.44, 0.33), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.46, 0.62), (0.90, 0.68), (0.92, 0.61), (0.70, 0.58), (0.50, 0.57)],
        drl=[(0.48, 0.615), (0.90, 0.672), (0.905, 0.658), (0.70, 0.62), (0.50, 0.602)], projectors=[(0.62, 0.595), (0.74, 0.605)],
        grille_c=[(-0.48, 0.52), (0.48, 0.52), (0.56, 0.40), (0.50, 0.20), (-0.50, 0.20), (-0.56, 0.40)], grille_style="hex", grille_frame="Trim",
        intakes=[[(0.64, 0.42), (0.90, 0.48), (0.92, 0.22), (0.68, 0.20)]],
        lip=[(-0.86, 0.13), (0.86, 0.13), (0.90, 0.16), (-0.90, 0.16)], lip_part="Trim",
        side_decals=[("Trim", [(2.90, 0.30), (3.18, 0.30), (3.30, 0.92), (3.05, 0.92)]), ("GrilleMesh", [(2.96, 0.38), (3.12, 0.38), (3.20, 0.82), (3.06, 0.82)])],
        top_decals=LOUVRES(3.45, 4.0, 6, 0.38),
        tails=[[(0.36, 0.92), (0.92, 0.94), (0.94, 0.88), (0.40, 0.89)]], tail_c=None,
        tail_panel=[(-0.80, 0.86), (0.80, 0.86), (0.80, 0.60), (-0.80, 0.60)],
        diffuser=[(-0.74, 0.36), (0.74, 0.36), (0.82, 0.15), (-0.82, 0.15)], diff_accent=False,
        exhaust=dict(style="oval", xs=[0.60], z=0.28, r=0.07),
        wing=dict(style="lip", x=4.30, h=0.0, chord=0.14, span=0.80),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.11, color=(0.10, 0.10, 0.11), w=0.05),
        caliper=RED, hood_vents=False, plate=(0.0, 0.30),
    ),
    "Hurricane": dict(  # raging bull: wedge nose, Y lights, hex intakes, roof fin and big wing
        foot="Hypercar", L=4.55, W=1.945, H=1.22, WB=2.62, FO=0.98, tyre=0.69, tw=0.31, rim=0.508, coupe=True, two_seat=True, roof_fin=True,
        paint=(0.42, 0.78, 0.05), top=[(0, 0.42), (0.08, 0.52), (0.40, 0.62), (0.9, 0.72), (1.30, 0.80), (2.3, 0.90), (3.25, 1.03), (4.30, 1.05), (4.55, 0.95)],
        bottom=[(0, 0.22), (0.25, 0.12), (4.25, 0.13), (4.55, 0.36)], plan=[], cabin=[(1.30, 0.80), (1.65, 1.00), (2.05, 1.20), (2.40, 1.22), (2.75, 1.16), (3.05, 1.09), (3.25, 1.03)],
        cabin_w=(0.44, 0.32), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.44, 0.54), (0.92, 0.62), (0.94, 0.55), (0.70, 0.50), (0.48, 0.48)],
        drl=[(0.50, 0.53), (0.70, 0.56), (0.90, 0.61), (0.91, 0.595), (0.72, 0.548), (0.80, 0.52), (0.78, 0.512), (0.69, 0.540), (0.52, 0.518)],
        projectors=[(0.60, 0.515), (0.70, 0.525)],
        grille_c=[(-0.36, 0.40), (0.36, 0.40), (0.42, 0.20), (-0.42, 0.20)], grille_style="hex", grille_frame="Trim",
        intakes=[[(0.48, 0.44), (0.92, 0.50), (0.94, 0.16), (0.56, 0.16)]], intake_blades=True,
        lip=[(-0.88, 0.11), (0.88, 0.11), (0.92, 0.14), (-0.92, 0.14)], lip_part="Trim",
        side_decals=[("Trim", [(2.80, 0.40), (3.45, 0.84), (3.60, 0.84), (3.60, 0.30), (2.90, 0.30)])],
        top_decals=LOUVRES(3.50, 4.10, 7, 0.40),
        tails=[[(0.40, 0.98), (0.90, 1.00), (0.92, 0.90), (0.84, 0.90), (0.82, 0.95), (0.44, 0.95)]], tail_c=None,
        tail_panel=[(-0.86, 0.88), (0.86, 0.88), (0.86, 0.62), (-0.86, 0.62)],
        diffuser=[(-0.76, 0.40), (0.76, 0.40), (0.84, 0.15), (-0.84, 0.15)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.11], z=0.70, r=0.055),
        wing=dict(style="pedestal", x=4.42, h=0.26, chord=0.30, span=0.90),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=6, pair=0.06, color=(0.06, 0.06, 0.065), w=0.05),
        caliper=(0.85, 0.55, 0.10), hood_vents=True, plate=(0.0, 0.30),
    ),
    "Ferrara812": dict(  # front-engine V12 GT: very long hood, egg-crate mouth, quad round tails
        foot="GT", L=4.657, W=1.971, H=1.276, WB=2.72, FO=1.00, tyre=0.71, tw=0.30, rim=0.508, coupe=True, two_seat=True,
        paint=(0.78, 0.03, 0.03), top=[(0, 0.52), (0.08, 0.64), (0.40, 0.72), (1.2, 0.86), (2.05, 0.94), (3.0, 0.97), (4.10, 1.00), (4.50, 0.99), (4.657, 0.90)],
        bottom=[(0, 0.26), (0.25, 0.14), (4.35, 0.15), (4.657, 0.36)], plan=[], cabin=[(2.05, 0.94), (2.45, 1.12), (2.80, 1.27), (3.15, 1.276), (3.45, 1.20), (3.85, 1.07), (4.10, 1.00)],
        cabin_w=(0.44, 0.33), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.40, 0.66), (0.90, 0.71), (0.92, 0.63), (0.70, 0.60), (0.48, 0.60)],
        drl=[(0.42, 0.655), (0.90, 0.703), (0.905, 0.69), (0.44, 0.644)], projectors=[(0.62, 0.635), (0.74, 0.645)],
        grille_c=[(-0.48, 0.50), (0.48, 0.50), (0.56, 0.36), (0.48, 0.22), (-0.48, 0.22), (-0.56, 0.36)], grille_style="mesh", grille_frame="Trim",
        intakes=[[(0.62, 0.42), (0.88, 0.48), (0.90, 0.24), (0.66, 0.22)]],
        lip=[(-0.86, 0.13), (0.86, 0.13), (0.90, 0.16), (-0.90, 0.16)], lip_part="Trim",
        side_decals=[("Trim", [(1.50, 0.55), (1.95, 0.62), (1.95, 0.50), (1.55, 0.48)])],
        tails=[circ(0.78, 0.90, 0.055), circ(0.62, 0.90, 0.055)], tail_c=None,
        diffuser=[(-0.72, 0.36), (0.72, 0.36), (0.80, 0.15), (-0.80, 0.15)], diff_accent=False,
        exhaust=dict(style="round", xs=[0.56, 0.68], z=0.26, r=0.05),
        wing=dict(style="lip", x=4.52, h=0.0, chord=0.14, span=0.80),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=5, pair=0.11, color=(0.12, 0.12, 0.13), w=0.05),
        caliper=(0.92, 0.75, 0.05), hood_vents=True, plate=(0.0, 0.30),
    ),
    "McLaronP1": dict(  # hypercar: teardrop canopy, huge front ducts, C-shaped tail light, active wing
        foot="Hypercar", L=4.588, W=1.946, H=1.188, WB=2.67, FO=1.00, tyre=0.70, tw=0.31, rim=0.508, coupe=True, two_seat=True,
        paint=(0.98, 0.42, 0.04), top=[(0, 0.44), (0.08, 0.54), (0.40, 0.62), (0.9, 0.70), (1.25, 0.76), (2.3, 0.86), (3.20, 1.00), (4.30, 1.02), (4.588, 0.90)],
        bottom=[(0, 0.22), (0.25, 0.11), (4.25, 0.12), (4.588, 0.34)], plan=[], cabin=[(1.25, 0.76), (1.60, 0.98), (2.0, 1.17), (2.35, 1.188), (2.70, 1.12), (3.0, 1.05), (3.20, 1.00)],
        cabin_w=(0.44, 0.31), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.46, 0.53), (0.88, 0.60), (0.90, 0.53), (0.70, 0.49), (0.50, 0.47)],
        drl=[(0.50, 0.52), (0.86, 0.585), (0.87, 0.57), (0.70, 0.53), (0.52, 0.505)], projectors=[(0.66, 0.515), (0.76, 0.525)],
        intakes=[[(0.30, 0.40), (0.92, 0.46), (0.94, 0.16), (0.36, 0.16)]], intake_blades=True,
        lip=[(-0.88, 0.10), (0.88, 0.10), (0.92, 0.13), (-0.92, 0.13)], lip_part="Trim",
        side_decals=[("Trim", [(2.70, 0.35), (3.35, 0.82), (3.50, 0.82), (3.50, 0.26), (2.80, 0.26)])],
        top_decals=LOUVRES(3.40, 4.05, 7, 0.40),
        tail_c=[(-0.90, 0.955), (0.90, 0.955), (0.90, 0.93), (-0.90, 0.93)],
        tails=[[(0.82, 0.955), (0.92, 0.955), (0.92, 0.80), (0.86, 0.80)]],
        tail_panel=[(-0.86, 0.90), (0.86, 0.90), (0.86, 0.50), (-0.86, 0.50)],
        diffuser=[(-0.78, 0.40), (0.78, 0.40), (0.86, 0.14), (-0.86, 0.14)], diff_accent=False,
        exhaust=dict(style="center", xs=[0.0], z=0.62, r=0.09),
        wing=dict(style="pedestal", x=4.42, h=0.20, chord=0.32, span=0.90),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.10, 0.10, 0.11), w=0.035),
        caliper=(0.85, 0.85, 0.88), hood_vents=True, plate=(0.0, 0.30),
    ),
    "Chyron": dict(  # 1500 hp hypercar: horseshoe grille, chrome C-line, light-bar tail, centre exhaust
        foot="Hypercar", L=4.544, W=2.038, H=1.212, WB=2.711, FO=0.95, tyre=0.71, tw=0.32, rim=0.533, coupe=True, two_seat=True,
        paint=(0.05, 0.09, 0.24), top=[(0, 0.50), (0.08, 0.60), (0.40, 0.70), (1.0, 0.80), (1.35, 0.85), (2.3, 0.93), (3.25, 1.02), (4.30, 1.04), (4.544, 0.92)],
        bottom=[(0, 0.24), (0.25, 0.12), (4.25, 0.13), (4.544, 0.36)], plan=[], cabin=[(1.35, 0.85), (1.70, 1.03), (2.05, 1.20), (2.45, 1.212), (2.80, 1.15), (3.05, 1.08), (3.25, 1.02)],
        cabin_w=(0.44, 0.32), shoulder=0.3, tuck=0.88, topr=0.9, p=4.6,
        head_housing=[(0.50, 0.66), (0.90, 0.70), (0.92, 0.62), (0.56, 0.60)],
        drl=[(0.52, 0.66), (0.90, 0.695), (0.905, 0.685), (0.54, 0.65)], projectors=[(0.60, 0.635), (0.68, 0.64), (0.76, 0.645), (0.84, 0.65)],
        grille_c=[(0.0, 0.64), (0.15, 0.60), (0.18, 0.44), (0.11, 0.30), (-0.11, 0.30), (-0.18, 0.44), (-0.15, 0.60)], grille_style="mesh", grille_frame="Chrome",
        intakes=[[(0.40, 0.46), (0.92, 0.52), (0.94, 0.18), (0.46, 0.18)]], intake_blades=True,
        lip=[(-0.90, 0.12), (0.90, 0.12), (0.94, 0.15), (-0.94, 0.15)], lip_part="Trim",
        side_decals=[("Chrome", [(2.75 + 0.42 * math.cos(math.radians(a)), 0.62 + 0.42 * math.sin(math.radians(a))) for a in range(70, 291, 10)]
                      + [(2.75 + 0.36 * math.cos(math.radians(a)), 0.62 + 0.36 * math.sin(math.radians(a))) for a in range(290, 69, -10)]),
                     ("Trim", [(2.75 + 0.33 * math.cos(math.radians(a)), 0.62 + 0.30 * math.sin(math.radians(a))) for a in range(100, 261, 10)])],
        top_decals=LOUVRES(3.45, 4.05, 7, 0.40),
        tail_c=[(-0.90, 0.93), (0.90, 0.93), (0.90, 0.905), (-0.90, 0.905)], tails=[[(0.70, 0.935), (0.92, 0.935), (0.92, 0.90), (0.72, 0.90)]],
        tail_panel=[(-0.86, 0.88), (0.86, 0.88), (0.86, 0.48), (-0.86, 0.48)],
        diffuser=[(-0.80, 0.40), (0.80, 0.40), (0.88, 0.14), (-0.88, 0.14)], diff_accent=False,
        exhaust=dict(style="center", xs=[0.0], z=0.30, r=0.11),
        wing=dict(style="pedestal", x=4.40, h=0.07, chord=0.30, span=0.86),
        skirt_accent=False, arch_trim=False, rims=dict(spokes=10, pair=0.0, color=(0.55, 0.56, 0.60), w=0.04),
        caliper=(0.05, 0.25, 0.80), hood_vents=False, plate=(0.0, 0.30),
    ),
})

# ------------------------------------------------------------------ the shell model


class Shell:
    """Lower body: a lofted ring per Y whose half-width peaks at the shoulder line."""

    def __init__(self, c):
        Lg, Wg = FOOT[c["foot"]]
        self.c = c
        self.L, self.W = Lg, Wg
        self.k = Lg / c["L"]
        self.kx = (Wg - 0.2) / c["W"]  # body width (mirrors out) = collider width - 0.2
        self.kz = self.k * HEIGHT_K
        Lr = c["L"]
        top = list(c["top"])
        # tail: a near-vertical rear face down from the deck edge
        top[-1] = (Lr, top[-2][1] - 0.05)
        # the bonnet's leading edge sits just above the headlights (no lights smeared onto the hood)
        hl_top = max(p[1] for p in c["head_housing"])
        top[0] = (0, max(top[0][1], hl_top - 0.10))
        top[1] = (top[1][0], max(top[1][1], hl_top + 0.025))
        self.top = [(self.Y(x), self.Z(z)) for x, z in top]
        sill = c["bottom"][1][1]
        bottom = [(0, sill + 0.07), (0.22, sill), (Lr - 0.32, sill + 0.01), (Lr, sill + 0.09)]
        self.bottom = [(self.Y(x), self.Z(z)) for x, z in bottom]
        plan = [(0, 0.80), (0.10, 0.92), (0.45, 0.985), (1.1, 1), (Lr - 1.1, 1), (Lr - 0.3, 0.975), (Lr, 0.9)]
        self.plan = [(self.Y(x), f * (Wg - 0.2) / 2) for x, f in plan]
        self.vs, self.tuck, self.topr, self.p = 0.35, 0.9, 0.93, 7.0
        self.y0, self.y1 = -Lg / 2, Lg / 2

    def Y(self, x):
        return -self.L / 2 + x * self.k

    def Z(self, z):
        return z * self.kz

    def X(self, x):
        return x * self.kx

    def f(self, v):
        if v < self.vs:
            t = (v + 1) / (self.vs + 1)
            return self.tuck + (1 - self.tuck) * math.sin(t * math.pi / 2)
        t = (v - self.vs) / (1 - self.vs)
        return 1 - (1 - self.topr) * t**1.6

    def section(self, y):
        zb, zt = sample(self.bottom, y), sample(self.top, y)
        return (zb + zt) / 2, (zt - zb) / 2, sample(self.plan, y)

    def half_at(self, y, z):
        """Body half-width at (y, z); 0 outside the section."""
        if y < self.y0 - 1e-6 or y > self.y1 + 1e-6:
            return 0.0
        zc, hh, w = self.section(y)
        v = (z - zc) / hh
        if abs(v) >= 1:
            return 0.0
        s = abs(v) ** (self.p / 2)
        c = math.sqrt(max(0.0, 1 - s * s))
        return c ** (2 / self.p) * w * self.f(v)

    def _scan(self, x, z, start, step):
        y, best, best_y = start, -1.0, start
        for _ in range(300):
            h = self.half_at(y, z)
            if h >= abs(x):
                lo, hi = y - step, y  # refine: lo outside, hi inside
                for _ in range(14):
                    mid = (lo + hi) / 2
                    if self.half_at(mid, z) >= abs(x):
                        hi = mid
                    else:
                        lo = mid
                return hi
            if h > best:
                best, best_y = h, y
            y += step
        return best_y

    def front_y(self, x, z):
        return self._scan(x, z, self.y0, 0.015)

    def rear_y(self, x, z):
        return self._scan(x, z, self.y1, -0.015)

    def top_z(self, x, y):
        zc, hh, w = self.section(y)
        lo, hi = self.vs, 1.0

        def half(v):
            s = abs(v) ** (self.p / 2)
            return math.sqrt(max(0.0, 1 - s * s)) ** (2 / self.p) * w * self.f(v)

        if half(lo) < abs(x):
            return None
        for _ in range(30):
            mid = (lo + hi) / 2
            if half(mid) >= abs(x):
                lo = mid
            else:
                hi = mid
        return zc + lo * hh

    def build(self, mat):
        bm = bmesh.new()
        ring = 48
        rings = []
        for y in cosine_spacing(self.y0, self.y1, 60):
            zc, hh, w = self.section(y)
            verts = []
            for i in range(ring):
                a = 2 * math.pi * i / ring
                ca, sa = math.cos(a), math.sin(a)
                u = math.copysign(abs(ca) ** (2 / self.p), ca)
                v = math.copysign(abs(sa) ** (2 / self.p), sa)
                verts.append(bm.verts.new((u * w * self.f(v), y, zc + v * hh)))
            rings.append(verts)
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(ring):
                j = (i + 1) % ring
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
        return link_mesh("Body", bm, mat)


# ------------------------------------------------------------------ geometry helpers


def densify(poly, step):
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        d = math.dist(a, b)
        k = max(1, int(d / step))
        for j in range(k):
            t = j / k
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def prism(bm, poly, project, depth, step=0.18):
    """Extrude a 2D outline projected onto the body: project(a, b, off) -> 3D point,
    off > 0 is outward. Front face at +depth[0], back face at -depth[1]."""
    out_off, in_off = depth
    if step < 1.0:
        # surface-conforming patch: clip the outline into small cells, project each corner
        hint = getattr(project, "hint", None)
        for piece in cells(poly, CELL):
            vs = [bm.verts.new(project(a, b, out_off)) for a, b in piece]
            try:
                f = bm.faces.new(vs)
            except ValueError:
                continue
            f.normal_update()
            if hint is not None and f.normal.dot(hint) < 0:
                f.normal_flip()
        return
    poly = densify(poly, step)
    if len(poly) < 3:
        return
    front = [bm.verts.new(project(a, b, out_off)) for a, b in poly]
    back = [bm.verts.new(project(a, b, -in_off)) for a, b in poly]
    made = []
    try:
        made.append(bm.faces.new(front))
        made.append(bm.faces.new(list(reversed(back))))
    except ValueError:
        pass
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        try:
            made.append(bm.faces.new((front[i], back[i], back[j], front[j])))
        except ValueError:
            pass
    if made:
        bmesh.ops.recalc_face_normals(bm, faces=made)


CELL = 0.05  # metres


def clip(poly, axis, val, keep_above):
    out = []
    n = len(poly)
    for i in range(n):
        p, q = poly[i], poly[(i + 1) % n]
        pin = (p[axis] >= val) == keep_above
        qin = (q[axis] >= val) == keep_above
        if pin:
            out.append(p)
        if pin != qin:
            t = (val - p[axis]) / (q[axis] - p[axis])
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def cells(poly, size):
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    x = min(xs)
    while x < max(xs):
        y = min(ys)
        while y < max(ys):
            piece = poly
            for axis, val, above in ((0, x, True), (0, x + size, False), (1, y, True), (1, y + size, False)):
                piece = clip(piece, axis, val, above)
                if len(piece) < 3:
                    break
            if len(piece) >= 3:
                yield piece
            y += size
        x += size


def mirror_x(poly):
    return [(-a, b) for a, b in reversed(poly)]


def inside(poly, x, y):
    hit = False
    n = len(poly)
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            hit = not hit
    return hit


def scale_poly(poly, s, center=None):
    cx = sum(p[0] for p in poly) / len(poly) if center is None else center[0]
    cy = sum(p[1] for p in poly) / len(poly) if center is None else center[1]
    return [(cx + (x - cx) * s, cy + (y - cy) * s) for x, y in poly]


def finish(name, bm, mat, bev=0.0, smooth_angle=None, recalc=True):
    if not bm.verts:
        bm.free()
        return None
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    if recalc:
        obj = link_mesh(name, bm, mat)
    else:  # decals: faces were oriented one by one
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(mat)
    if bev:
        bevel(obj, bev)
    if smooth_angle:
        smooth(obj, smooth_angle)
    return obj


# ------------------------------------------------------------------ the car


def build_car(car_id):
    c = CARS[car_id]
    clear_scene()
    sh = Shell(c)
    L, W = sh.L, sh.W
    X, Y, Z = sh.X, sh.Y, sh.Z

    mats = {
        "Paint": material("Paint", c["paint"], metallic=0.6, rough=0.25),
        "Glass": material("Glass", (0.02, 0.03, 0.04), metallic=0.3, rough=0.05),
        "Trim": material("Trim", BLACK, rough=0.35),
        "Chrome": material("Chrome", CHROME, metallic=1.0, rough=0.15),
        "Accents": material("Accents", RED, rough=0.4),
        "GrilleMesh": material("GrilleMesh", GRILLE, rough=0.5),
        "Headlights": material("Headlight", (1.0, 0.98, 0.94), emission=3.0),
        "Taillights": material("Taillight", (0.8, 0.02, 0.02), emission=3.0),
        "Rubber": material("Rubber", (0.025, 0.025, 0.025), rough=0.85),
        "Rims": material("Rim", c["rims"]["color"], metallic=0.9, rough=0.25),
        "Brakes": material("Brakes", (0.33, 0.33, 0.35), metallic=0.8, rough=0.4),
        "Calipers": material("Calipers", c["caliper"], rough=0.35),
        "Interior": material("Interior", (0.05, 0.05, 0.055), rough=0.7),
        "Carbon": material("Carbon", (0.025, 0.025, 0.028), rough=0.3),
    }
    for m in mats.values():  # Workbench previews show the viewport colour
        bsdf = m.node_tree.nodes["Principled BSDF"]
        m.diffuse_color = bsdf.inputs["Base Color"].default_value
        m.metallic = min(0.5, bsdf.inputs["Metallic"].default_value)
        m.roughness = 0.35
    bms = {k: bmesh.new() for k in ("Trim", "Chrome", "Accents", "GrilleMesh", "Headlights", "Taillights")}

    # --- body + arches
    body = sh.build(mats["Paint"])
    r = c["tyre"] / 2 * sh.kz
    axles = (Y(c["FO"]), Y(c["FO"] + c["WB"]))
    cut_arches(body, axles, r + 0.16, r + 0.03, W - 0.2, well_depth=1.0)
    smooth(body, 40)

    # projections (studs); front/rear outlines are given in metres
    def surf(base, hint):
        """base(a, b) -> surface point (studs); offsets go along the numeric surface normal."""
        hint = Vector(hint)

        def p(a, b, off):
            P = Vector(base(a, b))
            if not off:
                return tuple(P)
            e = 0.012
            n = (Vector(base(a + e, b)) - Vector(base(a - e, b))).cross(Vector(base(a, b + e)) - Vector(base(a, b - e)))
            if n.length < 1e-9:
                n = hint.copy()
            n.normalize()
            if n.dot(hint) < 0:
                n = -n
            if n.dot(hint) < 0.25:  # silhouette edge: lean toward the view direction
                n = (n + hint).normalized()
            return tuple(P + n * off)

        p.hint = hint
        return p

    proj_front = surf(lambda a, b: (X(a), sh.front_y(X(a), Z(b)), Z(b)), (0, -1, 0))
    proj_rear = surf(lambda a, b: (X(a), sh.rear_y(X(a), Z(b)), Z(b)), (0, 1, 0))

    def side_proj(side):  # a = x along the car (m), b = z (m)
        return surf(lambda a, b: (side * sh.half_at(Y(a), Z(b)), Y(a), Z(b)), (side, 0, 0))

    top_proj = surf(lambda a, b: (X(a), Y(b), sh.top_z(X(a), Y(b)) or Z(0.9)), (0, 0, 1))  # a across, b along

    def both(poly):
        return [poly, mirror_x(poly)]

    # --- greenhouse: glass and painted roof
    cab = [(Y(x), Z(z)) for x, z in c["cabin"]]
    c0, c1 = cab[0][0], cab[-1][0]
    belt = [(y, sample(sh.top, y) - 0.25) for y in cosine_spacing(c0, c1, 10)]
    half_b = [(y, sh.half_at(y, zb) * 0.93) for y, zb in belt]
    cw0, cw1 = c["cabin_w"]
    cw1 = cw1 * 1.1
    half_t = [(c0, W * (cw1 - 0.05)), ((c0 + c1) / 2, W * cw1), (c1, W * (cw1 - 0.04))]
    green = loft("Greenhouse", cosine_spacing(c0, c1, 80), belt, cab, half_b, half_t, mats["Glass"], ring=88, power=GLASS_P)

    def glass_half(y, z):
        zb, zt = sample(belt, y), sample(cab, y)
        zc, hh = (zb + zt) / 2, (zt - zb) / 2
        v = max(-1.0, min(1.0, (z - zc) / hh))
        ss = abs(v) ** (GLASS_P / 2)
        cc = math.sqrt(max(0.0, 1 - ss * ss)) ** (2 / GLASS_P)
        wb, wt = sample(half_b, y), sample(half_t, y)
        return cc * (wb + (wt - wb) * (v + 1) / 2)

    # Split the greenhouse face by face: window glass, painted roof + A/C pillars, black B-pillar.
    xs_cab = [p[0] for p in c["cabin"]]
    zs_cab = [p[1] for p in c["cabin"]]
    b_pillar = (xs_cab[2] + xs_cab[4]) / 2 + 0.05
    belt_m = lambda xm: sample(sh.top, Y(xm)) / sh.kz
    cab_m = lambda xm: sample(cab, Y(xm)) / sh.kz
    a0 = xs_cab[0] + c.get("a_pillar", 0.30)
    r_top = xs_cab[4] + c.get("dlo_rear", 0.0)
    r_bot = xs_cab[5] - 0.05 + c.get("dlo_rear", 0.0)
    dlo = [(a0, belt_m(a0) + 0.03)]
    for i in range(11):  # up the A-pillar, parallel to the windscreen
        t = i / 10
        xm = a0 + (xs_cab[2] + 0.06 - a0) * t
        dlo.append((xm, min(cab_m(xm - 0.18) - 0.06, belt_m(a0) + 0.03 + (zs_cab[2] - 0.10 - belt_m(a0) - 0.03) * t)))
    for i in range(1, 11):  # along the roof
        xm = xs_cab[2] + 0.06 + (r_top - xs_cab[2] - 0.06) * i / 10
        dlo.append((xm, cab_m(xm) - 0.10))
    dlo += [(r_bot, cab_m(r_bot) - 0.14), (r_bot - 0.12, belt_m(r_bot - 0.12) + 0.03)]
    for i in range(1, 10):  # back along the belt
        xm = r_bot - 0.12 + (a0 - r_bot + 0.12) * i / 10
        dlo.append((xm, belt_m(xm) + 0.03))
    ws_end, rg_start = Y(xs_cab[2]), Y(xs_cab[4])
    mid_half = lambda y: glass_half(y, (sample(belt, y) + sample(cab, y)) / 2)
    bm = bmesh.new()
    bm.from_mesh(green.data)
    for face in bm.faces:
        p, n = face.calc_center_median(), face.normal
        am, bz = (p.y + L / 2) / sh.k, p.z / sh.kz
        if p.z < sample(sh.top, p.y) - 0.05:
            kind = 0  # inside the body, unseen
        elif abs(n.x) >= 0.55:
            if inside(dlo, am, bz):
                kind = 2 if abs(am - b_pillar) < 0.05 and not c.get("coupe") else 0
            else:
                kind = 1
        elif p.y < ws_end:
            kind = 0 if abs(p.x) < mid_half(p.y) - 0.42 else 1
        elif p.y > rg_start:
            kind = 0 if abs(p.x) < mid_half(p.y) - 0.62 and p.z > sample(sh.top, p.y) + 0.12 else 1
        else:
            kind = 1
        face.material_index = kind
    bm.to_mesh(green.data)
    bm.free()
    green.data.materials.append(mats["Carbon"] if c.get("black_roof") else mats["Paint"])
    green.data.materials.append(mats["Trim"])
    select_only(green)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.context.scene.objects):
        if obj.name.startswith("Greenhouse"):
            used = {poly.material_index for poly in obj.data.polygons}
            mat = obj.data.materials[used.pop()] if used else None
            name = {"Glass": "Glass", "Trim": "BPillar"}.get(mat.name if mat else "", "Roof")
            obj.name = name
            obj.data.name = name
            # keep only the one material slot this piece uses
            keep = mat
            obj.data.materials.clear()
            obj.data.materials.append(keep)
            for poly in obj.data.polygons:
                poly.material_index = 0
            smooth(obj, 40)

    # window surrounds: black pillar strips (A and B) on the glass sides
    gl_bm = bms["Trim"]
    xs_cab = [p[0] for p in c["cabin"]]
    b_pillar = (xs_cab[2] + xs_cab[4]) / 2 + 0.05
    for side in (-1, 1):
        if c.get("belt_chrome"):
            band = [(xs_cab[0] + 0.15, 0.0), (xs_cab[-1] - 0.05, 0.0)]
            pts = []
            for i in range(13):
                xa = band[0][0] + (band[1][0] - band[0][0]) * i / 12
                pts.append(xa)
            sp = side_proj(side)
            for x0, x1 in zip(pts, pts[1:]):
                yy0, yy1 = Y(x0), Y(x1)
                z0 = sample(sh.top, yy0) - 0.12
                z1 = sample(sh.top, yy1) - 0.12
                h0, h1 = sh.half_at(yy0, z0), sh.half_at(yy1, z1)
                add_box(bms["Chrome"], (0.05, yy1 - yy0 + 0.02, 0.07), (side * ((h0 + h1) / 2 + 0.005), (yy0 + yy1) / 2, (z0 + z1) / 2))

    # --- front fascia
    pf = proj_front
    for poly in both(c["head_housing"]):
        prism(bms["Trim"], poly, pf, (0.02, 0.15), step=0.04)
    for poly in both(c["drl"]):
        # thicken thin DRL strips so they read at game distance
        zc_ = sum(p[1] for p in poly) / len(poly)
        poly = [(a, zc_ + (b - zc_) * 1.8) for a, b in poly]
        prism(bms["Headlights"], poly, pf, (0.045, 0.1), step=0.04)
    for side in (-1, 1):
        for px, pz in c["projectors"]:
            sq = [(side * px - 0.028, pz - 0.022), (side * px + 0.028, pz - 0.022), (side * px + 0.028, pz + 0.022), (side * px - 0.028, pz + 0.022)]
            prism(bms["Headlights"], sq, pf, (0.04, 0.1), step=0.05)

    def grille(poly, frame_part):
        # frame (slightly bigger outline), recessed black fill, pattern on top of the fill
        prism(bms[frame_part], scale_poly(poly, 1.0), pf, (0.04, 0.1), step=0.06)
        inner = scale_poly(poly, 0.93)
        prism(bms["Trim"], inner, pf, (0.06, 0.12), step=0.06)  # fill sits proud of the frame's inner lip
        style = c["grille_style"]
        xs = [p[0] for p in inner]
        zs = [p[1] for p in inner]
        mesh_bm = bms["Chrome"] if style in ("dots", "vslats") else bms["GrilleMesh"]
        if style == "slats":
            z = min(zs) + 0.03
            while z < max(zs) - 0.02:
                row = [x for x in frange(min(xs), max(xs), 0.01) if inside(inner, x, z)]
                if row:
                    prism(mesh_bm, [(row[0], z - 0.008), (row[-1], z - 0.008), (row[-1], z + 0.008), (row[0], z + 0.008)], pf, (0.08, 0.05), step=0.05)
                z += 0.045
            return
        if style == "vslats":
            x = min(xs) + 0.03
            while x < max(xs) - 0.02:
                col = [z for z in frange(min(zs), max(zs), 0.01) if inside(inner, x, z)]
                if col:
                    prism(mesh_bm, [(x - 0.007, col[0]), (x + 0.007, col[0]), (x + 0.007, col[-1]), (x - 0.007, col[-1])], pf, (0.08, 0.05), step=0.05)
                x += 0.04
            return
        sp = {"diamond": 0.06, "hex": 0.055, "mesh": 0.045, "dots": 0.05}[style]
        sz = {"diamond": 0.022, "hex": 0.022, "mesh": 0.016, "dots": 0.012}[style]
        row = 0
        z = min(zs) + sp / 2
        while z < max(zs):
            x = min(xs) + (sp / 2 if row % 2 else 0)
            while x < max(xs):
                if inside(inner, x, z) and inside(inner, x + sz, z) and inside(inner, x - sz, z):
                    if style in ("diamond", "mesh"):
                        cell = [(x - sz, z), (x, z - sz * 0.8), (x + sz, z), (x, z + sz * 0.8)]
                    elif style == "hex":
                        cell = [(x + sz * math.cos(a), z + sz * 0.85 * math.sin(a)) for a in [i * math.pi / 3 for i in range(6)]]
                    else:
                        cell = [(x - sz, z - sz), (x + sz, z - sz), (x + sz, z + sz), (x - sz, z + sz)]
                    prism(mesh_bm, cell, pf, (0.08, 0.04), step=1.0)
                x += sp
            z += sp * 0.86
            row += 1

    if "grille_c" in c:
        grille(c["grille_c"], c["grille_frame"])
    if "grille2_c" in c:
        grille(c["grille2_c"], c["grille_frame"])
    if "kidneys" in c:
        for poly in both(c["kidneys"]):
            grille(poly, c["grille_frame"])
    if "badge" in c:
        bd = c["badge"]
        circ = [(bd["r"] * math.cos(a), bd["z"] + bd["r"] * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]]
        prism(bms["Chrome"], circ, pf, (0.11, 0.02), step=1.0)
        inner = [(bd["r"] * 0.75 * math.cos(a), bd["z"] + bd["r"] * 0.75 * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]]
        prism(bms["Trim"], inner, pf, (0.12, 0.0), step=1.0)
    for poly in c.get("intakes", []):
        for pp in both(poly):
            prism(bms["Trim"], pp, pf, (0.03, 0.12), step=0.05)
            if c.get("intake_frame"):
                prism(bms["Chrome"], pp, pf, (0.02, 0.0), step=0.05)
            if c.get("intake_blades"):
                xs = [p[0] for p in pp]
                zs = [p[1] for p in pp]
                for k in range(1, 4):
                    zz = min(zs) + (max(zs) - min(zs)) * k / 4
                    row = [x for x in frange(min(xs), max(xs), 0.01) if inside(pp, x, zz)]
                    if row:
                        prism(bms["GrilleMesh"], [(row[0], zz - 0.012), (row[-1], zz - 0.012), (row[-1], zz + 0.012), (row[0], zz + 0.012)], pf, (0.06, 0.03), step=0.05)
    fb = c["bottom"][0][1]
    if "lip" in c:
        lip = c["lip"]
        if c.get("lip_part", "Accents") != "Chrome":  # chrome lips are styling lines, the rest sit on the bumper bottom
            dz = fb + 0.015 - min(p[1] for p in lip)
            lip = [(a, b + dz) for a, b in lip]
        prism(bms[c.get("lip_part", "Accents")], lip, pf, (0.05, 0.1), step=0.05)
        # black splitter under the lip
        sp = [(-0.84, fb - 0.01), (0.84, fb - 0.01), (0.84, fb + 0.02), (-0.84, fb + 0.02)]
        prism(bms["Trim"], sp, pf, (0.07, 0.15), step=0.05)
    # front plate (blank)
    px, pz = c["plate"]
    prism(bms["Trim"], [(-0.27, pz - 0.06), (0.27, pz - 0.06), (0.27, pz + 0.06), (-0.27, pz + 0.06)], pf, (0.03, 0.05), step=0.06)

    # hood vents / scoop (hot hatch)
    if c.get("hood_vents"):
        scoop = [(-0.20, 0.55), (0.20, 0.55), (0.26, 0.95), (-0.26, 0.95)]
        prism(bms["Trim"], scoop, top_proj, (0.07, 0.05), step=0.05)
        for side in (-1, 1):
            vent = [(side * 0.45, 0.70), (side * 0.62, 0.66), (side * 0.66, 0.80), (side * 0.48, 0.84)]
            prism(bms["Trim"], vent, top_proj, (0.025, 0.05), step=0.05)

    # --- side and top decals (intakes, blades, C-line, louvres)
    for part, poly in c.get("side_decals", []):
        for side in (-1, 1):
            prism(bms[part], poly, side_proj(side), (0.03, 0.05), step=0.04)
    for part, poly in c.get("top_decals", []):
        prism(bms[part], poly, top_proj, (0.03, 0.05), step=0.04)

    # --- rear
    pr = proj_rear
    # keep the tail graphics on the rear face: under the deck edge, inside the tail's width
    deck_top = c["top"][-2][1] - 0.05
    tail_polys = list(c["tails"]) + ([c["tail_c"]] if c.get("tail_c") else [])
    zmax = max(p[1] for poly in tail_polys for p in poly)
    xmax = max(abs(p[0]) for poly in tail_polys for p in poly)
    dz = min(0.0, deck_top - 0.07 - zmax)
    fx = min(1.0, 0.97 * c["W"] / 2 / xmax)
    fit = lambda poly: [(a * fx, b + dz) for a, b in poly]
    if c.get("tail_panel"):
        prism(bms["Trim"], fit(c["tail_panel"]), pr, (0.018, 0.05), step=0.04)
    for poly in c["tails"]:
        for pp in both(fit(poly)):
            prism(bms["Taillights"], pp, pr, (0.03, 0.14), step=0.035)
    if c.get("tail_c"):
        prism(bms["Taillights"], fit(c["tail_c"]), pr, (0.03, 0.1), step=0.035)
    rb = c["bottom"][1][1] + 0.12  # rear bumper bottom (m)
    shift = rb - min(p[1] for p in c["diffuser"])
    diffuser = [(a, b + shift) for a, b in c["diffuser"]]
    prism(bms["Trim"], diffuser, pr, (0.04, 0.12), step=0.05)
    if c.get("diff_accent"):
        dz = rb
        prism(bms["Accents"], [(-0.7, dz - 0.005), (0.7, dz - 0.005), (0.7, dz + 0.02), (-0.7, dz + 0.02)], pr, (0.06, 0.1), step=0.05)
    prism(bms["Trim"], [(-0.25, rb + 0.22), (0.25, rb + 0.22), (0.25, rb + 0.33), (-0.25, rb + 0.33)], pr, (0.02, 0.05), step=0.06)  # plate
    # bumper crease and boot-lid cut across the rear face
    for zl in (rb + 0.40, deck_top - 0.03):
        prism(bms["Trim"], [(-0.9, zl - 0.006), (0.9, zl - 0.006), (0.9, zl + 0.006), (-0.9, zl + 0.006)], pr, (0.012, 0.0), step=0.06)

    ex = c["exhaust"]
    xs_ex = []
    if ex["style"] == "center":
        xs_ex = [(0.0, ex["r"])]
    elif ex["style"] == "triple":
        xs_ex = [(0.0, ex["r"] * 1.25)] + [(s * ex["xs"][1], ex["r"]) for s in (-1, 1)]
    else:
        for xe in ex["xs"]:
            for s in (-1, 1):
                xs_ex.append((s * xe, ex["r"]))
    for xe, re in xs_ex:
        if ex["style"] == "trapezoid":
            outline = [(xe - 0.15, ex["z"] - 0.04), (xe + 0.15, ex["z"] - 0.04), (xe + 0.12, ex["z"] + 0.04), (xe - 0.12, ex["z"] + 0.04)]
        elif ex["style"] == "oval":
            outline = [(xe + re * 1.3 * math.cos(a), ex["z"] + re * 0.8 * math.sin(a)) for a in [i * math.pi / 10 for i in range(20)]]
        else:
            outline = [(xe + re * math.cos(a), ex["z"] + re * math.sin(a)) for a in [i * math.pi / 10 for i in range(20)]]
        prism(bms["Chrome"], outline, pr, (0.10, 0.05), step=1.0)
        prism(bms["Trim"], scale_poly(outline, 0.78), pr, (0.105, 0.0), step=1.0)

    # --- sides: skirts, accents, panel lines, handles, arch trims
    fr, rr_ = c["FO"] + c["tyre"] / 2 + 0.08, c["FO"] + c["WB"] - c["tyre"] / 2 - 0.08
    sill = c["bottom"][1][1]
    for side in (-1, 1):
        sp = side_proj(side)
        prism(bms["Trim"], [(fr, sill + 0.01), (rr_, sill + 0.01), (rr_, sill + 0.10), (fr, sill + 0.10)], sp, (0.035, 0.08), step=0.08)
        if c.get("skirt_accent"):
            prism(bms["Accents"], [(fr + 0.05, sill + 0.005), (rr_ - 0.05, sill + 0.005), (rr_ - 0.05, sill + 0.025), (fr + 0.05, sill + 0.025)], sp, (0.05, 0.05), step=0.08)
        # door cut lines: front door leading edge, B pillar, rear door trailing edge
        belt_m = lambda xm: sample(sh.top, Y(xm)) / sh.kz - 0.04
        door_lines = (c["cabin"][0][0] + 0.12, b_pillar + 0.35) if c.get("coupe") else (c["cabin"][0][0] + 0.12, b_pillar, rr_ - 0.12)
        for xm in door_lines:
            prism(bms["Trim"], [(xm - 0.006, sill + 0.13), (xm + 0.006, sill + 0.13), (xm + 0.006 + 0.03, belt_m(xm)), (xm - 0.006 + 0.03, belt_m(xm))], sp, (0.012, 0.03), step=0.05)
        # handles
        for xm in (b_pillar - 0.35, rr_ - 0.45):
            zh = belt_m(xm) - 0.10
            prism(bms["Chrome" if c.get("belt_chrome") else "Trim"], [(xm, zh - 0.015), (xm + 0.16, zh - 0.015), (xm + 0.16, zh + 0.015), (xm, zh + 0.015)], sp, (0.025, 0.02), step=0.05)
        # wheel-arch trims (black flares)
        if c.get("arch_trim"):
            for xa in (c["FO"], c["FO"] + c["WB"]):
                ro, ri = c["tyre"] / 2 + 0.10, c["tyre"] / 2 + 0.065
                zc = c["tyre"] / 2
                outer = [(xa + ro * math.cos(a), zc + ro * math.sin(a)) for a in [math.pi * i / 16 for i in range(17)]]
                inner = [(xa + ri * math.cos(a), zc + ri * math.sin(a)) for a in [math.pi * i / 16 for i in range(16, -1, -1)]]
                prism(bms["Trim"], outer + inner, sp, (0.05, 0.03), step=0.05)

    # --- wing / spoiler
    wg = c["wing"]
    wbm = bmesh.new()
    deck_y = Y(wg["x"])
    deck_z = sample(sh.top, deck_y)
    span = W * wg["span"]
    if wg["style"] == "lip":
        add_box(wbm, (span, wg["chord"] * sh.k, 0.12), (0, deck_y, deck_z + 0.03), Matrix.Rotation(0.12, 3, "X"))
        wing_name = "Spoiler"
    else:
        h = Z(wg["h"])
        chord = wg["chord"] * sh.k
        add_box(wbm, (span, chord, 0.13), (0, deck_y, deck_z + h), Matrix.Rotation(-0.10, 3, "X"))
        for s in (-1, 1):
            if wg["style"] == "hoop":
                add_box(wbm, (0.16, chord * 0.7, h + 0.12), (s * span * 0.47, deck_y + 0.05, deck_z + h / 2))
                continue
            add_box(wbm, (0.07, chord * 1.1, 0.55 if wg["style"] == "swan" else 0.4), (s * span / 2, deck_y + 0.05, deck_z + h + 0.05))  # end plates
            if wg["style"] == "swan":
                add_box(wbm, (0.12, 0.35, h + 0.15), (s * span * 0.30, deck_y - chord * 0.25, deck_z + h / 2 + 0.05), Matrix.Rotation(-0.35, 3, "X"))
            else:
                add_box(wbm, (0.12, chord * 0.6, h + 0.1), (s * span * 0.33, deck_y, deck_z + h / 2))
        wing_name = "Wing"
        if c.get("roof_fin"):  # spine from the roof to the wing (engine-cover fin)
            y0f = Y(c["cabin"][4][0])
            add_box(wbm, (0.08, deck_y - y0f, Z(0.10)), (0, (y0f + deck_y) / 2, sample(sh.top, (y0f + deck_y) / 2) + Z(0.05)))
    finish(wing_name, wbm, mats["Carbon"], bev=0.03)

    # --- mirrors: arm + shaped head
    mbm = bmesh.new()
    my = Y(c["cabin"][0][0] + 0.25)
    mz = sample(sh.top, my) + 0.12
    hx = sh.half_at(my, mz - 0.3)
    for s in (-1, 1):
        add_box(mbm, (0.3, 0.16, 0.12), (s * (hx - 0.05), my + 0.1, mz - 0.05))
        add_box(mbm, (0.5, 0.3, 0.34), (s * (hx + 0.12), my + 0.1, mz + 0.1), Matrix.Rotation(s * 0.18, 3, "Z"))
    finish("Mirrors", mbm, mats["Paint"], bev=0.09)

    # --- wheels: tyre, dark barrel, brake disc, caliper, rim with spokes
    tw = c["tw"] * sh.kx * 1.05
    track = W / 2 - tw / 2 - 0.05  # flush with the arches: a wide, planted stance
    rim_r = c["rim"] / 2 * sh.kz + 0.12  # big rims, low-profile tyres
    tyres, rims, discs, cals = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    rs = c["rims"]
    for s in (-1, 1):
        x = s * track
        outer = x + s * (tw / 2 - 0.06)
        for y in axles:
            tube(tyres, r, rim_r * 0.99, tw, (x, y, r), seg=36)
            add_wheel_cylinder(tyres, rim_r, 0.05, (x - s * 0.15, y, r), 24)  # dark wheel face behind the spokes
            add_wheel_cylinder(discs, rim_r * 0.78, 0.12, (x + s * (tw / 2 - 0.45), y, r), 24)
            # caliper: a block at the trailing-top of the disc
            ca = 0.55 if y < 0 else -0.55
            add_box(cals, (0.28, 0.45, 0.6), (x + s * (tw / 2 - 0.36), y + math.sin(ca) * rim_r * 0.62, r + math.cos(ca) * rim_r * 0.62), Matrix.Rotation(-ca, 3, "X"))
            # rim lip ring + hub
            tube(rims, rim_r, rim_r * 0.9, 0.1, (outer - s * 0.02, y, r))
            add_wheel_cylinder(rims, rim_r * 0.2, 0.14, (outer - s * 0.02, y, r), 16)
            n = rs["spokes"]
            for k in range(n):
                base = 2 * math.pi * k / n
                angles = [base - rs["pair"], base + rs["pair"]] if rs["pair"] else [base]
                for a in angles:
                    rot = Matrix.Rotation(a, 3, "X")
                    centre = Vector((outer - s * 0.03, y, r)) + rot @ Vector((0, 0, rim_r * 0.55))
                    add_box(rims, (0.1, rs["w"] * sh.k, rim_r * 0.8), centre, rot @ Matrix.Rotation(s * 0.12, 3, "Y"))
            # dark inner barrel so the spokes read against shadow
            add_wheel_cylinder(tyres, rim_r * 0.97, 0.04, (x + s * (tw / 2 - 0.62), y, r), 24)
    wheels = finish("Wheels", tyres, mats["Rubber"])
    bevel(wheels, 0.1, 2, angle=40)
    smooth(wheels, 50)
    finish("Rims", rims, mats["Rims"])
    finish("Brakes", discs, mats["Brakes"])
    finish("Calipers", cals, mats["Calipers"], bev=0.05)

    # --- interior: dash, console, two front buckets, rear bench (one part, the garage tints it)
    ib = bmesh.new()
    cowl_y, cowl_z = Y(c["cabin"][0][0]), sample(sh.top, Y(c["cabin"][0][0]))
    cab_mid = (c0 + c1) / 2
    floor = Z(c["bottom"][1][1]) + 0.25
    add_box(ib, (W * 0.78, 1.5, 0.75), (0, cowl_y + 0.55, cowl_z - 0.45))  # dash
    add_box(ib, (0.9, 3.2, 0.7), (0, cab_mid - 0.6, floor + 0.5))  # console
    for s in (-1, 1):
        sx = s * W * 0.19
        sy = cab_mid + 0.6
        add_box(ib, (1.55, 1.6, 0.45), (sx, sy, floor + 0.45))
        add_box(ib, (1.55, 0.4, 2.0), (sx, sy + 0.9, floor + 1.45), Matrix.Rotation(-0.22, 3, "X"))
        add_box(ib, (1.0, 0.35, 0.55), (sx, sy + 1.12, floor + 2.65))
        for bx in (-1, 1):  # bolsters
            add_box(ib, (0.25, 1.5, 0.35), (sx + bx * 0.7, sy, floor + 0.75))
    rear_y = sample([(c0, c0), (c1, c1)], c1) - 1.6
    if not c.get("two_seat"):
        add_box(ib, (W * 0.66, 1.5, 0.5), (0, rear_y - 0.2, floor + 0.5))
    if not c.get("two_seat"):
        add_box(ib, (W * 0.66, 0.4, 1.7), (0, rear_y + 0.7, floor + 1.35), Matrix.Rotation(-0.3, 3, "X"))
    finish("Interior", ib, mats["Interior"], bev=0.08)

    # --- decals
    for name, bm_ in bms.items():
        mat = mats[name] if name in mats else mats["Trim"]
        finish(name, bm_, mat, recalc=False)
    return sh, stats()


def tube(bm, r_out, r_in, depth, center, seg=32):
    """A short ring along X (rim lip)."""
    cx, cy, cz = center
    rings = []
    for x in (cx - depth / 2, cx + depth / 2):
        for rad in (r_out, r_in):
            rings.append([bm.verts.new((x, cy + rad * math.cos(2 * math.pi * i / seg), cz + rad * math.sin(2 * math.pi * i / seg))) for i in range(seg)])
    oa, ia, ob, ib = rings
    for a, b in ((oa, ob), (ib, ia), (ia, oa), (ob, ib)):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))


def frange(a, b, step):
    out = []
    v = a
    while v <= b:
        out.append(v)
        v += step
    return out


# ------------------------------------------------------------------ preview


def render_preview(path):
    import numpy as np

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh_ = scene.display.shading
    sh_.light = "STUDIO"
    sh_.color_type = "MATERIAL"
    sh_.show_cavity = True
    sh_.show_shadows = True
    sh_.show_specular_highlight = True
    scene.display.shading.background_type = "VIEWPORT"
    scene.display.shading.background_color = (0.86, 0.88, 0.9)
    world = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    scene.world = world
    world.color = (0.86, 0.88, 0.9)
    scene.render.film_transparent = False
    scene.render.resolution_x, scene.render.resolution_y = 640, 400
    scene.render.image_settings.file_format = "PNG"
    # ground plane
    bm = bmesh.new()
    add_box(bm, (60, 60, 0.02), (0, 0, -0.01))
    gm = material("PreviewGround", (0.6, 0.62, 0.64))
    gm.diffuse_color = (0.6, 0.62, 0.64, 1)
    ground = link_mesh("PreviewGround", bm, gm)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    shots = []
    views = [((-13.5, -15.5, 5.2), (0, -0.5, 1.8), "PERSP"), ((13.0, 15.0, 5.6), (0, 0.5, 1.9), "PERSP"), ((30, 0, 2.4), (0, 0, 2.4), "ORTHO")]
    tmp = path[:-4]
    for i, (loc, target, kind) in enumerate(views):
        cam_data.type = kind
        cam_data.lens = 45
        cam_data.ortho_scale = 17
        cam.location = loc
        d = Vector(target) - Vector(loc)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{tmp}_{i}.png"
        bpy.ops.render.render(write_still=True)
        shots.append(f"{tmp}_{i}.png")
    imgs = [bpy.data.images.load(p) for p in shots]
    w, h = imgs[0].size
    out = np.zeros((h, w * len(imgs), 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        out[:, i * w : (i + 1) * w] = px
    big = bpy.data.images.new("Sheet", w * len(imgs), h, alpha=True)
    big.pixels = out.ravel().tolist()
    big.filepath_raw = path
    big.file_format = "PNG"
    big.save()
    for p in shots:
        os.remove(p)
    for obj in (cam, ground):
        bpy.data.objects.remove(obj, do_unlink=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    ids = [a for a in args if not a.startswith("--")] or list(CARS)
    export_path = os.path.join(HERE, "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(REPO, "art", "blender", "Abdur", "previews")
    os.makedirs(preview_dir, exist_ok=True)
    log = []
    for car_id in ids:
        try:
            sh, result = build_car(car_id)
            if not noexport:
                ens["export"]("Nafis", f"{car_id}Car")
            render_preview(os.path.join(preview_dir, f"{car_id}.png"))
            log.append(f"{car_id}: size {result['size']} tris {result['total']} parts {sorted(result['triangles'])}")
        except Exception as e:  # keep going, report
            import traceback

            log.append(f"{car_id}: FAILED {e}\n{traceback.format_exc()}")
    with open(os.path.join(preview_dir, "startercars-log.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(log))
    if len(ids) > 1:
        contact_sheet([os.path.join(preview_dir, f"{i}.png") for i in ids], os.path.join(preview_dir, "_AllStarterCars.png"))


def contact_sheet(paths, out_path):
    """Front and rear 3/4 panels of every car, half size, one row per car."""
    import numpy as np

    rows = []
    for p in paths:
        if not os.path.exists(p):
            continue
        im = bpy.data.images.load(p)
        w, h = im.size
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        rows.append(px[::2, : (w * 2) // 3 : 2])
    if not rows:
        return
    sheet = np.concatenate(rows[::-1], axis=0)  # Blender images are bottom-up
    big = bpy.data.images.new("Contact", sheet.shape[1], sheet.shape[0], alpha=True)
    big.pixels = sheet.ravel().tolist()
    big.filepath_raw = out_path
    big.file_format = "PNG"
    big.save()


if __name__ == "__main__":
    main()
