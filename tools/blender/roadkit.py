"""HD beltway road kit (Nafis 2026-11-15: "create all highway roads through Blender, even the
beltway; very detailed, clean, sharp, realistic").

Builds, with seamless PBR textures generated here (numpy, tileable by construction):
  textures   art/export/Nafis/textures/{Asphalt,Concrete,Paint}_{Color,Normal,Rough}.png
             (1024 px; asphalt and paint 32 studs per tile = 32 px/stud, concrete 16)
  HwDeck            one carriageway, straight 256: asphalt deck (top z=1), shoulders with milled
                    rumble strips, solid edge lines, dashed lane lines (10 on / 32), cat's-eye
                    reflectors, drain grates, an expansion joint
  HwDeckCurveN      the same bent to the beltway curve for the northbound carriageway
  HwDeckCurveS      ... southbound (it faces the other way, so it turns the other way)
  HwBarrier         Jersey barrier 256 with joints every 12.8, delineators on top
  HwBarrierCurve_<r> the barrier bent to radius r (the four barrier lines on the curves)
  HwMedianCurve     median floor bent for the curves

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, front = -Y, up = +Z, origin = bottom
centre. Curve pieces: CURVE_PIECES per half circle (must match tools/roblox/BuildHighway.luau);
the import maps Blender (x, y, z) to Roblox (-x, z, y) (measured 2026-11-15), so a piece that
turns right in Roblox bends towards -X here (turn = -1). In practice the pieces import mirrored, so
BuildHighway places them turned 180 degrees (checked by raycasting the edges, 2026-11-15).

Run headless:
    blender --background --python tools/blender/roadkit.py
"""

import math
import os

import bmesh
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
TEX_DIR = os.path.join(REPO, "art", "export", "Nafis", "textures")

# Must match Shared/Highway.luau and tools/roblox/BuildHighway.luau.
LANES, LANE_W, SHOULDER = 4, 14, 10
ROAD_W = LANES * LANE_W
FULL_W = ROAD_W + 2 * SHOULDER  # 76
R = 6000
SOUTH_CENTRE = -(FULL_W + 6)  # -82 ... GetSouthboundOffset = -(76 + 6) = -82
CURVE_PIECES = round(math.pi * R / 64)  # 295
DTHETA = math.pi / CURVE_PIECES
TILE = 256
DASH, DASH_GAP = 10, 32
TEX_STUDS = 32

# ---------------------------------------------------------------------------------------
# Textures (numpy, periodic => seamless)
# ---------------------------------------------------------------------------------------
rng = np.random.default_rng(20261115)


def fbm(size, beta, lo=1.0):
    """Periodic 1/f^beta noise in [0, 1] (FFT synthesis tiles perfectly)."""
    f = np.fft.fftfreq(size)[:, None] ** 2 + np.fft.fftfreq(size)[None, :] ** 2
    f = np.sqrt(f) * size
    f[0, 0] = 1
    amp = 1.0 / np.maximum(f, lo) ** beta
    amp[0, 0] = 0
    phase = np.exp(2j * np.pi * rng.random((size, size)))
    n = np.real(np.fft.ifft2(amp * phase))
    n -= n.min()
    return n / max(n.max(), 1e-9)


def blur(a, radius):
    """Periodic box-ish blur via FFT gaussian."""
    size = a.shape[0]
    fx = np.fft.fftfreq(size)[:, None]
    fy = np.fft.fftfreq(size)[None, :]
    g = np.exp(-2 * (np.pi * radius) ** 2 * (fx**2 + fy**2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def cracks(size, count, length):
    """Thin random-walk cracks (wrapping)."""
    m = np.zeros((size, size))
    for _ in range(count):
        x, y = rng.integers(0, size, 2).astype(float)
        a = rng.random() * 2 * np.pi
        for _ in range(length):
            a += rng.normal(0, 0.25)
            x, y = (x + np.cos(a)) % size, (y + np.sin(a)) % size
            m[int(y), int(x)] = 1
            if rng.random() < 0.01:  # branch-ish jitter
                a += rng.normal(0, 1.2)
    return np.clip(blur(m, 0.6) * 3, 0, 1)


def save_image(name, rgb, non_color=False):
    os.makedirs(TEX_DIR, exist_ok=True)
    size = rgb.shape[0]
    img = bpy.data.images.get(name) or bpy.data.images.new(name, size, size, alpha=False)
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((size, size, 1))], -1)
    img.pixels.foreach_set(rgba[::-1].astype(np.float32).ravel())  # Blender rows go bottom-up
    img.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    img.file_format = "PNG"
    img.save()
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def gray(a):
    return np.repeat(a[..., None], 3, -1)


