"""Detail pass on the police / SWAT / army models (play-test 2026-11-16: "improve the
models a bit, not too bland and boring").

Opens each existing art/blender/Abdur/<Name>.blend and ADDS new objects; the parts the
game code uses (Body, Glass, Wheels, Rims, LightLeft/Right, Barrel...) are untouched.
Everything is placed from the model's own bounds, so it follows each body's size.
New parts:
  Chrome     hub caps, spotlights, mirror heads, grille bars (light metal)
  Trim       side skirts, mirror arms, antenna, rack, ladder, armour plates (dark)
  Plates     licence plates (white)
  Accent     stripes (police blue / SWAT blue / tank camo)
  LightBar   light-bar end caps + centre unit (white, glows)

Run after the base script built the .blend; then export_fbx export("Abdur", name).
"""

import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402

CHROME = (0.75, 0.77, 0.8, 1.0)
TRIM = (0.04, 0.04, 0.045, 1.0)
PLATE = (0.92, 0.92, 0.88, 1.0)
WHITE = (0.95, 0.97, 1.0, 1.0)


def bounds(names=None):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or (names and obj.name not in names):
            continue
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def box(bm, x0, x1, y0, y1, z0, z1):
    ab.add_box(bm, (min(x0, x1), min(y0, y1), min(z0, z1)), (max(x0, x1), max(y0, y1), max(z0, z1)))


def wheel_centres():
    """Wheel centres from the Wheels object's islands (approximated by its 4 quadrants)."""
    obj = bpy.context.scene.objects.get("Wheels")
    if not obj:
        return []
    lo, hi = bounds({"Wheels"})
    radius = (hi.z - lo.z) / 2
    xs = (lo.x + radius * 0.0, hi.x)
    centres = []
    width = 1.0
    for x in (lo.x + width / 2, hi.x - width / 2):
        for y in (lo.y + radius, hi.y - radius):
            centres.append((x, y, lo.z + radius, radius))
    del xs
    return centres


def road_car(stripe_color, light_bar=True):
    lo, hi = bounds({"Body"})
    half = hi.x
    front, rear = lo.y, hi.y
    roof_lo, roof_hi = bounds({"Glass"})
    chrome, trim, plates, accent, bar = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    # Hub caps on every wheel.
    for x, y, z, r in wheel_centres():
        side = 1 if x > 0 else -1
        ab.add_cylinder(chrome, (x + side * 0.55, y, z), r * 0.42, 0.12, segments=10)
    # Side skirts between the wheels.
    for side in (-1, 1):
        box(trim, side * (half - 0.05), side * (half + 0.12), front + 3.2, rear - 3.2, lo.z + 0.05, lo.z + 0.35)
    # Mirrors on arms at the base of the windscreen.
    for side in (-1, 1):
        y = roof_lo.y + 0.4
        box(trim, side * (half - 0.1), side * (half + 0.35), y, y + 0.2, roof_lo.z + 0.1, roof_lo.z + 0.2)
        box(chrome, side * (half + 0.3), side * (half + 0.75), y - 0.1, y + 0.35, roof_lo.z + 0.05, roof_lo.z + 0.45)
    # A-pillar spotlight (driver side) and a whip antenna at the back.
    ab.add_cylinder(chrome, (-half + 0.55, roof_lo.y + 0.9, roof_hi.z - 0.25), 0.22, 0.45, axis="Y", segments=10)
    box(trim, half - 0.6, half - 0.5, rear - 1.2, rear - 1.1, hi.z, hi.z + 2.6)
    # Licence plates.
    box(plates, -0.75, 0.75, front - 0.06, front + 0.02, lo.z + 0.5, lo.z + 0.95)
    box(plates, -0.75, 0.75, rear - 0.02, rear + 0.06, lo.z + 0.9, lo.z + 1.35)
    # Door stripe (police blue) with a thin chrome pin line.
    for side in (-1, 1):
        box(accent, side * (half + 0.01), side * (half + 0.06), front + 2.6, rear - 2.6, (lo.z + hi.z) / 2 - 0.15, (lo.z + hi.z) / 2 + 0.15)
        box(chrome, side * (half + 0.01), side * (half + 0.07), front + 2.6, rear - 2.6, (lo.z + hi.z) / 2 + 0.2, (lo.z + hi.z) / 2 + 0.26)
    # Light bar: end caps and a centre unit on top of the existing red / blue halves.
    if light_bar and bpy.context.scene.objects.get("LightLeft"):
        llo, lhi = bounds({"LightLeft", "LightRight"})
        box(bar, llo.x - 0.25, llo.x, llo.y, lhi.y, llo.z, lhi.z)
        box(bar, lhi.x, lhi.x + 0.25, llo.y, lhi.y, llo.z, lhi.z)
        box(bar, -0.3, 0.3, llo.y - 0.05, lhi.y + 0.05, lhi.z, lhi.z + 0.12)
        box(trim, llo.x - 0.3, lhi.x + 0.3, llo.y + 0.1, lhi.y - 0.1, llo.z - 0.12, llo.z)
    parts = [
        ab.finish("Chrome", chrome, CHROME, roughness=0.15),
        ab.finish("Trim", trim, TRIM, roughness=0.5),
        ab.finish("Plates", plates, PLATE),
        ab.finish("Accent", accent, stripe_color, roughness=0.3),
    ]
    if len(bar.verts) > 0:
        parts.append(ab.finish("LightBar", bar, WHITE))
    else:
        bar.free()
    return parts


