"""Tune shop props, one vertex-coloured mesh each (plus a Glow mesh where something is lit).
Floor pieces stand on z = 0, front = -Y. Own geometry. blender --background --python props.py -- OUT"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa
import kit

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
G = "Props"
DK, BLK, STEEL, CHR = (0.12, 0.125, 0.14), (0.045, 0.045, 0.05), (0.45, 0.46, 0.48), (0.78, 0.8, 0.83)
WOOD, NAVY, RED, ORANGE = (0.72, 0.54, 0.35), (0.16, 0.2, 0.29), (0.66, 0.07, 0.07), (0.9, 0.32, 0.08)


def mul(c, k):
    c = (c, c, c) if not isinstance(c, tuple) else c
    return tuple(min(1, x * k) for x in c)


def done(name, m, glow=None):
    finish(G, name, m, (1, 1, 1), "matte", recalc=True)
    if glow:
        finish(G, name + "Glow", glow, (1, 1, 1), "neon")


def drawers(m, x0, x1, y, z0, z1, n, c, handle):
    """drawer fronts standing 0.06 proud of a cabinet face at y, with a bar handle each"""
    step = (z1 - z0) / n
    for i in range(n):
        a, b = z0 + i * step + 0.05, z0 + (i + 1) * step - 0.05
        m.span((x0 + 0.06, y - 0.06, a), (x1 - 0.06, y, b), c, skip="Y")
        m.span((x0 + (x1 - x0) * 0.2, y - 0.17, b - 0.2), (x1 - (x1 - x0) * 0.2, y - 0.06, b - 0.1), handle, skip="Y")


def tool_chest():
    m = Mesh()  # body is white: tint with the part colour
    m.span((-2, -1, 0.55), (2, 1, 3.7), 0.8)
    drawers(m, -2, 0.55, -1, 0.65, 3.6, 6, 1.0, 0.12)
    drawers(m, 0.55, 2, -1, 0.65, 3.6, 4, 1.0, 0.12)
    m.span((-2.1, -1.12, 3.7), (2.1, 1.1, 3.85), 0.1)
    m.tube([(2.02, -0.7, 3.2), (2.4, -0.7, 3.2), (2.4, 0.7, 3.2), (2.02, 0.7, 3.2)], 0.07, 6, 0.35)
    for x in (-1.6, 1.6):
        for y in (-0.65, 0.65):
            m.lathe([(0, -0.12), (0.26, -0.12), (0.26, 0.12), (0, 0.12)], (x, y, 0.27), "X", 10, 0.09)
            m.box((0.1, 0.3, 0.22), (x + 0.2, y, 0.44), 0.2)
    m.span((-1.7, -0.5, 3.85), (-0.5, 0.3, 4.35), 0.35)
    m.tube([(-1.5, -0.1, 4.35), (-1.5, -0.1, 4.55), (-0.7, -0.1, 4.55), (-0.7, -0.1, 4.35)], 0.05, 6, 0.1)
    for k in range(4):
        m.cyl(0.13 - 0.015 * k, 0.32, (0.3 + 0.36 * k, 0.1, 3.85), 8, c=0.75)
    done("ToolChest", m)


def workbench():
    m, g = Mesh(), Mesh()
    m.span((-5, -1.4, 2.85), (5, 1.4, 3.1), WOOD)
    m.span((-5, -1.41, 2.88), (5, -1.4, 3.07), mul(WOOD, 0.8))
    for x0, x1, n in ((-4.8, -2.2, 3), (2.2, 4.8, 3)):
        m.span((x0, -1.1, 0.25), (x1, 1.2, 2.85), NAVY, skip="Z")
        drawers(m, x0, x1, -1.1, 0.35, 2.8, n, mul(NAVY, 1.25), CHR)
        m.span((x0 + 0.1, -0.95, 0), (x1 - 0.1, 1.1, 0.25), BLK, skip="Zz")
    m.span((-2.2, 1.0, 0.6), (2.2, 1.2, 2.85), mul(NAVY, 0.7), skip="Z")
    rng = random.Random(2)
    for sx, yaw in ((-1.25, 0.14), (1.25, -0.14)):
        r = Matrix.Rotation(yaw, 3, "Z")
        o = Vector((sx, 0.35, 0))
        m.box((0.8, 0.6, 0.06), o + Vector((0, 0, 3.13)), BLK)
        m.box((0.12, 0.12, 0.7), o + Vector((0, 0.1, 3.45)), BLK)
        m.box((2.3, 0.1, 1.36), o + Vector((0, 0, 4.3)), BLK, r)
        def scr(u0, u1, z0, z1, c, k=0.056):
            g.face([o + r @ Vector((u, -k, z)) for u, z in ((u0, z0), (u1, z0), (u1, z1), (u0, z1))], c)
        scr(-1.08, 1.08, 3.68, 4.92, (0.03, 0.07, 0.12))
        for k in range(12):
            u = -0.98 + k * 0.085
            scr(u, u + 0.06, 3.78, 3.82 + 0.3 * abs(math.sin(k * 0.7 + sx)), (0.1, 0.75, 0.95), 0.06)
        for k in range(5):
            scr(0.2, 0.2 + rng.uniform(0.3, 0.8), 3.8 + k * 0.1, 3.85 + k * 0.1, ((0.95, 0.6, 0.1), (0.2, 0.9, 0.4))[k % 2], 0.06)
        pts = [(-0.98 + 0.16 * k, 4.45 + 0.22 * math.sin(k * 0.55 + sx)) for k in range(13)]
        for a, b in zip(pts, pts[1:]):
            scr_pts = ((a[0], a[1]), (b[0], b[1]), (b[0], b[1] + 0.04), (a[0], a[1] + 0.04))
            g.face([o + r @ Vector((u, -0.06, z)) for u, z in scr_pts], (0.95, 0.2, 0.25))
    m.box((1.7, 0.55, 0.07), (0, -0.75, 3.14), BLK)
    m.box((1.55, 0.4, 0.03), (0, -0.75, 3.19), (0.2, 0.2, 0.22))
    m.box((0.22, 0.34, 0.09), (1.3, -0.75, 3.15), BLK)
    m.lathe([(0, 0), (0.17, 0), (0.17, 0.4), (0, 0.4)], (-3.2, -0.5, 3.1), seg=10, c=(0.85, 0.3, 0.1))
    m.box((1.3, 0.8, 0.5), (3.5, 0.3, 3.35), RED)
    m.box((0.7, 0.12, 0.12), (3.5, 0.3, 3.72), BLK)
    done("Workbench", m, g)


def lift_post():
    m, g = Mesh(), Mesh()  # one post; the car is on its -X side
    m.box((2.2, 2.8, 0.2), (0.3, 0, 0.1), DK)
    m.span((-0.35, -0.85, 0.2), (0.75, 0.85, 13), (0.17, 0.18, 0.2))
    for y in (-0.7, 0.7):
        m.span((-0.55, y - 0.15, 0.2), (-0.35, y + 0.15, 13), mul(STEEL, 0.8))
    for k in range(9):  # hazard band
        m.span((-0.38, -0.87, 1.2 + k * 0.32), (0.78, 0.87, 1.36 + k * 0.32), (0.92, 0.68, 0.05) if k % 2 == 0 else BLK, skip="zZ")
    m.span((0.75, -0.45, 3.6), (1.15, 0.45, 5.4), DK)
    m.lathe([(0.12, 0), (0.12, 0.06), (0, 0.08)], (1.15, -0.2, 5.0), "X", 8, (0.1, 0.8, 0.3))
    m.lathe([(0.12, 0), (0.12, 0.06), (0, 0.08)], (1.15, 0.2, 5.0), "X", 8, (0.85, 0.1, 0.1))
    m.tube([(0.95, 0, 5.4), (0.95, 0, 12.6)], 0.09, 6, BLK)
    for y in (-0.95, 0.95):
        g.span((0.05, y - 0.06, 5.0), (0.35, y + 0.06, 12.6), 1.0)
    done("LiftPost", m, g)


def shelf():
    m = Mesh()
    rng = random.Random(6)
    for x in (-3.9, 3.9):
        for y in (-1.1, 1.1):
            m.box((0.18, 0.18, 8), (x, y, 4), DK)
    for z in (0.5, 2.7, 4.9, 7.1):
        m.box((8, 2.4, 0.14), (0, 0, z), STEEL)
        m.box((8, 0.08, 0.3), (0, -1.2, z), mul(ORANGE, 0.9))
    card = (0.66, 0.5, 0.33)
    for z, items in ((0.57, "ccbbo"), (2.77, "obcco"), (4.97, "bocbc"), (7.17, "cboc")):
        x = -3.5
        for it in items:
            if it == "c":
                w, h, d = rng.uniform(1.2, 1.6), rng.uniform(0.9, 1.5), 1.6
                m.span((x, -0.8, z), (x + w, 0.8, z + h), mul(card, rng.uniform(0.85, 1.1)), skip="z")
                m.span((x + w / 2 - 0.1, -0.82, z + 0.02), (x + w / 2 + 0.1, 0.82, z + h + 0.01), mul(card, 1.35), skip="z")
            elif it == "b":
                w = 1.1
                c = rng.choice([RED, (0.1, 0.3, 0.6), (0.85, 0.65, 0.08)])
                m.span((x, -0.75, z), (x + w, 0.7, z + 0.75), c, skip="z")
                m.span((x + 0.08, -0.67, z + 0.7), (x + w - 0.08, 0.62, z + 0.76), mul(c, 0.4), skip="z")
            else:
                w = 1.0
                for k in range(2):
                    m.cyl(0.32, 0.85, (x + 0.5, -0.4 + k * 0.8, z), 10, c=rng.choice([DK, (0.75, 0.76, 0.78), ORANGE]))
                    m.cyl(0.12, 0.14, (x + 0.5, -0.4 + k * 0.8, z + 0.85), 8, c=BLK)
            x += w + 0.28
    done("ShelfRack", m)


def tyre(m, at, axis, r=1.35, w=0.95, rim=None, seg=22):
    h = w / 2
    t = (0.075, 0.075, 0.08)
    prof = [(r * 0.66, -h * 0.9), (r * 0.9, -h), (r, -h * 0.72), (r, -0.06), (r * 0.965, -0.05), (r * 0.965, 0.05), (r, 0.06), (r, h * 0.72), (r * 0.9, h), (r * 0.66, h * 0.9)]
    cols = [mul(t, 1.15), t, t, mul(t, 0.4), mul(t, 0.4), mul(t, 0.4), t, t, mul(t, 1.15)]
    m.lathe(prof, at, axis, seg, t, True, cols)
    if rim:
        m.lathe([(r * 0.68, -h * 0.9), (r * 0.62, -h * 0.55), (r * 0.6, h * 0.5), (r * 0.68, h * 0.9)], at, axis, seg, mul(rim, 0.55))
    else:
        m.lathe([(r * 0.66, h * 0.9), (r * 0.6, 0), (r * 0.66, -h * 0.9)], at, axis, seg, mul(t, 0.35))


def tyre_stack():
    m = Mesh()
    rng = random.Random(1)
    for k in range(4):
        tyre(m, (rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), 0.48 + k * 0.97), "Z")
    done("TyreStack", m)


def spokes(m, r, y, n, c, twin=True):
    for k in range(n):
        a = 2 * math.pi * k / n
        for da in ((-0.1, 0.1) if twin else (0,)):
            p0 = Vector((math.cos(a) * r * 0.16, 0, math.sin(a) * r * 0.16))
            b = a + da * 1.6
            p1 = Vector((math.cos(b) * r * 0.64, 0, math.sin(b) * r * 0.64))
            mid = (p0 + p1) / 2
            ln = (p1 - p0).length
            ang = math.atan2(p1.z - p0.z, p1.x - p0.x)
            m.box((ln, 0.16, r * 0.085), mid + Vector((0, y, 0)), c, Matrix.Rotation(-ang, 3, "Y"))
    m.lathe([(r * 0.2, 0.0), (r * 0.2, -0.16), (r * 0.12, -0.24), (0, -0.26)], (0, y, 0), "Y", 14, mul(c, 0.8))


def wheel_wall():
    m = Mesh()  # hangs on a wall: back at y = 0, centre at z = 0
    tyre(m, (0, -0.6, 0), "Y", 1.35, 0.95, CHR, 26)
    spokes(m, 1.35, -0.85, 5, 1.0)
    m.lathe([(0.9, 0.0), (0.93, -0.1), (0.86, -0.12)], (0, -0.98, 0), "Y", 26, 1.0)
    m.box((0.5, 0.35, 0.5), (0, -0.175, 0), DK)
    done("WheelWall", m)


def engine_stand():
    m = Mesh()
    for x in (-1.3, 1.3):
        m.box((0.25, 4.4, 0.25), (x, 0, 0.45), RED)
        for y in (-2.0, 2.0):
            m.lathe([(0, -0.1), (0.22, -0.1), (0.22, 0.1), (0, 0.1)], (x, y, 0.22), "X", 10, BLK)
    for y in (-1.5, 1.7):
        m.box((2.35, 0.25, 0.25), (0, y, 0.45), RED)
    m.box((0.35, 0.35, 2.4), (0, 1.7, 1.77), RED)
    m.box((1.2, 0.2, 1.2), (0, 1.42, 2.9), DK)
    al, dk = (0.6, 0.61, 0.63), (0.22, 0.22, 0.24)
    m.box((1.5, 2.6, 1.3), (0, 0.02, 2.55), dk)
    m.box((1.1, 2.3, 0.5), (0, 0.02, 1.65), mul(al, 0.7))
    for s in (-1, 1):
        r = Matrix.Rotation(s * math.radians(42), 3, "Y")
        m.box((0.95, 2.5, 0.8), (s * 0.78, 0.02, 3.35), al, r)
        m.box((0.8, 2.4, 0.3), (s * 1.16, 0.02, 3.77), RED, r)
        for k in range(4):
            y = -0.93 + k * 0.62
            m.tube([(s * 1.05, y, 2.95), (s * 1.5, y, 2.75), (s * 1.55, y + 0.1, 2.3), (s * 1.42, 0.7, 1.95)], 0.13, 7, (0.62, 0.5, 0.38))
        m.tube([(s * 1.42, 0.65, 1.95), (s * 1.42, 1.25, 1.85)], 0.2, 8, (0.5, 0.42, 0.34))
    m.box((0.9, 2.1, 0.35), (0, 0.02, 4.02), dk)
    for k in range(4):
        m.lathe([(0.2, 0), (0.26, 0.5), (0.2, 0.52), (0.14, 0.1)], (0, -0.75 + 0.5 * k, 4.2), seg=10, c=CHR)
    m.lathe([(0, -0.16), (0.55, -0.16), (0.55, 0.0), (0, 0.0)], (0, -1.3, 2.2), "Y", 16, al)
    for x, z in ((-0.62, 3.0), (0.62, 3.0)):
        m.lathe([(0, -0.14), (0.28, -0.14), (0.28, 0.0), (0, 0.0)], (x, -1.3, z), "Y", 12, mul(al, 0.8))
    done("EngineStand", m)


def bike():
    m, g = Mesh(), Mesh()  # nose toward -Y; body panels white: tint with the part colour
    for y in (-2.45, 2.25):
        tyre(m, (0, y, 1.05), "X", 1.05, 0.5 if y < 0 else 0.66, CHR, 22)
        for k in range(5):
            a = 2 * math.pi * k / 5
            m.box((0.1, 0.14, 0.66), (0, y + math.cos(a) * 0.36, 1.05 + math.sin(a) * 0.36), 0.3, Matrix.Rotation(math.pi / 2 - a, 3, "X") if False else Matrix.Rotation(a - math.pi / 2, 3, "X"))
        m.lathe([(0, -0.24), (0.14, -0.24), (0.14, 0.24), (0, 0.24)], (0, y, 1.05), "X", 8, 0.25)
        for s in (-1, 1):
            m.lathe([(0.3, 0), (0.5, 0)], (s * 0.19, y, 1.05), "X", 14, 0.6)
    for s in (-1, 1):
        m.tube([(s * 0.38, -2.45, 1.05), (s * 0.36, -1.62, 2.75)], [0.11, 0.09], 8, (0.75, 0.6, 0.25))
        m.tube([(s * 0.42, 2.25, 1.05), (s * 0.34, 0.6, 1.25)], 0.12, 6, 0.28)
        m.tube([(s * 0.3, -1.6, 2.95), (s * 0.85, -1.42, 2.98)], 0.06, 6, 0.08)
        m.tube([(s * 0.42, -2.05, 3.05), (s * 0.95, -1.95, 3.35)], 0.035, 5, 0.1)
        m.box((0.42, 0.1, 0.24), (s * 1.05, -1.95, 3.4), 0.08)
        # side fairing: a flat shield shape on each flank
        poly = [(-2.15, 2.0), (-1.2, 1.05), (-0.1, 0.75), (0.45, 1.05), (-0.1, 1.9), (-0.9, 2.55), (-1.9, 2.75)]
        a, b = sorted((s * 0.38, s * 0.5))
        m.prism(poly, "yz", a, b, 1.0)
        m.prism([(-1.4, 1.75), (-0.7, 1.35), (-0.35, 1.45), (-0.9, 1.95)], "yz", *sorted((s * 0.5, s * 0.52)), 0.1)
    # nose, screen, tank, seat, tail, belly, exhaust
    m.prism([(-0.36, 2.35), (0.36, 2.35), (0.46, 2.8), (0.22, 3.12), (-0.22, 3.12), (-0.46, 2.8)], "xz", -2.55, -1.95, 1.0)
    for s in (-1, 1):
        g.face([(s * 0.1, -2.56, 2.55), (s * 0.38, -2.56, 2.72), (s * 0.36, -2.56, 2.85), (s * 0.1, -2.56, 2.7)][:: 1 if s > 0 else -1], (1, 1, 1))
    m.prism([(-2.2, 3.1), (-1.6, 3.55), (-1.52, 3.5), (-1.95, 3.1)], "yz", -0.24, 0.24, 0.16)
    m.prism([(-1.45, 2.5), (-1.3, 2.98), (-0.85, 3.12), (-0.25, 2.95), (0.15, 2.5)], "yz", -0.34, 0.34, 1.0)
    m.prism([(0.18, 2.42), (0.2, 2.62), (1.0, 2.72), (1.05, 2.45)], "yz", -0.27, 0.27, 0.08)
    m.prism([(1.08, 2.42), (1.08, 2.8), (2.35, 3.2), (2.5, 3.08)], "yz", -0.2, 0.2, 1.0)
    g.face([(0.14, 2.51, 3.0), (-0.14, 2.51, 3.0), (-0.14, 2.45, 3.12), (0.14, 2.45, 3.12)], (1, 0.08, 0.05))
    m.box((0.6, 1.5, 0.95), (0, -0.45, 1.55), 0.3)
    m.tube([(0.5, 0.5, 1.0), (0.62, 1.2, 1.3), (0.66, 2.2, 1.75)], [0.12, 0.2, 0.22], 10, 0.62)
    m.tube([(-0.35, 0.35, 0.95), (-0.85, 0.5, 0.05)], 0.05, 5, 0.15)
    done("SportBike", m, g)


def bonsai():
    m = Mesh()
    rng = random.Random(4)
    m.prism([(-2.2, -1.4), (2.2, -1.4), (2.2, 1.4), (-2.2, 1.4)], "xy", 0, 1.5, (0.1, 0.105, 0.11))
    m.box((4.1, 2.5, 0.06), (0, 0, 1.53), (0.2, 0.14, 0.09))
    bark = (0.32, 0.21, 0.13)
    m.tube([(0, 0, 1.5), (0.25, 0, 2.6), (-0.25, 0.1, 3.8), (0.2, 0, 5.0), (0, 0, 6.3)], [0.42, 0.34, 0.27, 0.2, 0.1], 8, bark)
    pads = [(1.5, -0.1, 3.6, 1.25), (-1.6, 0.2, 4.4, 1.35), (1.2, 0.3, 5.3, 1.15), (-0.9, -0.3, 6.0, 1.05), (0.15, 0.0, 6.9, 1.1)]
    for x, y, z, r in pads:
        m.tube([(0, 0.05, z - 0.75), (x * 0.8, y, z - 0.12)], [0.13, 0.07], 6, bark)
        for k in range(4):
            a = 2 * math.pi * k / 4 + rng.random()
            q = r * rng.uniform(0.5, 0.62)
            c = mul((0.17, 0.4, 0.13), rng.uniform(0.75, 1.25))
            ox, oy = math.cos(a) * r * 0.45, math.sin(a) * r * 0.4
            m.lathe([(0, -0.1), (q, 0), (q * 0.82, q * 0.4), (q * 0.4, q * 0.62), (0, q * 0.66)], (x + ox, y + oy, z), seg=8, c=c, smooth=False,
                    cols=[mul(c, 0.45), mul(c, 0.8), c, mul(c, 1.2)])
    for k in range(9):  # moss and stones on the soil
        a, x, y = rng.random() * 6.28, rng.uniform(-1.8, 1.8), rng.uniform(-1.0, 1.0)
        if abs(x) < 0.6 and abs(y) < 0.6:
            continue
        r = rng.uniform(0.15, 0.32)
        m.lathe([(r, 0), (r * 0.7, r * 0.6), (0, r * 0.75)], (x, y, 1.56), seg=6, c=rng.choice([(0.25, 0.42, 0.16), (0.45, 0.45, 0.43)]), smooth=False)
    done("Bonsai", m)


def extinguisher():
    m = Mesh()
    m.lathe([(0, 0), (0.36, 0), (0.38, 0.1), (0.38, 1.6), (0.26, 1.85), (0.1, 1.95), (0.1, 2.1), (0, 2.1)], (0, 0, 0), seg=14, c=(0.75, 0.05, 0.05))
    m.lathe([(0.385, 0.75), (0.385, 1.3)], (0, 0, 0), seg=14, c=(0.9, 0.9, 0.86))
    m.box((0.16, 0.6, 0.1), (0, -0.12, 2.2), BLK)
    m.tube([(0, 0.18, 2.1), (0, 0.5, 1.8), (0, 0.5, 0.8)], 0.06, 6, BLK)
    done("Extinguisher", m)


def jack():
    m = Mesh()
    for s in (-1, 1):
        m.prism([(-1.9, 0.12), (-1.9, 0.4), (-0.4, 0.62), (1.4, 0.62), (1.4, 0.2)], "yz", s * 0.5 - 0.06, s * 0.5 + 0.06, 1.0)
        m.lathe([(0, -0.1), (0.24, -0.1), (0.24, 0.1), (0, 0.1)], (s * 0.68, -1.55, 0.24), "X", 12, 0.2)
        m.lathe([(0, -0.08), (0.18, -0.08), (0.18, 0.08), (0, 0.08)], (s * 0.68, 1.1, 0.18), "X", 10, 0.2)
    m.box((0.8, 1.0, 0.36), (0, 0.8, 0.42), 0.25)
    m.box((0.3, 2.0, 0.22), (0, -0.7, 0.72), 0.8, Matrix.Rotation(-0.12, 3, "X"))
    m.cyl(0.34, 0.12, (0, -1.6, 0.92), 12, c=0.1)
    m.tube([(0, 1.35, 0.6), (0, 3.4, 2.6)], 0.09, 7, 0.55)
    m.tube([(0, 3.0, 2.21), (0, 3.55, 2.75)], 0.13, 7, 0.08)
    done("FloorJack", m)


def stairs():
    m = Mesh()  # climbs toward +Y, 10 studs high
    n = 13
    for k in range(n):
        m.box((4, 0.95, 0.12), (0, 0.45 + k * 0.9, 10 * (k + 1) / n - 0.06), STEEL)
    L = n * 0.9
    a = math.atan2(10, L)
    for s in (-1, 1):
        m.box((0.16, math.hypot(10, L), 0.6), (s * 2.1, L / 2, 5 - 0.25), DK, Matrix.Rotation(a, 3, "X"))
        m.tube([(s * 2.1, 0.2, 3.2), (s * 2.1, L, 13)], 0.08, 6, CHR)
        m.tube([(s * 2.1, 0.2, 1.8), (s * 2.1, L, 11.6)], 0.04, 5, CHR)
        for k in range(5):
            y = 0.3 + (L - 0.4) * k / 4
            z = 10 * y / L
            m.tube([(s * 2.1, y, z), (s * 2.1, y, z + 3.08)], 0.06, 6, CHR)
    done("Stairs", m)


def stool():
    m = Mesh()
    m.box((1.5, 1.5, 0.35), (0, 0, 2.55), ORANGE)
    m.box((1.4, 1.4, 0.1), (0, 0, 2.33), BLK)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.tube([(sx * 0.7, sy * 0.7, 0), (sx * 0.6, sy * 0.6, 2.3)], 0.05, 5, BLK)
    for s in (-1, 1):
        m.box((1.28, 0.07, 0.07), (0, s * 0.67, 0.8), BLK)
        m.box((0.07, 1.28, 0.07), (s * 0.67, 0, 0.8), BLK)
    done("Stool", m)


def cart():
    m = Mesh()
    m.box((3, 4.6, 0.2), (0, 0, 0.75), DK)
    for sx in (-1.2, 1.2):
        for sy in (-1.9, 1.9):
            m.lathe([(0, -0.12), (0.32, -0.12), (0.32, 0.12), (0, 0.12)], (sx, sy, 0.32), "X", 12, BLK)
    m.tube([(-1.35, 2.2, 0.85), (-1.35, 2.35, 3.3), (-0.9, 2.4, 3.75), (0.9, 2.4, 3.75), (1.35, 2.35, 3.3), (1.35, 2.2, 0.85)], 0.11, 8, ORANGE)
    card = (0.66, 0.5, 0.33)
    m.span((-1.2, -2.0, 0.85), (0.9, -0.1, 2.25), card)
    m.span((-0.25, -2.02, 0.87), (0.0, -0.08, 2.27), mul(card, 1.35))
    m.span((-1.0, 0.15, 0.85), (1.1, 1.9, 1.9), mul(card, 0.88))
    m.span((-0.7, -1.7, 2.28), (0.5, -0.5, 3.0), mul(card, 1.1))
    done("BoxCart", m)


def drum():
    m = Mesh()
    m.lathe([(0, 0), (1.0, 0), (1.04, 0.1), (1.0, 0.2), (1.0, 1.0), (1.05, 1.08), (1.0, 1.16), (1.0, 2.0), (1.05, 2.08), (1.0, 2.16), (1.0, 2.9), (1.04, 3.0), (0.96, 3.02), (0.94, 2.92), (0, 2.92)], (0, 0, 0), seg=18, c=1.0)
    m.cyl(0.14, 0.12, (0.55, 0, 2.92), 8, c=0.2)
    done("OilDrum", m)


def compressor():
    m = Mesh()
    m.lathe([(0, -2.1), (0.6, -2.0), (0.95, -1.6), (0.95, 1.6), (0.6, 2.0), (0, 2.1)], (0, 0, 1.6), "X", 16, (0.12, 0.2, 0.42))
    for x in (-1.3, 1.3):
        m.box((0.25, 1.5, 0.75), (x, 0, 0.375), DK)
    m.box((2.6, 1.1, 0.12), (0, 0, 2.58), DK)
    m.box((0.9, 0.8, 1.0), (-0.75, 0, 3.14), STEEL)
    for k in range(5):
        m.box((1.05, 0.95, 0.06), (-0.75, 0, 2.82 + k * 0.17), mul(STEEL, 0.7))
    m.lathe([(0, -0.55), (0.38, -0.55), (0.38, 0.55), (0, 0.55)], (0.75, 0, 3.02), "X", 12, RED)
    m.lathe([(0, -0.08), (0.6, -0.08), (0.6, 0.0), (0, 0.0)], (-0.75, -0.55, 3.14), "Y", 14, BLK)
    m.lathe([(0.16, 0), (0.16, -0.08), (0, -0.09)], (1.5, -0.95, 1.9), "Y", 10, (0.9, 0.9, 0.9))
    done("Compressor", m)


ALL = [tool_chest, workbench, lift_post, shelf, tyre_stack, wheel_wall, engine_stand, bike, bonsai, extinguisher, jack, stairs, stool, cart, drum, compressor]

if __name__ == "__main__":
    reset()
    for f in ALL:
        f()
    x, row, y, tall = 0, 0, 0, 0
    base = {}
    for grp, name, ob, _, _ in kit.PARTS:
        lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
        print(f"PART {name} tris={tris(ob)} lo={[round(a, 2) for a in lo]} hi={[round(a, 2) for a in hi]}")
        key = name[:-4] if name.endswith("Glow") else name
        if key not in base:
            w = hi[0] - lo[0]
            if x + w > 44:
                x, y = 0, y + 15
            base[key] = (x - lo[0], y, 1.6 if key == "WheelWall" else 0)
            x += w + 1.6
        ob.location = base[key]
    for o in bpy.data.objects:
        if o.name in ("Props__ToolChest",):
            o.data.materials[0] = preview((0.7, 0.08, 0.08), "matte")
        if o.name == "Props__SportBike":
            o.data.materials[0] = preview((0.85, 0.75, 0.1), "matte")
    render(os.path.join(OUT, "props.png"), (22, -46, 30), (22, 14, 0), 33, (1700, 1100))
