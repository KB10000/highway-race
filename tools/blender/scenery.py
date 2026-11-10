"""Roadside scenery for Highway Race (Blender 5.x).

  PineTree      trunk + stacked cones, ~22 tall
  OakTree       trunk + clustered round canopy, ~18 tall
  OfficeTower   glass-banded tower, 40 x 40 x 96
  OfficeBlock   wider, lower office block, 60 x 36 x 48
  Overpass      road bridge crossing the highway, deck underside 26 above the road

Front = -Y (direction of travel), 1 unit = 1 stud, origin at the bottom centre.
Run from Blender MCP:
    path = r"<repo>/tools/blender/scenery.py"
    ns = {"__name__": "scenery", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["build_and_export_all"]()
"""

import math
import os

import bmesh
import bpy

HERE = os.path.dirname(__file__)
cars_path = os.path.join(HERE, "cars.py")
_cars = {"__name__": "cars", "__file__": cars_path}
exec(compile(open(cars_path, encoding="utf-8").read(), cars_path, "exec"), _cars)

clear_scene = _cars["clear_scene"]
material = _cars["material"]
link_mesh = _cars["link_mesh"]
add_box = _cars["add_box"]
smooth = _cars["smooth"]
stats = _cars["stats"]


def add_cone(bm, radius_bottom, radius_top, height, base_z, segments=12, x=0.0, y=0.0):
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius_bottom, radius2=radius_top, depth=height
    )
    bmesh.ops.translate(bm, verts=res["verts"], vec=(x, y, base_z + height / 2))


def add_sphere(bm, radius, centre, subdivisions=2):
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    bmesh.ops.translate(bm, verts=res["verts"], vec=centre)


def build_pine():
    clear_scene()
    bark = material("Bark", (0.25, 0.16, 0.09), rough=0.9)
    needles = material("Needles", (0.08, 0.26, 0.12), rough=0.85)
    trunk = bmesh.new()
    add_cone(trunk, 0.8, 0.55, 6, 0, segments=10)
    link_mesh("Trunk", trunk, bark)
    leaves = bmesh.new()
    for i, (r, h, z) in enumerate(((6.0, 8, 4), (4.8, 7, 9), (3.4, 6, 13.5), (2.0, 5, 17))):
        add_cone(leaves, r, 0.2 if i == 3 else r * 0.25, h, z, segments=14)
    smooth(link_mesh("Leaves", leaves, needles), 60)
    return stats()


def build_oak():
    clear_scene()
    bark = material("Bark", (0.3, 0.2, 0.12), rough=0.9)
    foliage = material("Foliage", (0.17, 0.38, 0.12), rough=0.85)
    trunk = bmesh.new()
    add_cone(trunk, 1.0, 0.7, 9, 0, segments=10)
    link_mesh("Trunk", trunk, bark)
    canopy = bmesh.new()
    for centre, radius in (
        ((0, 0, 13), 5.5),
        ((3.2, 1.0, 11.5), 4.0),
        ((-3.0, -1.2, 11.8), 4.2),
        ((0.8, -3.0, 12.0), 3.8),
        ((-0.6, 2.8, 14.5), 3.6),
    ):
        add_sphere(canopy, radius, centre)
    smooth(link_mesh("Leaves", canopy, foliage), 70)
    return stats()


def build_office(width, depth, height, floor=4.0, name_paint=(0.55, 0.56, 0.58)):
    clear_scene()
    concrete = material("Concrete", name_paint, rough=0.8)
    glass = material("Windows", (0.12, 0.2, 0.28), metallic=0.6, rough=0.1)
    roof = material("Roof", (0.25, 0.25, 0.27), rough=0.9)

    frame = bmesh.new()
    add_box(frame, (width, depth, height), (0, 0, height / 2))
    link_mesh("Building", frame, concrete)

    bands = bmesh.new()
    floors = int(height // floor)
    for i in range(1, floors):
        z = i * floor + floor * 0.15
        band_h = floor * 0.55
        add_box(bands, (width + 0.2, depth * 0.9, band_h), (0, 0, z + band_h / 2))  # front/back faces
        add_box(bands, (width * 0.9, depth + 0.2, band_h), (0, 0, z + band_h / 2))  # side faces
    link_mesh("Windows", bands, glass)

    top = bmesh.new()
    add_box(top, (width * 0.4, depth * 0.4, 4), (width * 0.15, -depth * 0.1, height + 2))  # roof plant room
    add_box(top, (width + 0.6, depth + 0.6, 1.2), (0, 0, height + 0.6))  # parapet slab
    link_mesh("Roof", top, roof)
    return stats()


def build_overpass():
    clear_scene()
    concrete = material("Concrete", (0.6, 0.6, 0.58), rough=0.9)
    asphalt = material("Asphalt", (0.1, 0.1, 0.11), rough=0.9)
    steel = material("Steel", (0.5, 0.52, 0.55), metallic=0.8, rough=0.4)
    span = 240  # across the highway (X), well past the barriers and grass edge
    deck_width = 30  # along the highway (Y)
    clearance = 26  # road surface to deck underside
    deck_thickness = 3

    struct = bmesh.new()
    add_box(struct, (span, deck_width, deck_thickness), (0, 0, clearance + deck_thickness / 2))  # deck
    for x in (-60, -45, 45, 60):
        for y in (-9, 9):
            add_cone(struct, 1.6, 1.6, clearance, 0, segments=14, x=x, y=y)  # piers outside the road
    for x in (-60, -45, 45, 60):
        add_box(struct, (4, deck_width - 2, 2), (x, 0, clearance - 1))  # pier caps
    link_mesh("Structure", struct, concrete)

    road = bmesh.new()
    add_box(road, (span, deck_width - 4, 0.2), (0, 0, clearance + deck_thickness + 0.1))
    link_mesh("DeckRoad", road, asphalt)

    rails = bmesh.new()
    for y in (-deck_width / 2 + 0.5, deck_width / 2 - 0.5):
        add_box(rails, (span, 0.5, 1.6), (0, y, clearance + deck_thickness + 0.8))
    link_mesh("Railings", rails, steel)
    return stats()


PIECES = {
    "PineTree": build_pine,
    "OakTree": build_oak,
    "OfficeTower": lambda: build_office(40, 40, 96),
    "OfficeBlock": lambda: build_office(60, 36, 48, name_paint=(0.68, 0.64, 0.58)),
    "Overpass": build_overpass,
}


def build(name):
    return PIECES[name]()


def build_and_export_all(owner="Nafis"):
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    results = {}
    for name, builder in PIECES.items():
        result = builder()
        exported = ns["export"](owner, "Scenery" + name)
        results[name] = {"size": result["size"], "total": result["total"], "over": exported["over_limit"]}
    return results
