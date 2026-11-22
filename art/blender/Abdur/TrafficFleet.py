"""Traffic trucks, buses and emergency vehicles, rebuilt with detail (2026-11-20).

Replaces the plain TrafficKit.py bodies (never imported) and Nafis's first BoxTruck / Ambulance /
FireTruck. Footprints = CarConfig.Traffic (Size X x Z, studs):
  BoxTruck 7.6 x 22   OilTanker 7.6 x 26   CityBus 8 x 28      SchoolBus 7.6 x 24
  GarbageTruck 7.8 x 22   CementMixer 7.8 x 22   Ambulance 7.6 x 18   FireTruck 7.6 x 26

Part contract (CarBuilder.BuildTrafficCar, TrafficPaint, Server/Traffic, Client/CarLights):
  Body       painted with the vehicle's colour; spans the whole vehicle (the Hitbox is sized from it)
  Glass, Headlights, Taillights (Neon), Wheels, Rims
  Detail     dark plastic (TrafficPaint paints it dark grey)      Trim   chrome (TrafficPaint: metal)
  Glow       amber marker / beacon lamps (TrafficPaint: neon)     StopArm  the school bus's stop sign
  Stripe     Ambulance red band / FireTruck yellow band (Server/Traffic colours it)
  Ladder     FireTruck ladder (Server/Traffic: silver metal)
  LightBarA / LightBarB / LightBarB2   emergency bars (Client/CarLights flashes them)
  Chassis, Livery, Doors, Tank fittings ...: fixed colours set once by tools/roblox/SetupTrafficSkins.luau
1 unit = 1 stud, front = -Y, up = +Z, origin at the bottom centre.

Run headless (previews art/blender/Abdur/previews/<Name>.png, exports art/export/Nafis/Traffic<Name>.fbx):
  blender-launcher.exe --background --factory-startup --python art/blender/Abdur/TrafficFleet.py -- [Name ...] [--noexport]
"""

import math
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402
import HeavyForces as hf  # noqa: E402

merge, s_box, s_cbox, s_cyl, s_tube = hf.merge, hf.s_box, hf.s_cbox, hf.s_cyl, hf.s_tube
s_prism_x, s_prism_y, s_slab, s_lathe, T, R = hf.s_prism_x, hf.s_prism_y, hf.s_slab, hf.s_lathe, hf.T, hf.R

DARK = (0.03, 0.03, 0.033)
CHROME = (0.62, 0.63, 0.66)
CHASSIS = (0.05, 0.05, 0.055)
RUBBER = (0.018, 0.018, 0.02)
GLASS = (0.025, 0.035, 0.05)
HEAD = (1.0, 0.96, 0.85)
TAIL = (0.8, 0.02, 0.02)
AMBER = (1.0, 0.45, 0.04)
WHITE = (0.85, 0.85, 0.83)


def srgb(r, g, b):
    return tuple((c / 255) ** 2.2 for c in (r, g, b))


