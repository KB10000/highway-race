"""Small mesh kit for the city V3 models: bmesh + per-face vertex colour, 1 unit = 1 stud, front = -Y.

Vertex colours multiply the MeshPart colour in Roblox, so one part can carry window variety,
soft contact shading and small coloured details without extra parts or textures.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

PARTS = []  # (group, name, object, preview rgb, kind)


class Mesh:
    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Col")

    def paint(self, faces, c, smooth=False):
        if not isinstance(c, (tuple, list)):
            c = (c, c, c)
        for f in faces:
            f.smooth = smooth
            for l in f.loops:
                l[self.col] = (c[0], c[1], c[2], 1)

    def face(self, pts, c=1.0, smooth=False):
        f = self.bm.faces.new([self.bm.verts.new(p) for p in pts])
        self.paint([f], c, smooth)
        return f

    # box centred at pos; skip = letters of faces left out: x X y Y z Z (lower = negative side)
    def box(self, size, pos, c=1.0, rot=None, skip=""):
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        p = [Vector((sx * hx, sy * hy, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        if rot is not None:
            p = [rot @ v for v in p]
        o = Vector(pos)
        v = [self.bm.verts.new(q + o) for q in p]
        faces = {
            "x": (0, 1, 3, 2), "X": (4, 6, 7, 5), "y": (0, 4, 5, 1),
            "Y": (2, 3, 7, 6), "z": (0, 2, 6, 4), "Z": (1, 5, 7, 3),
        }
        made = [self.bm.faces.new([v[i] for i in ids]) for k, ids in faces.items() if k not in skip]
        self.paint(made, c)
        return made

    # solid between two corner points
    def span(self, a, b, c=1.0, skip=""):
        return self.box([abs(b[i] - a[i]) for i in range(3)], [(a[i] + b[i]) / 2 for i in range(3)], c, None, skip)

    # tube through points with a radius each
    def tube(self, pts, radii, seg=10, c=1.0, caps=True, smooth=True):
        pts = [Vector(p) for p in pts]
        rings = []
        up = None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if up is None:
                up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
            side = d.cross(up).normalized()
            u = side.cross(d).normalized()
            up = u
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([
                self.bm.verts.new(p + side * math.cos(2 * math.pi * k / seg) * r + u * math.sin(2 * math.pi * k / seg) * r)
                for k in range(seg)
            ])
        made = []
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                j = (k + 1) % seg
                made.append(self.bm.faces.new((a[k], a[j], b[j], b[k])))
        self.paint(made, c, smooth)
        if caps:
            ends = [self.bm.faces.new(list(reversed(rings[0]))), self.bm.faces.new(rings[-1])]
            self.paint(ends, c)
        return made

    def cyl(self, r, h, base, seg=14, top=None, c=1.0, smooth=True, caps=True):
        b = Vector(base)
        return self.tube([b, b + Vector((0, 0, h))], [r, r if top is None else top], seg, c, caps, smooth)

    # lathe: profile of (radius, offset) about an axis through `at`
    def lathe(self, prof, at, axis="Z", seg=16, c=1.0, smooth=True, cols=None):
        rot = {"Z": Matrix.Identity(3), "X": Matrix.Rotation(math.pi / 2, 3, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 3, "X")}[axis]
        o = Vector(at)
        rings = []
        for r, h in prof:
            if r < 1e-4:
                rings.append([self.bm.verts.new(o + rot @ Vector((0, 0, h)))])
            else:
                rings.append([
                    self.bm.verts.new(o + rot @ Vector((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), h)))
                    for k in range(seg)
                ])
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            made = []
            for k in range(seg):
                j = (k + 1) % seg
                if len(a) == 1 and len(b) == 1:
                    break
                if len(a) == 1:
                    made.append(self.bm.faces.new((a[0], b[j], b[k])))
                elif len(b) == 1:
                    made.append(self.bm.faces.new((a[k], a[j], b[0])))
                else:
                    made.append(self.bm.faces.new((a[k], a[j], b[j], b[k])))
            self.paint(made, cols[i] if cols else c, smooth)

    # extrude a polygon given in two axes ("xz", "yz", "xy") between lo and hi on the third
    def prism(self, poly, plane, lo, hi, c=1.0, caps=True):
        def at(p, t):
            return {"xz": (p[0], t, p[1]), "yz": (t, p[0], p[1]), "xy": (p[0], p[1], t)}[plane]
        a = [self.bm.verts.new(at(p, lo)) for p in poly]
        b = [self.bm.verts.new(at(p, hi)) for p in poly]
        n = len(poly)
        made = [self.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n)]
        if caps:
            made += [self.bm.faces.new(list(reversed(a))), self.bm.faces.new(b)]
        self.paint(made, c)
        return made

    # multiply colours by fn(position)
    def shade(self, fn):
        for f in self.bm.faces:
            for l in f.loops:
                k = fn(l.vert.co)
                r, g, b, a = l[self.col]
                l[self.col] = (r * k, g * k, b * k, a)

    def move(self, matrix):
        self.bm.transform(matrix)


# the four sides of a w x d block: maps (u along, out, z) to a point; u runs left to right seen from outside
def side(w, d, s):
    if s == "S":
        return lambda u, o, z: (u, -d / 2 - o, z)
    if s == "N":
        return lambda u, o, z: (-u, d / 2 + o, z)
    if s == "E":
        return lambda u, o, z: (w / 2 + o, u, z)
    return lambda u, o, z: (-w / 2 - o, -u, z)


# outward-facing quad on a side
def pane(m, at, u0, u1, z0, z1, o, c):
    m.face([at(u0, o, z0), at(u1, o, z0), at(u1, o, z1), at(u0, o, z1)], c)


# a block standing on the wall: no back face
def relief(m, at, u0, u1, z0, z1, o0, o1, c, ends=True, bottom=True):
    pane(m, at, u0, u1, z0, z1, o1, c)
    m.face([at(u0, o1, z1), at(u1, o1, z1), at(u1, o0, z1), at(u0, o0, z1)], c)
    if bottom:
        m.face([at(u0, o0, z0), at(u1, o0, z0), at(u1, o1, z0), at(u0, o1, z0)], c)
    if ends:
        m.face([at(u0, o0, z0), at(u0, o1, z0), at(u0, o1, z1), at(u0, o0, z1)], c)
        m.face([at(u1, o1, z0), at(u1, o0, z0), at(u1, o0, z1), at(u1, o1, z1)], c)


def finish(group, name, m, rgb=(1, 1, 1), kind="matte", recalc=False):
    if recalc:
        bmesh.ops.recalc_face_normals(m.bm, faces=m.bm.faces[:])
    bmesh.ops.triangulate(m.bm, faces=[f for f in m.bm.faces if len(f.verts) > 4])
    me = bpy.data.meshes.new(f"{group}__{name}")
    m.bm.to_mesh(me)
    m.bm.free()
    # sRGB bytes on corners: what Roblox reads as vertex colour
    src = me.color_attributes["Col"]
    vals = [tuple(max(0, min(1, x)) for x in d.color) for d in src.data]
    me.color_attributes.remove(src)
    dst = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    for d, v in zip(dst.data, vals):
        d.color_srgb = v
    me.color_attributes.active_color = dst
    ob = bpy.data.objects.new(f"{group}__{name}", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(preview(rgb, kind))
    PARTS.append((group, name, ob, rgb, kind))
    return ob


_mats = {}


def srgb(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def preview(rgb, kind):
    key = (rgb, kind)
    if key in _mats:
        return _mats[key]
    mat = bpy.data.materials.new(f"P{len(_mats)}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    att = nt.nodes.new("ShaderNodeVertexColor")
    att.layer_name = "Color"
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"
    mul.inputs[0].default_value = 1
    mul.inputs[7].default_value = (*srgb(rgb), 1)
    nt.links.new(att.outputs[0], mul.inputs[6])
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = {"glass": 0.12, "metal": 0.35}.get(kind, 0.8)
    bsdf.inputs["Metallic"].default_value = {"glass": 0.5, "metal": 0.7}.get(kind, 0)
    if kind == "neon":
        nt.links.new(mul.outputs[2], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 3
    _mats[key] = mat
    return mat


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PARTS.clear()
    _mats.clear()


def export(path):
    bpy.ops.export_scene.fbx(
        filepath=path, object_types={"MESH"}, global_scale=1.0, apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y", bake_space_transform=True,
        use_mesh_modifiers=True, mesh_smooth_type="FACE", add_leaf_bones=False, colors_type="SRGB",
        prioritize_active_color=True,
    )


def render(path, eye, look, lens=40, res=(1100, 800), sun=(50, 0, 35), strength=3.0, sky=(0.55, 0.68, 0.85), ground=True, amb=0.7):
    sc = bpy.context.scene
    for o in [o for o in bpy.data.objects if o.name.startswith("_")]:
        bpy.data.objects.remove(o)
    cam = bpy.data.objects.new("_cam", bpy.data.cameras.new("_cam"))
    cam.data.lens, cam.data.clip_end = lens, 5000
    cam.location = eye
    cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    s = bpy.data.objects.new("_sun", bpy.data.lights.new("_sun", "SUN"))
    s.data.energy, s.data.angle = strength, 0.05
    s.rotation_euler = [math.radians(a) for a in sun]
    sc.collection.objects.link(s)
    if ground:
        me = bpy.data.meshes.new("_g")
        me.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)])
        g = bpy.data.objects.new("_ground", me)
        m = bpy.data.materials.new("_g")
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.16, 0.17, 1)
        me.materials.append(m)
        sc.collection.objects.link(g)
    w = bpy.data.worlds.new("_w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*sky, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = amb
    sc.world = w
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = path
    sc.eevee.taa_render_samples = 24
    bpy.ops.render.render(write_still=True)
