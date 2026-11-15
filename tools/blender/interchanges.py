"""HD Blender meshes for the beltway interchanges (ramps, bridges, connector freeways), swept
along the exact paths tools/roblox/BuildInterchanges.luau builds its colliders on
(tools/blender/data/interchanges.json, exported from Studio).

One FBX per exit: art/export/Nafis/Interchange<n>.fbx, objects in chunks of at most ~1,500 studs
(MeshPart size and triangle limits), all positioned relative to the exit's origin ORIGIN_<n>
(written into the result) so the Roblox builder can drop the imported model at that world
position. Same textures as tools/blender/roadkit.py (asphalt, concrete, paint), world-scale UVs.

Coordinates: geometry is made in Roblox world space (Y up) and converted with the measured import
mapping Roblox (x, y, z) = Blender (-x, z, y) about the pivot (measured on the first import,
2026-11-15: X came in mirrored), relative to the exit origin.

Run headless (after roadkit.py has written the textures):
    blender --background --python tools/blender/interchanges.py
"""

import json
import math
import os

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
TEX_DIR = os.path.join(REPO, "art", "export", "Nafis", "textures")
DATA = os.path.join(HERE, "data", "interchanges.json")

STEP = 8
CHUNK = 1500
Y0 = 0.5
# Highway (Shared/Highway.luau) for the "on the beltway" pier test.
LA, R = 30000, 6000
SOUTH_CENTRE = -82


# ---------------------------------------------------------------------------------------
# Small vector helpers (tuples)
# ---------------------------------------------------------------------------------------
def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def length(a):
    return math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2)


def norm(a):
    m = length(a) or 1.0
    return (a[0] / m, a[1] / m, a[2] / m)


def flat_dist(a, b):
    return math.hypot(a[0] - b[0], a[2] - b[2])


