"""Manhattan-style city kit for Highway Race (Blender 5.x). See docs/city-plan.md.

Front = -Y (the street side for buildings, travel direction for roads), 1 unit = 1 stud,
origin at the bottom centre. Pieces with parts Roblox scripts drive are separate objects
with fixed names (RedLamp/YellowLamp/GreenLamp, Lamp, Screen*, Sign*, ShieldFace).

Buildings
  Brownstone       24 x 44 x 40   stoop, cornice, framed sash windows
  Tenement         60 x 60 x 96   brick walk-up: shopfronts + awnings, fire escape, water tank
  ArtDecoTower     70 x 70 x 330  stepped setbacks, stone piers, crown + spire
  GlassTower       64 x 64 x 260  curtain wall (mullions + floor bands), lobby canopy
  BillboardTower   60 x 60 x 150  plaza building wrapped in big screens (ScreenFront/Left/Right)
Streets (2 lanes each way, 12 per lane, 16 sidewalks: 80 wide in total)
  StreetSegment    80 x 90 straight block of street, double yellow, lane dashes, kerbs, manhole
  Intersection     80 x 80 crossing with zebra crosswalks on all four sides
  RampTile         24 x 64 single-lane ramp slab with edge lines + low walls
Street props
  TrafficLight     corner pole + mast arm over the road, signal head with three lamps
  StreetLamp       cast-iron style lamp post with arm and Lamp head
  Hydrant, SubwayEntrance (stair railing + globe lamps), Newsstand
Highway signs
  ExitSign         overhead truss across a 76 carriageway with SignLeft, SignRight, ExitTab
  RouteShield      interstate-style shield (ShieldFace takes the number via SurfaceGui)
Bridge
  BridgeTower      suspension tower spanning both carriageways (~170 wide), 190 tall
  BridgeDeck       256-long deck section: girders, railings, suspender cables, main cable

Run from Blender MCP:
    path = r"<repo>/tools/blender/city.py"
    ns = {"__name__": "city", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["build_and_export_all"]()
"""

import math
import os
import random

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

LANE = 12
ROAD = 4 * LANE  # 48
WALK = 16
STREET = ROAD + 2 * WALK  # 80


# ---------------------------------------------------------------- helpers


def cyl(bm, radius, height, base, segments=12, top=None):
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius if top is None else top, depth=height
    )
    bmesh.ops.translate(bm, verts=res["verts"], vec=(base[0], base[1], base[2] + height / 2))


def sphere(bm, radius, centre, subdivisions=1):
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    bmesh.ops.translate(bm, verts=res["verts"], vec=centre)