def make_textures(size=1024):
    # Asphalt: dark binder, light aggregate chips, broad tone variation, a few cracks,
    # sealed patches.
    broad = fbm(size, 1.8, 4)
    mid = fbm(size, 1.2, 16)
    white = rng.random((size, size))
    chips = np.clip((blur(white, 0.9) - 0.53) * 9, 0, 1)
    fines = np.clip((blur(rng.random((size, size)), 0.5) - 0.5) * 6, 0, 1)
    crack = cracks(size, 4, 700)
    patch = np.clip((fbm(size, 2.4, 2) - 0.72) * 12, 0, 1)
    tone = 0.068 + broad * 0.03 + mid * 0.015 + chips * 0.11 + fines * 0.04
    tone = tone * (1 - crack * 0.55) * (1 - patch * 0.25)
    color = gray(tone) * np.array([1.0, 0.99, 0.97])
    save_image("Asphalt_Color", color)
    save_image("Asphalt_Rough", gray(np.clip(0.9 - chips * 0.14 - patch * 0.08 + crack * 0.05, 0, 1)), True)
    height = chips * 0.8 + fines * 0.3 + mid * 0.2 - crack * 1.2
    save_image("Asphalt_Normal", normal_from_height(height, 1.1), True)

    # Concrete: light grey, pores, faint formwork streaks down the face, grime.
    c_broad = fbm(size, 1.9, 3)
    pores = np.clip((0.47 - blur(rng.random((size, size)), 0.7)) * 14, 0, 1)
    streak = blur(np.repeat(rng.random((1, size)), size, 0), 1.5)
    grime = np.clip((fbm(size, 2.0, 2) - 0.55) * 3, 0, 1)
    c_tone = 0.56 + c_broad * 0.07 + (streak - 0.5) * 0.05 - pores * 0.12 - grime * 0.1
    save_image("Concrete_Color", gray(c_tone) * np.array([1.0, 0.985, 0.95]))
    save_image("Concrete_Rough", gray(np.clip(0.88 + pores * 0.08, 0, 1)), True)
    save_image("Concrete_Normal", normal_from_height(c_broad * 0.4 - pores * 0.8, 2.0), True)

    # Line paint: thermoplastic white with worn patches showing binder, glass-bead sparkle.
    wear = np.clip((fbm(size, 1.6, 6) - 0.62) * 5, 0, 1)
    beads = np.clip((rng.random((size, size)) - 0.985) * 60, 0, 1)
    p_tone = 0.86 - wear * 0.55 + beads * 0.1
    save_image("Paint_Color", gray(p_tone) * np.array([1.0, 1.0, 0.97]))
    save_image("Paint_Rough", gray(np.clip(0.55 + wear * 0.35 - beads * 0.3, 0, 1)), True)
    save_image("Paint_Normal", normal_from_height(wear * 0.6 + beads * 0.4, 1.5), True)


def pbr_material(name, tex, metallic=0.0, tint=(1, 1, 1)):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    col = nodes.new("ShaderNodeTexImage")
    col.image = bpy.data.images[tex + "_Color"]
    if tint != (1, 1, 1):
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
    rough.image = bpy.data.images[tex + "_Rough"]
    rough.image.colorspace_settings.name = "Non-Color"
    links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
    nrm = nodes.new("ShaderNodeTexImage")
    nrm.image = bpy.data.images[tex + "_Normal"]
    nrm.image.colorspace_settings.name = "Non-Color"
    nmap = nodes.new("ShaderNodeNormalMap")
    links.new(nrm.outputs["Color"], nmap.inputs["Color"])
    links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metallic
    mat.diffuse_color = (*[0.5 * t for t in tint], 1)
    return mat


def flat_material(name, rgb, metallic=0.0, rough=0.5, emission=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


# ---------------------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------------------
def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def grid_strip(bm, x0, x1, y0, y1, z, nx, ny):
    """Flat quad grid on z (top surface), subdivided so it can bend."""
    verts = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            y = y0 + (y1 - y0) * j / ny
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))