class Kit:
    """Named parts plus the shared truck pieces (cab, wheels, chassis, rear)."""

    def __init__(self, paint):
        self.P = hf.Parts()
        self.paint = paint

    def __call__(self, name):
        colours = {
            "Body": (self.paint, 0.35),
            "Glass": (GLASS, 0.05),
            "Detail": (DARK, 0.6),
            "Trim": (CHROME, 0.25),
            "Chassis": (CHASSIS, 0.7),
            "Wheels": (RUBBER, 0.9),
            "Rims": (CHROME, 0.3),
            "Headlights": (HEAD, 0.2),
            "Taillights": (TAIL, 0.3),
            "Glow": (AMBER, 0.3),
            "StopArm": ((0.6, 0.01, 0.01), 0.4),
            "Ladder": (CHROME, 0.3),
        }
        colour, rough = colours.get(name, (WHITE, 0.5))
        return self.P(name, colour, rough)

    def part(self, name, colour, rough=0.5):
        return self.P(name, colour, rough)

    # ---------------------------------------------------------------- cab
    def cab(self, y0, depth, hw, z0, z1, hood=0.0, rake=0.6, crew=False):
        """Cab from y0 (front face) back `depth`; floor z0 (chassis top), roof z1.
        hood > 0: a bonnet in front of the windscreen (conventional / van nose)."""
        body, glass, det, trim = self("Body"), self("Glass"), self("Detail"), self("Trim")
        if hood > 0:
            zh = z0 + 1.7
            prof = [(y0, z0 - 0.3), (y0, zh), (y0 + 0.5, zh + 0.25), (y0 + hood, zh + 0.5), (y0 + hood + rake, z1 - 0.15), (y0 + hood + rake + 0.3, z1), (y0 + depth, z1), (y0 + depth, z0 - 0.3)]
            ws_a, ws_b = Vector((y0 + hood, zh + 0.5)), Vector((y0 + hood + rake, z1 - 0.15))
            grille_top = zh - 0.15
        else:
            zm = z0 + 1.9
            prof = [(y0, z0 - 0.3), (y0, zm), (y0 + rake, z1 - 0.35), (y0 + rake + 0.4, z1), (y0 + depth, z1), (y0 + depth, z0 - 0.3)]
            ws_a, ws_b = Vector((y0, zm)), Vector((y0 + rake, z1 - 0.35))
            grille_top = zm - 0.25
        merge(body, s_prism_x(prof, -hw, hw, bevel=0.22))
        # Windscreen (two panes with a centre post on big cabs) on the raked front.
        d = ws_b - ws_a
        n = Vector((0, -d.y, d.x)).normalized()  # (x, y, z): out and up
        n = Vector((0, -abs(n.y), abs(n.z)))
        a = Vector((0, ws_a.x, ws_a.y))
        dd = Vector((0, d.x, d.y))
        p0, p1 = a + dd * 0.08, a + dd * 0.9
        span = hw - 0.4
        merge(glass, s_slab(Vector((-span, 0, 0)) + p0, Vector((span, 0, 0)) + p0, Vector((span, 0, 0)) + p1, Vector((-span, 0, 0)) + p1, n, 0.0, 0.05))
        merge(det, s_slab(Vector((-0.06, 0, 0)) + p0, Vector((0.06, 0, 0)) + p0, Vector((0.06, 0, 0)) + p1, Vector((-0.06, 0, 0)) + p1, n, 0.04, 0.08))
        # Sun visor over the windscreen, wipers.
        top = a + dd * 0.97
        merge(det, s_box((-span, top.y - 0.25, top.z), (span, top.y + 0.2, top.z + 0.18), 0.05))
        for s in (-1, 1):
            w0 = a + dd * 0.12 + Vector((s * 0.4, 0, 0))
            merge(det, s_tube(w0 + n * 0.08, w0 + n * 0.08 + Vector((s * 1.6, 0, 0)) + dd * 0.25, 0.04, 4))
        # Side windows and doors.
        y_glass0 = max(ws_a.x, ws_b.x) + 0.25 if hood == 0 else ws_b.x + 0.2
        zw0 = (ws_a.y + 0.25) if hood > 0 else z0 + 2.4
        y_door1 = y0 + depth - (1.6 if not crew else depth * 0.5)
        for s in (-1, 1):
            xa, xb = sorted((s * hw, s * (hw + 0.05)))
            merge(glass, s_box((xa, y_glass0, zw0), (xb, y_door1 - 0.2, z1 - 0.45)))
            if crew:
                merge(glass, s_box((xa, y_door1 + 0.25, zw0), (xb, y0 + depth - 0.5, z1 - 0.45)))
            # door seams, handle, step
            for yy in ((y_glass0 - 0.1, y_door1) if not crew else (y_glass0 - 0.1, y_door1, y0 + depth - 0.3)):
                merge(det, s_box((xa - 0.01, yy - 0.04, z0 + 0.1), (xb + 0.01, yy + 0.04, z1 - 0.4)))
            merge(trim, s_box((xa - 0.03, y_door1 - 0.75, zw0 - 0.55), (xb + 0.03, y_door1 - 0.3, zw0 - 0.42)))
            xs0, xs1 = sorted((s * (hw - 0.6), s * (hw + 0.05)))
            merge(trim, s_box((xs0, y_glass0, z0 - 0.75), (xs1, y_door1 - 0.1, z0 - 0.62)))
            # mirror: arm + tall head
            ym = y0 + (hood + 0.4 if hood > 0 else 0.6)
            merge(det, s_tube((s * hw, ym + 0.3, zw0 + 0.2), (s * (hw + 0.85), ym - 0.1, zw0 + 0.6), 0.05, 5))
            merge(det, s_box((s * (hw + 0.85) - 0.14, ym - 0.3, zw0 - 0.2), (s * (hw + 0.85) + 0.14, ym + 0.05, zw0 + 1.3), 0.05))
        # Grille, headlights, bumper, fog lamps.
        gz0 = z0 - 0.1
        merge(det, s_box((-hw + 1.1, y0 - 0.06, gz0), (hw - 1.1, y0 + 0.1, grille_top)))
        k = 5
        for i in range(k):
            zz = gz0 + 0.15 + (grille_top - gz0 - 0.3) * i / (k - 1)
            merge(trim, s_box((-hw + 1.15, y0 - 0.12, zz - 0.05), (hw - 1.15, y0 - 0.04, zz + 0.05)))
        merge(trim, s_box((-hw + 1.0, y0 - 0.1, grille_top - 0.02), (hw - 1.0, y0 + 0.05, grille_top + 0.12)))
        head = self("Headlights")
        for s in (-1, 1):
            xa, xb = sorted((s * (hw - 0.25), s * (hw - 1.0)))
            merge(trim, s_box((xa - 0.05, y0 - 0.1, z0 + 0.15), (xb + 0.05, y0 + 0.05, z0 + 0.85), 0.03))
            merge(head, s_box((xa, y0 - 0.14, z0 + 0.22), (xb, y0 - 0.06, z0 + 0.78)))
            xa, xb = sorted((s * (hw - 0.05), s * (hw + 0.02)))
            merge(self("Glow"), s_box((xa, y0 + 0.2, z0 + 0.3), (xb, y0 + 0.6, z0 + 0.6)))
        merge(det, s_box((-hw - 0.05, y0 - 0.45, z0 - 1.25), (hw + 0.05, y0 + 0.25, z0 - 0.25), 0.1))
        for s in (-1, 1):
            merge(head, s_cyl(0.18, 0.08, "Y", 12), T(s * (hw - 0.8), y0 - 0.47, z0 - 0.75))
        # Roof marker lamps.
        glow = self("Glow")
        roof_y = (ws_b.x + 0.5) if hood == 0 else ws_b.x + 0.5
        for i in range(5):
            x = -1.2 + i * 0.6
            merge(glow, s_box((x - 0.12, roof_y - 0.1, z1), (x + 0.12, roof_y + 0.1, z1 + 0.12)))
        return y0 + depth

    # ---------------------------------------------------------------- running gear
    def chassis(self, y0, y1, z_top, hw=1.6):
        ch = self("Chassis")
        for s in (-1, 1):
            xa, xb = sorted((s * (hw - 0.45), s * hw))
            merge(ch, s_box((xa, y0, z_top - 0.9), (xb, y1, z_top)))
        merge(ch, s_box((-hw, y0, z_top - 0.4), (hw, y1, z_top - 0.1)))

    def wheels(self, axles, track, r=1.6, width=0.95, dual=()):
        tyres, rims, det = self("Wheels"), self("Rims"), self("Detail")
        for y in axles:
            for s in (-1, 1):
                if y in dual:
                    for off in (0, -1.0):
                        x = s * (track + off)
                        hf.treaded_wheel(tyres, rims, (x, y, r), r, width, s, rim_r=r * 0.62, blocks=14)
                else:
                    hf.treaded_wheel(tyres, rims, (s * track, y, r), r, width, s, rim_r=r * 0.62, blocks=14)
                # hub cover / axle
                merge(det, s_cyl(r * 0.25, 0.3, "X", 10), T(s * (track - 0.6), y, r))

    def arch(self, y, hw, r, z_top=None, part="Detail"):
        """Black wheel-arch flare (U over the wheel) on both sides."""
        bm = self(part)
        zc = r
        for s in (-1, 1):
            xa, xb = sorted((s * (hw - 0.6), s * (hw + 0.08)))
            pts = []
            for i in range(9):
                a = math.pi * i / 8
                pts.append((y + math.cos(a) * (r + 0.25), zc + math.sin(a) * (r + 0.25)))
            for (ya, za), (yb, zb) in zip(pts, pts[1:]):
                prof = [(ya, za), (yb, zb), (yb + (yb - y) * 0.12, zb + (zb - zc) * 0.12), (ya + (ya - y) * 0.12, za + (za - zc) * 0.12)]
                merge(bm, s_prism_x(prof, xa, xb))

    def mudflaps(self, ys, hw):
        det = self("Detail")
        for y in ys:
            for s in (-1, 1):
                xa, xb = sorted((s * (hw - 1.4), s * (hw - 0.2)))
                merge(det, s_box((xa, y, 0.35), (xb, y + 0.08, 2.0)))

    def rear(self, y1, hw, z0, lamps_z=None):
        """Rear bumper, light clusters, reflectors."""
        det, tail, glow = self("Detail"), self("Taillights"), self("Glow")
        lz = lamps_z or z0 - 0.2
        merge(det, s_box((-hw + 0.1, y1 - 0.3, z0 - 1.1), (hw - 0.1, y1 + 0.15, z0 - 0.5), 0.05))
        for s in (-1, 1):
            xa, xb = sorted((s * (hw - 0.3), s * (hw - 1.4)))
            merge(det, s_box((xa - 0.05, y1 + 0.1, lz - 0.05), (xb + 0.05, y1 + 0.2, lz + 0.55)))
            ta, tb = sorted((s * (hw - 0.35), s * (hw - 0.85)))
            merge(tail, s_box((ta, y1 + 0.18, lz), (tb, y1 + 0.26, lz + 0.5)))
            ga, gb = sorted((s * (hw - 0.9), s * (hw - 1.3)))
            merge(glow, s_box((ga, y1 + 0.18, lz), (gb, y1 + 0.26, lz + 0.5)))

    def side_markers(self, y0, y1, hw, z, n):
        glow = self("Glow")
        for i in range(n):
            y = y0 + (y1 - y0) * (i + 0.5) / n
            for s in (-1, 1):
                xa, xb = sorted((s * hw, s * (hw + 0.06)))
                merge(glow, s_box((xa, y - 0.15, z - 0.1), (xb, y + 0.15, z + 0.1)))

    def finish(self):
        return self.P.finish()


