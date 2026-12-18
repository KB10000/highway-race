# Robux store icons (play-test 2026-12-18: "make an image for each robux item in the game").
# One 512x512 PNG per game pass / developer product in src/Nafis/Shared/Store.luau (plus
# Abdur's Skip Spin pass), rendered from simple original 3D props on a radial-gradient
# backdrop. Roblox shows pass icons cropped to a circle, so each subject sits in the middle
# ~70 % of the frame.
#
# Run (Blender 4.x / 5.x, background):
#   blender --background --factory-startup --python tools/blender/robux_icons.py -- <out_dir> [Key ...]
import math
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = argv[0] if argv else "//robux"
ONLY = set(argv[1:])

GOLD = (1.0, 0.62, 0.08)
CASH = (0.12, 0.6, 0.22)
CASH_LIGHT = (0.62, 0.95, 0.6)
INK = (0.03, 0.03, 0.05)


GLOW_NOTE = []


def glow(scene):
    # Subtle glimmer: a soft bloom on the brightest highlights only (Blender 5 compositor).
    try:
        tree = bpy.data.node_groups.new("Comp", "CompositorNodeTree")
        tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        scene.compositing_node_group = tree
        layers = tree.nodes.new("CompositorNodeRLayers")
        glare = tree.nodes.new("CompositorNodeGlare")
        out = tree.nodes.new("NodeGroupOutput")
        for name, value in (("Type", "Bloom"), ("Threshold", 1.6), ("Strength", 0.22), ("Size", 0.4)):
            if name in glare.inputs:
                try:
                    glare.inputs[name].default_value = value
                except Exception as err:  # noqa: BLE001
                    GLOW_NOTE.append(f"glare {name}: {err}")
        tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        tree.links.new(glare.outputs["Image"], out.inputs[0])
    except Exception as err:  # noqa: BLE001
        GLOW_NOTE.append(f"glow off: {err}")


def studio_world(world):
    # A studio environment for reflections: dark below the horizon, a soft grey band, and a
    # bright softbox overhead. Metals and gloss mirror it, which is what makes them read shiny.
    nodes = world.node_tree.nodes
    links = world.node_tree.links
    bg = nodes["Background"]
    coord = nodes.new("ShaderNodeTexCoord")
    split = nodes.new("ShaderNodeSeparateXYZ")
    ramp = nodes.new("ShaderNodeValToRGB")
    links.new(coord.outputs["Generated"], split.inputs[0])
    links.new(split.outputs["Z"], ramp.inputs["Fac"])
    stops = ramp.color_ramp.elements
    stops[0].position = 0.3
    stops[0].color = (0.32, 0.3, 0.28, 1)
    stops[1].position = 0.9
    stops[1].color = (3.0, 2.95, 2.8, 1)
    mid = stops.new(0.5)
    mid.color = (0.9, 0.88, 0.85, 1)
    dip = stops.new(0.62)
    dip.color = (0.45, 0.45, 0.48, 1)
    links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.75


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "Medium High Contrast"
    except TypeError:
        pass
    eevee = scene.eevee
    for attr, value in (("taa_render_samples", 64), ("use_gtao", True), ("use_bloom", True)):
        if hasattr(eevee, attr):
            setattr(eevee, attr, value)
    glow(scene)
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    studio_world(world)
    return scene


