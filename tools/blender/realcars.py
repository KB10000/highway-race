"""Task 3 (2026-11-15): player cars rebuilt from their real counterparts' proportions.

The first roster pass stretched ~8 generic bodies to each car's collider. Here every car
gets its own silhouette from the real stock car: length, height, wheelbase, front overhang,
tyre size, and side-profile keypoints measured from the front bumper (metres):
  nose   - height of the front edge of the bonnet
  cowl   - (x, z) base of the windscreen
  ws     - x of the top of the windscreen (start of the roof)
  roof   - x where the roof ends and the rear glass starts
  deck   - (x, z) base of the rear glass (boot lid / engine cover / hatch)
  tail   - height of the rear deck at the tail
  sill   - height of the body's lower edge
plus the plan-view shape (mid-engine hips, nose taper) and signature parts (wings, roof fin).
Real metres are scaled to the car's game footprint (the CarConfig collider, unchanged), so the
model fits the same physics box; heights get the same scale plus 8% so the bodies keep their
stance next to the game's slightly wider-than-real widths.

Run headless (builds, exports art/export/Nafis/<Id>Car.fbx and renders a side-view sheet):
  blender --background --factory-startup --python tools/blender/realcars.py -- [Id ...]
"""

import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
_ns = {"__name__": "cars", "__file__": os.path.join(HERE, "cars.py")}
exec(compile(open(_ns["__file__"], encoding="utf-8").read(), _ns["__file__"], "exec"), _ns)
SPECS, build_from_spec = _ns["SPECS"], _ns["build_from_spec"]