# -------------------------------------------------------------------- vehicles
# Wheel radius 1.6 (about 1 m tyres), chassis top 2.4, cab roof ~9.


def box_truck():
    k = Kit(srgb(235, 235, 232))
    L, hw = 22.0, 3.7
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.45, 5.6, hw, 2.6, 8.4, rake=0.7)
    k.chassis(cab_end - 1, y1 - 0.3, 2.6)
    body = k("Body")
    bx0 = cab_end + 0.25
    merge(body, s_box((-hw - 0.05, bx0, 2.7), (hw + 0.05, y1 - 0.2, 10.6), 0.12))
    det, trim = k("Detail"), k("Trim")
    # Box: corner posts, top / bottom rails, side ribs, roller door.
    for s in (-1, 1):
        for yy in (bx0, y1 - 0.2):
            merge(trim, s_box((s * (hw + 0.07) - 0.12, yy - 0.12, 2.7), (s * (hw + 0.07) + 0.12, yy + 0.12, 10.6)))
        xa, xb = sorted((s * (hw + 0.05), s * (hw + 0.1)))
        for z in (2.7, 10.45):
            merge(trim, s_box((xa, bx0, z), (xb, y1 - 0.2, z + 0.15)))
        for i in range(1, 8):
            y = bx0 + (y1 - 0.2 - bx0) * i / 8
            merge(det, s_box((xa, y - 0.05, 2.85), (xb, y + 0.05, 10.4)))
    doors = k.part("Doors", srgb(200, 202, 206), 0.45)
    merge(doors, s_box((-hw + 0.3, y1 - 0.2, 3.0), (hw - 0.3, y1 - 0.12, 10.3)))
    for i in range(12):
        z = 3.2 + i * 0.6
        merge(det, s_box((-hw + 0.3, y1 - 0.14, z), (hw - 0.3, y1 - 0.08, z + 0.05)))
    merge(trim, s_box((-0.4, y1 - 0.2, 3.3), (0.4, y1 - 0.02, 3.55)))
    # Side skirt guards (under-run bars) and fuel tank.
    for s in (-1, 1):
        xa, xb = sorted((s * (hw - 0.1), s * hw))
        for z in (1.3, 2.0):
            merge(trim, s_box((xa, bx0 + 3.2, z), (xb, y1 - 4.7, z + 0.15)))
    merge(trim, s_cyl(0.7, 2.4, "Y", 16), T(-2.6, cab_end + 1.5, 1.7))
    k.side_markers(bx0, y1, hw + 0.05, 3.1, 4)
    axles = (y0 + 3.6, y1 - 4.2)
    k.wheels(axles, 3.05, dual=(axles[1],))
    k.arch(axles[0], hw, 1.6)
    k.mudflaps((axles[1] + 1.8,), hw)
    k.rear(y1 - 0.1, hw, 2.6)
    return k.finish()


