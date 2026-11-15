"""Supertall skyline kit (Nafis 2026-11-15: "a lot of skyscrapers like the actual New York City,
a lot of them above the clouds, seen hazy in the far distance from the beltway's curves").
Original designs, no real buildings copied.

Six towers, real heights (no scaling in Roblox, so the facade textures stay sharp):
  SkySpire     art-deco setback tower in stone and glass with a stainless spire   1,750
  SkyNeedle    slender square glass tower, chamfered corners, lit crown           1,950
  SkyTwist     glass tower, every 4 floors turned 1.5 degrees                     1,500
  SkyDrum      round glass tower with vertical fins                               1,250
  SkySlab      broad slab with two setbacks                                        1,050
  SkyObelisk   square tower tapering to a mast                                     2,040
Facades: a seamless curtain-wall texture (glass panes, mullions, spandrels, a scatter of lit
office windows) mapped 40 studs x 56 studs (4 bays x 4 floors) so floors read at 14 studs.
Each tower stays under 2,048 studs on every axis (MeshPart limit).

Export: art/export/Nafis/Sky<Name>.fbx -> Assets/Nafis/Skyline/<Name>. Server/Skyline places them.
Conventions: 1 unit = 1 stud, up = +Z, origin = ground centre.

Run headless:
    blender --background --python tools/blender/skyline.py
"""

import math
import os

import bmesh
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
TEX_DIR = os.path.join(REPO, "art", "export", "Nafis", "textures")
FLOOR, BAY = 14, 10
TILE_U, TILE_V = 8 * BAY, 6 * FLOOR  # texture repeat in studs (8 bays x 6 floors)
rng = np.random.default_rng(1115)