def spline(points):
    """Catmull-Rom, identical to BuildInterchanges.luau."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        steps = max(1, math.ceil(length(sub(p2, p1)) / STEP))
        for k in range(steps):
            t = k / steps
            t2, t3 = t * t, t * t * t
            out.append(
                tuple(
                    0.5
                    * (
                        2 * p1[c]
                        + (p2[c] - p0[c]) * t
                        + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t2
                        + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * t3
                    )
                    for c in range(3)
                )
            )
    out.append(tuple(points[-1]))
    return out


def locate_lateral(p):
    """Lateral of a world point on the beltway loop (Highway.Locate)."""
    a = -p[2]  # along straight A: Direction = (0, 0, -1)
    x = p[0]  # Right = (1, 0, 0)
    if a > LA:
        va, vx = a - LA, x - R
        return R - math.hypot(va, vx)
    if a < 0:
        vx = x - R
        return R - math.hypot(a, vx)
    if x > R:
        return 2 * R - x
    return x


# ---------------------------------------------------------------------------------------
# Materials (reuse roadkit textures)
# ---------------------------------------------------------------------------------------
def image(name, non_color=False):
    img = bpy.data.images.get(name)
    if not img:
        img = bpy.data.images.load(os.path.join(TEX_DIR, name + ".png"))
        img.name = name
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def pbr(name, tex, tint=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    col = nodes.new("ShaderNodeTexImage")
    col.image = image(tex + "_Color")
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
    rough = nodes.new("ShaderNodeTexImage")
    rough.image = image(tex + "_Rough", True)
    links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
    nrm = nodes.new("ShaderNodeTexImage")
    nrm.image = image(tex + "_Normal", True)
    nmap = nodes.new("ShaderNodeNormalMap")
    links.new(nrm.outputs["Color"], nmap.inputs["Color"])
    links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------------------
# Sweep builder
# ---------------------------------------------------------------------------------------
class Mesh:
    """Collects quads in Roblox world space; converted to Blender at link time."""

    def __init__(self, studs):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.studs = studs

    def quad(self, a, b, c, d, uvs):
        verts = [self.bm.verts.new(v) for v in (a, b, c, d)]
        face = self.bm.faces.new(verts)
        for loop, uv in zip(face.loops, uvs):
            loop[self.uv].uv = (uv[0] / self.studs, uv[1] / self.studs)

    def empty(self):
        return len(self.bm.verts) == 0


def frames(samples):
    """(point, right, up) per sample: right is horizontal, up follows the grade."""
    out = []
    n = len(samples)
    for i, p in enumerate(samples):
        a = samples[max(i - 1, 0)]
        b = samples[min(i + 1, n - 1)]
        t = norm(sub(b, a))
        right = norm((-t[2], 0, t[0]))  # Roblox: look x up = (-tz, 0, tx) for up (0,1,0)
        up = norm((t[1] * right[2] - t[2] * right[1], t[2] * right[0] - t[0] * right[2], t[0] * right[1] - t[1] * right[0]))
        if up[1] < 0:
            up = mul(up, -1)
        out.append((p, right, up))
    return out


def strip(mesh, fr, dist, i0, i1, x0, x1, dy, v_scale=1.0):
    """Surface strip between lateral x0..x1, dy above the path, samples i0..i1."""
    for i in range(i0, i1):
        (p, r, u), (q, s, w) = fr[i], fr[i + 1]
        a = add(add(p, mul(r, x0)), mul(u, dy))
        b = add(add(p, mul(r, x1)), mul(u, dy))
        c = add(add(q, mul(s, x1)), mul(w, dy))
        d = add(add(q, mul(s, x0)), mul(w, dy))
        mesh.quad(a, b, c, d, [(x0, dist[i] * v_scale), (x1, dist[i] * v_scale), (x1, dist[i + 1] * v_scale), (x0, dist[i + 1] * v_scale)])


def side_wall(mesh, fr, dist, i0, i1, x, y0, y1, outward):
    for i in range(i0, i1):
        (p, r, u), (q, s, w) = fr[i], fr[i + 1]
        a = add(add(p, mul(r, x)), mul(u, y0))
        b = add(add(p, mul(r, x)), mul(u, y1))
        c = add(add(q, mul(s, x)), mul(w, y1))
        d = add(add(q, mul(s, x)), mul(w, y0))
        quad = (a, b, c, d) if outward > 0 else (d, c, b, a)
        mesh.quad(*quad, [(dist[i], y0), (dist[i], y1), (dist[i + 1], y1), (dist[i + 1], y0)])


JERSEY = [(-1.0, 0.0), (-1.0, 0.25), (-0.55, 0.9), (-0.28, 3.15), (-0.2, 3.25), (0.2, 3.25), (0.28, 3.15), (0.55, 0.9), (1.0, 0.25), (1.0, 0.0)]


def barrier(mesh, fr, dist, i0, i1, centre):
    for k in range(len(JERSEY) - 1):
        (x0, y0), (x1, y1) = JERSEY[k], JERSEY[k + 1]
        for i in range(i0, i1):
            (p, r, u), (q, s, w) = fr[i], fr[i + 1]
            a = add(add(p, mul(r, centre + x0)), mul(u, y0))
            b = add(add(p, mul(r, centre + x1)), mul(u, y1))
            c = add(add(q, mul(s, centre + x1)), mul(w, y1))
            d = add(add(q, mul(s, centre + x0)), mul(w, y0))
            mesh.quad(a, b, c, d, [(dist[i], y0 + x0), (dist[i], y1 + x1), (dist[i + 1], y1 + x1), (dist[i + 1], y0 + x0)])


def box_at(mesh, centre, right, fwd, size):
    """Axis box oriented by (right, up=Y, fwd) at centre; size = (w, h, d)."""
    w, h, d = size[0] / 2, size[1] / 2, size[2] / 2
    up = (0, 1, 0)

    def pt(sx, sy, sz):
        return add(add(add(centre, mul(right, sx * w)), mul(up, sy * h)), mul(fwd, sz * d))

    faces = [
        ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
        ((1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)),
        ((1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)),
        ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)),
        ((-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)),
        ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)),
    ]
    for f in faces:
        verts = [pt(*c) for c in f]
        mesh.quad(*verts, [(0, 0), (size[0], 0), (size[0], size[1]), (0, size[1])])


# ---------------------------------------------------------------------------------------
def build_exit(data, exit_paths, origin, name):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    mats = {
        "asphalt": pbr("IcAsphalt", "Asphalt"),
        "concrete": pbr("IcConcrete", "Concrete"),
        "paint": pbr("IcPaint", "Paint"),
        "yellow": pbr("IcYellow", "Paint", tint=(1.0, 0.72, 0.12)),
    }
    zones = data["openZones"]
    crossings = data["crossings"]

    def in_open_zone(p):
        return any(flat_dist(p, (z[0], z[1], z[2])) < z[3] for z in zones)

    def near_crossing(p):
        return any(flat_dist(p, c) < 70 for c in crossings)

    objects = 0
    for path in exit_paths:
        samples = spline([tuple(p) for p in path["points"]])
        fr = frames(samples)
        dist = [0.0]
        for i in range(1, len(samples)):
            dist.append(dist[-1] + length(sub(samples[i], samples[i - 1])))
        total = dist[-1]
        W = path["width"]
        # Chunk boundaries every CHUNK studs.
        bounds = [0]
        for i in range(1, len(samples)):
            if dist[i] - dist[bounds[-1]] >= CHUNK:
                bounds.append(i)
        if bounds[-1] != len(samples) - 1:
            bounds.append(len(samples) - 1)
        for c in range(len(bounds) - 1):
            i0, i1 = bounds[c], bounds[c + 1]
            meshes = {k: Mesh(16 if k != "asphalt" else 32) for k in ("asphalt", "concrete", "paint", "yellow")}
            # Deck: top, sides, bottom (girder under raised parts).
            strip(meshes["asphalt"], fr, dist, i0, i1, -W / 2, W / 2, 0)
            side_wall(meshes["concrete"], fr, dist, i0, i1, -W / 2, -1.2, 0, -1)
            side_wall(meshes["concrete"], fr, dist, i0, i1, W / 2, -1.2, 0, 1)
            strip(meshes["concrete"], fr, dist, i0, i1, W / 2, -W / 2, -1.2)
            # Box girder under the deck where it's raised.
            raised = [i for i in range(i0, i1) if samples[i][1] - Y0 > 6]
            if raised:
                g0, g1 = raised[0], min(raised[-1] + 1, i1)
                gw = W * 0.32
                side_wall(meshes["concrete"], fr, dist, g0, g1, -gw, -5.5, -1.2, -1)
                side_wall(meshes["concrete"], fr, dist, g0, g1, gw, -5.5, -1.2, 1)
                strip(meshes["concrete"], fr, dist, g0, g1, gw, -gw, -5.5)
            # Lines: edges, centre (double yellow) or lane divider dashes.
            for x in (-W / 2 + 1.5, W / 2 - 1.5):
                strip(meshes["paint"], fr, dist, i0, i1, x - 0.25, x + 0.25, 0.03)
            if path["twoWay"]:
                for x in (-0.45, 0.25):
                    strip(meshes["yellow"], fr, dist, i0, i1, x, x + 0.25, 0.03)
            dash_x = (-W / 4, W / 4) if path["twoWay"] else (0,)
            for i in range(i0, i1):
                if (dist[i] % 36) < 12 and (dist[i + 1] % 36) >= (dist[i] % 36):
                    for x in dash_x:
                        strip(meshes["paint"], fr, dist, i, i + 1, x - 0.2, x + 0.2, 0.03)
            # Barriers (same open rules as the colliders).
            run = None
            for i in range(i0, i1 + 1):
                on = path["openStart"] < dist[i] < total - path["openEnd"] and not in_open_zone(samples[i])
                if on and run is None:
                    run = i
                if (not on or i == i1) and run is not None:
                    end = i if on else i - 1
                    if end > run:
                        for side in (-1, 1):
                            barrier(meshes["concrete"], fr, dist, run, end, side * (W / 2 + 0.75))
                    run = None
            # Piers: hammerhead columns every ~64 studs under raised deck.
            since = 999.0
            for i in range(i0, i1):
                p = samples[i]
                h = p[1] - Y0
                since += dist[i + 1] - dist[i]
                if h > 9 and since >= 64:
                    lat = locate_lateral(p)
                    if -152 < lat < 48 or near_crossing(p):
                        continue
                    since = 0
                    _, r, _ = fr[i]
                    fwd = (r[2], 0, -r[0])
                    col_h = h - 5.5
                    box_at(meshes["concrete"], (p[0], Y0 + col_h / 2, p[2]), r, fwd, (4.5, col_h, 4.5))
                    box_at(meshes["concrete"], (p[0], Y0 + col_h - 1.2, p[2]), r, fwd, (W * 0.5, 2.4, 5.0))
                    box_at(meshes["concrete"], (p[0], Y0 + 0.4, p[2]), r, fwd, (7, 0.8, 7))
            # End wall (dead end of the bridge).
            if path.get("endWall") and c == 0:
                p, r, _ = fr[0]
                fwd = norm(sub(samples[1], samples[0]))
                box_at(meshes["concrete"], add(p, (0, 1.5, 0)), r, (fwd[0], 0, fwd[2]), (W + 3, 4, 2))
            for key, mesh in meshes.items():
                if mesh.empty():
                    mesh.bm.free()
                    continue
                # Roblox world -> Blender, relative to the exit origin.
                for v in mesh.bm.verts:
                    x, y, z = v.co
                    v.co = (-(x - origin[0]), z - origin[2], y - origin[1])
                # Face directions: these are open sweeps, so recalc_face_normals guessed and
                # flipped some top faces down (Roblox draws one side only -> holes in the road,
                # Nafis's test 2026-11-15). Road surfaces and paint: every face points up.
                # Concrete (walls, girders, barriers, piers): made double-sided instead.
                faces = mesh.bm.faces[:]
                if key == "concrete":
                    dup = bmesh.ops.duplicate(mesh.bm, geom=faces + mesh.bm.verts[:] + mesh.bm.edges[:])
                    bmesh.ops.reverse_faces(mesh.bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
                else:
                    for f in faces:
                        f.normal_update()
                        if f.normal.z < 0:
                            f.normal_flip()
                me = bpy.data.meshes.new(f"{path['name']}_{c}_{key}")
                mesh.bm.to_mesh(me)
                mesh.bm.free()
                obj = bpy.data.objects.new(me.name, me)
                bpy.context.scene.collection.objects.link(obj)
                me.materials.append(mats[key])
                objects += 1
    path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    exported = ns["export"]("Nafis", name)
    return {"objects": objects, "tris": sum(exported["triangles"].values()), "over": exported["over_limit"]}


NETWORK = os.path.join(HERE, "data", "network.json")
CITY_CENTRE = (6000.0, 0.5, -15000.0)  # Roblox world: x 6000, along 15000 -> z -15000


def ring_points(rx, ry, steps=120):
    pts = []
    for k in range(steps + 1):
        t = k / steps * math.pi * 2
        x = CITY_CENTRE[0] + ry * math.sin(t)
        a = 15000 + rx * math.cos(t)
        pts.append([x, 0.5, -a])
    return pts


def build_all():
    data = json.load(open(DATA, encoding="utf-8"))
    paths = list(data["paths"])
    if os.path.exists(NETWORK):
        for p in json.load(open(NETWORK, encoding="utf-8"))["paths"]:
            if p.get("ring"):
                p = dict(p, points=ring_points(p["rx"], p["ry"]))
            paths.append(p)
    data["paths"] = paths
    groups = {}
    for p in paths:
        key = p["name"].split("_")[0]
        groups.setdefault(key if key.startswith("Exit") else "Network", []).append(p)
    results = {}
    for group_name, group in sorted(groups.items()):
        bridge = next((p for p in group if p["name"].endswith("_Bridge")), None)
        if bridge:
            mid = bridge["points"][len(bridge["points"]) // 2]
            origin = (round(mid[0]), 0.0, round(mid[2]))
        else:
            origin = (CITY_CENTRE[0], 0.0, CITY_CENTRE[2])
        name = "Interchange" + group_name.replace("Exit", "")
        results[group_name] = build_exit(data, group, origin, name)
        results[group_name]["origin"] = origin
    return results


if __name__ == "__main__":
    print("INTERCHANGES", build_all())