# id: game footprint (L, W) from the existing spec, paint, real data.
#   L, H, WB, FO, tyre (diameter), tyre_w, nose, cowl, ws, roof, deck, tail, sill, kind, extras
# kind: "sedan" | "coupe" | "fastback" | "hatch" | "mid" (mid-engine) | "rear" (rear-engine)
REAL = {
    "TLS": dict(L=4.94, H=1.43, WB=2.87, FO=0.98, tyre=0.69, tw=0.26, nose=0.74, cowl=(1.85, 0.98), ws=2.75, roof=3.62, deck=(4.28, 1.03), tail=1.00, sill=0.20, kind="sedan"),
    "ElantisN": dict(L=4.68, H=1.42, WB=2.72, FO=0.93, tyre=0.67, tw=0.25, nose=0.72, cowl=(1.70, 0.95), ws=2.55, roof=3.30, deck=(4.10, 1.02), tail=1.00, sill=0.19, kind="fastback", extras=["lip_spoiler"]),
    "CivixR": dict(L=4.59, H=1.40, WB=2.73, FO=0.92, tyre=0.67, tw=0.27, nose=0.73, cowl=(1.65, 0.96), ws=2.45, roof=3.45, deck=(4.35, 1.08), tail=1.06, sill=0.17, kind="hatch", extras=["big_wing"]),
    "MercC3": dict(L=4.75, H=1.44, WB=2.87, FO=0.85, tyre=0.67, tw=0.24, nose=0.78, cowl=(1.65, 0.99), ws=2.50, roof=3.35, deck=(4.05, 1.04), tail=1.02, sill=0.21, kind="sedan"),
    "AvdiS5": dict(L=4.64, H=1.37, WB=2.75, FO=0.87, tyre=0.66, tw=0.25, nose=0.77, cowl=(1.70, 0.97), ws=2.55, roof=3.20, deck=(4.00, 1.02), tail=1.00, sill=0.19, kind="coupe"),
    "BmvM44": dict(L=4.78, H=1.44, WB=2.86, FO=0.85, tyre=0.69, tw=0.26, nose=0.78, cowl=(1.75, 1.00), ws=2.60, roof=3.25, deck=(4.35, 1.05), tail=1.03, sill=0.19, kind="fastback"),
    "KamriTRS": dict(L=4.93, H=1.43, WB=2.83, FO=0.98, tyre=0.66, tw=0.24, nose=0.76, cowl=(1.80, 0.98), ws=2.65, roof=3.50, deck=(4.25, 1.03), tail=1.01, sill=0.18, kind="sedan", extras=["lip_spoiler"]),
    "NissonZed": dict(L=4.38, H=1.31, WB=2.55, FO=0.88, tyre=0.67, tw=0.27, nose=0.70, cowl=(1.85, 0.92), ws=2.60, roof=3.00, deck=(3.95, 1.00), tail=0.98, sill=0.17, kind="fastback"),
    "Stallion": dict(L=4.81, H=1.40, WB=2.72, FO=0.95, tyre=0.69, tw=0.28, nose=0.80, cowl=(2.00, 1.00), ws=2.80, roof=3.25, deck=(4.15, 1.02), tail=1.00, sill=0.19, kind="fastback", extras=["lip_spoiler"]),
    "BmvM3": dict(L=4.79, H=1.43, WB=2.86, FO=0.85, tyre=0.70, tw=0.28, nose=0.78, cowl=(1.75, 1.00), ws=2.60, roof=3.40, deck=(4.15, 1.05), tail=1.03, sill=0.18, kind="sedan", extras=["lip_spoiler"]),
    "Suprema": dict(L=4.52, H=1.27, WB=2.55, FO=0.95, tyre=0.65, tw=0.27, nose=0.62, cowl=(1.95, 0.88), ws=2.75, roof=3.15, deck=(3.90, 0.98), tail=0.98, sill=0.16, kind="coupe", extras=["hoop_wing"]),
    "MercC63": dict(L=4.75, H=1.43, WB=2.84, FO=0.88, tyre=0.69, tw=0.27, nose=0.78, cowl=(1.68, 0.99), ws=2.52, roof=3.35, deck=(4.05, 1.04), tail=1.02, sill=0.18, kind="sedan", extras=["lip_spoiler"]),
    "AvdiRS3": dict(L=4.54, H=1.41, WB=2.63, FO=0.90, tyre=0.67, tw=0.26, nose=0.75, cowl=(1.60, 0.97), ws=2.45, roof=3.25, deck=(3.95, 1.02), tail=1.00, sill=0.18, kind="sedan", extras=["lip_spoiler"]),
    "Porshe991": dict(L=4.52, H=1.30, WB=2.45, FO=0.98, tyre=0.68, tw=0.29, nose=0.62, cowl=(1.45, 0.88), ws=2.25, roof=2.80, deck=(4.30, 0.99), tail=0.97, sill=0.16, kind="rear", extras=["ducktail"]),
    "CorvettZR1": dict(L=4.68, H=1.24, WB=2.72, FO=0.95, tyre=0.69, tw=0.31, nose=0.60, cowl=(1.35, 0.82), ws=2.15, roof=2.75, deck=(3.25, 1.10), tail=1.03, sill=0.14, kind="mid", extras=["big_wing"]),
    "NissonGTX": dict(L=4.71, H=1.37, WB=2.78, FO=0.95, tyre=0.69, tw=0.29, nose=0.76, cowl=(1.70, 0.98), ws=2.55, roof=3.10, deck=(4.15, 1.08), tail=1.06, sill=0.16, kind="fastback", extras=["pedestal_wing"]),
    "AvdiR8": dict(L=4.43, H=1.24, WB=2.65, FO=0.90, tyre=0.66, tw=0.30, nose=0.62, cowl=(1.25, 0.82), ws=2.00, roof=2.60, deck=(3.15, 1.05), tail=1.00, sill=0.13, kind="mid", extras=["side_blades", "lip_spoiler"]),
    "Hurricane": dict(L=4.55, H=1.22, WB=2.62, FO=1.00, tyre=0.67, tw=0.32, nose=0.50, cowl=(1.30, 0.80), ws=2.05, roof=2.55, deck=(3.60, 1.08), tail=1.00, sill=0.12, kind="mid", extras=["roof_fin", "big_wing"]),
    "Ferrara812": dict(L=4.66, H=1.28, WB=2.72, FO=0.95, tyre=0.69, tw=0.30, nose=0.70, cowl=(2.05, 0.92), ws=2.80, roof=3.20, deck=(3.95, 1.00), tail=0.98, sill=0.15, kind="fastback"),
    "McLaronP1": dict(L=4.59, H=1.19, WB=2.67, FO=1.00, tyre=0.68, tw=0.32, nose=0.50, cowl=(1.25, 0.78), ws=2.00, roof=2.55, deck=(3.60, 1.02), tail=0.95, sill=0.11, kind="mid", extras=["big_wing"]),
    "Chyron": dict(L=4.54, H=1.21, WB=2.71, FO=0.95, tyre=0.71, tw=0.33, nose=0.60, cowl=(1.35, 0.82), ws=2.10, roof=2.65, deck=(3.55, 1.05), tail=1.00, sill=0.13, kind="mid", extras=["side_blades", "lip_spoiler"]),
}