def box(bm, size, center, ny=1):
    """Axis-aligned box, its length (Y) split into ny segments so it bends smoothly."""
    sx, sy, sz = size
    cx, cy, cz = center
    xs, zs = (cx - sx / 2, cx + sx / 2), (cz - sz / 2, cz + sz / 2)
    rings = []
    for j in range(ny + 1):
        y = cy - sy / 2 + sy * j / ny
        rings.append([bm.verts.new((x, y, z)) for x, z in ((xs[0], zs[0]), (xs[1], zs[0]), (xs[1], zs[1]), (xs[0], zs[1]))])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for j in range(ny):
        a, b = rings[j], rings[j + 1]
        for k in range(4):
            m = (k + 1) % 4
            bm.faces.new((a[k], a[m], b[m], b[k]))


def prism(bm, profile, y0, y1, ny):
    """Extrude a closed (x, z) profile along Y in ny segments."""
    rings = []
    for j in range(ny + 1):
        y = y0 + (y1 - y0) * j / ny
        rings.append([bm.verts.new((x, y, z)) for x, z in profile])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    n = len(profile)
    for j in range(ny):
        a, b = rings[j], rings[j + 1]
        for k in range(n):
            m = (k + 1) % n
            bm.faces.new((a[k], a[m], b[m], b[k]))


def world_uv(bm, studs=TEX_STUDS):
    """Box-projected UVs in world scale (before bending, so textures follow the road)."""
    uv = bm.loops.layers.uv.verify()
    bm.normal_update()
    for face in bm.faces:
        n = face.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in face.loops:
            co = loop.vert.co
            if ax == 2:
                u, v = co.x, co.y
            elif ax == 0:
                u, v = co.y, co.z
            else:
                u, v = co.x, co.z
            loop[uv].uv = (u / studs, v / studs)


def bend(bm, radius_centre, turn):
    """Bend geometry built along Y (front = -Y) round a circle. radius_centre = radius of the
    local x=0 line; turn = +1 bends towards +X, -1 towards -X."""
    for v in bm.verts:
        x, y, z = v.co
        s = -y
        theta = s / radius_centre
        if turn > 0:
            rho = radius_centre - x
            v.co = (radius_centre - rho * math.cos(theta), -rho * math.sin(theta), z)
        else:
            rho = radius_centre + x
            v.co = (-radius_centre + rho * math.cos(theta), -rho * math.sin(theta), z)


