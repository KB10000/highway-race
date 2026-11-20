"""Civilian traffic cars (Sedan, Hatchback, SUV) on the same body builder as the 21 player cars
(tools/blender/startercars.py), 2026-11-20. Original everyday designs: chrome-framed grilles, silver
multi-spoke rims, no wings or racing accents, and a lighter mesh (coarser decal cells, no calipers)
because ~30 of these can be on screen at once.

Footprints match CarConfig.Traffic.Types (Size X x Z): Sedan 7 x 14, Hatchback 6.8 x 12.5, SUV 7.2 x 15.5.
Parts (CarBuilder.BuildTrafficCar): Body, Roof, Mirrors (painted with the traffic colour), Glass,
Headlights, Taillights (Neon) + visual-only Trim, Chrome, GrilleMesh, BPillar, Wheels, Rims, Brakes,
Interior. tools/roblox/SetupTrafficSkins.luau gives the imported parts their stock colours.

Run headless (renders art/blender/Abdur/previews/Traffic<Id>.png + _TrafficCars.png, exports
art/export/Nafis/Traffic<Id>.fbx):
  blender-launcher.exe --background --factory-startup --python tools/blender/trafficcars.py -- [Id ...] [--noexport]
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
_path = os.path.join(HERE, "startercars.py")
sc = {"__name__": "startercars", "__file__": _path}
exec(compile(open(_path, encoding="utf-8").read(), _path, "exec"), sc)

sc["FOOT"].update({"TSedan": (14.0, 7.0), "THatch": (12.5, 6.8), "TSUV": (15.5, 7.2)})
DECIMATE = {"Glass": 0.4, "Roof": 0.45, "Body": 0.6, "Wheels": 0.5}  # lighter than the player cars

SILVER = (0.55, 0.56, 0.58)
COMMON = dict(
    grille_frame="Chrome",
    lip_part="Trim",
    skirt_accent=False,
    diff_accent=False,
    hood_vents=False,
    caliper=(0.3, 0.3, 0.32),
    wing=dict(style="lip", x=0, chord=0.05, span=0.5),  # removed after the build
)

TRAFFIC = {
    # Everyday mid-size saloon: long bonnet, upright glasshouse, wide chrome-barred grille.
    "Sedan": dict(
        COMMON,
        foot="TSedan", L=4.85, W=1.84, H=1.46, WB=2.80, FO=0.98, tyre=0.66, tw=0.215, rim=0.43,
        paint=(0.3, 0.33, 0.4),
        top=[(0, 0.54), (0.08, 0.70), (0.40, 0.81), (1.1, 0.90), (1.78, 0.98), (3.2, 1.01), (4.25, 1.05), (4.68, 1.03), (4.85, 0.88)],
        bottom=[(0, 0.26), (0.28, 0.17), (4.55, 0.18), (4.85, 0.38)],
        plan=[(0, 0.72), (0.15, 0.9), (0.65, 0.985), (1.3, 1), (3.8, 1), (4.62, 0.96), (4.85, 0.84)],
        cabin=[(1.78, 0.98), (2.22, 1.24), (2.66, 1.44), (3.30, 1.46), (3.78, 1.38), (4.10, 1.21), (4.25, 1.05)],
        cabin_w=(0.45, 0.37), shoulder=0.22, tuck=0.86, topr=0.9, p=4.2,
        head_housing=[(0.40, 0.70), (0.68, 0.72), (0.88, 0.76), (0.92, 0.60), (0.70, 0.56), (0.44, 0.58)],
        drl=[(0.42, 0.68), (0.88, 0.735), (0.89, 0.715), (0.44, 0.665)],
        projectors=[(0.60, 0.63), (0.76, 0.65)],
        grille_c=[(-0.40, 0.66), (0.40, 0.66), (0.44, 0.56), (0.38, 0.46), (-0.38, 0.46), (-0.44, 0.56)],
        grille2_c=[(-0.48, 0.38), (0.48, 0.38), (0.54, 0.24), (-0.54, 0.24)],
        grille_style="slats",
        intakes=[[(0.70, 0.42), (0.86, 0.46), (0.86, 0.30), (0.72, 0.28)]],
        lip=[(-0.80, 0.14), (0.80, 0.14), (0.84, 0.165), (-0.84, 0.165)],
        tails=[[(0.46, 0.99), (0.92, 0.99), (0.94, 0.86), (0.60, 0.90)]], tail_c=None,
        diffuser=[(-0.60, 0.34), (0.60, 0.34), (0.66, 0.18), (-0.66, 0.18)],
        exhaust=dict(style="round", xs=[0.55], z=0.24, r=0.035),
        arch_trim=False, rims=dict(spokes=10, pair=0.0, color=SILVER, w=0.045),
        plate=(0.0, 0.36), belt_chrome=True,
    ),
    # Five-door city hatch: short nose, tall roof that runs to a near-upright tailgate.
    "Hatchback": dict(
        COMMON,
        foot="THatch", L=4.10, W=1.78, H=1.47, WB=2.58, FO=0.84, tyre=0.63, tw=0.205, rim=0.41,
        paint=(0.55, 0.12, 0.1),
        top=[(0, 0.55), (0.08, 0.70), (0.35, 0.82), (0.9, 0.92), (1.42, 1.00), (3.0, 1.03), (3.80, 1.05), (4.02, 1.04), (4.10, 0.90)],
        bottom=[(0, 0.26), (0.24, 0.17), (3.84, 0.18), (4.10, 0.40)],
        plan=[(0, 0.72), (0.14, 0.9), (0.55, 0.985), (1.1, 1), (3.3, 1), (3.95, 0.97), (4.10, 0.88)],
        cabin=[(1.42, 1.00), (1.86, 1.26), (2.30, 1.45), (3.10, 1.47), (3.72, 1.44), (3.94, 1.30), (4.02, 1.04)],
        cabin_w=(0.44, 0.38), shoulder=0.2, tuck=0.85, topr=0.9, p=4.0,
        head_housing=[(0.36, 0.74), (0.62, 0.76), (0.86, 0.80), (0.90, 0.64), (0.66, 0.60), (0.40, 0.62)],
        drl=[(0.38, 0.72), (0.86, 0.775), (0.87, 0.755), (0.40, 0.705)],
        projectors=[(0.58, 0.67), (0.72, 0.69)],
        grille_c=[(-0.34, 0.70), (0.34, 0.70), (0.36, 0.62), (-0.36, 0.62)],
        grille2_c=[(-0.52, 0.52), (0.52, 0.52), (0.60, 0.26), (-0.60, 0.26)],
        grille_style="hex",
        intakes=[[(0.72, 0.40), (0.84, 0.44), (0.84, 0.30), (0.74, 0.28)]],
        lip=[(-0.78, 0.14), (0.78, 0.14), (0.82, 0.165), (-0.82, 0.165)],
        tails=[[(0.56, 0.98), (0.90, 0.98), (0.92, 0.78), (0.80, 0.78), (0.78, 0.88), (0.58, 0.90)]], tail_c=None,
        diffuser=[(-0.58, 0.36), (0.58, 0.36), (0.64, 0.18), (-0.64, 0.18)],
        exhaust=dict(style="round", xs=[0.50], z=0.25, r=0.035),
        arch_trim=False, rims=dict(spokes=5, pair=0.12, color=SILVER, w=0.05),
        plate=(0.0, 0.38), dlo_rear=True,
    ),
    # Mid-size SUV: tall body, raised ride, black wheel-arch cladding, long roof, roof rails.
    "SUV": dict(
        COMMON,
        foot="TSUV", L=4.78, W=1.92, H=1.76, WB=2.82, FO=0.94, tyre=0.76, tw=0.235, rim=0.48,
        paint=(0.12, 0.16, 0.14),
        top=[(0, 0.68), (0.08, 0.86), (0.40, 0.99), (1.1, 1.08), (1.70, 1.15), (3.3, 1.18), (4.40, 1.20), (4.64, 1.19), (4.78, 1.02)],
        bottom=[(0, 0.36), (0.30, 0.25), (4.45, 0.26), (4.78, 0.48)],
        plan=[(0, 0.74), (0.15, 0.9), (0.6, 0.985), (1.2, 1), (3.9, 1), (4.6, 0.97), (4.78, 0.88)],
        cabin=[(1.70, 1.15), (2.12, 1.42), (2.55, 1.73), (3.40, 1.76), (4.36, 1.74), (4.58, 1.55), (4.64, 1.19)],
        cabin_w=(0.45, 0.40), shoulder=0.18, tuck=0.88, topr=0.92, p=4.8,
        head_housing=[(0.38, 0.90), (0.66, 0.92), (0.90, 0.95), (0.93, 0.78), (0.70, 0.74), (0.42, 0.76)],
        drl=[(0.40, 0.88), (0.90, 0.925), (0.91, 0.905), (0.42, 0.865)],
        projectors=[(0.60, 0.82), (0.76, 0.84)],
        grille_c=[(-0.46, 0.86), (0.46, 0.86), (0.50, 0.72), (0.44, 0.56), (-0.44, 0.56), (-0.50, 0.72)],
        grille_style="slats",
        intakes=[[(0.66, 0.50), (0.86, 0.54), (0.86, 0.36), (0.68, 0.34)]],
        lip=[(-0.80, 0.24), (0.80, 0.24), (0.84, 0.27), (-0.84, 0.27)],
        tails=[[(0.60, 1.12), (0.93, 1.12), (0.95, 0.92), (0.84, 0.92), (0.82, 1.02), (0.62, 1.04)]], tail_c=None,
        diffuser=[(-0.62, 0.44), (0.62, 0.44), (0.70, 0.28), (-0.70, 0.28)],
        exhaust=dict(style="round", xs=[0.55], z=0.33, r=0.04),
        arch_trim=True, rims=dict(spokes=6, pair=0.08, color=SILVER, w=0.05),
        plate=(0.0, 0.46), dlo_rear=True, roof_rails=True,
    ),
}


def tidy(car_id):
    """Drop the racing bits the shared builder always makes; add SUV roof rails."""
    for name in ("Spoiler", "Wing", "Calipers"):
        obj = bpy.data.objects.get(name)
        if obj:
            bpy.data.objects.remove(obj, do_unlink=True)
    c = TRAFFIC[car_id]
    if c.get("roof_rails"):
        import bmesh

        roof = bpy.data.objects.get("Roof")
        zs = [v.co.z for v in roof.data.vertices]
        ys = [v.co.y for v in roof.data.vertices]
        xs = [abs(v.co.x) for v in roof.data.vertices]
        top, y0, y1 = max(zs), min(ys), max(ys)
        bm = bmesh.new()
        half = max(xs) * 0.62
        for s in (-1, 1):
            sc["add_box"](bm, (0.18, (y1 - y0) * 0.62, 0.14), (s * half, (y0 + y1) / 2 + 0.3, top + 0.16))
            for t in (0.25, 0.55, 0.85):
                y = y0 + (y1 - y0) * t
                sc["add_box"](bm, (0.2, 0.35, 0.16), (s * half, y, top + 0.05))
        sc["finish"]("Trim2", bm, bpy.data.objects["Trim"].data.materials[0], bev=0.03)
        trim2 = bpy.data.objects["Trim2"]
        trim = bpy.data.objects["Trim"]
        bpy.ops.object.select_all(action="DESELECT")
        trim.select_set(True)
        trim2.select_set(True)
        bpy.context.view_layer.objects.active = trim
        bpy.ops.object.join()


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    ids = [a for a in args if not a.startswith("--")] or list(TRAFFIC)
    sc["CARS"].update(TRAFFIC)
    export_path = os.path.join(HERE, "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(REPO, "art", "blender", "Abdur", "previews")
    os.makedirs(preview_dir, exist_ok=True)
    log = []
    for car_id in ids:
        try:
            sc["build_car"](car_id)
            tidy(car_id)
            for name, ratio in DECIMATE.items():
                obj = bpy.data.objects.get(name)
                if obj:
                    mod = obj.modifiers.new("Lighter", "DECIMATE")
                    mod.ratio = ratio
            tris = {}
            dg = bpy.context.evaluated_depsgraph_get()
            for obj in bpy.context.scene.objects:
                if obj.type == "MESH":
                    me = obj.evaluated_get(dg).to_mesh()
                    me.calc_loop_triangles()
                    tris[obj.name] = len(me.loop_triangles)
                    obj.evaluated_get(dg).to_mesh_clear()
            if not noexport:
                ens["export"]("Nafis", f"Traffic{car_id}")
            sc["render_preview"](os.path.join(preview_dir, f"Traffic{car_id}.png"))
            log.append(f"{car_id}: tris {sum(tris.values())} {tris}")
        except Exception as e:  # keep going, report
            import traceback

            log.append(f"{car_id}: FAILED {e}\n{traceback.format_exc()}")
    with open(os.path.join(preview_dir, "trafficcars-log.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(log))
    if len(ids) > 1:
        sc["contact_sheet"]([os.path.join(preview_dir, f"Traffic{i}.png") for i in ids], os.path.join(preview_dir, "_TrafficCars.png"))


main()