def mat(name, color, metal=0.0, rough=0.4, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    if emit is not None:
        key = "Emission Color" if "Emission Color" in p.inputs else "Emission"
        p.inputs[key].default_value = (*emit, 1)
        p.inputs["Emission Strength"].default_value = strength
    return m


# Every object is tagged with the prop it belongs to. Parts of one prop may touch or overlap
# (a bag and its neck); different props must not (play-test 2026-12-18: the money bag sank
# into the cash). separate() pushes props apart until their boxes are clear.
GROUP = ["main"]
COUNTER = [0]


class group:
    def __init__(self, name=None):
        COUNTER[0] += 1
        self.name = name or f"prop{COUNTER[0]}"

    def __enter__(self):
        self.prev = GROUP[0]
        GROUP[0] = self.name

    def __exit__(self, *exc):
        GROUP[0] = self.prev


def give(obj, material):
    obj["prop"] = GROUP[0]
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return obj


def smooth(obj, bevel=0.0, segments=3):
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "ANGLE"
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def cube(name, loc, size, material, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    return smooth(give(o, material), bevel)


def cyl(name, loc, radius, depth, material, rot=(0, 0, 0), verts=48, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    return smooth(give(o, material), bevel)


def torus(name, loc, major, minor, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(location=loc, rotation=rot, major_radius=major, minor_radius=minor,
                                     major_segments=64, minor_segments=24)
    o = bpy.context.object
    o.name = name
    return smooth(give(o, material))


def sphere(name, loc, radius, material, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=48, ring_count=24)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    return smooth(give(o, material))


def text(body, loc, size, material, rot=(math.radians(90), 0, 0), extrude=0.12, bevel=0.03):
    bpy.ops.object.text_add(location=loc, rotation=rot)
    o = bpy.context.object
    o.data.body = body
    o.data.size = size
    o.data.extrude = extrude
    o.data.bevel_depth = bevel
    o.data.bevel_resolution = 3
    o.data.align_x = "CENTER"
    o.data.align_y = "CENTER"
    o.data.materials.append(material)
    o["prop"] = GROUP[0]
    return o


def backdrop(inner, outer):
    # A big plane behind the subject with a radial gradient (bright centre, deep edge).
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 6, 0), rotation=(math.radians(90), 0, 0))
    plane = bpy.context.object
    m = bpy.data.materials.new("Backdrop")
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    ramp = nodes.new("ShaderNodeValToRGB")
    grad = nodes.new("ShaderNodeTexGradient")
    grad.gradient_type = "SPHERICAL"
    mapping = nodes.new("ShaderNodeMapping")
    coord = nodes.new("ShaderNodeTexCoord")
    mapping.inputs["Scale"].default_value = (0.16, 0.16, 0.16)
    links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], grad.inputs["Vector"])
    links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].color = (*outer, 1)
    ramp.color_ramp.elements[1].color = (*inner, 1)
    ramp.color_ramp.elements[1].position = 0.92
    links.new(ramp.outputs["Color"], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    plane.data.materials.append(m)
    # Sunburst: 12 soft light wedges added over the backdrop (transparent + emission).
    ray = bpy.data.materials.new("Ray")
    ray.use_nodes = True
    rn = ray.node_tree.nodes
    rl = ray.node_tree.links
    rn.clear()
    rout = rn.new("ShaderNodeOutputMaterial")
    add = rn.new("ShaderNodeAddShader")
    clear = rn.new("ShaderNodeBsdfTransparent")
    glow = rn.new("ShaderNodeEmission")
    glow.inputs["Color"].default_value = (1, 1, 1, 1)
    glow.inputs["Strength"].default_value = 0.022
    rl.new(clear.outputs[0], add.inputs[0])
    rl.new(glow.outputs[0], add.inputs[1])
    rl.new(add.outputs[0], rout.inputs["Surface"])
    for attr, value in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        if hasattr(ray, attr):
            try:
                setattr(ray, attr, value)
            except TypeError:
                pass
    for k in range(12):
        a = k * math.pi / 6
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
        r = bpy.context.object
        r.name = f"Ray{k}"
        r.scale = (1.8, 18, 1)
        bpy.ops.object.transform_apply(scale=True)
        # Pinch the inner half to the centre so each ray is a wedge from the middle out.
        for v in r.data.vertices:
            if v.co.y < 0:
                v.co.x = 0
                v.co.y = 0
        r.data.update()
        r.location = (0, 5.9, 0)
        r.rotation_euler = (math.radians(90), a, 0)
        give(r, ray)
        del r["prop"]  # background, not a prop


def rig(distance=6.2, height=0.9, lens=50, frame=None, fill=0.75, glints=2):
    scene = bpy.context.scene
    # Frame the props (or only the groups in `frame`): centre the camera on their box and
    # back off until it fills `fill` of the picture.
    bpy.context.view_layer.update()
    props = [o for o in bpy.data.objects if o.get("prop") is not None and (frame is None or o["prop"] in frame)]
    cx, cz = 0.0, 0.0
    if props:
        lo, hi = world_box(props)
        cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
        half = max(hi[0] - lo[0], hi[2] - lo[2]) / 2 / fill
        distance = max(half / (18 / lens), 2.2 - lo[1], 3.0)
    bpy.ops.object.camera_add(location=(cx, -distance, cz + height))
    cam = bpy.context.object
    cam.data.lens = lens
    direction = (0, distance, -height)
    cam.rotation_euler = (math.atan2(math.hypot(direction[0], direction[1]), -direction[2]), 0, 0)
    scene.camera = cam
    bpy.ops.object.light_add(type="AREA", location=(-3, -4, 4))
    key = bpy.context.object
    key.data.energy = 420
    key.data.size = 4
    key.rotation_euler = (math.radians(50), 0, math.radians(-35))
    bpy.ops.object.light_add(type="AREA", location=(3.5, -2, 2))
    fill = bpy.context.object
    fill.data.energy = 160
    fill.data.size = 3
    fill.rotation_euler = (math.radians(65), 0, math.radians(55))
    bpy.ops.object.light_add(type="AREA", location=(0, 3, 3.5))
    rim = bpy.context.object
    rim.data.energy = 380
    rim.data.size = 3
    rim.rotation_euler = (math.radians(-45), 0, 0)
    # A long thin softbox overhead-front: draws a crisp highlight streak along metal edges.
    bpy.ops.object.light_add(type="AREA", location=(0, -3.5, 5.0))
    strip = bpy.context.object
    strip.data.shape = "RECTANGLE"
    strip.data.size = 7
    strip.data.size_y = 0.5
    strip.data.energy = 260
    strip.rotation_euler = (math.radians(35), 0, 0)
    intersections(LOG)
    if glints:
        lo, hi = world_box(props or [o for o in bpy.data.objects if o.get("prop") is not None])
        place_twinkles(cam, glints, max(hi[0] - lo[0], hi[2] - lo[2]) * 0.06)


# Props -----------------------------------------------------------------------------------


def bill(loc, rot_z=0.0, tilt=0.0):
    green = mat("Bill", CASH, rough=0.55)
    band = mat("Band", (0.95, 0.95, 0.88), rough=0.5)
    with group() if GROUP[0] == "main" else _same():
        b = cube("Bill", loc, (2.4, 1.1, 0.18), green, rot=(tilt, 0, rot_z), bevel=0.03)
        # Paper band round the bill, a hair thicker than it so it reads as wrapped.
        c = cube("Band", loc, (0.42, 1.14, 0.186), band, rot=(tilt, 0, rot_z), bevel=0.01)
    return b, c


class _same:
    def __enter__(self):
        pass

    def __exit__(self, *exc):
        pass


def stack(loc, layers, rot_z=0.0):
    x, y, z = loc
    with group():
        for i in range(layers):
            bill((x, y, z + 0.093 + i * 0.187), rot_z + (0.04 if i % 2 else -0.03))


def coin(loc, radius=0.45, rot=(math.radians(90), 0, 0)):
    # A standing coin: body, raised rim and an embossed $ on its face. Built flat at the
    # origin, then the whole coin is moved and turned as one piece.
    from mathutils import Euler, Matrix

    gold = mat("Coin", GOLD, metal=1, rough=0.14)
    with group():
        parts = [
            cyl("Coin", (0, 0, 0), radius, 0.12, gold, bevel=0.02),
            torus("CoinRim", (0, 0, 0.055), radius * 0.86, 0.025, gold),
            text("$", (0, 0, 0.06), radius * 1.05, mat("CoinMark", (1.0, 0.72, 0.2), metal=1, rough=0.1),
                 rot=(0, 0, 0), extrude=0.02, bevel=0.008),
        ]
        move = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4()
        bpy.context.view_layer.update()
        for o in parts:
            o.matrix_world = move @ o.matrix_world
        return parts[0]


def coin_stack(loc, count, radius=0.36):
    # Flat coins resting on each other, nudged a little so the pile looks hand-stacked.
    gold = mat("Coin", GOLD, metal=1, rough=0.16)
    x, y, z = loc
    with group():
        for i in range(count):
            jx = 0.035 * math.sin(i * 2.3)
            jy = 0.035 * math.cos(i * 1.7)
            cyl("Coin", (x + jx, y + jy, z + 0.06 + i * 0.121), radius, 0.12, gold, bevel=0.015)
        top = z + 0.12 + (count - 1) * 0.121
        jx = 0.035 * math.sin((count - 1) * 2.3)
        jy = 0.035 * math.cos((count - 1) * 1.7)
        torus("CoinRim", (x + jx, y + jy, top - 0.005), radius * 0.86, 0.022, gold)
        text("$", (x + jx, y + jy, top), radius * 1.05, mat("CoinMark", (1.0, 0.72, 0.2), metal=1, rough=0.1),
             rot=(0, 0, 0), extrude=0.015, bevel=0.006)


def gold_bar(loc, material, s=1.0):
    # Trapezoid ingot: the top face is narrower than the base.
    o = cube("Ingot", loc, (0.9 * s, 0.44 * s, 0.3 * s), material, bevel=0.025)
    for v in o.data.vertices:
        if v.co.z > 0:
            v.co.x *= 0.78
            v.co.y *= 0.7
    o.data.update()
    return o


def gold_pyramid(loc, s=1.0):
    # 3 + 2 + 1 ingots, each resting on the two below (one prop).
    material = mat("GoldBar", GOLD, metal=1, rough=0.12)
    x, y, z = loc
    with group():
        for i in range(3):
            gold_bar((x + (i - 1) * 0.92 * s, y, z + 0.15 * s), material, s)
        for i in range(2):
            gold_bar((x + (i - 0.5) * 0.92 * s, y, z + 0.45 * s), material, s)
        gold_bar((x, y, z + 0.75 * s), material, s)


def note(loc, rot, material, length=1.3, width=0.6):
    return cube("Note", loc, (length, width, 0.07), material, rot=rot, bevel=0.012)


def star_mesh(name, size, material):
    # A four-point twinkle with pinched sides (long vertical arms), flat, facing the camera.
    import bmesh

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    centre = bm.verts.new((0, 0, 0))
    ring = []
    for k in range(8):
        a = k * math.pi / 4
        if k % 2 == 0:
            r = size * (1.0 if k in (2, 6) else 0.62)
        else:
            r = size * 0.11
        ring.append(bm.verts.new((math.cos(a) * r, 0, math.sin(a) * r)))
    for k in range(8):
        bm.faces.new((centre, ring[k], ring[(k + 1) % 8]))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def soft_glow(name, radius, color, strength):
    # A round glow that fades to nothing at its edge (emission through a radial alpha ramp).
    m = bpy.data.materials.new(name + "Mat")
    m.use_nodes = True
    n = m.node_tree.nodes
    ln = m.node_tree.links
    n.clear()
    out = n.new("ShaderNodeOutputMaterial")
    mix = n.new("ShaderNodeMixShader")
    clear = n.new("ShaderNodeBsdfTransparent")
    emit = n.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (*color, 1)
    emit.inputs["Strength"].default_value = strength
    grad = n.new("ShaderNodeTexGradient")
    grad.gradient_type = "SPHERICAL"
    coord = n.new("ShaderNodeTexCoord")
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    ln.new(coord.outputs["Object"], grad.inputs["Vector"])
    ln.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    ln.new(ramp.outputs["Color"], mix.inputs["Fac"])
    ln.new(clear.outputs[0], mix.inputs[1])
    ln.new(emit.outputs[0], mix.inputs[2])
    ln.new(mix.outputs[0], out.inputs["Surface"])
    for attr, value in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        if hasattr(m, attr):
            try:
                setattr(m, attr, value)
            except TypeError:
                pass
    bpy.ops.mesh.primitive_circle_add(vertices=48, radius=radius, fill_type="NGON", rotation=(math.radians(90), 0, 0))
    o = bpy.context.object
    o.name = name
    o.data.materials.append(m)
    # The gradient's object coords run 0..1 over one unit, so scale the mesh to that.
    return o


def twinkle(point, toward_cam, size):
    # Glimmer: a small star with a faint halo, just in front of a highlight on a prop.
    star_mat = mat("Twinkle", (1, 1, 1), emit=(1, 0.96, 0.82), strength=9)
    pos = point + toward_cam * 0.06
    star = star_mesh("Twinkle", size, star_mat)
    star.location = pos
    halo = soft_glow("TwinkleHalo", 1.0, (1, 0.95, 0.8), 1.4)
    halo.scale = (size * 0.55, size * 0.55, size * 0.55)
    halo.location = pos + toward_cam * 0.01
    star.rotation_euler = (0, math.radians(8), 0)


def is_shiny(o):
    if o.type not in ("MESH", "FONT") or o.get("prop") is None or not o.data.materials:
        return False
    m = o.data.materials[0]
    p = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
    return p is not None and p.inputs["Metallic"].default_value > 0.5


def place_twinkles(cam, count, size):
    # Look at each shiny prop from the camera and put a star on its top-front edge, where the
    # overhead softbox makes the brightest highlight. One star per prop, the biggest first.
    from mathutils import Vector

    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eye = cam.matrix_world.translation
    best = {}
    for o in bpy.data.objects:
        if not is_shiny(o):
            continue
        ev = o.evaluated_get(depsgraph)
        mesh = ev.to_mesh()
        mw = o.matrix_world
        pts = [mw @ v.co for v in mesh.vertices]
        ev.to_mesh_clear()
        if not pts:
            continue
        area = (max(p.x for p in pts) - min(p.x for p in pts)) * (max(p.z for p in pts) - min(p.z for p in pts))
        top = max(pts, key=lambda p: p.z - 0.35 * p.y + 0.15 * p.x)
        key = o["prop"]
        if key not in best or area > best[key][0]:
            best[key] = (area, top, o)
    picks = sorted(best.values(), key=lambda b: -b[0])[:count]
    for k, (_, top, o) in enumerate(picks):
        ray = (top - eye).normalized()
        hit, where, _n, _i, obj, _m = bpy.context.scene.ray_cast(depsgraph, eye, ray)
        if not hit or obj.get("prop") is None:
            continue
        toward = (eye - where).normalized()
        twinkle(where, toward, size * (1.0 if k == 0 else 0.72))


def intersections(log):
    # Real mesh-against-mesh test between different props (boxes can't see a ring a key
    # passes through). Any hit is written to the log, and the icon must be fixed.
    from mathutils.bvhtree import BVHTree

    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    trees = []
    for o in bpy.data.objects:
        if o.get("prop") is None or o.type not in ("MESH", "FONT"):
            continue
        ev = o.evaluated_get(depsgraph)
        mesh = ev.to_mesh()
        mw = o.matrix_world
        verts = [mw @ v.co for v in mesh.vertices]
        polys = [tuple(p.vertices) for p in mesh.polygons]
        ev.to_mesh_clear()
        if verts and polys:
            trees.append((o["prop"], o.name, BVHTree.FromPolygons(verts, polys), world_box([o])))
    hits = 0
    for i in range(len(trees)):
        for j in range(i + 1, len(trees)):
            a, b = trees[i], trees[j]
            if a[0] == b[0] or not boxes_overlap(a[3], b[3], 0.0):
                continue
            if a[2].overlap(b[2]):
                hits += 1
                log.append(f"INTERSECT {a[0]}:{a[1]} x {b[0]}:{b[1]}")
    log.append(f"mesh check: {hits} intersections")


def world_box(objs):
    lo = [1e9, 1e9, 1e9]
    hi = [-1e9, -1e9, -1e9]
    for o in objs:
        for corner in o.bound_box:
            w = o.matrix_world @ __import__("mathutils").Vector(corner)
            for k in range(3):
                lo[k] = min(lo[k], w[k])
                hi[k] = max(hi[k], w[k])
    return lo, hi


def boxes_overlap(a, b, gap=0.05):
    return all(a[0][k] < b[1][k] + gap and b[0][k] < a[1][k] + gap for k in range(3))


def separate(log):
    # Props in creation order; "main" stays put, each later prop is pushed straight away
    # from the props before it until its box clears all of them with a small gap.
    order = []
    groups = {}
    for o in bpy.data.objects:
        name = o.get("prop")
        if name is None:
            continue
        if name not in groups:
            groups[name] = []
            order.append(name)
        groups[name].append(o)
    if "main" in order:
        order.remove("main")
        order.insert(0, "main")
    behind = [n for n in order if n.startswith("behind")]
    order = [n for n in order if not n.startswith("behind")]
    placed = []
    for name in order:
        objs = groups[name]
        moved = 0
        for _ in range(200):
            bpy.context.view_layer.update()
            box = world_box(objs)
            hits = [p for p in placed if boxes_overlap(box, world_box(groups[p]))]
            if not hits:
                break
            other = world_box(groups[hits[0]])
            centre = [(box[0][k] + box[1][k]) / 2 for k in range(3)]
            ocentre = [(other[0][k] + other[1][k]) / 2 for k in range(3)]
            d = [centre[k] - ocentre[k] for k in range(3)]
            # Slide sideways so props stay on the same "floor"; straight down/up only when a
            # prop sits directly above or below another.
            if abs(d[0]) > 0.25:
                d = [d[0], 0.0, 0.0]
            else:
                d = [0.0, 0.0, d[2]]
            length = math.sqrt(sum(v * v for v in d)) or 1.0
            if length < 1e-6:
                d = [1.0, 0.0, 0.0]
                length = 1.0
            for o in objs:
                o.location.x += d[0] / length * 0.04
                o.location.y += d[1] / length * 0.04
                o.location.z += d[2] / length * 0.04
            moved += 1
        if moved:
            log.append(f"{name}: pushed {moved * 0.04:.2f} clear of overlap")
        placed.append(name)
    # Background props (cash bursting out behind the 2x) only ever move straight back, until
    # every part is behind everything in front.
    for name in behind:
        objs = groups[name]
        bpy.context.view_layer.update()
        front = max(world_box(groups[p])[1][1] for p in placed) if placed else -1e9
        gap = world_box(objs)[0][1] - front
        if gap < 0.05:
            for o in objs:
                o.location.y += 0.05 - gap
            log.append(f"{name}: moved back {0.05 - gap:.2f} behind the front props")


def key(loc, body, glow=None, scale=1.0):
    m = mat("Key", body, metal=1 if glow is None else 0.6, rough=0.2,
            emit=glow, strength=0.9 if glow else 0.0)
    x, y, z = loc
    s = scale
    torus("Bow", (x - 1.05 * s, y, z + 0.0), 0.5 * s, 0.17 * s, m, rot=(math.radians(90), 0, 0))
    cyl("Shaft", (x + 0.35 * s, y, z), 0.13 * s, 1.9 * s, m, rot=(0, math.radians(90), 0))
    cube("Tooth1", (x + 0.9 * s, y, z - 0.28 * s), (0.18 * s, 0.22 * s, 0.4 * s), m)
    cube("Tooth2", (x + 1.2 * s, y, z - 0.22 * s), (0.18 * s, 0.22 * s, 0.3 * s), m)
    sphere("Cap", (x + 1.3 * s, y, z), 0.15 * s, m)
    # Collar where the shaft meets the bow, and a second ring halfway: machined detail.
    torus("Collar", (x - 0.5 * s, y, z), 0.17 * s, 0.06 * s, m, rot=(0, math.radians(90), 0))
    torus("Ridge", (x + 0.25 * s, y, z), 0.15 * s, 0.035 * s, m, rot=(0, math.radians(90), 0))


LOG = []


def tilt_all(angle_z, angle_x=0.0):
    separate(LOG)
    # Rotate every prop (not the backdrop, camera or lights) round the origin.
    bpy.ops.object.empty_add(location=(0, 0, 0))
    pivot = bpy.context.object
    for o in bpy.data.objects:
        if o.type in ("MESH", "FONT") and not o.name.startswith(("Plane", "Ray")):
            if o.location.y > 5:
                continue
            o.parent = pivot
    pivot.rotation_euler = (angle_x, 0, angle_z)


# Icons -----------------------------------------------------------------------------------


def icon_cash_small():
    backdrop((0.45, 1.0, 0.55), (0.02, 0.28, 0.1))
    stack((0, 0, -0.6), 4, 0.15)
    coin_stack((1.85, -0.2, -0.6), 5, 0.34)
    coin((-1.85, -0.7, -0.14), 0.42, rot=(math.radians(80), 0, math.radians(-18)))
    tilt_all(math.radians(-18), math.radians(12))
    rig(fill=0.9)


def icon_cash_medium():
    # A big, heavy money bag: squat body, gathered top, rope tie with a knot and loose ends,
    # a stitched leather patch with a $. Coins stacked on the left, a pile of cash on the right.
    backdrop((0.55, 1.0, 0.45), (0.05, 0.3, 0.06))
    sack = mat("Sack", (0.5, 0.28, 0.1), rough=0.68)
    sack_dark = mat("SackDark", (0.36, 0.2, 0.08), rough=0.6)
    rope = mat("Rope", GOLD, metal=1, rough=0.25)
    floor = -1.67
    sphere("Bag", (0, 0, -0.35), 1.5, sack, scale=(1.05, 0.95, 0.88))
    cyl("Neck", (0, 0, 1.0), 0.5, 0.55, sack)
    sphere("Top", (0, 0, 1.36), 0.62, sack, scale=(1, 1, 0.42))
    for k in range(7):
        a = k * math.tau / 7
        sphere(f"Fold{k}", (math.cos(a) * 0.52, math.sin(a) * 0.52, 1.42), 0.17, sack, scale=(1, 1, 1.3))
    torus("Tie", (0, 0, 0.95), 0.55, 0.1, rope)
    sphere("Knot", (0.36, -0.42, 0.93), 0.16, rope)
    cyl("RopeEndA", (0.47, -0.5, 0.62), 0.055, 0.6, rope, rot=(math.radians(10), math.radians(18), 0))
    cyl("RopeEndB", (0.28, -0.52, 0.64), 0.055, 0.55, rope, rot=(math.radians(10), math.radians(-14), 0))
    cyl("Patch", (0, -1.38, -0.3), 0.66, 0.09, sack_dark, rot=(math.radians(90), 0, 0), bevel=0.02)
    torus("Stitch", (0, -1.43, -0.3), 0.56, 0.022, mat("Thread", (0.95, 0.85, 0.6), rough=0.6),
          rot=(math.radians(90), 0, 0))
    text("$", (0, -1.47, -0.33), 1.0, mat("Dollar", (0.12, 0.62, 0.2), rough=0.3), extrude=0.06)
    coin_stack((-2.45, -0.2, floor), 10)
    coin_stack((-2.0, -1.25, floor), 7)
    coin_stack((-2.95, -1.35, floor), 4)
    # Cash: stacks of different heights packed beside the bag, one laid across the top.
    with group():
        for x, y, n in ((2.2, 0.1, 7), (3.4, 0.1, 5), (2.2, -1.35, 4), (3.4, -1.35, 6)):
            for i in range(n):
                bill((x, y, floor + 0.093 + i * 0.187), math.pi / 2 + (0.03 if i % 2 else -0.02))
        for i in range(2):
            bill((2.8, 0.1, floor + 0.093 + (7 + i) * 0.187), 0.05 * (1 if i else -1))
    tilt_all(math.radians(-10), math.radians(8))
    rig(distance=6.9, lens=48, fill=0.86, height=2.2)


def icon_cash_large():
    # A big, sharp-edged vault with a detailed door, a pyramid of gold bars and plenty of cash.
    backdrop((1.0, 0.86, 0.35), (0.3, 0.16, 0.02))
    steel = mat("Steel", (0.66, 0.7, 0.76), metal=1, rough=0.2)
    plate = mat("Plate", (0.45, 0.48, 0.53), metal=1, rough=0.3)
    dark = mat("SteelDark", (0.2, 0.22, 0.25), metal=1, rough=0.32)
    brass = mat("Brass", GOLD, metal=1, rough=0.14)
    floor = -1.85
    cube("Body", (0, 0.65, 0), (3.4, 1.3, 3.4), dark, bevel=0.035)
    for x in (-1.35, 1.35):
        for z in (0.95,):
            pass
    for x in (-1.35, 1.35):
        cube(f"Foot{x}", (x, 0.65, -1.775), (0.4, 1.0, 0.15), dark, bevel=0.02)
    cube("Face", (0, -0.03, 0), (3.0, 0.06, 3.0), plate, bevel=0.012)
    torus("DoorRing", (0, -0.1, 0.05), 1.24, 0.09, steel, rot=(math.radians(90), 0, 0))
    cyl("Door", (0, -0.18, 0.05), 1.12, 0.24, steel, rot=(math.radians(90), 0, 0), bevel=0.025)
    for k in range(12):
        a = k * math.tau / 12
        sphere(f"Rivet{k}", (math.cos(a) * 0.95, -0.3, 0.05 + math.sin(a) * 0.95), 0.065, brass)
    cyl("Hub", (0, -0.38, 0.05), 0.3, 0.2, brass, rot=(math.radians(90), 0, 0), bevel=0.03)
    for k in range(3):
        a = k * math.pi / 3
        cyl(f"Spoke{k}", (0, -0.42, 0.05), 0.055, 1.5, steel, rot=(0, a, 0))
        for sgn in (-1, 1):
            sphere(f"Knob{k}{sgn}", (math.sin(a) * 0.75 * sgn, -0.42, 0.05 + math.cos(a) * 0.75 * sgn), 0.1, brass)
    for z in (-0.65, 0.75):
        cyl(f"Hinge{z}", (-1.27, -0.12, z), 0.12, 0.42, steel, bevel=0.02)
    cyl("Dial", (1.18, -0.1, 1.18), 0.24, 0.08, steel, rot=(math.radians(90), 0, 0), bevel=0.015)
    cyl("DialKnob", (1.18, -0.17, 1.18), 0.08, 0.06, brass, rot=(math.radians(90), 0, 0))
    for k in range(8):
        a = k * math.tau / 8
        cube(f"Tick{k}", (1.18 + math.cos(a) * 0.19, -0.145, 1.18 + math.sin(a) * 0.19), (0.03, 0.01, 0.06), brass,
             rot=(0, -a + math.pi / 2, 0), bevel=0)
    gold_pyramid((-2.0, -1.5, floor), 1.3)
    with group():
        for x, y, n in ((1.75, -1.3, 6), (2.95, -1.3, 4), (1.75, 0.0, 8), (2.95, 0.0, 7)):
            for i in range(n):
                bill((x, y, floor + 0.093 + i * 0.187), math.pi / 2 + (0.03 if i % 2 else -0.02))
    stack((0.2, -2.6, floor), 3, 0.18)
    coin_stack((-3.3, -0.35, floor), 9)
    coin_stack((-1.0, -2.75, floor), 5)
    tilt_all(math.radians(-16), math.radians(10))
    rig(distance=7.2, lens=44, fill=0.88, height=2.0)


def icon_street_key():
    backdrop((0.75, 0.5, 1.0), (0.14, 0.04, 0.3))
    key((0, 0, 0), GOLD, scale=1.25)
    tilt_all(math.radians(-25), math.radians(-30))
    rig()


def icon_midnight_key():
    backdrop((0.22, 0.14, 0.55), (0.01, 0.0, 0.05))
    # Stars
    star = mat("Star", (1, 1, 1), emit=(1, 1, 1), strength=6)
    import random
    rnd = random.Random(7)
    for _ in range(26):
        del sphere("Star", (rnd.uniform(-3.2, 3.2), 4.5, rnd.uniform(-3.2, 3.2)), rnd.uniform(0.02, 0.06), star)["prop"]
    key((0, 0, 0), (0.85, 0.1, 0.6), glow=(1.0, 0.1, 0.65), scale=1.1)
    tilt_all(math.radians(-25), math.radians(-30))
    rig()


def icon_vip():
    backdrop((1.0, 0.82, 0.3), (0.35, 0.1, 0.0))
    gold = mat("Crown", GOLD, metal=1, rough=0.18)
    cyl("Band", (0, 0, -0.5), 1.25, 0.6, gold, bevel=0.05)
    for k in range(5):
        a = (k - 2) * math.radians(30)
        x = math.sin(a) * 1.15
        y = -math.cos(a) * 1.15
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.38, depth=1.0, location=(x, y, 0.25))
        cone = bpy.context.object
        cone.rotation_euler = (0, 0, a + math.pi / 4)
        smooth(give(cone, gold), 0.03)
        sphere(f"Gem{k}", (x, y, 0.8), 0.16, mat("Pearl", (1, 0.95, 0.9), rough=0.15))
    ruby = mat("Ruby", (0.9, 0.05, 0.2), rough=0.1)
    sphere("Ruby", (0, -1.27, -0.5), 0.2, ruby, scale=(1, 0.5, 1))
    sapphire = mat("Sapphire", (0.1, 0.3, 0.95), rough=0.08)
    for a in (-38, 38):
        r = math.radians(a)
        sphere(f"Jewel{a}", (math.sin(r) * 1.27, -math.cos(r) * 1.27, -0.5), 0.13, sapphire, scale=(1, 0.5, 1))
        bpy.context.object.rotation_euler = (0, 0, r)
    text("VIP", (0, -1.25, -1.4), 0.85, mat("VipText", (1, 1, 1), rough=0.3), extrude=0.15)
    tilt_all(0, math.radians(6))
    rig(height=1.4, fill=0.6)