def swat_van():
    parts = road_car((0.05, 0.25, 0.85, 1.0), light_bar=True)
    lo, hi = bounds({"Body"})
    half, front, rear, top = hi.x, lo.y, hi.y, hi.z
    trim, chrome = bmesh.new(), bmesh.new()
    # Roof rack with rails and cross bars.
    for side in (-1, 1):
        box(trim, side * (half - 0.5), side * (half - 0.3), front + 2.5, rear - 0.6, top + 0.35, top + 0.5)
    for y in range(int(front + 3), int(rear - 0.5), 2):
        box(trim, -half + 0.5, half - 0.5, y, y + 0.18, top + 0.35, top + 0.5)
    for side in (-1, 1):
        for y in (front + 2.6, rear - 0.8):
            box(trim, side * (half - 0.5), side * (half - 0.3), y, y + 0.2, top, top + 0.4)
    # Ladder up the back.
    for x in (-0.9, 0.9):
        box(trim, x - 0.08, x + 0.08, rear + 0.05, rear + 0.2, lo.z + 0.8, top + 0.45)
    for z in range(int(lo.z + 1), int(top), 1):
        box(trim, -0.9, 0.9, rear + 0.08, rear + 0.18, z, z + 0.1)
    # Window grilles (vertical bars) on the side glass.
    glo, ghi = bounds({"Glass"})
    for side in (-1, 1):
        y = glo.y + 0.6
        while y < ghi.y - 0.4:
            box(trim, side * (ghi.x + 0.02), side * (ghi.x + 0.1), y, y + 0.12, glo.z + 0.1, ghi.z - 0.1)
            y += 0.7
    # Twin roof spotlights at the front and a heavy ram plate.
    for x in (-1.6, 1.6):
        ab.add_cylinder(chrome, (x, front + 1.4, top + 0.55), 0.3, 0.6, axis="Y", segments=10)
    box(trim, -half + 0.2, half - 0.2, front - 0.9, front - 0.5, lo.z + 0.2, lo.z + 1.6)
    # Step boards under the side doors.
    for side in (-1, 1):
        box(trim, side * (half - 0.1), side * (half + 0.5), front + 3.0, rear - 2.0, lo.z - 0.15, lo.z + 0.05)
    parts.append(ab.finish("Rack", trim, TRIM, roughness=0.5))
    parts.append(ab.finish("Lamps", chrome, CHROME, roughness=0.15))
    return parts


def army_tank():
    lo, hi = bounds()
    hull_lo, hull_hi = bounds({"Hull"}) if bpy.context.scene.objects.get("Hull") else (lo, hi)
    half, front, rear = hull_hi.x, hull_lo.y, hull_hi.y
    trim, camo, chrome = bmesh.new(), bmesh.new(), bmesh.new()
    # Armour skirts over the tracks, in plates.
    y = front + 1.0
    while y < rear - 1.0:
        for side in (-1, 1):
            box(trim, side * (half + 0.05), side * (half + 0.3), y, y + 1.8, hull_lo.z + 1.0, hull_lo.z + 2.2)
        y += 2.0
    # Camo patches on the hull top and sides.
    patches = [(-1.5, front + 2, 2.2, 1.6), (1.2, front + 5, 1.8, 2.2), (-0.6, rear - 4, 2.6, 1.4), (1.5, rear - 2.5, 1.2, 1.2)]
    for x, y0, w, d in patches:
        box(camo, x - w / 2, x + w / 2, y0, y0 + d, hull_hi.z - 0.02, hull_hi.z + 0.03)
    for side in (-1, 1):
        box(camo, side * (half + 0.3), side * (half + 0.34), front + 3, front + 6, hull_lo.z + 1.2, hull_lo.z + 2.0)
        box(camo, side * (half + 0.3), side * (half + 0.34), rear - 6, rear - 3.5, hull_lo.z + 1.3, hull_lo.z + 2.1)
    # Turret extras: smoke launchers, commander hatch with a machine gun, antenna.
    tlo, thi = bounds({"Turret"}) if bpy.context.scene.objects.get("Turret") else (hull_lo, hull_hi)
    for side in (-1, 1):
        for i in range(3):
            ab.add_cylinder(trim, (side * (thi.x + 0.15), tlo.y + 0.8 + i * 0.45, thi.z - 0.4), 0.16, 0.5, axis="X", segments=8)
    ab.add_cylinder(trim, (0.9, (tlo.y + thi.y) / 2 + 0.6, thi.z + 0.15), 0.55, 0.3, axis="Z", segments=12)
    box(trim, 0.85, 0.95, (tlo.y + thi.y) / 2 - 0.9, (tlo.y + thi.y) / 2 + 0.6, thi.z + 0.45, thi.z + 0.55)
    box(trim, -thi.x + 0.4, -thi.x + 0.5, thi.y - 0.6, thi.y - 0.5, thi.z, thi.z + 3.2)
    # Tow hooks and exhaust grille.
    for x in (-1.6, 1.6):
        box(chrome, x - 0.2, x + 0.2, front - 0.3, front, hull_lo.z + 1.2, hull_lo.z + 1.6)
    for i in range(5):
        box(trim, -1.5 + i * 0.75, -1.2 + i * 0.75, rear - 1.6, rear - 0.4, hull_hi.z, hull_hi.z + 0.08)
    return [
        ab.finish("Trim", trim, (0.18, 0.2, 0.14, 1.0), roughness=0.6),
        ab.finish("Accent", camo, (0.2, 0.23, 0.12, 1.0), roughness=0.8),
        ab.finish("Chrome", chrome, (0.3, 0.3, 0.3, 1.0), roughness=0.4),
    ]


DETAILS = {
    "PoliceCruiser": lambda: road_car((0.05, 0.3, 0.95, 1.0)),
    "PoliceInterceptor": lambda: road_car((0.05, 0.3, 0.95, 1.0)),
    "PoliceSUV": lambda: road_car((0.05, 0.3, 0.95, 1.0)),
    "SwatVan": swat_van,
    "ArmyTank": army_tank,
}
