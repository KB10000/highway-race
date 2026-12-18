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
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.55, 0.6, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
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
    glow.inputs["Strength"].default_value = 0.045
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


def rig(distance=6.2, height=0.9, lens=50):
    scene = bpy.context.scene
    # Frame every prop: centre the camera on their box and back off until it fills ~75 %.
    bpy.context.view_layer.update()
    props = [o for o in bpy.data.objects if o.get("prop") is not None]
    cx, cz = 0.0, 0.0
    if props:
        lo, hi = world_box(props)
        cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
        half = max(hi[0] - lo[0], hi[2] - lo[2]) / 2 / 0.75
        distance = max(half / (18 / lens), 3.0) + max(0.0, -lo[1])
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
            bill((x, y, z + i * 0.2), rot_z + (0.04 if i % 2 else -0.03))


def coin(loc, radius=0.45, rot=(math.radians(90), 0, 0)):
    gold = mat("Coin", GOLD, metal=1, rough=0.22)
    with group():
        return cyl("Coin", loc, radius, 0.12, gold, rot=rot, bevel=0.02)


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
    coin((1.25, -0.6, -0.25), 0.42, rot=(math.radians(80), math.radians(20), 0))
    tilt_all(math.radians(-18), math.radians(12))
    rig()


def icon_cash_medium():
    backdrop((0.55, 1.0, 0.45), (0.05, 0.3, 0.06))
    sack = mat("Sack", (0.7, 0.47, 0.25), rough=0.8)
    sphere("Bag", (0, 0, -0.45), 1.25, sack, scale=(1, 0.95, 0.95))
    cyl("Neck", (0, 0, 0.75), 0.42, 0.5, sack)
    torus("Tie", (0, 0, 0.62), 0.46, 0.09, mat("Rope", GOLD, metal=1, rough=0.3))
    sphere("Top", (0, 0, 1.08), 0.55, sack, scale=(1, 1, 0.45))
    text("$", (0, -1.2, -0.45), 1.5, mat("Dollar", (0.1, 0.55, 0.18), rough=0.4), extrude=0.08)
    stack((2.05, -0.4, -1.55), 2, 1.45)
    coin((-1.65, -0.7, -1.58), 0.38, rot=(0, 0, 0))
    coin((-1.62, -0.75, -1.14), 0.36, rot=(math.radians(80), 0, math.radians(25)))
    tilt_all(math.radians(-10), math.radians(8))
    rig(distance=6.9, lens=48)


def icon_cash_large():
    backdrop((1.0, 0.86, 0.35), (0.3, 0.16, 0.02))
    steel = mat("Steel", (0.62, 0.66, 0.72), metal=1, rough=0.28)
    dark = mat("SteelDark", (0.25, 0.27, 0.3), metal=1, rough=0.35)
    cube("Body", (0, 0.5, 0), (2.9, 1.0, 2.9), dark, bevel=0.12)
    cyl("Door", (0, -0.05, 0), 1.2, 0.3, steel, rot=(math.radians(90), 0, 0), bevel=0.04)
    cyl("Hub", (0, -0.28, 0), 0.32, 0.25, mat("HubGold", GOLD, metal=1, rough=0.2),
        rot=(math.radians(90), 0, 0), bevel=0.03)
    for k in range(4):
        a = k * math.pi / 4
        cyl(f"Spoke{k}", (0, -0.3, 0), 0.07, 1.6, steel, rot=(0, a, 0))
    for k in range(3):
        cube(f"Bar{k}", (-0.95 + k * 0.95, -1.0, -1.45), (0.85, 0.45, 0.32),
             mat("GoldBar", GOLD, metal=1, rough=0.18), bevel=0.05)
    stack((1.4, -1.2, -1.2), 2, 0.4)
    tilt_all(math.radians(-16), math.radians(10))
    rig(distance=7.2, lens=44)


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
    text("VIP", (0, -1.25, -1.4), 0.85, mat("VipText", (1, 1, 1), rough=0.3), extrude=0.15)
    tilt_all(0, math.radians(6))
    rig(height=1.4)


def icon_double_cash():
    backdrop((0.5, 1.0, 0.5), (0.02, 0.25, 0.08))
    stack((0, -0.6, -1.95), 3, 0.12)
    text("2x", (0, -0.6, 0.15), 2.4, mat("TwoX", GOLD, metal=1, rough=0.2), extrude=0.3, bevel=0.06)
    tilt_all(math.radians(-8), math.radians(4))
    rig()


def icon_skip_spin():
    backdrop((0.35, 0.9, 1.0), (0.02, 0.12, 0.35))
    m = mat("Arrow", (1, 1, 1), rough=0.3, emit=(0.6, 0.95, 1), strength=0.4)
    for k, x in enumerate((-0.85, 0.35)):
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.95, depth=0.45, location=(x, 0, 0.1))
        tri = bpy.context.object
        tri.rotation_euler = (math.radians(90), math.radians(210), 0)
        smooth(give(tri, m), 0.06)
    cube("Bar", (1.25, 0, 0.1), (0.28, 0.45, 1.7), m, bevel=0.06)
    # A little prize wheel behind the arrows.
    ring = mat("Ring", GOLD, metal=1, rough=0.25)
    torus("Wheel", (0.1, 1.3, 0.1), 1.85, 0.1, ring, rot=(math.radians(90), 0, 0))
    tilt_all(math.radians(-12), math.radians(6))
    rig()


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
    build()
    scene.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)

with open(f"{OUT}/_overlaps.txt", "w") as report:
    report.write("\n".join(LOG) or "no overlaps")