def prism(bm, profile_xz, y0, y1):
    v0 = [bm.verts.new((x, y0, z)) for x, z in profile_xz]
    v1 = [bm.verts.new((x, y1, z)) for x, z in profile_xz]
    bm.faces.new(list(reversed(v0)))
    bm.faces.new(v1)
    n = len(profile_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((v0[i], v0[j], v1[j], v1[i]))


def face_windows(glass, frames, width, depth, z0, z1, floor_h, spacing, win_w, win_h, sides="NSEW", sill=True):
    """Window grid on the four walls of a width x depth block between z0 and z1."""
    floors = int((z1 - z0) // floor_h)
    for side in sides:
        along = width if side in "NS" else depth
        cols = max(1, int(along // spacing))
        margin = (along - cols * spacing) / 2 + spacing / 2
        for f in range(floors):
            zc = z0 + f * floor_h + floor_h * 0.55
            for c in range(cols):
                u = -along / 2 + margin + c * spacing
                if side == "S":  # front, -Y
                    pos, size = (u, -depth / 2 - 0.1, zc), (win_w, 0.4, win_h)
                    sill_pos, sill_size = (u, -depth / 2 - 0.35, zc - win_h / 2 - 0.15), (win_w + 0.6, 0.7, 0.3)
                elif side == "N":
                    pos, size = (u, depth / 2 + 0.1, zc), (win_w, 0.4, win_h)
                    sill_pos, sill_size = (u, depth / 2 + 0.35, zc - win_h / 2 - 0.15), (win_w + 0.6, 0.7, 0.3)
                elif side == "E":
                    pos, size = (width / 2 + 0.1, u, zc), (0.4, win_w, win_h)
                    sill_pos, sill_size = (width / 2 + 0.35, u, zc - win_h / 2 - 0.15), (0.7, win_w + 0.6, 0.3)
                else:
                    pos, size = (-width / 2 - 0.1, u, zc), (0.4, win_w, win_h)
                    sill_pos, sill_size = (-width / 2 - 0.35, u, zc - win_h / 2 - 0.15), (0.7, win_w + 0.6, 0.3)
                add_box(glass, size, pos)
                if sill and frames is not None:
                    add_box(frames, sill_size, sill_pos)


# ---------------------------------------------------------------- buildings


def build_brownstone():
    clear_scene()
    stone = material("Brownstone", (0.33, 0.2, 0.14), rough=0.9)
    trim = material("Trim", (0.72, 0.68, 0.6), rough=0.7)
    glass = material("Windows", (0.08, 0.1, 0.12), metallic=0.3, rough=0.15)
    iron = material("Iron", (0.05, 0.05, 0.05), metallic=0.7, rough=0.5)
    door_mat = material("Door", (0.18, 0.08, 0.04), rough=0.6)
    w, d, h = 24, 44, 40

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    link_mesh("Body", body, stone)

    t = bmesh.new()
    add_box(t, (w + 1.6, d + 1.6, 1.6), (0, 0, h + 0.8))  # cornice
    add_box(t, (w + 0.8, d + 0.8, 0.6), (0, 0, h - 1.2))  # dentil band
    add_box(t, (w + 0.4, d + 0.4, 1.0), (0, 0, 9.5))  # string course above the parlour floor
    win = bmesh.new()
    face_windows(win, t, w, d, 10, h - 2, 9, 7, 3.2, 6, sides="SN")
    face_windows(win, t, w, d, 2, 9, 9, 7, 3.2, 4.5, sides="N")
    # Lintels over front windows
    for f in range(3):
        zc = 10 + f * 9 + 9 * 0.55
        for c in range(3):
            add_box(t, (4.2, 0.6, 0.7), (-7 + c * 7, -d / 2 - 0.3, zc + 3.4))
    link_mesh("Trim", t, trim)
    link_mesh("Windows", win, glass)

    stoop = bmesh.new()
    for i in range(8):  # steps up to the parlour door
        add_box(stoop, (6, 1.2, 0.9 * (i + 1)), (5, -d / 2 - 9.6 + i * 1.2, 0.45 * (i + 1)))
    add_box(stoop, (6, 3, 7.2), (5, -d / 2 - 1.5, 3.6))  # landing
    link_mesh("Stoop", stoop, stone)

    rail = bmesh.new()
    for x in (2, 8):
        for i in range(9):
            add_box(rail, (0.15, 0.15, 3), (x, -d / 2 - 10 + i * 1.2, 1.5 + i * 0.85))
        add_box(rail, (0.25, 11, 0.25), (x, -d / 2 - 4.8, 6.6), rot=_tilt_x(math.atan2(7, 11)))
    add_box(rail, (w - 1, 0.2, 3), (0, -d / 2 - 12, 1.5))  # area railing along the pavement
    link_mesh("Railings", rail, iron)

    door = bmesh.new()
    add_box(door, (3.6, 0.5, 7), (5, -d / 2 - 0.1, 10.7))
    link_mesh("Door", door, door_mat)
    return stats()


def _tilt_x(angle):
    from mathutils import Matrix

    return Matrix.Rotation(angle, 3, "X")


def build_tenement():
    clear_scene()
    rng = random.Random(7)
    brick = material("Brick", (0.42, 0.17, 0.12), rough=0.95)
    trim = material("Trim", (0.7, 0.66, 0.58), rough=0.7)
    glass = material("Windows", (0.07, 0.09, 0.11), metallic=0.3, rough=0.15)
    shop = material("Shopfront", (0.85, 0.75, 0.55), rough=0.2, emission=0.6)
    awning_mats = [
        material("AwningRed", (0.55, 0.06, 0.05), rough=0.8),
        material("AwningGreen", (0.05, 0.3, 0.12), rough=0.8),
    ]
    iron = material("Iron", (0.06, 0.06, 0.06), metallic=0.7, rough=0.5)
    wood = material("TankWood", (0.32, 0.22, 0.14), rough=0.9)
    metal = material("AC", (0.6, 0.6, 0.6), metallic=0.5, rough=0.5)
    w, d, h = 60, 60, 96

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    link_mesh("Body", body, brick)

    t = bmesh.new()
    add_box(t, (w + 2, d + 2, 2), (0, 0, h + 1))  # cornice
    add_box(t, (w + 0.6, d + 0.6, 1.4), (0, 0, 12.7))  # storefront cornice
    for x in (-w / 2, w / 2):  # stone quoins
        for y in (-d / 2, d / 2):
            for z in range(14, h, 6):
                add_box(t, (1.6, 1.6, 3), (x, y, z))
    win = bmesh.new()
    face_windows(win, t, w, d, 14, h - 2, 8, 6, 3.2, 5)
    link_mesh("Trim", t, trim)
    link_mesh("Windows", win, glass)

    front = bmesh.new()  # ground-floor shop windows, front and right side
    for i in range(4):
        add_box(front, (11, 0.4, 8), (-22.5 + i * 15, -d / 2 - 0.2, 5.5))
        add_box(front, (0.4, 11, 8), (w / 2 + 0.2, -22.5 + i * 15, 5.5))
    link_mesh("Shopfront", front, shop)

    for i in range(4):
        aw = bmesh.new()
        add_box(aw, (12, 4, 0.4), (-22.5 + i * 15, -d / 2 - 2, 11), rot=_tilt_x(-0.35))
        link_mesh(f"Awning{i + 1}", aw, awning_mats[rng.randrange(2)])

    fire = bmesh.new()  # fire escape on the front, every floor
    for z in range(22, h - 2, 8):
        add_box(fire, (24, 4, 0.3), (0, -d / 2 - 2.2, z))  # platform
        add_box(fire, (24, 0.15, 3), (0, -d / 2 - 4.1, z + 1.6))  # front rail
        add_box(fire, (0.15, 4, 3), (-12, -d / 2 - 2.2, z + 1.6))
        add_box(fire, (0.15, 4, 3), (12, -d / 2 - 2.2, z + 1.6))
        add_box(fire, (2.2, 9.5, 0.3), (8, -d / 2 - 2.2, z - 4), rot=_tilt_x(0.0))  # ladder flight
    link_mesh("FireEscape", fire, iron)

    tank = bmesh.new()  # rooftop water tank on legs
    for x in (-3.5, 3.5):
        for y in (-3.5, 3.5):
            add_box(tank, (0.6, 0.6, 6), (12 + x, 10 + y, h + 3))
    link_mesh("TankLegs", tank, iron)
    barrel = bmesh.new()
    cyl(barrel, 5, 9, (12, 10, h + 6), segments=16)
    cyl(barrel, 5.3, 3, (12, 10, h + 15), segments=16, top=0.3)
    link_mesh("WaterTank", barrel, wood)

    ac = bmesh.new()
    for _ in range(10):
        f = rng.randrange(3, 11)
        c = rng.randrange(-4, 5)
        add_box(ac, (2.4, 1.6, 1.6), (c * 6, -d / 2 - 0.9, 14 + f * 8 + 0.6))
    for _ in range(4):
        add_box(ac, (6, 6, 3), (rng.uniform(-20, 0), rng.uniform(-20, 20), h + 1.5))
    link_mesh("AC", ac, metal)
    return stats()


def build_art_deco():
    clear_scene()
    stone = material("Limestone", (0.78, 0.74, 0.66), rough=0.75)
    dark = material("Windows", (0.08, 0.1, 0.13), metallic=0.4, rough=0.15)
    steel = material("Steel", (0.75, 0.76, 0.78), metallic=0.9, rough=0.25)
    tiers = [(70, 0, 120), (56, 120, 210), (42, 210, 270), (28, 270, 310)]

    body = bmesh.new()
    strips = bmesh.new()
    for size, z0, z1 in tiers:
        add_box(body, (size, size, z1 - z0), (0, 0, (z0 + z1) / 2))
        add_box(body, (size + 2, size + 2, 2), (0, 0, z1 - 1))  # setback ledge
        cols = int(size // 7)
        for c in range(cols):
            u = -size / 2 + 3.5 + c * 7
            for side in range(4):
                if side == 0:
                    pos, sz = (u, -size / 2 - 0.15, (z0 + z1) / 2 + 1), (3.2, 0.4, z1 - z0 - 8)
                elif side == 1:
                    pos, sz = (u, size / 2 + 0.15, (z0 + z1) / 2 + 1), (3.2, 0.4, z1 - z0 - 8)
                elif side == 2:
                    pos, sz = (size / 2 + 0.15, u, (z0 + z1) / 2 + 1), (0.4, 3.2, z1 - z0 - 8)
                else:
                    pos, sz = (-size / 2 - 0.15, u, (z0 + z1) / 2 + 1), (0.4, 3.2, z1 - z0 - 8)
                add_box(strips, sz, pos)
        # spandrel bands across the strips every 4 studs (floors)
        for z in range(z0 + 6, z1 - 4, 4):
            add_box(body, (size + 0.5, size * 0.98, 0.6), (0, 0, z))
            add_box(body, (size * 0.98, size + 0.5, 0.6), (0, 0, z))
    link_mesh("Body", body, stone)
    link_mesh("Windows", strips, dark)

    crown = bmesh.new()
    for i in range(6):  # stacked crown arches, shrinking
        s = 26 - i * 4
        add_box(crown, (s, s, 3), (0, 0, 311.5 + i * 3))
    cyl(crown, 1.4, 30, (0, 0, 329), segments=8, top=0.1)  # spire
    link_mesh("Crown", crown, steel)

    lobby = bmesh.new()
    add_box(lobby, (24, 1.2, 18), (0, -35.6, 9))
    link_mesh("Entrance", lobby, steel)
    return stats()


def build_glass_tower():
    clear_scene()
    glass = material("CurtainWall", (0.14, 0.22, 0.3), metallic=0.7, rough=0.08)
    mullion = material("Mullions", (0.55, 0.57, 0.6), metallic=0.8, rough=0.3)
    concrete = material("Podium", (0.6, 0.6, 0.6), rough=0.8)
    w, h = 64, 260

    body = bmesh.new()
    add_box(body, (w, w, h), (0, 0, h / 2))
    link_mesh("Glass", body, glass)

    m = bmesh.new()
    for i in range(int(w // 4) + 1):
        u = -w / 2 + i * 4
        add_box(m, (0.35, w + 0.5, h - 20), (u, 0, h / 2 + 10))  # vertical mullions N/S
        add_box(m, (w + 0.5, 0.35, h - 20), (0, u, h / 2 + 10))  # vertical mullions E/W
    for z in range(24, h, 8):
        add_box(m, (w + 0.6, w + 0.6, 0.5), (0, 0, z))  # floor bands
    add_box(m, (w + 1, w + 1, 3), (0, 0, h + 1.5))  # roof edge
    link_mesh("Mullions", m, mullion)

    base = bmesh.new()
    add_box(base, (w + 4, w + 4, 20), (0, 0, 10))  # podium
    add_box(base, (30, 10, 0.8), (0, -w / 2 - 6, 14))  # lobby canopy
    add_box(base, (24, 18, 10), (6, 4, h + 5))  # rooftop plant
    link_mesh("Podium", base, concrete)
    return stats()


def build_billboard_tower():
    clear_scene()
    body_mat = material("Facade", (0.2, 0.2, 0.22), rough=0.6)
    glass = material("Windows", (0.08, 0.1, 0.12), metallic=0.4, rough=0.15)
    frame = material("ScreenFrame", (0.05, 0.05, 0.05), metallic=0.6, rough=0.4)
    screen = material("Screen", (0.9, 0.9, 0.95), rough=0.2, emission=1.5)
    w, d, h = 60, 60, 150

    body = bmesh.new()
    add_box(body, (w, d, h), (0, 0, h / 2))
    link_mesh("Body", body, body_mat)
    win = bmesh.new()
    face_windows(win, None, w, d, 100, h - 4, 6, 5, 3.4, 4, sill=False)
    link_mesh("Windows", win, glass)

    f = bmesh.new()
    add_box(f, (52, 1.6, 50), (0, -d / 2 - 1, 60))
    add_box(f, (1.6, 46, 34), (w / 2 + 1, -2, 40))
    add_box(f, (1.6, 46, 34), (-w / 2 - 1, -2, 40))
    add_box(f, (56, 1.4, 14), (0, -d / 2 - 1, 22))  # lower ticker band frame
    link_mesh("ScreenFrames", f, frame)

    for name, size, pos in (
        ("ScreenFront", (49, 0.4, 47), (0, -d / 2 - 1.9, 60)),
        ("ScreenRight", (0.4, 43, 31), (w / 2 + 1.9, -2, 40)),
        ("ScreenLeft", (0.4, 43, 31), (-w / 2 - 1.9, -2, 40)),
        ("Ticker", (53, 0.4, 11), (0, -d / 2 - 1.8, 22)),
    ):
        s = bmesh.new()
        add_box(s, size, pos)
        link_mesh(name, s, screen)
    return stats()


# ---------------------------------------------------------------- streets


def _street_base(length, paint, asphalt, concrete, kerb_mat):
    road = bmesh.new()
    add_box(road, (ROAD, length, 1), (0, 0, 0.5))
    link_mesh("Road", road, asphalt)
    walk = bmesh.new()
    for side in (-1, 1):
        add_box(walk, (WALK, length, 1.6), (side * (ROAD / 2 + WALK / 2), 0, 0.8))
    link_mesh("Sidewalk", walk, concrete)
    kerb = bmesh.new()
    for side in (-1, 1):
        add_box(kerb, (0.6, length, 1.7), (side * (ROAD / 2 + 0.3), 0, 0.85))
    link_mesh("Kerb", kerb, kerb_mat)


def build_street_segment():
    clear_scene()
    asphalt = material("Asphalt", (0.08, 0.08, 0.09), rough=0.95)
    concrete = material("Sidewalk", (0.55, 0.54, 0.52), rough=0.9)
    kerb_mat = material("Kerb", (0.45, 0.45, 0.44), rough=0.85)
    yellow = material("Yellow", (0.85, 0.65, 0.1), rough=0.6)
    white = material("Paint", (0.9, 0.9, 0.88), rough=0.6)
    iron = material("Manhole", (0.12, 0.12, 0.12), metallic=0.6, rough=0.6)
    length = 90
    _street_base(length, None, asphalt, concrete, kerb_mat)

    y = bmesh.new()
    for x in (-0.35, 0.35):
        add_box(y, (0.3, length, 0.05), (x, 0, 1.03))
    link_mesh("CentreLine", y, yellow)
    dashes = bmesh.new()
    for x in (-LANE, LANE):
        for i in range(3):
            add_box(dashes, (0.4, 10, 0.05), (x, -length / 2 + 15 + i * 30, 1.03))
    link_mesh("Markings", dashes, white)
    mh = bmesh.new()
    cyl(mh, 1.4, 0.06, (LANE / 2, 12, 1.0), segments=16)
    link_mesh("Manhole", mh, iron)
    joints = bmesh.new()  # sidewalk slab joints
    for side in (-1, 1):
        for i in range(1, 15):
            add_box(joints, (WALK, 0.15, 0.04), (side * (ROAD / 2 + WALK / 2), -length / 2 + i * 6, 1.61))
    link_mesh("Joints", joints, kerb_mat)
    return stats()


def build_intersection():
    clear_scene()
    asphalt = material("Asphalt", (0.08, 0.08, 0.09), rough=0.95)
    concrete = material("Sidewalk", (0.55, 0.54, 0.52), rough=0.9)
    kerb_mat = material("Kerb", (0.45, 0.45, 0.44), rough=0.85)
    white = material("Paint", (0.9, 0.9, 0.88), rough=0.6)
    road = bmesh.new()
    add_box(road, (STREET, STREET, 1), (0, 0, 0.5))
    link_mesh("Road", road, asphalt)
    corners = bmesh.new()
    kerb = bmesh.new()
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = (sx * (ROAD / 2 + WALK / 2), sy * (ROAD / 2 + WALK / 2))
            add_box(corners, (WALK, WALK, 1.6), (c[0], c[1], 0.8))
            add_box(kerb, (WALK, 0.6, 1.7), (c[0], sy * (ROAD / 2 + 0.3), 0.85))
            add_box(kerb, (0.6, WALK, 1.7), (sx * (ROAD / 2 + 0.3), c[1], 0.85))
    link_mesh("Sidewalk", corners, concrete)
    link_mesh("Kerb", kerb, kerb_mat)
    zebra = bmesh.new()
    for i in range(10):  # crosswalks on all four sides, 6 deep, 1.8 bars
        u = -ROAD / 2 + 2.4 + i * 4.8
        for edge in (-1, 1):
            add_box(zebra, (2.4, 6, 0.05), (u, edge * (ROAD / 2 - 4), 1.03))
            add_box(zebra, (6, 2.4, 0.05), (edge * (ROAD / 2 - 4), u, 1.03))
    for edge in (-1, 1):  # stop lines
        add_box(zebra, (ROAD / 2, 0.8, 0.05), (edge * ROAD / 4, edge * (ROAD / 2 - 8), 1.03))
    link_mesh("Markings", zebra, white)
    return stats()


def build_ramp_tile():
    clear_scene()
    asphalt = material("Asphalt", (0.09, 0.09, 0.1), rough=0.9)
    concrete = material("Concrete", (0.62, 0.62, 0.6), rough=0.9)
    white = material("Paint", (0.9, 0.9, 0.88), rough=0.6)
    w, length = 24, 64
    road = bmesh.new()
    add_box(road, (w, length, 1), (0, 0, 0.5))
    link_mesh("Road", road, asphalt)
    walls = bmesh.new()
    for side in (-1, 1):
        prism(walls, [(side * w / 2, 0), (side * (w / 2 + 2), 0), (side * (w / 2 + 1.4), 3.6), (side * w / 2 + side * 0.4, 3.6)], -length / 2, length / 2)
    link_mesh("Walls", walls, concrete)
    lines = bmesh.new()
    for x in (-w / 2 + 1.5, w / 2 - 1.5):
        add_box(lines, (0.5, length, 0.05), (x, 0, 1.03))
    link_mesh("Markings", lines, white)
    return stats()


# ---------------------------------------------------------------- props


def build_traffic_light():
    clear_scene()
    pole_mat = material("SignalPole", (0.12, 0.13, 0.12), metallic=0.6, rough=0.5)
    housing = material("Housing", (0.1, 0.1, 0.05), rough=0.6)
    p = bmesh.new()
    cyl(p, 0.5, 20, (0, 0, 0), segments=10)
    cyl(p, 0.9, 1.2, (0, 0, 0), segments=10)
    # Built toward -X: the FBX import mirrors X, so in Roblox the arm points +X (matches BuildCity).
    add_box(p, (24, 0.5, 0.5), (-12, 0, 19.2))  # mast arm over the road
    link_mesh("Pole", p, pole_mat)
    h = bmesh.new()
    add_box(h, (1.6, 1.4, 4.8), (-18, 0, 16.6))
    for i in range(3):  # visors
        add_box(h, (1.4, 0.8, 0.15), (-18, -1.05, 18.1 - i * 1.5))
    add_box(h, (1.4, 1.2, 3.6), (-0.9, -0.5, 10))  # pedestrian head on the pole
    link_mesh("Housing", h, housing)
    for i, (name, rgb) in enumerate((("RedLamp", (0.9, 0.08, 0.05)), ("YellowLamp", (0.95, 0.65, 0.05)), ("GreenLamp", (0.1, 0.85, 0.35)))):
        lamp = bmesh.new()
        cyl(lamp, 0.55, 0.2, (0, 0, 0), segments=12)
        bmesh.ops.rotate(lamp, verts=lamp.verts[:], cent=(0, 0, 0), matrix=_tilt_x(math.pi / 2))
        bmesh.ops.translate(lamp, verts=lamp.verts[:], vec=(-18, -0.7, 18.1 - i * 1.5))
        link_mesh(name, lamp, material(name, rgb, rough=0.3, emission=0.0))
    return stats()


def build_street_lamp():
    clear_scene()
    iron = material("LampIron", (0.1, 0.12, 0.1), metallic=0.6, rough=0.5)
    light = material("Lamp", (1.0, 0.85, 0.6), rough=0.3, emission=2.0)
    p = bmesh.new()
    cyl(p, 0.9, 2.5, (0, 0, 0), segments=10, top=0.5)  # fluted base
    cyl(p, 0.35, 26, (0, 0, 2.5), segments=10, top=0.25)
    add_box(p, (8, 0.3, 0.3), (4, 0, 27.6))  # arm toward the road (+X)
    add_box(p, (2.2, 1.2, 0.6), (7.8, 0, 27.3))  # head
    link_mesh("Post", p, iron)
    l = bmesh.new()
    add_box(l, (1.8, 0.9, 0.2), (7.8, 0, 26.9))
    link_mesh("Lamp", l, light)
    return stats()


def build_hydrant():
    clear_scene()
    red = material("HydrantRed", (0.6, 0.06, 0.04), metallic=0.3, rough=0.5)
    b = bmesh.new()
    cyl(b, 0.6, 2.2, (0, 0, 0), segments=12)
    cyl(b, 0.65, 0.4, (0, 0, 2.2), segments=12, top=0.3)
    cyl(b, 0.75, 0.25, (0, 0, 0), segments=12)
    add_box(b, (2.0, 0.5, 0.5), (0, 0, 1.5))
    add_box(b, (0.5, 1.2, 0.5), (0, -0.5, 1.3))
    link_mesh("Hydrant", b, red)
    return stats()


def build_subway_entrance():
    clear_scene()
    iron = material("SubwayRail", (0.12, 0.25, 0.15), metallic=0.6, rough=0.5)
    stone = material("Stairs", (0.45, 0.45, 0.44), rough=0.9)
    globe = material("Globe", (0.2, 0.9, 0.35), rough=0.3, emission=1.5)
    r = bmesh.new()
    add_box(r, (0.2, 14, 3.4), (-3, 0, 1.7))
    add_box(r, (0.2, 14, 3.4), (3, 0, 1.7))
    add_box(r, (6.2, 0.2, 3.4), (0, 7, 1.7))
    for x in (-3, 3):
        cyl(r, 0.2, 6, (x, -7, 0), segments=8)
    link_mesh("Railing", r, iron)
    s = bmesh.new()
    for i in range(10):
        add_box(s, (5.8, 1.4, 0.3), (0, -6.3 + i * 1.4, -0.3 - i * 0.6))
    link_mesh("Stairs", s, stone)
    g = bmesh.new()
    for x in (-3, 3):
        sphere(g, 0.7, (x, -7, 6.6))
    link_mesh("Globes", g, globe)
    return stats()


def build_newsstand():
    clear_scene()
    green = material("StandGreen", (0.1, 0.25, 0.15), rough=0.6)
    roof = material("StandRoof", (0.15, 0.15, 0.15), metallic=0.5, rough=0.5)
    mags = material("Magazines", (0.8, 0.55, 0.3), rough=0.5)
    b = bmesh.new()
    add_box(b, (10, 6, 8), (0, 0, 4))
    link_mesh("Kiosk", b, green)
    t = bmesh.new()
    add_box(t, (11, 7.4, 0.5), (0, -0.4, 8.3))
    link_mesh("Roof", t, roof)
    m = bmesh.new()
    for i in range(4):
        add_box(m, (2, 0.3, 2.6), (-3.5 + i * 2.3, -3.15, 4.5))
    link_mesh("Magazines", m, mags)
    return stats()


def build_street_sign():
    """Corner post with two crossed green name blades (BladeAvenue along Y, BladeStreet along X)."""
    clear_scene()
    steel = material("SignPost", (0.35, 0.36, 0.38), metallic=0.7, rough=0.5)
    green = material("BladeGreen", (0.0, 0.33, 0.18), rough=0.5)
    p = bmesh.new()
    cyl(p, 0.18, 13, (0, 0, 0), segments=8)
    link_mesh("Post", p, steel)
    a = bmesh.new()
    add_box(a, (0.12, 7, 1.3), (0, 0, 12.4))
    link_mesh("BladeAvenue", a, green)
    s = bmesh.new()
    add_box(s, (7, 0.12, 1.3), (0, 0, 11.0))
    link_mesh("BladeStreet", s, green)
    return stats()


def build_sound_wall():
    """64-long highway sound wall: ribbed concrete panels between steel H-posts, 14 tall."""
    clear_scene()
    concrete = material("WallConcrete", (0.55, 0.53, 0.5), rough=0.95)
    steel = material("WallPost", (0.35, 0.37, 0.4), metallic=0.7, rough=0.5)
    length, height = 64, 14
    w = bmesh.new()
    add_box(w, (1.0, length, height), (0, 0, height / 2))
    for i in range(16):  # vertical ribs on both faces
        y = -length / 2 + 2 + i * 4
        for x in (-0.6, 0.6):
            add_box(w, (0.3, 1.2, height - 1), (x, y, height / 2))
    add_box(w, (1.6, length, 0.6), (0, 0, height + 0.3))  # cap
    link_mesh("Panels", w, concrete)
    p = bmesh.new()
    for y in (-length / 2, -length / 4, 0, length / 4):
        add_box(p, (1.8, 0.6, height + 1), (0, y, (height + 1) / 2))
    link_mesh("Posts", p, steel)
    return stats()


def build_crash_cushion():
    """Gore-point crash barrels: yellow sand barrels in a 1-2-3-3 wedge, black lids, plus a
    yellow/black chevron board in front. Front (-Y) faces oncoming traffic."""
    clear_scene()
    yellow = material("BarrelYellow", (0.95, 0.75, 0.05), rough=0.6)
    black = material("BarrelLid", (0.05, 0.05, 0.05), rough=0.6)
    stripe = material("Chevron", (0.95, 0.85, 0.1), rough=0.5)
    barrels = bmesh.new()
    lids = bmesh.new()
    rows = (1, 2, 3, 3)
    for r, count in enumerate(rows):
        y = -6 + r * 3.4
        for c in range(count):
            x = (c - (count - 1) / 2) * 3.3
            cyl(barrels, 1.5, 3.6, (x, y, 0), segments=14)
            cyl(lids, 1.55, 0.4, (x, y, 3.6), segments=14)
    smooth(link_mesh("Barrels", barrels, yellow), 40)
    link_mesh("Lids", lids, black)
    board = bmesh.new()
    add_box(board, (2.4, 0.2, 2.4), (0, -7.8, 2.4))
    cyl(board, 0.1, 1.5, (0, -7.7, 0), segments=6)
    link_mesh("Chevron", board, stripe)
    return stats()


def build_roadside_billboard():
    """Highway billboard: two steel columns, 44 x 15 face (ScreenFace) 26 up, catwalk + lamps."""
    clear_scene()
    steel = material("BillboardSteel", (0.4, 0.42, 0.45), metallic=0.8, rough=0.45)
    face = material("BillboardFace", (0.9, 0.9, 0.9), rough=0.5)
    frame = material("BillboardFrame", (0.12, 0.12, 0.12), metallic=0.5, rough=0.5)
    s = bmesh.new()
    for x in (-12, 12):
        cyl(s, 1.0, 34, (x, 1.5, 0), segments=12)
    add_box(s, (46, 1.2, 0.4), (0, -1.6, 25))  # catwalk
    add_box(s, (46, 0.15, 1.2), (0, -2.2, 25.8))  # catwalk rail
    for x in range(-18, 19, 12):
        add_box(s, (0.3, 2.2, 0.3), (x, -2.0, 26 + 15.5))  # lamp arms
    link_mesh("Structure", s, steel)
    f = bmesh.new()
    add_box(f, (46, 1.0, 17), (0, 0, 25.5 + 8.5))
    link_mesh("Frame", f, frame)
    sc = bmesh.new()
    add_box(sc, (44, 0.3, 15), (0, -0.6, 25.5 + 8.5))
    link_mesh("ScreenFace", sc, face)
    return stats()


VIADUCT_WIDTH = 166  # both carriageways + median (x -124..42 in game, centred)


def build_viaduct_deck():
    """256-long box girder under both carriageways. Origin = road surface, centred; the
    road tiles sit on top (their top at z=0)."""
    clear_scene()
    concrete = material("ViaductConcrete", (0.6, 0.59, 0.56), rough=0.9)
    stain = material("ViaductStain", (0.38, 0.37, 0.35), rough=0.95)
    length = 256
    g = bmesh.new()
    add_box(g, (VIADUCT_WIDTH - 20, length, 3.4), (0, 0, -1 - 1.7 - 0.6))  # girder body
    add_box(g, (VIADUCT_WIDTH, length, 0.8), (0, 0, -1.4))  # deck slab (under the road tiles)
    link_mesh("Girder", g, concrete)
    f = bmesh.new()
    for side in (-1, 1):
        add_box(f, (0.8, length, 2.2), (side * (VIADUCT_WIDTH / 2 + 0.4), 0, -1.9))  # fascia
        add_box(f, (0.3, length, 0.25), (side * (VIADUCT_WIDTH / 2 + 0.85), 0, -3.0))  # drip edge
    link_mesh("Fascia", f, stain)
    return stats()


def build_viaduct_pier():
    """Hammerhead pier: three columns under a cap beam. 20 tall to the cap top (the deck's
    underside on the flat viaduct); scaled shorter on the slopes."""
    clear_scene()
    concrete = material("PierConcrete", (0.62, 0.61, 0.58), rough=0.9)
    p = bmesh.new()
    add_box(p, (VIADUCT_WIDTH - 24, 7, 3), (0, 0, 18.5))  # cap beam
    for x in (-58, 0, 58):
        cyl(p, 2.6, 17, (x, 0, 0), segments=16)
        add_box(p, (7, 7, 0.8), (x, 0, 0.4))  # footing
    link_mesh("Pier", p, concrete)
    return stats()


# ---------------------------------------------------------------- highway signs


def build_exit_sign():
    clear_scene()
    steel = material("Truss", (0.55, 0.57, 0.6), metallic=0.8, rough=0.4)
    green = material("SignGreen", (0.0, 0.32, 0.18), rough=0.6)
    span, height = 84, 24
    t = bmesh.new()
    for x in (-span / 2, span / 2):
        cyl(t, 0.9, height + 6, (x, 0, 0), segments=10)
        cyl(t, 0.9, height + 6, (x, 3, 0), segments=10)
    for y in (0, 3):
        add_box(t, (span, 0.5, 0.5), (0, y, height))
        add_box(t, (span, 0.5, 0.5), (0, y, height + 5))
    for i in range(22):  # diagonal web
        x = -span / 2 + 2 + i * 3.8
        add_box(t, (0.3, 3, 0.3), (x, 1.5, height))
        add_box(t, (0.3, 0.3, 5.6), (x, 0, height + 2.5), rot=_tilt_y(0.6 if i % 2 else -0.6))
    link_mesh("Truss", t, steel)
    for name, size, pos in (
        # X built mirrored: the FBX import flips X, so in Roblox SignLeft ends up on the left.
        ("SignLeft", (30, 0.4, 12), (17, -0.6, height + 2.5)),
        ("SignRight", (30, 0.4, 12), (-18, -0.6, height + 2.5)),
        ("ExitTab", (10, 0.4, 3.2), (-26, -0.6, height + 10.1)),
    ):
        s = bmesh.new()
        add_box(s, size, pos)
        link_mesh(name, s, green)
    return stats()


def _tilt_y(angle):
    from mathutils import Matrix

    return Matrix.Rotation(angle, 3, "Y")


def build_route_shield():
    clear_scene()
    blue = material("ShieldBlue", (0.0, 0.2, 0.55), rough=0.5)
    red = material("ShieldRed", (0.7, 0.05, 0.08), rough=0.5)
    white = material("ShieldWhite", (0.95, 0.95, 0.95), rough=0.5)
    steel = material("Post", (0.55, 0.57, 0.6), metallic=0.8, rough=0.4)
    # Interstate-style outline (x, z), 6 wide, 6 tall, mounted 7 up.
    outline = [(-3, 12.4), (-1.5, 13), (0, 12.6), (1.5, 13), (3, 12.4), (3, 9.6), (2, 8), (0, 7), (-2, 8), (-3, 9.6)]
    s = bmesh.new()
    prism(s, outline, 0.1, 0.4)
    link_mesh("ShieldBack", s, white)
    top = bmesh.new()
    add_box(top, (5.6, 0.2, 1.3), (0, 0, 11.9))
    link_mesh("ShieldTop", top, red)
    face = bmesh.new()
    add_box(face, (5.2, 0.2, 3.6), (0, 0, 9.4))
    link_mesh("ShieldFace", face, blue)
    p = bmesh.new()
    add_box(p, (0.3, 0.3, 8), (0, 0.6, 4))
    link_mesh("Post", p, steel)
    return stats()


# ---------------------------------------------------------------- bridge


BRIDGE_WIDTH = 170  # both carriageways + walkways


def build_bridge_tower():
    clear_scene()
    stone = material("TowerStone", (0.62, 0.58, 0.5), rough=0.85)
    h = 190
    t = bmesh.new()
    for x in (-BRIDGE_WIDTH / 2 - 6, BRIDGE_WIDTH / 2 + 6):
        add_box(t, (12, 20, h), (x, 0, h / 2))
        add_box(t, (14, 22, 6), (x, 0, h + 3))  # saddle
    for z in (40, 120, 175):  # portal beams
        add_box(t, (BRIDGE_WIDTH + 12, 14, 10), (0, 0, z))
    for z in (60, 140):  # gothic-ish openings implied by recessed panels
        add_box(t, (BRIDGE_WIDTH - 20, 10, 2), (0, 0, z))
    link_mesh("Tower", t, stone)
    return stats()


def build_bridge_deck():
    clear_scene()
    steel = material("BridgeSteel", (0.42, 0.45, 0.5), metallic=0.8, rough=0.45)
    asphalt = material("Asphalt", (0.09, 0.09, 0.1), rough=0.9)
    cable_mat = material("Cable", (0.3, 0.32, 0.35), metallic=0.9, rough=0.4)
    length = 256
    d = bmesh.new()
    add_box(d, (BRIDGE_WIDTH, length, 1), (0, 0, -0.5))
    link_mesh("Deck", d, asphalt)
    g = bmesh.new()
    for x in (-BRIDGE_WIDTH / 2, -BRIDGE_WIDTH / 2 + 4, BRIDGE_WIDTH / 2 - 4, BRIDGE_WIDTH / 2):
        add_box(g, (1.5, length, 10), (x, 0, -6))  # stiffening girders
    for i in range(17):
        add_box(g, (BRIDGE_WIDTH, 1.2, 1.2), (0, -length / 2 + i * 16, -10.5))  # floor beams
        for x in (-BRIDGE_WIDTH / 2, BRIDGE_WIDTH / 2):
            add_box(g, (0.6, 0.6, 14), (x, -length / 2 + i * 16, -6), rot=_tilt_x(0.6))  # truss diagonals
    for x in (-BRIDGE_WIDTH / 2 + 1, BRIDGE_WIDTH / 2 - 1):
        add_box(g, (0.4, length, 4), (x, 0, 2))  # railings
    link_mesh("Girders", g, steel)
    c = bmesh.new()
    for x in (-BRIDGE_WIDTH / 2 - 6, BRIDGE_WIDTH / 2 + 6):
        add_box(c, (1.4, length, 1.4), (x, 0, 60))  # main cable (straight section; sag via placement)
        for i in range(17):
            add_box(c, (0.25, 0.25, 60), (x, -length / 2 + i * 16, 30))  # suspenders
    link_mesh("Cables", c, cable_mat)
    return stats()


PIECES = {
    "Brownstone": build_brownstone,
    "Tenement": build_tenement,
    "ArtDecoTower": build_art_deco,
    "GlassTower": build_glass_tower,
    "BillboardTower": build_billboard_tower,
    "StreetSegment": build_street_segment,
    "Intersection": build_intersection,
    "RampTile": build_ramp_tile,
    "TrafficLight": build_traffic_light,
    "StreetLamp": build_street_lamp,
    "Hydrant": build_hydrant,
    "SubwayEntrance": build_subway_entrance,
    "Newsstand": build_newsstand,
    "StreetSign": build_street_sign,
    "SoundWall": build_sound_wall,
    "CrashCushion": build_crash_cushion,
    "RoadsideBillboard": build_roadside_billboard,
    "ViaductDeck": build_viaduct_deck,
    "ViaductPier": build_viaduct_pier,
    "ExitSign": build_exit_sign,
    "RouteShield": build_route_shield,
    "BridgeTower": build_bridge_tower,
    "BridgeDeck": build_bridge_deck,
}


def build(name):
    return PIECES[name]()


def build_and_export_all(owner="Nafis", names=None):
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    results = {}
    for name in names or PIECES:
        result = PIECES[name]()
        exported = ns["export"](owner, "City" + name)
        results[name] = {"size": [round(v, 1) for v in result["size"]], "over": exported["over_limit"]}
    return results
