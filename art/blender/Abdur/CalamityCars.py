"""Builds the four road-size Calamity cars (the Terrorizer has its own script).

Each fits a normal car collider (about 7 wide, 15 long, front = -Y, 1 unit = 1 stud) and
uses Nafis's part names so CarBuilder, PaintShop and PaintFX work on it:
  Body / Roof / Mirrors (painted)   Glass   Headlights   Taillights   Wheels   Rims
plus each car's own pieces (Glow = neon accent light, etc.).

  Riftwalker  (Perk Teleport)  low wedge hypercar, violet light seams, floating rear wing,
                               rift ring behind the cabin.
  Skybreaker  (Perk Flight)    jet car: long nose, swept wings that fold out, twin tail
                               fins, two glowing turbine nozzles and cyan underglow.
  Prism       (Perk Laser)     faceted supercar with a roof emitter (part LaserMuzzle,
                               the laser fires from it) and a red crystal core.
  Wraith      (Perk Phase)     smooth ghost coupe, big translucent canopy, cyan edge light,
                               spectral fins.

Run: build(name) then tools/blender/export_fbx.py export("Abdur", name).
Import as ReplicatedStorage/Assets/Nafis/Vehicles/<name>.
"""

import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

TYRE = (0.012, 0.012, 0.012, 1.0)
GLASS = (0.02, 0.03, 0.05, 1.0)
HEAD = (0.95, 0.97, 1.0, 1.0)
TAIL = (0.9, 0.02, 0.03, 1.0)


def wedge_body(bm, half_w, front, rear, bottom, nose_top, tail_top, pinch=0.82, bevel=0.35, wheels_at=None, radius=1.05):
    """Box shell whose top slopes from nose_top (front) to tail_top (rear), nose pinched,
    with wheel arches over `wheels_at` = (wheel_x, y_front, y_rear) so the tyres sit
    inside the body instead of poking out above it."""
    if wheels_at:
        wx, yf, yr = wheels_at
        for side in (-1, 1):
            for y in (yf, yr):
                xa, xb = sorted((side * (half_w - 0.6), side * (wx + 0.62)))
                ab.add_box(bm, (xa, y - radius - 0.45, radius * 1.05), (xb, y + radius + 0.45, radius * 2 + 0.3))
    shell = ab.add_box(bm, (-half_w, front, bottom), (half_w, rear, max(nose_top, tail_top)))
    span = rear - front
    for v in shell:
        t = (v.co.y - front) / span
        if v.co.z > bottom + 0.01:
            v.co.z = nose_top + (tail_top - nose_top) * t
        if t < 0.5:
            v.co.x *= pinch + (1 - pinch) * (t / 0.5)
    ab.bevel_all(bm, bevel)


def wheels(name_rims, rim_color, wheel_x, wheel_y_front, wheel_y_rear, radius, width, spokes=5):
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-wheel_x, wheel_x):
        for y in (wheel_y_front, wheel_y_rear):
            ab.add_cylinder(tyres, (x, y, radius), radius, width, segments=24)
            ab.add_cylinder(rims, (x, y, radius), radius * 0.62, width + 0.08, segments=spokes * 2)
    return ab.finish("Wheels", tyres, TYRE, roughness=0.9), ab.finish(name_rims, rims, rim_color, roughness=0.15)


def lights(front, rear, head_z, tail_z, head_x=(1.3, 2.7), tail_x=(0.6, 3.0)):
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * head_x[0], side * head_x[1]))
        ab.add_box(head, (xa, front - 0.05, head_z), (xb, front + 0.12, head_z + 0.22))
        xa, xb = sorted((side * tail_x[0], side * tail_x[1]))
        ab.add_box(tail, (xa, rear - 0.1, tail_z), (xb, rear + 0.06, tail_z + 0.18))
    return ab.finish("Headlights", head, HEAD), ab.finish("Taillights", tail, TAIL)


def mirrors(color, x, y, z):
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * x, side * (x + 0.7)))
        ab.add_box(bm, (xa, y, z), (xb, y + 0.45, z + 0.35))
    return ab.finish("Mirrors", bm, color)


def strip(bm, x0, x1, y0, y1, z0, z1):
    ab.add_box(bm, (min(x0, x1), min(y0, y1), z0), (max(x0, x1), max(y0, y1), z1))


