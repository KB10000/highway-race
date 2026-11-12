"""Hero building 1 (overnight plan A20): an Art Deco stepped skyscraper, original design in the
spirit of 1930s New York towers, with a walkable ground-floor lobby.

One FBX: art/export/Nafis/HeroTower.fbx -> import to Assets/Nafis/City/HeroTower.
Server/HeroTower places it on a city block and adds invisible colliders that match
LOBBY / PODIUM / SETBACKS below (keep them in sync), so the meshes are visual only.

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin = ground centre of the
footprint, the entrance faces -Y (towards the street). Footprint 100 x 100.

Run headless:
    blender --background --python tools/blender/herotower.py
"""

import math
import os
import sys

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

HALF = 50  # footprint half-size
PODIUM_TOP = 60
# The walkable lobby: x -30..30, y -50..10, z 0..24, entrance x -15..15, z 0..18 in the front wall.
LOBBY = {"x": 30, "y0": -50, "y1": 10, "h": 24, "door_half": 15, "door_h": 18}
# Setbacks above the podium: (half size, bottom z, top z).
SETBACKS = [(40, 60, 180), (30, 180, 300), (22, 300, 380), (14, 380, 420)]
SPIRE = (3.0, 420, 480)


def mats():
    return {
        "stone": material("Limestone", (0.78, 0.74, 0.66), rough=0.75),
        "pier": material("PierStone", (0.86, 0.83, 0.76), rough=0.7),
        "glass": material("TowerGlass", (0.12, 0.16, 0.2), metallic=0.4, rough=0.15),
        "marble": material("LobbyMarble", (0.88, 0.86, 0.82), rough=0.2),
        "dark": material("LobbyDark", (0.1, 0.09, 0.08), rough=0.4),
        "brass": material("Brass", (0.85, 0.65, 0.25), metallic=1.0, rough=0.25),
        "light": material("LobbyLight", (1.0, 0.92, 0.75), emission=6.0),
        "spire": material("SpireSteel", (0.75, 0.77, 0.8), metallic=1.0, rough=0.2),
    }


def bx(bm, x0, x1, y0, y1, z0, z1):
    box(bm, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))