def icon_double_cash():
    # A sharp gold 2x with a dark outline, and bills bursting out from behind it.
    backdrop((0.55, 1.0, 0.5), (0.0, 0.2, 0.05))
    gold = mat("TwoX", GOLD, metal=1, rough=0.1)
    two = text("2x", (0, -0.6, 0.0), 3.1, gold, extrude=0.32, bevel=0.025)
    edge = text("2x", (0, -0.25, 0.0), 3.1, mat("TwoXInk", INK, rough=0.5), extrude=0.12, bevel=0.0)
    edge.data.offset = 0.09
    two.data.bevel_resolution = 2
    green = mat("Note", CASH, rough=0.45)
    light = mat("NoteLight", (0.2, 0.6, 0.27), rough=0.45)
    with group("behind_burst"):
        for ring, (radius, depth, count, turn) in enumerate(((2.35, 0.9, 10, 0.0), (3.25, 1.5, 12, 0.26))):
            for k in range(count):
                a = turn + k * math.tau / count
                x, z = math.cos(a) * radius, math.sin(a) * radius
                spin = math.radians(25 if k % 2 else -25)
                note((x, depth, z), (spin, -a, 0), green if (k + ring) % 2 else light)
    tilt_all(math.radians(-6), math.radians(4))
    rig(frame={"main"}, fill=0.62)