# ---------------------------------------------------------------------------------------
def riftwalker():
    paint = (0.05, 0.02, 0.09, 1.0)
    violet = (0.62, 0.22, 1.0, 1.0)
    hw, front, rear = 3.4, -7.6, 7.6
    body = bmesh.new()
    wedge_body(body, hw, front, rear, 0.45, 1.55, 2.15, pinch=0.72, wheels_at=(2.95, -4.8, 4.7))
    # Side intakes and a splitter.
    for side in (-1, 1):
        strip(body, side * (hw - 0.1), side * (hw + 0.35), 0.5, 3.6, 0.7, 1.6)
    ab.add_box(body, (-3.2, front - 0.5, 0.35), (3.2, front + 0.4, 0.5))
    roof = bmesh.new()
    ab.add_frustum(roof, (2.6, -2.8, 3.4, 1.6), (1.6, -1.2, 2.2, 3.0))
    ab.bevel_all(roof, 0.18)
    glass = bmesh.new()
    ab.add_frustum(glass, (2.65, -3.0, 3.0, 1.62), (1.65, -1.35, 1.9, 2.95))
    # Floating rear wing: no posts, hangs over the deck (held by the rift ring).
    wing = bmesh.new()
    ab.add_box(wing, (-3.3, 6.0, 2.9), (3.3, 7.1, 3.05))
    for side in (-1, 1):
        strip(wing, side * 3.2, side * 3.4, 5.9, 7.2, 2.6, 3.3)
    glow = bmesh.new()
    # Violet seams: along both sides, across the nose and the tail, around the wing.
    for side in (-1, 1):
        strip(glow, side * (hw - 0.02), side * (hw + 0.05), front + 1.0, rear - 0.8, 1.0, 1.12)
        strip(glow, side * 3.0, side * 3.4, 6.05, 7.05, 3.05, 3.12)
    strip(glow, -2.6, 2.6, front - 0.02, front + 0.05, 0.9, 0.98)
    strip(glow, -3.0, 3.0, rear - 0.05, rear + 0.04, 1.4, 1.48)
    # Rift ring behind the cabin (a hoop of light standing over the deck).
    ring = bmesh.new()
    segments = 20
    for i in range(segments):
        a0 = math.pi * i / segments
        a1 = math.pi * (i + 1) / segments
        x0, z0 = math.cos(a0) * 2.4, 2.0 + math.sin(a0) * 1.4
        x1, z1 = math.cos(a1) * 2.4, 2.0 + math.sin(a1) * 1.4
        ab.add_box(ring, (min(x0, x1) - 0.08, 4.0, min(z0, z1) - 0.08), (max(x0, x1) + 0.08, 4.25, max(z0, z1) + 0.08))
    parts = [
        ab.finish("Body", body, paint, roughness=0.25),
        ab.finish("Roof", roof, paint, roughness=0.25),
        ab.finish("Glass", glass, GLASS, roughness=0.05),
        ab.finish("Wing", wing, paint, roughness=0.25),
        ab.finish("Glow", glow, violet),
        ab.finish("RiftRing", ring, violet),
        mirrors(paint, 2.3, -1.6, 1.9),
        *wheels("Rims", violet, 2.95, -4.8, 4.7, 1.05, 1.1, spokes=6),
        *lights(front, rear, 0.95, 1.5, head_x=(1.0, 2.5), tail_x=(0.4, 3.0)),
    ]
    return parts