def oil_tanker():
    k = Kit(srgb(200, 204, 212))
    L, hw = 26.0, 3.7
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.45, 5.2, hw, 2.6, 8.8, rake=0.6)
    livery = k.part("Livery", srgb(190, 25, 25), 0.4)
    det, trim, body = k("Detail"), k("Trim"), k("Body")
    for s in (-1, 1):  # cab stripe
        xa, xb = sorted((s * (hw + 0.02), s * (hw + 0.06)))
        merge(livery, s_box((xa, y0 + 1.8, 4.6), (xb, cab_end - 0.25, 5.0)))
    # Exhaust stacks + air deflector behind the cab.
    for s in (-1, 1):
        merge(trim, s_cyl(0.2, 6.0, "Z", 12), T(s * 3.1, cab_end + 0.2, 6.6))
    merge(body, s_prism_x([(cab_end - 0.3, 8.8), (cab_end + 0.6, 9.9), (cab_end + 0.6, 8.8)], -hw + 0.5, hw - 0.5, 0.05))
    # Tractor chassis, fifth wheel, trailer frame.
    k.chassis(cab_end - 1, y1 - 0.3, 2.6)
    merge(det, s_cyl(1.3, 0.3, "Z", 18), T(0, cab_end + 2.3, 2.75))
    # Tank: an oval barrel (superellipse loft) with dished end caps.
    t0, t1, zc, rx, rz = cab_end + 1.3, y1 - 0.5, 6.1, 3.65, 3.0
    rings = [hf.superellipse(0, y, rx, zc - rz, zc + rz, n=28, p=2.3) for y in (t0, t0 + 0.4, t1 - 0.4, t1)]
    rings[0] = hf.superellipse(0, t0, rx - 0.3, zc - rz + 0.3, zc + rz - 0.3, n=28, p=2.3)
    rings[-1] = hf.superellipse(0, t1, rx - 0.3, zc - rz + 0.3, zc + rz - 0.3, n=28, p=2.3)
    merge(body, hf.s_loft(rings))
    for y in [t0 + 0.6 + (t1 - t0 - 1.2) * i / 4 for i in range(5)]:
        band = [hf.superellipse(0, y + d, rx + 0.06, zc - rz - 0.06, zc + rz + 0.06, n=28, p=2.3) for d in (0, 0.18)]
        merge(trim, hf.s_loft(band))
    # Top walkway, hatches, hand rail.
    merge(det, s_box((-0.6, t0 + 1.0, zc + rz - 0.05), (0.6, t1 - 1.0, zc + rz + 0.12)))
    for i in range(4):
        y = t0 + 2.5 + i * (t1 - t0 - 5) / 3
        merge(trim, s_cyl(0.55, 0.3, "Z", 14), T(0, y, zc + rz + 0.2))
    for s in (-1, 1):
        for y in (t0 + 1.2, t1 - 1.2):
            merge(trim, s_tube((s * 0.8, y, zc + rz), (s * 0.8, y, zc + rz + 0.9), 0.05, 5))
        merge(trim, s_tube((s * 0.8, t0 + 1.2, zc + rz + 0.9), (s * 0.8, t1 - 1.2, zc + rz + 0.9), 0.05, 5))
    # Hazard placards (red / white diamonds) on the sides and the back, red stripe.
    for s in (-1, 1):
        xa = s * (rx + 0.04)
        for y in (t0 + 3.0, t1 - 3.0):
            d = bmesh.new()
            pts = [(0, 0.75), (0.75, 0), (0, -0.75), (-0.75, 0)]
            vs = [d.verts.new((xa, y + u, zc + v)) for u, v in pts]
            vs2 = [d.verts.new((xa + s * 0.05, y + u, zc + v)) for u, v in pts]
            d.faces.new(vs)
            d.faces.new(list(reversed(vs2)))
            for i in range(4):
                j = (i + 1) % 4
                d.faces.new([vs[i], vs[j], vs2[j], vs2[i]])
            merge(livery, d)
        xa, xb = sorted((s * (rx - 0.15), s * (rx + 0.06)))
        merge(livery, s_box((xa, t0 + 0.8, zc - 1.2), (xb, t1 - 0.8, zc - 0.9)))
    merge(livery, s_box((-0.6, t1 + 0.05, zc - 0.6), (0.6, t1 + 0.12, zc + 0.6)))
    # Rear ladder, valves and hose tubes along the frame.
    for s in (-1, 1):
        merge(trim, s_tube((s * 0.45, t1 + 0.2, 2.8), (s * 0.45, t1 + 0.2, zc + rz), 0.05, 5))
    for i in range(7):
        merge(trim, s_tube((-0.45, t1 + 0.2, 3.2 + i * 0.9), (0.45, t1 + 0.2, 3.2 + i * 0.9), 0.04, 4))
    for s in (-1, 1):
        merge(det, s_cyl(0.25, 9.0, "Y", 10), T(s * 3.1, (t0 + t1) / 2 + 1, 2.6))
        merge(trim, s_cyl(0.7, 2.0, "Y", 16), T(s * 2.6, cab_end + 0.9, 1.75))
    axles = (y0 + 3.4, cab_end + 2.0, cab_end + 3.6, y1 - 5.0, y1 - 3.4)
    k.wheels(axles, 3.05, dual=axles[1:])
    k.arch(axles[0], hw, 1.6)
    k.mudflaps((axles[2] + 1.75, y1 - 1.6), hw)
    k.rear(y1 - 0.1, hw, 2.6)
    k.side_markers(t0, t1, rx, zc - 2.0, 5)
    return k.finish()


def lower_sides(k, y_a, y_b, hw, z0, z1, axles, r):
    """Lower body between z0 and z1 with open wheel wells round each axle (dark well behind)."""
    body, det = k("Body"), k("Detail")
    cuts = sorted((y - r - 0.3, y + r + 0.3) for y in axles)
    y = y_a
    for a, b in cuts:
        if a > y:
            merge(body, s_box((-hw, y, z0), (hw, a, z1), 0.12))
        merge(det, s_box((-hw + 1.0, a, z0), (hw - 1.0, b, z1)))
        y = b
    if y < y_b:
        merge(body, s_box((-hw, y, z0), (hw, y_b, z1), 0.12))
    for yc in axles:
        k.arch(yc, hw, r)


def bus_windows(k, y_a, y_b, hw, z0, z1, n, skip=()):
    glass, det = k("Glass"), k("Detail")
    for s in (-1, 1):
        xa, xb = sorted((s * hw, s * (hw + 0.06)))
        merge(det, s_box((xa - s * 0.02, y_a - 0.1, z0 - 0.12), (xb, y_b + 0.1, z1 + 0.12)))
        xa, xb = sorted((s * (hw + 0.04), s * (hw + 0.1)))
        for i in range(n):
            if i in skip:
                continue
            ya = y_a + (y_b - y_a) * i / n + 0.08
            yb = y_a + (y_b - y_a) * (i + 1) / n - 0.08
            merge(glass, s_box((xa, ya, z0), (xb, yb, z1)))