CARBON = (0.04, 0.04, 0.045)


def real_spec(car_id):
    old = SPECS[car_id]
    r = REAL[car_id]
    L, W = old["length"], old["width"]
    k = L / r["L"]  # studs per metre along the car
    kz = k * 1.08  # heights: same scale + 8% (game widths are wider than real)

    def y(x):  # metres from the front bumper -> stud Y (front = -Y)
        return -L / 2 + x * k

    def z(h):
        return h * kz

    cowl_x, cowl_z = r["cowl"]
    deck_x, deck_z = r["deck"]
    nose, tail, H, sill = r["nose"], r["tail"], r["H"], r["sill"]
    kind = r["kind"]

    body_top = [
        (y(0.0), z(nose * 0.72)),
        (y(0.12), z(nose * 0.93)),
        (y(0.45), z(nose + (cowl_z - nose) * 0.35)),
        (y(cowl_x * 0.7), z(nose + (cowl_z - nose) * 0.8)),
        (y(cowl_x), z(cowl_z)),
        (y((cowl_x + deck_x) / 2), z((cowl_z + deck_z) / 2 + 0.01)),
        (y(deck_x), z(deck_z)),
        (y(r["L"] - 0.22), z(tail)),
        (y(r["L"]), z(tail * 0.8)),
    ]
    body_bottom = [(y(0.0), z(sill + 0.16)), (y(0.35), z(sill)), (y(r["L"] - 0.35), z(sill)), (y(r["L"]), z(sill + 0.2))]

    # Glass cabin: windscreen rake, roof, rear glass down to the deck.
    ws_mid = cowl_x + (r["ws"] - cowl_x) * 0.55
    rear_mid = r["roof"] + (deck_x - r["roof"]) * 0.45
    rear_mid_h = H + (deck_z - H) * (0.62 if kind in ("fastback", "hatch", "rear") else 0.5)
    cabin = [
        (y(cowl_x), z(cowl_z)),
        (y(ws_mid), z(cowl_z + (H - cowl_z) * 0.66)),
        (y(r["ws"]), z(H - 0.015)),
        (y((r["ws"] + r["roof"]) / 2), z(H)),
        (y(r["roof"]), z(H - 0.02)),
        (y(rear_mid), z(rear_mid_h)),
        (y(deck_x), z(deck_z)),
    ]

    # Plan view: nose and tail taper; mid-engine cars have a pinched cabin and wide hips.
    half = W / 2
    rear_axle = r["FO"] + r["WB"]
    hips = 1.0 if kind == "mid" else 0.985
    body_half = [
        (y(0.0), half * 0.78),
        (y(0.35), half * 0.95),
        (y(r["FO"]), half),
        (y(cowl_x + 0.4), half * (0.95 if kind == "mid" else 0.985)),
        (y(rear_axle), half * hips),
        (y(r["L"] - 0.3), half * 0.96),
        (y(r["L"]), half * 0.84),
    ]
    body_half_top = [(yy, w * 0.9) for yy, w in body_half]
    taper = 0.36 if kind in ("mid", "rear", "coupe") else 0.39
    cabin_half = [(y(cowl_x), W * 0.43), (y((r["ws"] + r["roof"]) / 2), W * 0.44), (y(deck_x), W * 0.41)]
    cabin_half_top = [(y(cowl_x), W * 0.37), (y((r["ws"] + r["roof"]) / 2), W * taper), (y(deck_x), W * 0.35)]

    tyre_r = r["tyre"] / 2 * kz
    spec = {
        "export_name": old["export_name"],
        "paint": old["paint"],
        "width": W,
        "length": L,
        "body_bottom": body_bottom,
        "body_top": body_top,
        "body_half": body_half,
        "body_half_top": body_half_top,
        "belt": z(cowl_z),
        "cabin": cabin,
        "cabin_half": cabin_half,
        "cabin_half_top": cabin_half_top,
        "roof_span": (y(r["ws"] + 0.08), y(r["roof"] - 0.04)),
        "mirror_y": y(cowl_x + 0.22),
        "light_z": z(nose * 0.9),
        "front_inset": 0.32 * k,
        "rear_inset": 0.3 * k,
        "intake_z": z((sill + 0.18 + nose * 0.72) / 2),
        "valance_z": z(sill + 0.3),
        "tail_z": z(tail - 0.1),
        "wheel_r": tyre_r,
        "wheel_w": r["tw"] * k * 1.25,
        "axles": (y(r["FO"]), y(rear_axle)),
        "extras": extras(r, y, z, W) + [interior(r, y, z, W)],
    }
    return spec