def icon_skip_spin():
    backdrop((0.35, 0.9, 1.0), (0.02, 0.12, 0.35))
    gold = mat("Rim", GOLD, metal=1, rough=0.14)
    enamel = mat("Enamel", (0.08, 0.42, 0.95), metal=0.2, rough=0.2)
    white = mat("Symbol", (1, 1, 1), rough=0.25, emit=(0.75, 0.95, 1), strength=0.25)
    face = 0.15  # the disc's front face sits at y = -face
    cyl("Disc", (0, 0, 0), 1.7, face * 2, enamel, rot=(math.radians(90), 0, 0), verts=96, bevel=0.03)
    torus("RimOuter", (0, 0, 0), 1.74, 0.15, gold, rot=(math.radians(90), 0, 0))
    torus("RimInner", (0, -face, 0), 1.42, 0.035, gold, rot=(math.radians(90), 0, 0))
    # Two arrows and a bar, raised 0.02 off the face; the whole symbol fits inside radius 1.25.
    depth = 0.12
    y = -face - 0.02 - depth / 2
    for x in (-0.66, 0.14):
        tri = cyl("Arrow", (x, y, 0), 0.6, depth, white, rot=(math.radians(90), math.radians(90), 0), verts=3, bevel=0.03)
        tri.scale = (1, 1, 1)
    cube("Bar", (0.92, y, 0), (0.2, depth, 1.04), white, bevel=0.04)
    tilt_all(math.radians(-14), math.radians(8))
    rig(fill=0.78)

ICONS = {
    "CashSmall": icon_cash_small,
    "CashMedium": icon_cash_medium,
    "CashLarge": icon_cash_large,
    "StreetKey": icon_street_key,
    "MidnightKey": icon_midnight_key,
    "VIP": icon_vip,
    "DoubleCash": icon_double_cash,
    "SkipSpin": icon_skip_spin,
}

for name, build in ICONS.items():
    if ONLY and name not in ONLY:
        continue
    LOG.append(f"[{name}]")
    scene = reset()
    if name == "DoubleCash":
        try:
            scene.view_settings.look = "High Contrast"
        except TypeError:
            pass
    build()
    scene.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)

with open(f"{OUT}/_overlaps.txt", "w") as report:
    report.write("\n".join(LOG + GLOW_NOTE) or "no overlaps")