def city_bus():
    k = Kit(srgb(242, 244, 247))
    L, hw = 28.0, 3.85
    y0, y1 = -L / 2, L / 2
    body, glass, det, trim = k("Body"), k("Glass"), k("Detail"), k("Trim")
    livery = k.part("Livery", srgb(20, 90, 200), 0.4)
    # Low-floor shell: a rounded box, the front face raked back over the windscreen.
    prof = [(y0, 3.3), (y0, 5.0), (y0 + 0.5, 10.0), (y0 + 0.9, 10.4), (y1 - 0.3, 10.4), (y1, 9.8), (y1, 3.3)]
    merge(body, s_prism_x(prof, -hw, hw, bevel=0.35))
    axles = (y0 + 5.2, y1 - 7.0)
    lower_sides(k, y0, y1, hw, 1.1, 3.4, axles, 1.5)
    # Big windscreen + destination sign (lit).
    merge(glass, s_slab((-hw + 0.3, y0 - 0.02, 4.0), (hw - 0.3, y0 - 0.02, 4.0), (hw - 0.3, y0 + 0.42, 9.0), (-hw + 0.3, y0 + 0.42, 9.0), (0, -1, 0.09), 0.0, 0.05))
    merge(det, s_slab((-hw + 0.3, y0 + 0.44, 9.15), (hw - 0.3, y0 + 0.44, 9.15), (hw - 0.3, y0 + 0.52, 10.0), (-hw + 0.3, y0 + 0.52, 10.0), (0, -1, 0.09), 0.0, 0.06))
    merge(k("Glow"), s_slab((-hw + 0.7, y0 + 0.42, 9.3), (hw - 0.7, y0 + 0.42, 9.3), (hw - 0.7, y0 + 0.5, 9.85), (-hw + 0.7, y0 + 0.5, 9.85), (0, -1, 0.09), 0.0, 0.08))
    # Front: livery panel, headlights, bumper.
    merge(livery, s_box((-hw + 0.2, y0 - 0.06, 1.8), (hw - 0.2, y0 + 0.1, 3.7)))
    head = k("Headlights")
    for s in (-1, 1):
        xa, xb = sorted((s * (hw - 0.3), s * (hw - 1.3)))
        merge(head, s_box((xa, y0 - 0.12, 2.2), (xb, y0 - 0.04, 2.8), 0.03))
        merge(k("Glow"), s_box((xa, y0 - 0.1, 2.9), (xb, y0 - 0.04, 3.1)))
    merge(det, s_box((-hw - 0.02, y0 - 0.35, 0.9), (hw + 0.02, y0 + 0.4, 1.8), 0.12))
    # Side windows, livery band and skirt, doors (glass with frames) on the right (+x).
    bus_windows(k, y0 + 1.2, y1 - 1.0, hw, 5.0, 8.6, 8, skip=(0, 4))
    for s in (-1, 1):
        xa, xb = sorted((s * (hw + 0.02), s * (hw + 0.07)))
        merge(livery, s_box((xa, y0 + 0.4, 3.4), (xb, y1 - 0.4, 4.4)))
        merge(det, s_box((xa, y0 + 0.4, 1.05), (xb, y1 - 0.4, 1.6)))
    for yd in (y0 + 1.3, y0 + 1.2 + (y1 - y0 - 2.2) * 4 / 8 + 0.2):
        xa, xb = hw + 0.02, hw + 0.12
        merge(trim, s_box((xa, yd, 1.5), (xb, yd + 2.9, 9.0)))
        merge(glass, s_box((xb, yd + 0.15, 1.8), (xb + 0.04, yd + 1.4, 8.7)))
        merge(glass, s_box((xb, yd + 1.5, 1.8), (xb + 0.04, yd + 2.75, 8.7)))
    # Mirrors on stalks, roof AC pod, rear engine grille and lights.
    for s in (-1, 1):
        merge(det, s_tube((s * (hw - 0.3), y0 + 0.3, 9.6), (s * (hw + 0.6), y0 - 0.6, 9.0), 0.06, 5))
        merge(det, s_box((s * (hw + 0.6) - 0.15, y0 - 0.85, 7.3), (s * (hw + 0.6) + 0.15, y0 - 0.45, 9.0), 0.05))
    pod = k.part("RoofUnit", srgb(215, 218, 222), 0.5)
    merge(pod, s_box((-2.6, y0 + 7, 10.3), (2.6, y0 + 13, 11.2), 0.3))
    merge(det, s_box((-2.0, y0 + 8, 11.19), (2.0, y0 + 12, 11.25)))
    merge(det, s_box((-hw + 0.5, y1 - 0.05, 2.0), (hw - 0.5, y1 + 0.05, 4.2)))
    for i in range(8):
        merge(trim, s_box((-hw + 0.6, y1 + 0.04, 2.15 + i * 0.25), (hw - 0.6, y1 + 0.09, 2.25 + i * 0.25)))
    merge(glass, s_box((-hw + 0.4, y1 - 0.02, 6.0), (hw - 0.4, y1 + 0.04, 9.0)))
    tail = k("Taillights")
    for s in (-1, 1):
        xa, xb = sorted((s * (hw - 0.15), s * (hw - 0.6)))
        merge(tail, s_box((xa, y1 - 0.05, 4.6), (xb, y1 + 0.08, 6.6)))
    merge(det, s_box((-hw, y1 - 0.4, 0.9), (hw, y1 + 0.3, 1.8), 0.12))
    k.wheels(axles, hw - 0.55, r=1.5, dual=(axles[1],))
    return k.finish()


def school_bus():
    k = Kit(srgb(255, 184, 0))
    L, hw = 24.0, 3.7
    y0, y1 = -L / 2, L / 2
    body, det, glass = k("Body"), k("Detail"), k("Glass")
    # Bonnet + body: conventional nose, then the tall rounded-roof box.
    hood = [(y0 + 0.4, 1.5), (y0 + 0.4, 4.4), (y0 + 1.0, 5.0), (y0 + 3.6, 5.3), (y0 + 3.6, 1.5)]
    merge(body, s_prism_x(hood, -2.6, 2.6, 0.25))
    roof = [(y0 + 3.4, 3.4), (y0 + 3.4, 5.4), (y0 + 3.9, 9.4), (y0 + 4.3, 10.0), (y1 - 0.3, 10.0), (y1, 9.4), (y1, 3.4)]
    merge(body, s_prism_x(roof, -hw, hw, 0.35))
    axles = (y0 + 2.2, y1 - 5.2)
    lower_sides(k, y0 + 3.4, y1, hw, 1.5, 3.5, axles[1:], 1.5)
    for s in (-1, 1):  # front fenders
        xa, xb = sorted((s * 2.5, s * 3.6))
        merge(body, s_prism_x([(y0 + 0.9, 3.0), (y0 + 1.3, 3.9), (y0 + 3.5, 4.0), (y0 + 3.5, 3.0)], xa, xb, 0.12))
    # Grille, headlights, black bumper.
    merge(det, s_box((-1.8, y0 + 0.32, 1.9), (1.8, y0 + 0.45, 4.2)))
    for i in range(6):
        merge(k("Trim"), s_box((-1.75, y0 + 0.28, 2.0 + i * 0.4), (1.75, y0 + 0.34, 2.1 + i * 0.4)))
    for s in (-1, 1):
        merge(k("Trim"), s_cyl(0.42, 0.2, "Y", 16), T(s * 3.0, y0 + 0.85, 3.45))
        merge(k("Headlights"), s_cyl(0.34, 0.08, "Y", 16), T(s * 3.0, y0 + 0.72, 3.45))
    merge(det, s_box((-hw, y0 - 0.1, 1.1), (hw, y0 + 0.45, 2.0), 0.08))
    # Windscreen, split; warning lamps above it (amber outer, red inner) both ends.
    merge(glass, s_slab((-hw + 0.35, y0 + 3.45, 5.6), (hw - 0.35, y0 + 3.45, 5.6), (hw - 0.35, y0 + 3.85, 9.1), (-hw + 0.35, y0 + 3.85, 9.1), (0, -1, 0.11), 0.0, 0.05))
    merge(det, s_slab((-0.06, y0 + 3.45, 5.6), (0.06, y0 + 3.45, 5.6), (0.06, y0 + 3.85, 9.1), (-0.06, y0 + 3.85, 9.1), (0, -1, 0.11), 0.04, 0.08))
    for yy, nrm in ((y0 + 4.0, -1), (y1 + 0.02, 1)):
        for s in (-1, 1):
            for xx, part in ((2.6, "Glow"), (1.6, "Taillights")):
                merge(det, s_cyl(0.42, 0.14, "Y", 14), T(s * xx, yy + nrm * 0.04, 9.55))
                merge(k(part), s_cyl(0.3, 0.12, "Y", 14), T(s * xx, yy + nrm * 0.1, 9.55))
    # Side windows (9 bays), three black rub rails, mirrors.
    bus_windows(k, y0 + 4.6, y1 - 1.0, hw, 6.0, 8.6, 9)
    for s in (-1, 1):
        xa, xb = sorted((s * (hw + 0.02), s * (hw + 0.1)))
        for z in (2.6, 4.0, 5.4):
            merge(det, s_box((xa, y0 + 3.7, z), (xb, y1 - 0.2, z + 0.22)))
        merge(det, s_tube((s * 2.4, y0 + 1.2, 5.0), (s * 3.2, y0 + 0.6, 6.4), 0.05, 5))
        merge(det, s_box((s * 3.2 - 0.12, y0 + 0.45, 5.7), (s * 3.2 + 0.12, y0 + 0.75, 7.0), 0.05))
    # Entry door (right) and the folding STOP arm (left).
    merge(k("Trim"), s_box((hw + 0.02, y0 + 4.0, 1.6), (hw + 0.1, y0 + 6.2, 9.0)))
    merge(glass, s_box((hw + 0.1, y0 + 4.15, 2.2), (hw + 0.14, y0 + 6.05, 8.7)))
    stop = k("StopArm")
    oct_ = [(math.cos(math.pi / 8 + i * math.pi / 4) * 0.85, math.sin(math.pi / 8 + i * math.pi / 4) * 0.85) for i in range(8)]
    d = bmesh.new()
    xa = -hw - 0.1
    vs = [d.verts.new((xa, y0 + 5.3 + u, 7.2 + v)) for u, v in oct_]
    vs2 = [d.verts.new((xa - 0.06, y0 + 5.3 + u, 7.2 + v)) for u, v in oct_]
    d.faces.new(vs)
    d.faces.new(list(reversed(vs2)))
    for i in range(8):
        j = (i + 1) % 8
        d.faces.new([vs[i], vs[j], vs2[j], vs2[i]])
    merge(stop, d)
    merge(det, s_box((-hw - 0.12, y0 + 6.1, 7.0), (-hw, y0 + 6.4, 7.4)))
    # Rear: emergency door, lights, bumper.
    merge(det, s_box((-1.3, y1 - 0.02, 2.0), (1.3, y1 + 0.06, 9.0)))
    merge(glass, s_box((-1.1, y1 + 0.04, 6.0), (1.1, y1 + 0.1, 8.6)))
    merge(glass, s_box((-hw + 0.4, y1 + 0.02, 6.4), (-1.6, y1 + 0.08, 8.6)))
    merge(glass, s_box((1.6, y1 + 0.02, 6.4), (hw - 0.4, y1 + 0.08, 8.6)))
    k.rear(y1, hw, 3.3, lamps_z=3.4)
    k.chassis(y0 + 1, y1 - 1, 1.6)
    k.wheels(axles, hw - 0.55, r=1.5, dual=(axles[1],))
    return k.finish()


