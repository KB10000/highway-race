"""Abdur's downtown building kit: four new building types for the city's middle ring.

Gaps in the current city kit (tools/blender/city.py: Brownstone, Tenement, ArtDecoTower,
GlassTower, BillboardTower; tools/blender/zonekit.py: CornerStore, Warehouse, Depot, Strip,
Factory, Barn, Silo and houses): no civic building, no parking garage, no bank and no
low-rise restaurant. These give the blocks a mix of silhouettes and uses.

  FireStation     56 x 44 x 30   brick, two red bay doors, hose-drying tower (52 tall)
  ParkingGarage   60 x 60 x 56   open concrete decks, pillar grid, ramp on the east side
  CornerBank      50 x 50 x 58   limestone, four-column portico with pediment, cornice
  Diner           40 x 30 x 22   chrome band, glass front, striped awning, roof sign

Front = -Y (street side), 1 unit = 1 stud, origin at the bottom centre. Same conventions as
tools/blender/city.py. Each piece exports as art/export/Abdur/City<Name>.fbx.

Run from Blender (background):
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/city_buildings_abdur.py
"""

import math
import os

import bmesh
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def _load(rel):
    path = os.path.join(REPO, rel)
    ns = {"__name__": os.path.basename(rel), "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    return ns


_cars = _load(os.path.join("tools", "blender", "cars.py"))
clear_scene = _cars["clear_scene"]
material = _cars["material"]
link_mesh = _cars["link_mesh"]
add_box = _cars["add_box"]
stats = _cars["stats"]

_city = _load(os.path.join("tools", "blender", "city.py"))
cyl = _city["cyl"]
face_windows = _city["face_windows"]
prism = _city["prism"]

_export = _load(os.path.join("tools", "blender", "export_fbx.py"))["export"]


def _tilt_y(angle):
    return Matrix.Rotation(angle, 3, "Y")


def build_fire_station():
    clear_scene()
    brick = material("Brick", (0.45, 0.18, 0.12), rough=0.85)
    trim = material("Trim", (0.78, 0.75, 0.7), rough=0.7)
    bay = material("BayDoor", (0.6, 0.05, 0.05), rough=0.5)
    glass = material("Windows", (0.08, 0.1, 0.12), metallic=0.3, rough=0.15)
    w, d, h = 56, 44, 30

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    add_box(body, (14, 14, 52), (w / 2 - 7, d / 2 - 7, 26))  # hose-drying tower, back-right
    link_mesh("Body", body, brick)

    t = bmesh.new()
    add_box(t, (w + 1.6, d + 1.6, 1.6), (0, 0, h + 0.8))  # cornice
    add_box(t, (16, 16, 2), (w / 2 - 7, d / 2 - 7, 53))  # tower cap
    add_box(t, (w - 4, 0.6, 3), (0, -d / 2 - 0.3, h - 4))  # sign band above the bays
    for x in (-12, 6):
        add_box(t, (13.6, 0.4, 15), (x, -d / 2 - 0.1, 7.5))  # bay surrounds
    link_mesh("Trim", t, trim)

    win = bmesh.new()
    frames = bmesh.new()
    face_windows(win, frames, w, d, 14, h - 3, 8, 8, 3, 4.5, sides="SN")
    link_mesh("Windows", win, glass)
    link_mesh("Frames", frames, trim)

    doors = bmesh.new()
    for x in (-12, 6):
        add_box(doors, (12, 0.6, 14), (x, -d / 2 - 0.3, 7))
    link_mesh("BayDoors", doors, bay)
    return stats()


def build_parking_garage():
    clear_scene()
    concrete = material("Concrete", (0.6, 0.6, 0.6), rough=0.9)
    dark = material("Openings", (0.05, 0.05, 0.06), rough=0.8)
    blue = material("Sign", (0.1, 0.35, 0.8), rough=0.4)
    w, d, floor_h, levels = 60, 60, 14, 4
    h = floor_h * levels

    decks = bmesh.new()
    for i in range(levels + 1):
        add_box(decks, (w, d, 1.2), (0, 0, i * floor_h + 0.6))
    link_mesh("Decks", decks, concrete)

    pillars = bmesh.new()
    spandrels = bmesh.new()
    openings = bmesh.new()
    spacing = 10
    cols = int(w // spacing) + 1
    for i in range(cols):
        x = -w / 2 + i * (w / (cols - 1))
        for y in (-d / 2 + 0.6, d / 2 - 0.6):
            add_box(pillars, (1.4, 1.4, h), (x, y, h / 2))
    for level in range(levels):
        zc = level * floor_h + floor_h / 2
        # Front (-Y) face: open parking bays between the pillars
        for i in range(cols - 1):
            x = -w / 2 + (i + 0.5) * (w / (cols - 1))
            add_box(openings, (6, 0.3, floor_h - 4), (x, -d / 2 + 0.1, zc))
        add_box(spandrels, (w, 0.8, 2.2), (0, -d / 2 - 0.1, level * floor_h + floor_h - 1.1))
    link_mesh("Pillars", pillars, concrete)
    link_mesh("Spandrels", spandrels, concrete)
    link_mesh("Openings", openings, dark)

    # Ramp: from ground at the outer end (+X) up to level 1 at the garage wall (x = w/2).
    ramp = bmesh.new()
    run = 30
    slope = math.atan2(floor_h, run)
    length = math.hypot(run, floor_h)
    add_box(ramp, (length, 12, 1.2), (w / 2 + run / 2, 0, floor_h / 2 - 0.6), rot=_tilt_y(slope))
    link_mesh("Ramp", ramp, concrete)

    sign = bmesh.new()
    add_box(sign, (10, 0.5, 10), (0, -d / 2 - 0.4, h + 6))
    link_mesh("Sign", sign, blue)
    return stats()


def build_corner_bank():
    clear_scene()
    limestone = material("Limestone", (0.82, 0.79, 0.72), rough=0.7)
    bronze = material("Bronze", (0.35, 0.25, 0.12), metallic=0.8, rough=0.4)
    glass = material("Windows", (0.08, 0.1, 0.12), metallic=0.3, rough=0.15)
    w, d, h = 50, 50, 58

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    add_box(body, (w + 3, d + 3, 3), (0, 0, 1.5))  # plinth
    add_box(body, (w + 3, d + 3, 2.5), (0, 0, h + 1.25))  # cornice
    link_mesh("Body", body, limestone)

    portico = bmesh.new()
    for x in (-15, -5, 5, 15):
        cyl(portico, 1.4, h - 6, (x, -d / 2 - 2, 3), segments=16)
    prism(portico, [(-18, h - 6), (18, h - 6), (0, h + 3)], -d / 2 - 3, -d / 2 - 1)  # pediment
    add_box(portico, (w * 0.8, 3, 2), (0, -d / 2 - 2, 4))  # steps landing
    link_mesh("Portico", portico, limestone)

    win = bmesh.new()
    frames = bmesh.new()
    face_windows(win, frames, w, d, 6, h - 8, 8, 8, 2.8, 5, sides="EW")
    link_mesh("Windows", win, glass)
    link_mesh("Frames", frames, bronze)

    door = bmesh.new()
    add_box(door, (8, 0.4, 12), (0, -d / 2 - 0.2, 6))
    add_box(door, (9, 0.6, 1), (0, -d / 2 - 0.4, 12.5))  # bronze lintel
    link_mesh("Door", door, bronze)
    return stats()


def build_diner():
    clear_scene()
    steel = material("Steel", (0.7, 0.72, 0.75), metallic=0.6, rough=0.3)
    chrome = material("Chrome", (0.85, 0.86, 0.9), metallic=0.9, rough=0.15)
    glass = material("Windows", (0.08, 0.1, 0.12), metallic=0.3, rough=0.15)
    red = material("Awning", (0.8, 0.12, 0.12), rough=0.7)
    cream = material("Valance", (0.95, 0.92, 0.85), rough=0.7)
    neon = material("Neon", (1.0, 0.3, 0.45), rough=0.4)
    w, d, h = 40, 30, 22

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    add_box(body, (w + 1, d + 1, 1.5), (0, 0, h + 0.75))  # roof slab
    link_mesh("Body", body, steel)

    band = bmesh.new()
    add_box(band, (w + 0.6, d + 0.6, 1.2), (0, 0, 12))  # chrome band
    add_box(band, (w + 0.6, d + 0.6, 1.2), (0, 0, 1.2))  # kick plate
    link_mesh("Chrome", band, chrome)

    front = bmesh.new()
    add_box(front, (w - 6, 0.4, 11), (0, -d / 2 - 0.2, 6.5))  # big glass front
    add_box(front, (w - 4, 0.6, 1), (0, -d / 2 - 0.5, 1.5))  # sill
    link_mesh("Glass", front, glass)

    awning = bmesh.new()
    add_box(awning, (w - 4, 4, 0.8), (0, -d / 2 - 2, 14.4))
    link_mesh("Awning", awning, red)
    valance = bmesh.new()
    add_box(valance, (w - 4, 0.6, 2), (0, -d / 2 - 3.9, 13.4))
    link_mesh("Valance", valance, cream)

    sign = bmesh.new()
    add_box(sign, (18, 0.6, 4), (0, -d / 2 - 0.2, h + 3))
    add_box(sign, (16, 0.4, 2), (0, -d / 2 - 0.4, h + 5.5))
    link_mesh("Sign", sign, neon)
    return stats()


PIECES = {
    "FireStation": build_fire_station,
    "ParkingGarage": build_parking_garage,
    "CornerBank": build_corner_bank,
    "Diner": build_diner,
}


def build_and_export_all(names=None):
    results = {}
    for name in names or PIECES:
        result = PIECES[name]()
        exported = _export("Abdur", "City" + name)
        results[name] = {"size": [round(v, 1) for v in result["size"]], "over": exported["over_limit"]}
    return results


if __name__ == "__main__":
    print(build_and_export_all())