# ---------------------------------------------------------------------------------------
def skybreaker():
    paint = (0.85, 0.88, 0.92, 1.0)
    cyan = (0.1, 0.85, 1.0, 1.0)
    hw, front, rear = 3.2, -8.2, 7.4
    body = bmesh.new()
    wedge_body(body, hw, front, rear, 0.5, 1.45, 2.05, pinch=0.55, bevel=0.3, wheels_at=(2.85, -5.2, 4.6), radius=1.0)
    roof = bmesh.new()
    # Fighter-jet bubble canopy set forward.
    ab.add_frustum(roof, (2.2, -3.4, 1.8, 1.55), (1.2, -2.2, 0.8, 2.9))
    ab.bevel_all(roof, 0.25)
    glass = bmesh.new()
    ab.add_frustum(glass, (2.25, -3.6, 1.2, 1.57), (1.25, -2.4, 0.4, 2.85))
    wings = bmesh.new()
    # Swept wings (folded out), slightly drooped, with wingtip pods.
    for side in (-1, 1):
        root_x, tip_x = side * hw, side * (hw + 3.2)
        v = [
            wings.verts.new((root_x, 0.0, 1.25)),
            wings.verts.new((root_x, 3.8, 1.25)),
            wings.verts.new((tip_x, 4.6, 1.0)),
            wings.verts.new((tip_x, 3.4, 1.0)),
        ]
        top = [wings.verts.new((p.co.x, p.co.y, p.co.z + 0.18)) for p in v]
        wings.faces.new(v[::-1])
        wings.faces.new(top)
        for i in range(4):
            j = (i + 1) % 4
            wings.faces.new([v[i], v[j], top[j], top[i]])
        ab.add_cylinder(wings, (tip_x, 4.0, 1.1), 0.28, 1.8, axis="Y", segments=10)
    # Twin tail fins.
    for side in (-1, 1):
        x = side * 1.7
        v = [
            wings.verts.new((x - 0.1, 5.2, 1.9)),
            wings.verts.new((x - 0.1, 7.3, 1.9)),
            wings.verts.new((x - 0.1, 7.6, 3.6)),
            wings.verts.new((x - 0.1, 6.6, 3.6)),
        ]
        far = [wings.verts.new((p.co.x + 0.2, p.co.y, p.co.z)) for p in v]
        wings.faces.new(v[::-1])
        wings.faces.new(far)
        for i in range(4):
            j = (i + 1) % 4
            wings.faces.new([v[i], v[j], far[j], far[i]])
    glow = bmesh.new()
    # Turbine nozzles (glowing) and underglow.
    for side in (-1, 1):
        ab.add_cylinder(glow, (side * 1.4, rear + 0.15, 1.1), 0.55, 0.3, axis="Y", segments=16)
        strip(glow, side * (hw - 0.3), side * (hw - 0.1), front + 1.5, rear - 1.0, 0.42, 0.5)
        strip(glow, side * (hw + 2.9), side * (hw + 3.2), 3.5, 4.5, 1.18, 1.26)
    nozzles = bmesh.new()
    for side in (-1, 1):
        ab.add_cylinder(nozzles, (side * 1.4, rear - 0.2, 1.1), 0.75, 0.8, axis="Y", segments=16)
    return [
        ab.finish("Body", body, paint, roughness=0.2),
        ab.finish("Roof", roof, paint, roughness=0.2),
        ab.finish("Glass", glass, (0.05, 0.12, 0.2, 1.0), roughness=0.05),
        ab.finish("Wings", wings, paint, roughness=0.2),
        ab.finish("Nozzles", nozzles, (0.2, 0.21, 0.24, 1.0), roughness=0.3),
        ab.finish("Glow", glow, cyan),
        mirrors(paint, 2.2, -2.4, 1.75),
        *wheels("Rims", (0.15, 0.6, 0.9, 1.0), 2.85, -5.2, 4.6, 1.0, 1.0, spokes=4),
        *lights(front, rear, 0.9, 1.4, head_x=(0.6, 1.9), tail_x=(2.2, 3.0)),
    ]


# ---------------------------------------------------------------------------------------
def prism():
    paint = (0.6, 0.04, 0.08, 1.0)
    red = (1.0, 0.05, 0.12, 1.0)
    hw, front, rear = 3.4, -7.5, 7.5
    body = bmesh.new()
    wedge_body(body, hw, front, rear, 0.45, 1.6, 2.1, pinch=0.7, bevel=0.08, wheels_at=(2.95, -4.7, 4.7))
    # Faceted side blades.
    for side in (-1, 1):
        v = [
            body.verts.new((side * hw, -3.5, 0.6)),
            body.verts.new((side * hw, 4.5, 0.6)),
            body.verts.new((side * (hw + 0.45), 3.0, 1.2)),
            body.verts.new((side * (hw + 0.45), -2.0, 1.2)),
        ]
        body.faces.new(v if side > 0 else v[::-1])
    roof = bmesh.new()
    ab.add_frustum(roof, (2.7, -2.5, 3.6, 1.7), (1.5, -0.8, 2.4, 3.05))
    glass = bmesh.new()
    ab.add_frustum(glass, (2.75, -2.7, 3.2, 1.72), (1.55, -0.95, 2.1, 3.0))
    # Roof emitter: a turret base + a forward barrel (LaserMuzzle) + a crystal core.
    turret = bmesh.new()
    ab.add_cylinder(turret, (0, 0.6, 3.25), 0.9, 0.4, axis="Z", segments=8)
    muzzle = bmesh.new()
    ab.add_cylinder(muzzle, (0, -0.8, 3.55), 0.28, 2.6, axis="Y", segments=8)
    core = bmesh.new()
    ab.add_frustum(core, (0.5, 0.1, 1.1, 3.45), (0.02, 0.58, 0.62, 4.6))
    ab.add_frustum(core, (0.5, 0.1, 1.1, 3.45), (0.02, 0.58, 0.62, 2.6))
    glow = bmesh.new()
    for side in (-1, 1):
        strip(glow, side * (hw + 0.4), side * (hw + 0.47), -1.8, 2.8, 1.1, 1.2)
    strip(glow, -0.3, 0.3, front - 0.03, front + 0.05, 0.7, 1.15)
    ab.add_cylinder(glow, (0, -2.12, 3.55), 0.18, 0.1, axis="Y", segments=8)
    return [
        ab.finish("Body", body, paint, roughness=0.18),
        ab.finish("Roof", roof, paint, roughness=0.18),
        ab.finish("Glass", glass, GLASS, roughness=0.05),
        ab.finish("Turret", turret, (0.1, 0.1, 0.12, 1.0), roughness=0.3),
        ab.finish("LaserMuzzle", muzzle, (0.15, 0.15, 0.17, 1.0), roughness=0.25),
        ab.finish("Core", core, red),
        ab.finish("Glow", glow, red),
        mirrors(paint, 2.4, -1.8, 1.9),
        *wheels("Rims", (0.08, 0.08, 0.09, 1.0), 2.95, -4.7, 4.7, 1.05, 1.1, spokes=3),
        *lights(front, rear, 1.0, 1.55, head_x=(1.2, 2.6), tail_x=(1.0, 3.1)),
    ]