def garbage_truck():
    k = Kit(srgb(26, 115, 38))
    L, hw = 22.0, 3.8
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.45, 4.8, hw, 2.4, 8.6, rake=0.4, crew=True)
    k.chassis(cab_end - 1, y1 - 0.5, 2.4)
    body, det, trim = k("Body"), k("Detail"), k("Trim")
    livery = k.part("Livery", srgb(235, 235, 230), 0.5)
    # Compactor body: tall box, the hopper at the back slopes in, the tailgate rakes.
    c0 = cab_end + 0.6
    prof = [(c0, 2.6), (c0, 10.6), (y1 - 4.2, 10.6), (y1 - 3.6, 10.9), (y1 - 0.2, 9.8), (y1, 4.2), (y1 - 0.8, 2.0), (y1 - 4.2, 2.6)]
    merge(body, s_prism_x(prof, -hw, hw, 0.15))
    for s in (-1, 1):
        xa, xb = sorted((s * (hw + 0.02), s * (hw + 0.07)))
        merge(livery, s_box((xa, c0 + 0.4, 5.6), (xb, y1 - 4.5, 6.4)))
        for i in range(1, 6):  # vertical body ribs
            y = c0 + (y1 - 4.2 - c0) * i / 6
            merge(det, s_box((xa - s * 0.02, y - 0.08, 2.7), (xb + s * 0.03, y + 0.08, 10.5)))
        merge(det, s_box((xa, y1 - 4.25, 2.6), (xb + s * 0.05, y1 - 3.95, 10.7)))  # tailgate seam
    # Tailgate hydraulics, hopper lip, rear lights; side lifter arms for wheelie bins.
    for s in (-1, 1):
        merge(trim, s_tube((s * (hw + 0.15), y1 - 4.6, 4.0), (s * (hw + 0.15), y1 - 3.0, 10.2), 0.13, 8))
    merge(det, s_box((-hw + 0.3, y1 - 0.9, 2.0), (hw - 0.3, y1 + 0.1, 3.3), 0.08))
    merge(det, s_box((-hw + 0.5, y1 - 0.05, 3.6), (hw - 0.5, y1 + 0.1, 6.0)))
    for s in (-1, 1):
        xx = s * 1.4
        merge(trim, s_box((xx - 0.6, y1 + 0.1, 2.3), (xx + 0.6, y1 + 0.35, 2.55)))
        merge(trim, s_tube((xx, y1 + 0.25, 2.5), (xx, y1 + 0.25, 4.0), 0.08, 6))
    merge(k("Glow"), s_cyl(0.3, 0.4, "Z", 12), T(0, cab_end - 1.0, 8.8))
    merge(k("Glow"), s_cyl(0.3, 0.4, "Z", 12), T(0, y1 - 1.6, 10.6))
    k.rear(y1 - 0.2, hw, 2.6, lamps_z=6.4)
    axles = (y0 + 3.4, y1 - 6.4, y1 - 4.8)
    k.wheels(axles, 3.05, dual=axles[1:])
    k.arch(axles[0], hw, 1.6)
    k.mudflaps((axles[2] + 1.75,), hw)
    k.side_markers(c0, y1 - 4.3, hw + 0.05, 3.0, 3)
    return k.finish()