def interior(r, y, z, W):
    """Seats + dashboard inside the glass, one part named Interior (the garage tints it)."""
    cowl_x, cowl_z = r["cowl"]
    seat_x = cowl_x + (r["roof"] - cowl_x) * 0.55
    belt = z(cowl_z)
    boxes = [((W * 0.62, 0.7, 0.35), (0, y(cowl_x + 0.18), belt - 0.05))]  # dashboard
    for side in (-1, 1):
        sx = side * W * 0.17
        boxes.append(((W * 0.2, 1.3, 0.35), (sx, y(seat_x), belt - 0.75)))  # cushion
        boxes.append(((W * 0.2, 0.3, 1.25), (sx, y(seat_x) + 0.65, belt - 0.15)))  # backrest
    return {"name": "Interior", "rgb": (0.1, 0.1, 0.11), "boxes": boxes}


def extras(r, y, z, W):
    """Signature parts as named boxes (carbon / trim colour)."""
    out = []
    L = r["L"]
    for e in r.get("extras", []):
        if e == "lip_spoiler":
            out.append({"name": "Spoiler", "rgb": CARBON, "boxes": [((W * 0.72, 0.35, 0.12), (0, y(L - 0.12), z(r["tail"] + 0.02)))]})
        elif e == "ducktail":
            out.append({"name": "Spoiler", "rgb": CARBON, "boxes": [((W * 0.66, 0.5, 0.16), (0, y(L - 0.25), z(r["tail"] + 0.04)))]})
        elif e in ("big_wing", "pedestal_wing", "hoop_wing"):
            span = W * (0.82 if e != "pedestal_wing" else 0.78)
            lift = {"big_wing": 0.22, "pedestal_wing": 0.16, "hoop_wing": 0.2}[e]
            wy = y(L - 0.3)
            wz = z(r["tail"] + lift)
            boxes = [((span, 0.9, 0.12), (0, wy, wz))]
            for side in (-1, 1):
                boxes.append(((0.18, 0.5, z(lift)), (side * span * 0.36, wy + 0.1, wz - z(lift) / 2)))
                if e != "pedestal_wing":
                    boxes.append(((0.08, 1.0, 0.55), (side * span / 2, wy, wz)))  # end plates
            out.append({"name": "Wing", "rgb": CARBON, "boxes": boxes})
        elif e == "roof_fin":
            out.append({"name": "Fin", "rgb": CARBON, "boxes": [((0.1, y(r["L"] - 0.45) - y(r["roof"] + 0.2), z(0.12)), (0, (y(r["roof"] + 0.2) + y(r["L"] - 0.45)) / 2, z(r["deck"][1] + 0.02)))]})
        elif e == "side_blades":
            bx = y(r["FO"] + r["WB"] - 0.75)
            out.append({"name": "SideBlades", "rgb": CARBON, "boxes": [((0.16, 1.4, z(0.32)), (side * (W / 2 - 0.14), bx, z(0.55))) for side in (-1, 1)]})
    return out


def render_side(path):
    """Orthographic side view of the current scene (for checking silhouettes)."""
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("SideCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 20
    cam = bpy.data.objects.new("SideCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (30, 0, 2.2)
    cam.rotation_euler = (math.pi / 2, 0, math.pi / 2)
    scene.camera = cam
    sun = bpy.data.lights.new("SideSun", "SUN")
    sun_obj = bpy.data.objects.new("SideSun", sun)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (0.8, 0.2, 0.9)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x, scene.render.resolution_y = 640, 260
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for obj in (cam, sun_obj):
        bpy.data.objects.remove(obj, do_unlink=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    ids = args or list(REAL)
    export_path = os.path.join(HERE, "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(HERE, "..", "..", "art", "preview", "realcars")
    os.makedirs(preview_dir, exist_ok=True)
    for car_id in ids:
        spec = real_spec(car_id)
        result = build_from_spec(spec)
        render_side(os.path.join(preview_dir, f"{car_id}.png"))
        ens["export"]("Nafis", spec["export_name"])
        print(f"REALCAR {car_id}: size {result['size']} tris {result['total']}")


if __name__ == "__main__":
    main()