def tower(m):
    L = LOBBY

    def podium(bm):
        bx(bm, -HALF, -L["x"], -HALF, HALF, 0, PODIUM_TOP)  # left
        bx(bm, L["x"], HALF, -HALF, HALF, 0, PODIUM_TOP)  # right
        bx(bm, -L["x"], L["x"], L["y1"], HALF, 0, PODIUM_TOP)  # behind the lobby
        bx(bm, -L["x"], L["x"], -HALF, L["y1"], L["h"], PODIUM_TOP)  # above the lobby
        # Front wall with the entrance.
        bx(bm, -L["x"], -L["door_half"], -HALF, -HALF + 2, 0, L["h"])
        bx(bm, L["door_half"], L["x"], -HALF, -HALF + 2, 0, L["h"])
        bx(bm, -L["door_half"], L["door_half"], -HALF, -HALF + 2, L["door_h"], L["h"])

    make("Podium", podium, m["stone"], 0.1)

    def setbacks(bm):
        for half, z0, z1 in SETBACKS:
            bx(bm, -half, half, -half, half, z0, z1)
            bx(bm, -half - 0.6, half + 0.6, -half - 0.6, half + 0.6, z1 - 1.2, z1)  # cornice

    make("Setbacks", setbacks, m["stone"], 0.08)

    def glass(bm):
        # Window bands set slightly proud of each face between the piers.
        for half, z0, z1 in [(HALF, 30, PODIUM_TOP - 2)] + [(h, a + 2, b - 2) for h, a, b in SETBACKS]:
            for sx in (-1, 1):
                bx(bm, sx * half - 0.15, sx * half + 0.15, -half + 2, half - 2, z0, z1)
            for sy in (-1, 1):
                bx(bm, -half + 2, half - 2, sy * half - 0.15, sy * half + 0.15, z0, z1)

    make("Windows", glass, m["glass"], 0)

    def piers(bm):
        # Vertical stone ribs every 8 studs on every face: the Art Deco look.
        for half, z0, z1 in [(HALF, 26, PODIUM_TOP)] + list(SETBACKS):
            n = int((2 * half - 4) // 8)
            for i in range(n + 1):
                t = -half + 2 + i * (2 * half - 4) / max(n, 1)
                for s in (-1, 1):
                    bx(bm, s * half - 0.5, s * half + 0.5, t - 0.6, t + 0.6, z0, z1)
                    bx(bm, t - 0.6, t + 0.6, s * half - 0.5, s * half + 0.5, z0, z1)

    make("Piers", piers, m["pier"], 0)

    def spire(bm):
        r, z0, z1 = SPIRE
        cylinder(bm, r, z1 - z0, (0, 0, (z0 + z1) / 2), 12)
        for k in range(4):  # crown fins
            a = k * math.pi / 2
            box(bm, (1.0, 6.0, 18.0), (math.cos(a) * 9, math.sin(a) * 9, 412))

    make("Spire", spire, m["spire"], 0.05)

    # --- Lobby interior ---
    def floor(bm):
        bx(bm, -L["x"], L["x"], L["y0"] + 2, L["y1"], 0, 0.3)

    make("LobbyFloor", floor, m["marble"], 0)

    def walls(bm):  # marble lining inside the lobby
        bx(bm, -L["x"], -L["x"] + 0.4, L["y0"] + 2, L["y1"], 0.3, L["h"])
        bx(bm, L["x"] - 0.4, L["x"], L["y0"] + 2, L["y1"], 0.3, L["h"])
        bx(bm, -L["x"], L["x"], L["y1"] - 0.4, L["y1"], 0.3, L["h"])
        bx(bm, -L["x"], L["x"], L["y0"] + 2, L["y1"], L["h"] - 0.4, L["h"])  # ceiling

    make("LobbyWalls", walls, m["marble"], 0)

    def brass(bm):
        for x in (-20, -12, -4, 4, 12, 20):  # elevator doors on the back wall
            bx(bm, x - 2.5, x + 2.5, L["y1"] - 0.7, L["y1"] - 0.4, 0.3, 10.3)
            bx(bm, x - 3.2, x + 3.2, L["y1"] - 0.8, L["y1"] - 0.4, 10.3, 11.3)  # frame top
        bx(bm, -L["x"], L["x"], L["y1"] - 0.6, L["y1"] - 0.4, 14, 14.6)  # frieze band
        bx(bm, -L["door_half"] - 1, L["door_half"] + 1, -HALF - 0.3, -HALF + 0.2, L["door_h"], L["door_h"] + 1.2)
        for x in (-L["door_half"] - 0.6, L["door_half"] + 0.6):  # door frame
            bx(bm, x - 0.6, x + 0.6, -HALF - 0.3, -HALF + 0.2, 0, L["door_h"])

    make("Brass", brass, m["brass"], 0.02)

    def furniture(bm):
        bx(bm, -8, 8, -12, -9, 0.3, 3.8)  # reception desk
        bx(bm, -8.5, 8.5, -12.5, -8.5, 3.8, 4.2)  # desk top
        for x in (-18, 18):  # columns
            for y in (-38, -22, -6):
                cylinder(bm, 1.4, L["h"] - 0.3, (x, y, (L["h"] + 0.3) / 2), 12)

    make("LobbyFurniture", furniture, m["dark"], 0.02)

    def lights(bm):
        for x in (-12, 0, 12):
            for y in (-36, -20, -4):
                cylinder(bm, 1.6, 0.3, (x, y, L["h"] - 0.6), 12)

    make("LobbyLights", lights, m["light"], 0)


def build_and_export(name="HeroTower"):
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
    print("HEROTOWER", build_and_export())