def cement_mixer():
    k = Kit(srgb(217, 217, 209))
    L, hw = 22.0, 3.8
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.45, 4.6, hw, 2.6, 8.6, rake=0.6)
    k.chassis(cab_end - 1, y1 - 0.4, 2.6)
    body, det, trim = k("Body"), k("Detail"), k("Trim")
    livery = k.part("Livery", srgb(235, 110, 20), 0.5)
    # Drum: lathe profile (pear shape) lying along Y, tilted up toward the back.
    prof = [(0.0, 0.0), (1.2, 0.05), (2.6, 1.0), (3.3, 3.2), (3.4, 5.6), (3.0, 7.8), (2.0, 9.6), (1.15, 10.4), (1.0, 10.7), (0.0, 10.7)]
    tilt = 13.0
    base = Vector((0, cab_end + 1.0, 6.0))
    m = T(*base) @ R("X", -90 + tilt)
    merge(body, s_lathe(prof, seg=24), m)
    # Spiral stripes on the drum (orange bands following the drum surface).
    for k_ in range(3):
        for i in range(10):
            t = i / 10
            h = 1.6 + t * 7.5
            r = 3.2 if h < 7.8 else 2.7
            a = (k_ * math.tau / 3) + t * math.tau * 0.9
            p = m @ Vector((math.cos(a) * (r + 0.05), math.sin(a) * (r + 0.05), h))
            q_h = 1.6 + (t + 0.1) * 7.5
            q_r = 3.2 if q_h < 7.8 else 2.7
            qa = (k_ * math.tau / 3) + (t + 0.1) * math.tau * 0.9
            q = m @ Vector((math.cos(qa) * (q_r + 0.05), math.sin(qa) * (q_r + 0.05), q_h))
            merge(livery, s_tube(p, q, 0.22, 5))
    # Drum rings, rollers and pedestal, chute and hopper at the back, water tank, ladder.
    for h in (1.2, 9.9):
        rr = 2.3 if h < 2 else 1.25
        merge(det, s_cyl(rr + 0.12, 0.3, "Z", 24), m @ T(0, 0, h))
    merge(det, s_box((-1.3, cab_end + 0.2, 2.6), (1.3, cab_end + 1.4, 6.5), 0.08))
    top = m @ Vector((0, 0, 10.7))
    merge(det, s_box((-1.2, top.y - 0.4, 2.6), (1.2, top.y + 0.4, top.z - 1.4), 0.08))
    merge(trim, s_cyl(1.0, 1.2, "Z", 16, r2=0.5), T(0, top.y + 0.2, top.z + 0.3))
    merge(trim, s_tube((0, top.y + 0.5, top.z - 1.2), (0, y1 + 1.4, 3.6), 0.4, 8))
    merge(k.part("WaterTank", srgb(60, 120, 200), 0.4), s_cyl(0.9, 2.2, "Y", 16), T(0, cab_end + 0.4, 9.0))
    for s in (-1, 1):
        merge(trim, s_tube((s * 0.5, y1 - 0.6, 2.6), (s * 0.5, y1 - 0.9, 9.5), 0.05, 5))
    for i in range(7):
        merge(trim, s_tube((-0.5, y1 - 0.6 - i * 0.04, 3.2 + i * 0.9), (0.5, y1 - 0.6 - i * 0.04, 3.2 + i * 0.9), 0.04, 4))
    axles = (y0 + 3.4, y1 - 6.6, y1 - 4.9, y1 - 3.2)
    k.wheels(axles, 3.05, dual=axles[1:])
    k.arch(axles[0], hw, 1.6)
    k.mudflaps((axles[3] + 1.75,), hw)
    k.rear(y1 - 0.4, hw, 2.6)
    return k.finish()


def ambulance():
    k = Kit(srgb(240, 240, 236))
    L, hw = 18.0, 3.7
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.35, 5.6, hw - 0.3, 2.0, 7.6, hood=2.2, rake=1.1)
    k.chassis(cab_end - 2, y1 - 0.3, 2.0)
    body, det, glass = k("Body"), k("Detail"), k("Glass")
    stripe = k.part("Stripe", srgb(210, 20, 20), 0.4)
    # Box module, taller and wider than the cab, with a cab-over peak.
    b0 = cab_end - 0.1
    merge(body, s_box((-hw, b0, 2.1), (hw, y1 - 0.2, 10.4), 0.2))
    merge(body, s_prism_x([(b0, 8.2), (b0 - 1.4, 9.0), (b0 - 1.4, 10.2), (b0, 10.4)], -hw + 0.3, hw - 0.3, 0.1))
    for s in (-1, 1):
        xa, xb = sorted((s * (hw + 0.02), s * (hw + 0.06)))
        merge(stripe, s_box((xa, y0 + 1.0, 4.6), (xb, y1 - 0.3, 5.2)))
        merge(stripe, s_box((xa, b0 + 2.2, 6.9), (xb, b0 + 4.2, 7.5)))  # star-of-life cross
        merge(stripe, s_box((xa, b0 + 2.9, 6.2), (xb, b0 + 3.5, 8.2)))
        merge(glass, s_box((xa, b0 + 5.2, 6.2), (xb, b0 + 6.8, 8.2)))
        merge(k("Doors") if False else det, s_box((xa - s * 0.01, b0 + 0.6, 2.3), (xb + s * 0.01, b0 + 0.7, 9.6)))
    # Light bars: red flashers on the module corners, white on the cab peak (Client/CarLights).
    la, lb, lb2 = k.part("LightBarA", (0.9, 0.05, 0.05), 0.3), k.part("LightBarB", WHITE, 0.3), k.part("LightBarB2", WHITE, 0.3)
    for s in (-1, 1):
        merge(la, s_box((s * (hw - 0.2) - 0.35, b0 - 1.4, 10.0), (s * (hw - 0.2) + 0.35, b0 - 1.1, 10.5)))
        merge(la, s_box((s * (hw - 0.2) - 0.35, y1 - 0.5, 10.0), (s * (hw - 0.2) + 0.35, y1 - 0.15, 10.5)))
    merge(lb, s_box((-1.4, b0 - 1.45, 9.6), (-0.2, b0 - 1.3, 10.0)))
    merge(lb2, s_box((0.2, b0 - 1.45, 9.6), (1.4, b0 - 1.3, 10.0)))
    # Rear doors with windows, step, lights.
    merge(det, s_box((-0.05, y1 - 0.2, 2.4), (0.05, y1 - 0.1, 10.0)))
    for s in (-1, 1):
        merge(glass, s_box((s * 0.4, y1 - 0.2, 7.0), (s * 2.6, y1 - 0.12, 9.0)))
    merge(stripe, s_box((-hw + 0.2, y1 - 0.12, 4.6), (hw - 0.2, y1 - 0.08, 5.2)))
    merge(k("Trim"), s_box((-2.2, y1 - 0.2, 1.3), (2.2, y1 + 0.6, 1.5)))
    k.rear(y1 - 0.15, hw, 2.0, lamps_z=8.8)
    axles = (y0 + 2.9, y1 - 4.4)
    k.wheels(axles, 2.95, r=1.4, dual=(axles[1],))
    k.arch(axles[0], hw - 0.3, 1.4, part="Body")
    k.side_markers(b0, y1, hw, 2.6, 3)
    return k.finish()