def link(name, bm, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = False
    return obj


# ---------------------------------------------------------------------------------------
# Pieces
# ---------------------------------------------------------------------------------------
def deck(length, ny, curve=None):
    """One carriageway. curve = (radius of its centre line, turn) or None."""
    mats = {
        "asphalt": pbr_material("HwAsphalt", "Asphalt"),
        "paint": pbr_material("HwPaint", "Paint"),
        "rumble": pbr_material("HwRumble", "Asphalt", tint=(0.7, 0.7, 0.72)),
        "steel": flat_material("HwJointSteel", (0.32, 0.33, 0.35), metallic=0.9, rough=0.45),
        "grate": flat_material("HwGrate", (0.08, 0.08, 0.085), metallic=0.7, rough=0.6),
        "eye": flat_material("HwCatsEye", (1.0, 0.95, 0.85), rough=0.2, emission=0.6),
    }
    half = length / 2
    parts = {k: bmesh.new() for k in mats}

    # Deck slab: top grid (bendable) + sides + bottom, top at z = 1.
    a = parts["asphalt"]
    xs = [-FULL_W / 2, -ROAD_W / 2, -LANE_W, 0, LANE_W, ROAD_W / 2, FULL_W / 2]
    for i in range(len(xs) - 1):
        grid_strip(a, xs[i], xs[i + 1], -half, half, 1.0, 1, ny)
    box(a, (FULL_W, length, 0.9), (0, 0, 0.5), ny)  # body under the top skin

    # Milled rumble strips in both shoulders: short dark grooves every 3 studs.
    rb = parts["rumble"]
    for side in (-1, 1):
        x = side * (ROAD_W / 2 + 3.2)
        y = -half + 1.5
        while y < half - 1:
            box(rb, (2.6, 0.9, 0.04), (x, y, 1.005))
            y += 3

    # Lines: solid edges, dashed lane dividers (pattern continues across tiles).
    p = parts["paint"]
    for side in (-1, 1):
        box(p, (0.6, length, 0.05), (side * (ROAD_W / 2 - 0.5), 0, 1.012), ny)
    for k in range(1, LANES):
        x = -ROAD_W / 2 + k * LANE_W
        y = -half + DASH_GAP / 2
        while y < half:
            dash = min(DASH, half - (y - DASH / 2)) if y + DASH / 2 > half else DASH
            box(p, (0.5, dash, 0.05), (x, y, 1.012), 2)
            # Cat's eye in the gap after each dash.
            box(parts["eye"], (0.45, 0.45, 0.16), (x, y + DASH / 2 + (DASH_GAP - DASH) / 2, 1.06))
            y += DASH_GAP

    # Drain grates in the outer shoulder and an expansion joint at the tile end.
    g = parts["grate"]
    y = -half + 64
    while y < half:
        box(g, (2.2, 1.2, 0.04), (FULL_W / 2 - 2.0, y, 1.005))
        y += 128
    box(parts["steel"], (FULL_W - 0.4, 0.35, 0.04), (0, half - 0.6, 1.005), 1)

    objs = []
    for key, bm in parts.items():
        if not bm.verts:
            bm.free()
            continue
        world_uv(bm, 16 if key == "paint" else TEX_STUDS)
        if curve:
            bend(bm, curve[0], curve[1])
        objs.append(link(key.capitalize(), bm, mats[key]))
    return objs


JERSEY = [(-1.0, 0.0), (1.0, 0.0), (1.0, 0.25), (0.55, 0.9), (0.28, 3.15), (0.2, 3.25), (-0.2, 3.25), (-0.28, 3.15), (-0.55, 0.9), (-1.0, 0.25)]


def barrier(length, ny, curve=None):
    concrete = pbr_material("HwConcrete", "Concrete")
    joint = flat_material("HwBarrierJoint", (0.18, 0.18, 0.18), rough=0.9)
    reflector = flat_material("HwDelineator", (1.0, 0.75, 0.1), rough=0.3, emission=0.8)
    half = length / 2
    body = bmesh.new()
    prism(body, JERSEY, -half, half, ny)
    joints = bmesh.new()
    y = -half + 6.4
    while y < half:
        for side in (-1, 1):
            box(joints, (0.06, 0.12, 2.9), (side * 0.62, y, 1.5))  # sealant line on both faces
        y += 12.8
    refl = bmesh.new()
    y = -half + 16
    while y < half:
        box(refl, (0.3, 0.8, 0.5), (0, y, 3.45))
        y += 32
    out = []
    for name, bm, mat, studs in (("Barrier", body, concrete, 16), ("Joints", joints, joint, 16), ("Delineators", refl, reflector, 16)):
        world_uv(bm, studs)
        if curve:
            bend(bm, curve[0], curve[1])
        out.append(link(name, bm, mat))
    return out


def median(length, ny, width, curve=None):
    concrete = pbr_material("HwMedian", "Concrete", tint=(0.92, 0.92, 0.9))
    bm = bmesh.new()
    grid_strip(bm, -width / 2, width / 2, -length / 2, length / 2, 1.0, 2, ny)
    box(bm, (width, length, 0.9), (0, 0, 0.5), ny)
    world_uv(bm, 16)
    if curve:
        bend(bm, curve[0], curve[1])
    return [link("Median", bm, concrete)]


def export(name):
    path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    return ns["export"]("Nafis", name)


def build_all():
    clear_scene()
    make_textures()
    results = {}
    curve_len_n = R * DTHETA  # northbound centre line: lateral 0, radius R
    south_rc = R - SOUTH_CENTRE  # southbound centre line radius (outer)
    jobs = [
        ("HwDeck", lambda: deck(TILE, 32)),
        ("HwDeckCurveN", lambda: deck(curve_len_n, 8, (R, -1))),
        # Southbound pieces face south: in their own frame the loop turns the other way.
        ("HwDeckCurveS", lambda: deck(south_rc * DTHETA, 8, (south_rc, 1))),
        ("HwBarrier", lambda: barrier(TILE, 32)),
        ("HwMedianCurve", lambda: median((R - (SOUTH_CENTRE / 2)) * DTHETA, 8, -(SOUTH_CENTRE + FULL_W), (R - SOUTH_CENTRE / 2, -1))),
    ]
    for lateral in (-39, 39, SOUTH_CENTRE - 39, SOUTH_CENTRE + 39):
        rc = R - lateral
        jobs.append((f"HwBarrierCurve_{int(rc)}", lambda rc=rc: barrier(rc * DTHETA, 8, (rc, -1))))
    for name, job in jobs:
        clear_scene()
        job()
        exported = export(name)
        results[name] = {"tris": sum(exported["triangles"].values()), "over": exported["over_limit"]}
    results["curve_pieces"] = CURVE_PIECES
    return results


if __name__ == "__main__":
    print("ROADKIT", build_all())