# ---------------------------------------------------------------------------------------
def wraith():
    paint = (0.88, 0.92, 0.95, 1.0)
    cyan = (0.3, 1.0, 0.9, 1.0)
    hw, front, rear = 3.3, -7.4, 7.5
    body = bmesh.new()
    wedge_body(body, hw, front, rear, 0.5, 1.7, 2.1, pinch=0.85, bevel=0.6, wheels_at=(2.95, -4.6, 4.8))
    roof = bmesh.new()
    ab.add_frustum(roof, (2.8, -2.0, 4.6, 1.85), (2.0, -0.6, 3.6, 3.1))
    ab.bevel_all(roof, 0.4)
    glass = bmesh.new()
    # Big translucent canopy: nearly the whole cabin is glass.
    ab.add_frustum(glass, (2.85, -2.3, 4.4, 1.87), (2.05, -0.8, 3.3, 3.05))
    fins = bmesh.new()
    for side in (-1, 1):
        v = [
            fins.verts.new((side * 2.2, 4.0, 1.9)),
            fins.verts.new((side * 2.2, 7.4, 1.9)),
            fins.verts.new((side * 2.9, 8.2, 2.9)),
        ]
        far = [fins.verts.new((p.co.x + side * 0.15, p.co.y, p.co.z)) for p in v]
        fins.faces.new(v if side > 0 else v[::-1])
        fins.faces.new(far[::-1] if side > 0 else far)
        for i in range(3):
            j = (i + 1) % 3
            fins.faces.new([v[i], v[j], far[j], far[i]])
    glow = bmesh.new()
    # Cyan edge light around the whole body line and the canopy base.
    for side in (-1, 1):
        strip(glow, side * (hw - 0.02), side * (hw + 0.05), front + 0.9, rear - 0.6, 1.25, 1.33)
        strip(glow, side * 2.8, side * 2.9, -2.0, 4.6, 1.85, 1.93)
        strip(glow, side * 2.85, side * 3.0, 7.4, 8.2, 2.85, 2.95)
    strip(glow, -2.8, 2.8, rear - 0.05, rear + 0.04, 1.3, 1.38)
    strip(glow, -2.4, 2.4, front - 0.03, front + 0.05, 1.0, 1.08)
    return [
        ab.finish("Body", body, paint, roughness=0.12),
        ab.finish("Roof", roof, paint, roughness=0.12),
        ab.finish("Glass", glass, (0.35, 0.75, 0.8, 1.0), roughness=0.02),
        ab.finish("Fins", fins, paint, roughness=0.12),
        ab.finish("Glow", glow, cyan),
        mirrors(paint, 2.3, -1.4, 1.95),
        *wheels("Rims", cyan, 2.95, -4.6, 4.8, 1.05, 1.0, spokes=7),
        *lights(front, rear, 1.15, 1.55, head_x=(0.9, 2.7), tail_x=(0.2, 2.8)),
    ]


BUILDERS = {"Riftwalker": riftwalker, "Skybreaker": skybreaker, "Prism": prism, "Wraith": wraith}


def build(name):
    ab.clear_scene()
    return BUILDERS[name]()


if __name__ == "__main__":
    for car in BUILDERS:
        print(car, ab.report(build(car)))