def save(name, rgb, non_color=False):
    os.makedirs(TEX_DIR, exist_ok=True)
    h, w = rgb.shape[:2]
    img = bpy.data.images.get(name) or bpy.data.images.new(name, w, h, alpha=False)
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((h, w, 1))], -1)
    img.pixels.foreach_set(rgba[::-1].astype(np.float32).ravel())
    img.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    img.file_format = "PNG"
    img.save()
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def facade_textures():
    """Glass curtain wall and limestone facade, 8 bays x 6 floors each (seamless, ~12.8 px/stud)."""
    W, H = 1024, 1076
    px_bay, px_floor = W / 8, H / 6
    u = np.arange(W)[None, :].repeat(H, 0)
    v = np.arange(H)[:, None].repeat(W, 1)
    bay_i = (u // px_bay).astype(int)
    floor_i = (v // px_floor).astype(int)
    fu = (u % px_bay) / px_bay
    fv = (v % px_floor) / px_floor
    pane = rng.random((6, 8))
    lit = pane > 0.93
    dark = pane < 0.1
    floor_tone = rng.random(6)[floor_i][..., None]

    # Glass curtain wall.
    mullion = (fu < 0.035) | (fu > 0.965)
    spandrel = fv > 0.8
    transom = np.abs(fv - 0.64) < 0.01
    ref = 0.3 + 0.35 * (1 - fv)
    glass = np.stack([0.15 + 0.1 * ref, 0.22 + 0.14 * ref, 0.3 + 0.2 * ref], -1)
    glass = glass * (0.88 + 0.18 * pane[floor_i, bay_i][..., None] + 0.08 * floor_tone)
    warm = np.array([0.95, 0.84, 0.6])
    glass = np.where(lit[floor_i, bay_i][..., None], glass * 0.75 + warm * 0.2, glass)
    glass = np.where(dark[floor_i, bay_i][..., None], glass * 0.6, glass)
    color = np.where(spandrel[..., None], np.array([0.1, 0.11, 0.12]), glass)
    color = np.where((mullion | transom)[..., None], np.array([0.44, 0.46, 0.49]), color)
    save("Facade_Color", color)
    rough = np.where(mullion | transom, 0.35, np.where(spandrel, 0.6, 0.06))
    save("Facade_Rough", np.repeat(rough[..., None], 3, -1), True)
    save("Facade_Normal", relief(np.where(mullion | transom, 1.0, np.where(spandrel, 0.4, 0.0))), True)

    # Limestone with punched windows (art-deco piers).
    win = (fu > 0.24) & (fu < 0.76) & (fv > 0.12) & (fv < 0.74)
    pier = (fu < 0.08) | (fu > 0.92)
    grain = rng.random((H, W)) * 0.04
    stone = np.array([0.74, 0.69, 0.6]) * (0.92 + 0.08 * floor_tone) - grain[..., None]
    stone = np.where(pier[..., None], stone * 1.06, stone)
    wglass = np.stack([0.14 + 0.12 * (1 - fv), 0.18 + 0.14 * (1 - fv), 0.24 + 0.16 * (1 - fv)], -1)
    wglass = np.where(lit[floor_i, bay_i][..., None], wglass * 0.3 + warm * 0.7, wglass)
    scolor = np.where(win[..., None], wglass, stone)
    save("Stone_Color", scolor)
    save("Stone_Rough", np.repeat(np.where(win, 0.08, 0.85)[..., None], 3, -1), True)
    save("Stone_Normal", relief(np.where(win, -0.8, np.where(pier, 0.6, 0.0))), True)


def relief(height):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def material(name, tex=None, rgb=(0.5, 0.5, 0.5), metallic=0.0, rough=0.5, tint=None, emission=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if tex:
        col = nodes.new("ShaderNodeTexImage")
        col.image = bpy.data.images.get(tex + "_Color") or bpy.data.images.load(os.path.join(TEX_DIR, tex + "_Color.png"))
        if tint:
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = (*tint, 1)
            links.new(col.outputs["Color"], mix.inputs[6])
            links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
        r = nodes.new("ShaderNodeTexImage")
        r.image = bpy.data.images.get(tex + "_Rough") or bpy.data.images.load(os.path.join(TEX_DIR, tex + "_Rough.png"))
        r.image.colorspace_settings.name = "Non-Color"
        links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
        nrm = nodes.new("ShaderNodeTexImage")
        nrm.image = bpy.data.images.get(tex + "_Normal") or bpy.data.images.load(os.path.join(TEX_DIR, tex + "_Normal.png"))
        nrm.image.colorspace_settings.name = "Non-Color"
        nm = nodes.new("ShaderNodeNormalMap")
        links.new(nrm.outputs["Color"], nm.inputs["Color"])
        links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    else:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        if emission > 0:
            bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
            bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


class Builder:
    def __init__(self):
        self.parts = {}

    def bm(self, key):
        if key not in self.parts:
            b = bmesh.new()
            self.parts[key] = (b, b.loops.layers.uv.verify())
        return self.parts[key]

    def prism(self, key, outline, z0, z1, uv_scale=(TILE_U, TILE_V), cap=True):
        """Vertical prism from a closed (x, y) outline; side UVs run round the perimeter."""
        b, uv = self.bm(key)
        n = len(outline)
        bottom = [b.verts.new((x, y, z0)) for x, y in outline]
        top = [b.verts.new((x, y, z1)) for x, y in outline]
        run = 0.0
        for i in range(n):
            j = (i + 1) % n
            seg = math.dist(outline[i], outline[j])
            f = b.faces.new((bottom[i], bottom[j], top[j], top[i]))
            coords = [(run, z0), (run + seg, z0), (run + seg, z1), (run, z1)]
            for loop, (uu, vv) in zip(f.loops, coords):
                loop[uv].uv = (uu / uv_scale[0], vv / uv_scale[1])
            run += seg
        if cap:
            f = b.faces.new(top)
            for loop in f.loops:
                loop[uv].uv = (loop.vert.co.x / 64, loop.vert.co.y / 64)
            f = b.faces.new(list(reversed(bottom)))

    def link(self, mats):
        for key, (b, _) in self.parts.items():
            bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
            me = bpy.data.meshes.new(key)
            b.to_mesh(me)
            b.free()
            obj = bpy.data.objects.new(key, me)
            bpy.context.scene.collection.objects.link(obj)
            me.materials.append(mats[key])


def rect(w, d, chamfer=0.0):
    hw, hd = w / 2, d / 2
    if chamfer <= 0:
        return [(-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)]
    c = chamfer
    return [(-hw + c, -hd), (hw - c, -hd), (hw, -hd + c), (hw, hd - c), (hw - c, hd), (-hw + c, hd), (-hw, hd - c), (-hw, -hd + c)]


def circle(r, n=36, phase=0.0):
    return [(r * math.cos(phase + 2 * math.pi * i / n), r * math.sin(phase + 2 * math.pi * i / n)) for i in range(n)]


def rotate(outline, a):
    c, s = math.cos(a), math.sin(a)
    return [(x * c - y * s, x * s + y * c) for x, y in outline]


def mats():
    return {
        "Glass": material("SkyGlass", "Facade", rgb=(0.2, 0.27, 0.34)),
        "Stone": material("SkyStone", "Stone", rgb=(0.74, 0.69, 0.6)),
        "Metal": material("SkyMetal", rgb=(0.78, 0.8, 0.83), metallic=1.0, rough=0.22),
        "Crown": material("SkyCrown", rgb=(1.0, 0.92, 0.75), emission=3.0),
        "Roof": material("SkyRoof", rgb=(0.22, 0.22, 0.24), rough=0.8),
    }


def spire():
    b = Builder()
    tiers = [(170, 0, 520), (140, 520, 900), (112, 900, 1220), (84, 1220, 1450), (56, 1450, 1560)]
    for w, z0, z1 in tiers:
        b.prism("Stone", rect(w, w, w * 0.08), z0, z1)
        b.prism("Glass", rect(w * 0.6, w + 0.6), z0 + 6, z1 - 6, cap=False)  # glass bands on two faces
        b.prism("Glass", rect(w + 0.6, w * 0.6), z0 + 6, z1 - 6, cap=False)
        b.prism("Metal", rect(w + 2, w + 2, w * 0.08), z1 - 3, z1)  # setback cornice
    b.prism("Metal", circle(18, 16), 1560, 1640)
    b.prism("Metal", circle(8, 12), 1640, 1700)
    b.prism("Metal", circle(2, 8), 1700, 1750)
    b.prism("Crown", circle(18.5, 16), 1590, 1600, cap=False)
    return b


def needle():
    b = Builder()
    b.prism("Glass", rect(110, 110, 14), 0, 1880)
    for z in range(140, 1880, 280):  # mechanical floors
        b.prism("Roof", rect(111, 111, 14), z, z + 8, cap=False)
    b.prism("Crown", rect(100, 100, 12), 1880, 1910, cap=False)
    b.prism("Metal", rect(96, 96, 12), 1880, 1930)
    b.prism("Metal", circle(3, 8), 1930, 1950)
    return b


def twist():
    b = Builder()
    base = rect(140, 140, 10)
    z = 0
    k = 0
    while z < 1500:
        b.prism("Glass", rotate(base, math.radians(1.5 * k)), z, z + 4 * FLOOR)
        z += 4 * FLOOR
        k += 1
    b.prism("Roof", rotate(base, math.radians(1.5 * k)), z, z + 4)
    return b


def drum():
    b = Builder()
    b.prism("Glass", circle(75, 48), 0, 1230)
    for i in range(24):  # vertical fins
        a = 2 * math.pi * i / 24
        cx, cy = 76 * math.cos(a), 76 * math.sin(a)
        fin = [(cx + 1.2 * math.cos(a + math.pi / 2) * s + 3 * math.cos(a) * t, cy + 1.2 * math.sin(a + math.pi / 2) * s + 3 * math.sin(a) * t) for s, t in ((-1, -0.3), (1, -0.3), (1, 1), (-1, 1))]
        b.prism("Metal", fin, 0, 1230)
    b.prism("Crown", circle(70, 32), 1230, 1250, cap=True)
    return b


def slab():
    b = Builder()
    b.prism("Glass", rect(220, 90, 6), 0, 620)
    b.prism("Glass", rect(180, 80, 6), 620, 880)
    b.prism("Glass", rect(130, 70, 6), 880, 1040)
    for z in (620, 880, 1040):
        b.prism("Metal", rect(222 if z == 620 else 182 if z == 880 else 132, 92 if z == 620 else 82 if z == 880 else 72, 6), z - 2, z + 2)
    b.prism("Roof", rect(60, 40), 1040, 1052)
    return b


def obelisk():
    b = Builder()
    z, w = 0, 180
    while z < 1800:
        step = 6 * FLOOR
        w2 = 180 - (z + step) / 1800 * 100
        b.prism("Glass", rect(w, w, w * 0.06), z, z + step)
        b.prism("Metal", rect(w + 1, w + 1, w * 0.06), z + step - 1.5, z + step, cap=False)
        z += step
        w = w2
    b.prism("Roof", rect(w, w), z, z + 6)
    b.prism("Metal", circle(4, 10), z + 6, 2040)
    b.prism("Crown", circle(4.4, 10), 2010, 2016, cap=False)
    return b


TOWERS = {"Spire": spire, "Needle": needle, "Twist": twist, "Drum": drum, "Slab": slab, "Obelisk": obelisk}


def build_all():
    facade_textures()
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    results = {}
    for name, fn in TOWERS.items():
        for obj in list(bpy.data.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        fn().link(mats())
        e = ns["export"]("Nafis", "Sky" + name)
        results[name] = {"tris": sum(e["triangles"].values()), "over": e["over_limit"]}
    return results


if __name__ == "__main__":
    print("SKYLINE", build_all())