def fire_truck():
    k = Kit(srgb(190, 18, 18))
    L, hw = 26.0, 3.75
    y0, y1 = -L / 2, L / 2
    cab_end = k.cab(y0 + 0.45, 7.2, hw, 2.6, 9.0, rake=0.5, crew=True)
    k.chassis(cab_end - 1, y1 - 0.3, 2.6)
    body, det, trim = k("Body"), k("Detail"), k("Trim")
    stripe = k.part("Stripe", srgb(240, 210, 60), 0.4)
    doors = k.part("Doors", srgb(200, 202, 206), 0.3)
    # Pump / locker body with roller-door lockers each side.
    b0 = cab_end + 0.2
    merge(body, s_box((-hw, b0, 2.0), (hw, y1 - 0.2, 8.4), 0.12))
    for s in (-1, 1):
        xa, xb = sorted((s * (hw + 0.01), s * (hw + 0.07)))
        for i in range(4):
            ya = b0 + 0.3 + i * (y1 - b0 - 0.8) / 4
            yb = ya + (y1 - b0 - 0.8) / 4 - 0.3
            if i == 3:
                yb -= 0
            merge(doors, s_box((xa, ya, 3.4), (xb, yb, 8.0)))
            for z in [3.6 + j * 0.45 for j in range(10)]:
                merge(det, s_box((xa + s * 0.03 if s > 0 else xa - 0.03, ya, z), (xb + (0.03 if s > 0 else 0), yb, z + 0.04)))
        merge(stripe, s_box((xa, y0 + 0.6, 2.7), (xb, y1 - 0.3, 3.2)))
        merge(trim, s_box((xa, b0, 8.3), (xb + s * 0.02, y1 - 0.2, 8.5)))
        merge(det, s_cyl(0.6, 0.6, "X", 14), T(s * (hw + 0.2), b0 - 0.5, 5.0))  # hose reel
    xa, xb = sorted(((hw + 0.02), (hw + 0.07)))
    merge(stripe, s_box((-hw + 0.2, y0 + 0.36, 3.0), (hw - 0.2, y0 + 0.44, 3.4)))
    # Ladder: turntable at the back, two rail sets with rungs running forward over the cab.
    lad = k("Ladder")
    merge(det, s_cyl(1.5, 0.8, "Z", 20), T(0, y1 - 3.0, 8.8))
    merge(lad, s_box((-1.0, y1 - 3.8, 9.2), (1.0, y1 - 2.2, 10.2), 0.1))
    for x in (-1.15, -0.85, 0.85, 1.15):
        merge(lad, s_box((x - 0.08, y0 + 1.2, 9.8), (x + 0.08, y1 - 2.4, 10.25)))
    for i in range(36):
        y = y0 + 1.5 + i * (y1 - 2.8 - y0 - 1.5) / 35
        merge(lad, s_box((-1.15, y - 0.05, 9.95), (1.15, y + 0.05, 10.05)))
    merge(det, s_box((-0.8, y0 + 2.5, 9.0), (0.8, y0 + 3.0, 9.85)))  # ladder rest on the cab
    # Light bar on the cab roof (red A, white B) + red corner flashers at the back.
    la, lb = k.part("LightBarA", (0.9, 0.05, 0.05), 0.3), k.part("LightBarB", WHITE, 0.3)
    merge(det, s_box((-2.8, y0 + 1.2, 9.0), (2.8, y0 + 1.9, 9.15)))
    for i in range(6):
        x = -2.6 + i * 1.04
        part = la if i % 2 == 0 else lb
        merge(part, s_box((x, y0 + 1.25, 9.15), (x + 0.9, y0 + 1.85, 9.6), 0.05))
    for s in (-1, 1):
        merge(la, s_box((s * (hw - 0.3) - 0.3, y1 - 0.5, 8.4), (s * (hw - 0.3) + 0.3, y1 - 0.15, 8.9)))
    merge(trim, s_box((-hw, y0 + 0.1, 1.2), (hw, y0 + 0.4, 2.2), 0.06))  # chrome front bumper face
    k.rear(y1 - 0.1, hw, 2.6)
    axles = (y0 + 3.6, y1 - 6.4, y1 - 4.8)
    k.wheels(axles, 3.05, dual=axles[1:])
    k.arch(axles[0], hw, 1.6, part="Trim")
    k.side_markers(b0, y1, hw + 0.07, 2.4, 3)
    return k.finish()


MODELS = {
    "BoxTruck": box_truck,
    "OilTanker": oil_tanker,
    "CityBus": city_bus,
    "SchoolBus": school_bus,
    "GarbageTruck": garbage_truck,
    "CementMixer": cement_mixer,
    "Ambulance": ambulance,
    "FireTruck": fire_truck,
}

VIEWS = [((-1.0, -1.1, 0.5), "PERSP"), ((1.0, 1.15, 0.55), "PERSP")]


def contact(paths, out_path):
    import numpy as np

    rows = []
    for p in paths:
        if os.path.exists(p):
            im = bpy.data.images.load(p)
            w, h = im.size
            rows.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2])
    if not rows:
        return
    pairs = []
    for i in range(0, len(rows), 2):
        a = rows[i]
        b = rows[i + 1] if i + 1 < len(rows) else np.ones_like(a)
        pairs.append(np.concatenate([a, b], axis=1))
    sheet = np.concatenate(pairs[::-1], axis=0)
    big = bpy.data.images.new("Contact", sheet.shape[1], sheet.shape[0], alpha=True)
    big.pixels = sheet.ravel().tolist()
    big.filepath_raw = out_path
    big.file_format = "PNG"
    big.save()


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    names = [a for a in args if a in MODELS] or list(MODELS)
    export_path = os.path.join(REPO, "tools", "blender", "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(HERE, "previews")
    log = []
    for name in names:
        try:
            ab.clear_scene()
            for m in list(bpy.data.materials):
                bpy.data.materials.remove(m)
            objs = MODELS[name]()
            rep = ab.report(objs)
            log.append(f"{name}: size {rep['size']} min {rep['min']} tris {rep['total_triangles']} {rep['triangles']}")
            log.append("   colours: " + " ".join(hf.luau_colours(objs)))
            if not noexport:
                ens["export"]("Nafis", f"Traffic{name}")
            hf.render_preview(os.path.join(preview_dir, f"Traffic{name}.png"), objs, VIEWS)
        except Exception as e:
            import traceback

            log.append(f"{name}: FAILED {e}\n{traceback.format_exc()}")
        with open(os.path.join(preview_dir, "trafficfleet-log.txt"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(log))
    if len(names) > 1:
        contact([os.path.join(preview_dir, f"Traffic{n}.png") for n in names], os.path.join(preview_dir, "_TrafficFleet.png"))


if __name__ == "__main__":
    main()
