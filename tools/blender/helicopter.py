"""Police helicopter for the 4-star night chase (Server/Helicopter.luau).

SUPERSEDED 2026-11-19: the exported model now comes from art/blender/Abdur/HeavyForces.py (kept for reference).
Parts: Body, Glass, TailBoom, Rotor, TailRotor, Skids, Searchlight. Front = -Y.
Exported as art/export/Abdur/PoliceHelicopter.fbx (Assets/Abdur/Vehicles/PoliceHelicopter).
"""

import os

import bmesh

HERE = os.path.dirname(__file__)
_c = {"__name__": "city", "__file__": os.path.join(HERE, "city.py")}
exec(compile(open(_c["__file__"], encoding="utf-8").read(), _c["__file__"], "exec"), _c)
clear_scene, material, link_mesh, add_box, cyl, sphere, smooth, stats = (
    _c["clear_scene"], _c["material"], _c["link_mesh"], _c["add_box"], _c["cyl"], _c["sphere"], _c["smooth"], _c["stats"]
)


def build():
    clear_scene()
    navy = material("HeliBody", (0.08, 0.1, 0.16), metallic=0.4, rough=0.4)
    glass = material("HeliGlass", (0.1, 0.15, 0.2), metallic=0.6, rough=0.05)
    dark = material("HeliDark", (0.05, 0.05, 0.05), metallic=0.6, rough=0.5)
    light = material("Searchlight", (1.0, 0.97, 0.88), emission=3.0)
    b = bmesh.new()
    sphere(b, 3.2, (0, -1, 0), subdivisions=2)
    add_box(b, (5, 8, 4.2), (0, 2.5, 0))
    smooth(link_mesh("Body", b, navy), 40)
    g = bmesh.new()
    sphere(g, 2.6, (0, -2.6, 0.6), subdivisions=2)
    link_mesh("Glass", g, glass)
    t = bmesh.new()
    add_box(t, (1.1, 11, 1.2), (0, 11, 0.9))
    add_box(t, (0.3, 2, 3.2), (0, 16.2, 1.8))  # fin
    link_mesh("TailBoom", t, navy)
    r = bmesh.new()
    add_box(r, (26, 1.1, 0.18), (0, 0, 3.4))
    add_box(r, (1.1, 26, 0.18), (0, 0, 3.4))
    cyl(r, 0.5, 1.2, (0, 0, 2.2), segments=10)
    link_mesh("Rotor", r, dark)
    tr = bmesh.new()
    add_box(tr, (0.15, 4.5, 0.6), (0.7, 16.3, 1.8))
    link_mesh("TailRotor", tr, dark)
    s = bmesh.new()
    for x in (-2.1, 2.1):
        add_box(s, (0.3, 9, 0.3), (x, 0.5, -3.4))
        add_box(s, (0.25, 0.25, 1.8), (x, -1.5, -2.5))
        add_box(s, (0.25, 0.25, 1.8), (x, 2.5, -2.5))
    link_mesh("Skids", s, dark)
    sl = bmesh.new()
    cyl(sl, 0.55, 0.9, (0, -3.6, -3.1), segments=12)
    link_mesh("Searchlight", sl, light)
    return stats()


def build_and_export():
    ex = {"__name__": "export_fbx", "__file__": os.path.join(HERE, "export_fbx.py")}
    exec(compile(open(ex["__file__"], encoding="utf-8").read(), ex["__file__"], "exec"), ex)
    result = build()
    exported = ex["export"]("Abdur", "PoliceHelicopter")
    return {"size": [round(v, 1) for v in result["size"]], "over": exported["over_limit"]}
