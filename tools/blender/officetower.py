"""Hero building 3 (overnight plan A22): a 40-floor glass office tower, original design, with a
walkable lobby and three walkable floor styles reached by elevator:
  floor 0   lobby: reception desk, elevator bank, turnstiles, seating, planters
  floor 10  open-plan office: desk rows with lit monitors and chairs
  floor 20  meeting floor: glass-walled meeting rooms with tables and screens
  floor 30  tech lab: rows of server racks with status lights, workbenches
Every floor has a slab so the glass never shows an empty shaft.

One FBX: art/export/Nafis/OfficeTower.fbx -> import to Assets/Nafis/City/OfficeTower.
Server/OfficeTower places it, adds colliders (shell, slabs) and the elevator prompts; keep
HX / HY / FLOOR_H / FLOORS / WALKABLE / ELEVATOR in sync with it.

Conventions: 1 unit = 1 stud, up = +Z, origin = ground centre, entrance faces -Y.

Run headless:
    blender --background --python tools/blender/officetower.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
_fs = {"__name__": "fuelstation", "__file__": os.path.join(HERE, "fuelstation.py")}
exec(compile(open(_fs["__file__"], encoding="utf-8").read(), _fs["__file__"], "exec"), _fs)
clear_scene, material, box, cylinder, make = (
    _fs["clear_scene"],
    _fs["material"],
    _fs["box"],
    _fs["cylinder"],
    _fs["make"],
)

HX, HY = 45, 35
FLOOR_H = 14
FLOORS = 40
WALKABLE = (0, 10, 20, 30)
DOOR_HALF, DOOR_H = 12, 11
ELEVATOR_Y = 26  # elevator bank along the back (y) on every walkable floor, x -12..12


def mats():
    return {
        "glass": material("CurtainGlass", (0.18, 0.28, 0.36), metallic=0.5, rough=0.08),
        "frame": material("Mullion", (0.55, 0.58, 0.62), metallic=0.8, rough=0.3),
        "slab": material("Slab", (0.5, 0.5, 0.5), rough=0.8),
        "floor": material("OfficeFloor", (0.32, 0.33, 0.36), rough=0.6),
        "desk": material("DeskWhite", (0.92, 0.92, 0.9), rough=0.4),
        "dark": material("Furniture", (0.12, 0.12, 0.14), rough=0.5),
        "screen": material("Monitor", (0.4, 0.75, 1.0), emission=4.0),
        "led": material("RackLed", (0.2, 1.0, 0.45), emission=6.0),
        "light": material("PanelLight", (1.0, 1.0, 0.96), emission=6.0),
        "steel": material("Elevator", (0.75, 0.76, 0.78), metallic=1.0, rough=0.2),
        "plant": material("Plant", (0.15, 0.45, 0.18), rough=0.8),
        "partition": material("Partition", (0.7, 0.85, 0.9), metallic=0.1, rough=0.05),
    }


def bx(bm, x0, x1, y0, y1, z0, z1):
    box(bm, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))


def tower(m):
    top = FLOOR_H * FLOORS

    def glass(bm):
        bx(bm, -HX, -HX + 0.3, -HY, HY, 0, top)
        bx(bm, HX - 0.3, HX, -HY, HY, 0, top)
        bx(bm, -HX, HX, HY - 0.3, HY, 0, top)
        bx(bm, -HX, -DOOR_HALF, -HY, -HY + 0.3, 0, top)
        bx(bm, DOOR_HALF, HX, -HY, -HY + 0.3, 0, top)
        bx(bm, -DOOR_HALF, DOOR_HALF, -HY, -HY + 0.3, DOOR_H, top)

    make("Glass", glass, m["glass"], 0)

    def frame(bm):
        for n in range(1, FLOORS + 1):  # spandrel band at every floor line
            z = n * FLOOR_H
            bx(bm, -HX - 0.4, HX + 0.4, -HY - 0.4, -HY + 0.1, z - 0.6, z + 0.6)
            bx(bm, -HX - 0.4, HX + 0.4, HY - 0.1, HY + 0.4, z - 0.6, z + 0.6)
            bx(bm, -HX - 0.4, -HX + 0.1, -HY, HY, z - 0.6, z + 0.6)
            bx(bm, HX - 0.1, HX + 0.4, -HY, HY, z - 0.6, z + 0.6)
        for sx in (-1, 1):  # corner columns
            for sy in (-1, 1):
                bx(bm, sx * HX - 1, sx * HX + 1, sy * HY - 1, sy * HY + 1, 0, top + 6)
        bx(bm, -HX - 1, HX + 1, -HY - 1, HY + 1, top, top + 6)  # crown
        bx(bm, -10, 10, -8, 8, top + 6, top + 20)  # rooftop plant room
        bx(bm, -DOOR_HALF - 1, DOOR_HALF + 1, -HY - 2, -HY, DOOR_H, DOOR_H + 1.2)  # entrance canopy

    make("Frame", frame, m["frame"], 0)

    def slabs(bm):
        for n in range(1, FLOORS):
            bx(bm, -HX + 0.3, HX - 0.3, -HY + 0.3, HY - 0.3, n * FLOOR_H - 0.6, n * FLOOR_H)

    make("Slabs", slabs, m["slab"], 0)

    def floors(bm):
        for n in WALKABLE:
            z = n * FLOOR_H
            bx(bm, -HX + 0.3, HX - 0.3, -HY + 0.3, HY - 0.3, z, z + 0.25)

    make("WalkFloors", floors, m["floor"], 0)

    def ceiling_lights(bm):
        for n in WALKABLE:
            z = (n + 1) * FLOOR_H - 0.7
            for x in range(-36, 37, 12):
                for y in (-22, -6, 10):
                    bx(bm, x - 3, x + 3, y - 1, y + 1, z - 0.1, z)

    make("CeilingLights", ceiling_lights, m["light"], 0)

    def elevators(bm):
        for n in WALKABLE:
            z = n * FLOOR_H
            bx(bm, -14, 14, ELEVATOR_Y + 2, HY - 0.3, z, z + FLOOR_H - 0.6)  # core wall
            for x in (-9, -3, 3, 9):
                bx(bm, x - 2.2, x + 2.2, ELEVATOR_Y + 1.6, ELEVATOR_Y + 2, z + 0.25, z + 9)

    make("Elevators", elevators, m["steel"], 0.02)

    # Lobby (floor 0).
    def lobby(bm):
        bx(bm, -10, 10, -12, -9, 0.25, 3.8)  # reception desk
        for x in range(-16, 17, 4):  # turnstiles
            bx(bm, x - 0.3, x + 0.3, 8, 12, 0.25, 3.2)
        for x in (-30, 30):  # seating
            bx(bm, x - 6, x + 6, -20, -17, 0.25, 1.8)
            bx(bm, x - 6, x + 6, -17, -16, 0.25, 3.6)

    make("LobbyFurniture", lobby, m["dark"], 0.03)

    def planters(bm):
        for x in (-38, -20, 20, 38):
            bx(bm, x - 2, x + 2, -30, -26, 0.25, 4)
            cylinder(bm, 1.8, 3, (x, -28, 5.5), 10)

    make("Planters", planters, m["plant"], 0.02)

    # Floor 10: open-plan office.
    z10 = 10 * FLOOR_H

    def office_desks(bm):
        for x in range(-36, 37, 12):
            for y in (-26, -14, -2, 10):
                bx(bm, x - 4.5, x + 4.5, y - 2, y + 2, z10 + 2.8, z10 + 3.2)
                bx(bm, x - 4.3, x - 3.9, y - 1.8, y + 1.8, z10 + 0.25, z10 + 2.8)
                bx(bm, x + 3.9, x + 4.3, y - 1.8, y + 1.8, z10 + 0.25, z10 + 2.8)

    make("OfficeDesks", office_desks, m["desk"], 0.02)

    def office_chairs_monitors(bm):
        for x in range(-36, 37, 12):
            for y in (-26, -14, -2, 10):
                for dx in (-2, 2):
                    bx(bm, x + dx - 0.9, x + dx + 0.9, y - 3.6, y - 2.2, z10 + 0.25, z10 + 2.2)  # chair
                    bx(bm, x + dx - 1.1, x + dx + 1.1, y + 0.8, y + 1.0, z10 + 3.2, z10 + 4.8)  # monitor back

    make("OfficeChairs", office_chairs_monitors, m["dark"], 0)

    def office_screens(bm):
        for x in range(-36, 37, 12):
            for y in (-26, -14, -2, 10):
                for dx in (-2, 2):
                    bx(bm, x + dx - 1.0, x + dx + 1.0, y + 0.7, y + 0.8, z10 + 3.3, z10 + 4.7)

    make("OfficeScreens", office_screens, m["screen"], 0)

    # Floor 20: meeting rooms (glass partitions, tables, wall screens).
    z20 = 20 * FLOOR_H
    rooms = [(-30, -18), (0, -18), (30, -18), (-30, 6), (30, 6)]

    def partitions(bm):
        for x, y in rooms:
            bx(bm, x - 12, x + 12, y - 9, y - 8.8, z20 + 0.25, z20 + 10)
            bx(bm, x - 12, x - 11.8, y - 9, y + 9, z20 + 0.25, z20 + 10)
            bx(bm, x + 11.8, x + 12, y - 9, y + 9, z20 + 0.25, z20 + 10)

    make("MeetingGlass", partitions, m["partition"], 0)

    def meeting_tables(bm):
        for x, y in rooms:
            bx(bm, x - 6, x + 6, y - 2.5, y + 2.5, z20 + 2.8, z20 + 3.2)
            bx(bm, x - 0.6, x + 0.6, y - 0.6, y + 0.6, z20 + 0.25, z20 + 2.8)
            for dx in (-4, 0, 4):
                for sy in (-1, 1):
                    bx(bm, x + dx - 0.9, x + dx + 0.9, y + sy * 4 - 0.8, y + sy * 4 + 0.8, z20 + 0.25, z20 + 2.2)

    make("MeetingTables", meeting_tables, m["dark"], 0.02)

    def meeting_screens(bm):
        for x, y in rooms:
            bx(bm, x - 4, x + 4, y + 8.6, y + 8.8, z20 + 4, z20 + 8.5)

    make("MeetingScreens", meeting_screens, m["screen"], 0)

    # Floor 30: tech lab / server room.
    z30 = 30 * FLOOR_H

    def racks(bm):
        for x in range(-36, 37, 8):
            for y in (-24, -10):
                bx(bm, x - 2, x + 2, y - 3, y + 3, z30 + 0.25, z30 + 9)
        for x in (-30, 0, 30):  # workbenches
            bx(bm, x - 7, x + 7, 6, 10, z30 + 3, z30 + 3.4)

    make("ServerRacks", racks, m["dark"], 0.02)

    def leds(bm):
        for x in range(-36, 37, 8):
            for y in (-24, -10):
                for k in range(6):
                    z = z30 + 1.5 + k * 1.2
                    bx(bm, x - 1.6, x + 1.6, y - 3.05, y - 2.95, z, z + 0.15)

    make("RackLights", leds, m["led"], 0)


def build_and_export(name="OfficeTower"):
    clear_scene()
    tower(mats())
    import bpy

    result = {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", name)
    return result


if __name__ == "__main__":
    print("OFFICETOWER", build_and_export())
