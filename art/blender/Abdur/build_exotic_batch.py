"""Project EXOTIC batch (Abdur, 2026-12-13): build + render, validate, deployed views, LODs, FBX export,
round trip, attachment manifest in Roblox studs, contact sheet. Same CLI as build_vehicle_batch_v5.py,
whose validate / decimate / FBX / round-trip functions it reuses unchanged.

  blender-launcher.exe -b --factory-startup --python art/blender/Abdur/build_exotic_batch.py -- --all --resume
  options: --all | --vehicle ID [ID ...]; --stage build|validate|lod|export|mosaic; --resume; --validate-only; --output DIR
Writes art/export/Abdur/Exotic/<Id>/: <Id>_LOD0..3.fbx, validate.json, attachments.json; manifest.json,
batch.log, EXOTIC_contact_sheet.png. Every candidate is STAGING_ONLY (PASS_VISUAL is a person's call).
"""

import json
import math
import os
import runpy
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
V5_SRC = os.path.join(HERE, "build_vehicle_batch_v5.py")
v5 = {"__name__": "v5lib", "__file__": V5_SRC}
_src = open(V5_SRC, encoding="utf-8").read()
exec(compile(_src[: _src.rindex("\nmain()")], V5_SRC, "exec"), v5)  # library half only (no main())
sys.path.insert(0, HERE)

CARS = {  # game id -> (car script, brief name)
    "AetherX01": ("exotic_aether_abdur.py", "AETHER"),
    "HavocX02": ("exotic_havoc_abdur.py", "HAVOC"),
    "NullX03": ("exotic_null_abdur.py", "NULL"),
    "ChronosX04": ("exotic_chronos_abdur.py", "CHRONOS"),
}
STAGES = ["build", "validate", "lod", "export", "mosaic"]
STUDS = 4.0
GEO = json.load(open(os.path.join(REPO, "art", "reference", "Abdur", "Exotic_Production", "geometry.json"),
                     encoding="utf-8"))["cars"]
LOG = []


def log(m):
    LOG.append(m)
    print("[EXOTIC]", m)


def parse():
    a = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    opt = {"cars": [], "stages": [], "resume": False, "validate_only": False,
           "output": os.path.join(REPO, "art", "export", "Abdur", "Exotic")}
    key = None
    for t in a:
        if t == "--all":
            opt["cars"] = list(CARS)
        elif t in ("--resume", "--validate-only"):
            opt[t[2:].replace("-", "_")] = True
        elif t in ("--vehicle", "--stage", "--output"):
            key = t
        elif key == "--vehicle":
            opt["cars"].append(t)
        elif key == "--stage":
            opt["stages"].append(t)
        elif key == "--output":
            opt["output"], key = os.path.abspath(t), None
    opt["cars"] = opt["cars"] or list(CARS)
    opt["stages"] = ["validate"] if opt["validate_only"] else (opt["stages"] or STAGES)
    return opt


def exmod():
    import exotic_kit_abdur as ex
    return ex


# ---------------------------------------------------------------- build
def stage_build(cid):
    argv = sys.argv
    sys.argv = ["blender", "--", CARS[cid][0]]
    try:
        ns = runpy.run_path(os.path.join(HERE, "render_car_abdur.py"), run_name="__main__")
    finally:
        sys.argv = argv
    kit = ns["kit"]
    spec = {k: kit[k] for k in ("NAME", "L", "W", "H", "WB", "TRACK_F", "TRACK_R", "TYRE_R", "TYRE_W", "FRONT_OH")}
    spec["TYRE_W_REAR"] = kit["TYRE_W_REAR"]
    spec["split_y"] = kit["y_of"](kit["REAR_GLASS"][0] - 0.02)
    render_deployed(spec["NAME"])
    return spec


def render_deployed(name):
    """Deployed-state views (wings out, turret raised, lids open) in colour and clay."""
    ex = exmod()
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, f"{name}.blend"))
    ex.MODULES[:] = [o.name for o in bpy.data.objects if "pivot_m" in o.keys()]
    tur = bpy.data.objects.get("TurretPitch")
    if tur:  # show the cradle raised for the deployed view (limits from the object)
        tur["deploy_euler_deg"] = [25.0, 0.0, 0.0]
    ex.set_state(1.0)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y = 1200, 800
    sc.display.shading.light = "STUDIO"
    sc.display.shading.show_cavity = True
    sc.world = sc.world or bpy.data.worlds.new("World")
    sc.world.color = (0.58, 0.61, 0.65)
    centre = Vector((0.0, 0.0, 0.7))
    for view, loc, clay in (("deployed34", (-6.2, -6.8, 3.2), False), ("deployed_top", (0.0, 0.0, 11.0), True),
                            ("clay_deployed34", (-6.2, -6.8, 3.2), True)):
        sc.display.shading.color_type = "SINGLE" if clay else "MATERIAL"
        sc.display.shading.single_color = (0.66, 0.66, 0.68)
        cd = bpy.data.cameras.new("C")
        if view == "deployed_top":
            cd.type, cd.ortho_scale = "ORTHO", 6.2
        else:
            cd.lens = 50
        cam = bpy.data.objects.new("C", cd)
        sc.collection.objects.link(cam)
        cam.location = Vector(loc)
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.camera = cam
        sc.render.filepath = os.path.join(HERE, "previews", f"{name}_{view}.png")
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True)


# ---------------------------------------------------------------- validate
def stage_validate(cid, spec, outdir):
    ex = exmod()
    g = GEO[CARS[cid][1]]
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    parts = {o.name: v5["mesh_stats"](o) for o in meshes}
    total = sum(p["tris"] for p in parts.values())
    body = bpy.data.objects["Body"]
    blo, bhi = v5["bounds"]([body])
    alo, ahi = v5["bounds"]([o for o in meshes if not o.name.startswith("Mirrors")])
    wl, wh = v5["bounds"]([bpy.data.objects["Wheels"]])
    meas = {"length": bhi.y - blo.y, "width": bhi.x - blo.x, "height": ahi.z - min(0.0, alo.z),
            "wheel_envelope": wh.x - wl.x, "clearance": None}
    dims = {k: {"model_m": round(meas[k], 4), "target_m": g[k], "diff_pct": v5["pct"](meas[k], g[k])}
            for k in ("length", "width", "height")}
    issues = [f"{k} off by {d['diff_pct']}%" for k, d in dims.items() if abs(d["diff_pct"]) > 1.0]
    if meas["wheel_envelope"] > meas["width"] + 0.005:
        issues.append(f"tyres outside body: {meas['wheel_envelope']:.3f} > {meas['width']:.3f}")
    att = json.load(open(os.path.join(HERE, "previews", f"{spec['NAME']}_attach.json"), encoding="utf-8"))
    wc = att["wheel_centres_m"]
    wb = wc["rearL"][1] - wc["frontL"][1]
    if abs(wb - g["wheelbase"]) / g["wheelbase"] > 0.01:
        issues.append(f"wheelbase {wb:.3f} vs {g['wheelbase']}")
    if total > 60000:
        issues.append(f"LOD0 {total} > 60000")
    for n, p in parts.items():
        if p["tris"] > 20000:
            issues.append(f"{n} {p['tris']} tris > 20000")
        if p["degenerate_faces"] or p["loose_verts"] or not p["finite"]:
            issues.append(f"{n}: degenerate {p['degenerate_faces']} loose {p['loose_verts']}")
    # deployed envelope: every module at state 1, checked against the tyres and the body height
    ex.MODULES[:] = [o.name for o in meshes if "pivot_m" in o.keys()]
    ex.set_state(1.0)
    bpy.context.view_layer.update()
    env = {}
    for n in ex.MODULES:
        o = bpy.data.objects[n]
        lo, hi = v5["bounds"]([o])
        env[n] = {"min": [round(c, 3) for c in lo], "max": [round(c, 3) for c in hi]}
    if "WingL" in env:
        span = env["WingL"]["max"][0] - env["WingR"]["min"][0]
        env["_wing_span_m"] = round(span, 3)
        if abs(span - g["modules"]["deployedSpan"]) > 0.05:
            issues.append(f"wing span {span:.3f} vs {g['modules']['deployedSpan']}")
        tyre_r = spec["TYRE_R"]
        for side in ("L", "R"):  # deployed panel vs the rear tyre box (the arm passes ahead of the tyre)
            lo, hi = env[f"Wing{side}"]["min"], env[f"Wing{side}"]["max"]
            t = wc[f"rear{side}"]
            tw = (spec["TYRE_W_REAR"] or spec["TYRE_W"]) / 2
            ox = min(hi[0], abs(t[0]) + tw if side == "L" else -abs(t[0]) + tw) - max(lo[0], abs(t[0]) - tw if side == "L" else -abs(t[0]) - tw)
            oy = min(hi[1], t[1] + tyre_r) - max(lo[1], t[1] - tyre_r)
            env[f"_wing{side}_tyre_bbox_overlap_m"] = [round(ox, 3), round(oy, 3)]
    ex.set_state(0.0)
    res = {"vehicle": cid, "brief": CARS[cid][1], "lod0_tris": total, "parts": parts, "dimensions": dims,
           "wheelbase_m": round(wb, 4), "wheel_envelope_m": round(meas["wheel_envelope"], 4),
           "deployed_envelopes_m": env, "issues": issues,
           "notes": ["height includes everything at rest (HAVOC: stowed turret); width = Body shell, mirrors excluded",
                     "trim / lamp / badge shells are open single-sided parts wound outward (kit convention)"]}
    json.dump(res, open(os.path.join(outdir, "validate.json"), "w", encoding="utf-8"), indent=1)
    return res


# ---------------------------------------------------------------- export
def prepare(spec):
    v5["split_glass"](spec["split_y"])
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    from mathutils import Matrix
    for o in bpy.context.scene.objects:
        o.data.transform(o.matrix_world)
        o.matrix_world.identity()
        o.data.transform(Matrix.Scale(STUDS, 4))
        o.data.update()


def to_roblox(p, centre_y):
    """Blender metres (origin between the axles) -> Roblox studs relative to the skin's bounding-box
    bottom centre, which is how CarBuilder places a skin: (x, y, z)_B -> (-4x, 4z, 4(y - yc))_R."""
    return [round(-STUDS * p[0], 3), round(STUDS * p[2], 3), round(STUDS * (p[1] - centre_y), 3)]


def stage_lod_export(cid, spec, outdir):
    blend = os.path.join(HERE, f"{spec['NAME']}.blend")
    res = {}
    for lod in (0, 1, 2, 3):
        bpy.ops.wm.open_mainfile(filepath=blend)
        if lod == 0:  # attachments in studs from the rest-pose bounding box of all exported meshes
            lo, hi = v5["bounds"]([o for o in bpy.context.scene.objects if o.type == "MESH"])
            yc = 0.5 * (lo.y + hi.y)
            att = json.load(open(os.path.join(HERE, "previews", f"{spec['NAME']}_attach.json"), encoding="utf-8"))
            out = {"car": cid, "frame": "Roblox studs from the skin bounding-box bottom centre; nose -Z, up +Y, right +X",
                   "attachments": {n: {"pos": to_roblox(a["pos_m"], yc), "dir": [-a["dir"][0], a["dir"][2], a["dir"][1]],
                                       "follows": a["follows"]} for n, a in att["attachments"].items()},
                   "modules": {n: dict(m, pivot=to_roblox(m["pivot_m"], yc)) for n, m in att["modules"].items()},
                   "wheels": {n: to_roblox(p, yc) for n, p in att["wheel_centres_m"].items()},
                   "driverSeat": to_roblox(att["seat_driver_m"], yc) if att.get("seat_driver_m") else None,
                   # MeshPart.Position in Roblox = its mesh bounding-box centre: pivot_world = Body.CFrame * (pivot - partCentres.Body)
                   "partCentres": {o.name: to_roblox(list(0.5 * (v5["bounds"]([o])[0] + v5["bounds"]([o])[1])), yc)
                                   for o in bpy.context.scene.objects if o.type == "MESH"},
                   "euler_note": "module euler degrees are Blender XYZ about the pivot; Roblox axis map X->-X, Y->Z, Z->Y"}
            json.dump(out, open(os.path.join(outdir, "attachments.json"), "w", encoding="utf-8"), indent=1)
        prepare(spec)
        tris = v5["decimate_to"]({1: 30000, 2: 12000, 3: 3000}[lod]) if lod else v5["decimate_to"](60000)
        path = os.path.join(outdir, f"{cid}_LOD{lod}.fbx")
        v5["write_fbx"](path)
        res[f"LOD{lod}"] = {"tris": tris, "fbx": os.path.relpath(path, REPO).replace("\\", "/"), "sha": v5["sha"](path),
                            "round_trip": v5["round_trip"](path, spec["L"] * STUDS)}
    return res


def stage_mosaic(outdir, manifest):
    rows = []
    for cid in CARS:
        name = manifest["cars"].get(cid, {}).get("spec", {}).get("NAME")
        row = []
        for view in ("front34", "side", "rear34", "deployed34", "cabin_driver"):
            p = os.path.join(HERE, "previews", f"{name}_{view}.png")
            if not name or not os.path.exists(p):
                row.append(np.full((400, 600, 4), 0.5, dtype=np.float32))
                continue
            im = bpy.data.images.load(p)
            w, h = im.size
            row.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2])
            bpy.data.images.remove(im)
        rows.append(np.concatenate(row, axis=1))
    grid = np.concatenate(rows[::-1], axis=0)
    img = bpy.data.images.new("ExoticSheet", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel().tolist()
    img.filepath_raw = os.path.join(outdir, "EXOTIC_contact_sheet.png")
    img.file_format = "PNG"
    img.save()


def main():
    opt = parse()
    out = opt["output"]
    os.makedirs(out, exist_ok=True)
    mpath = os.path.join(out, "manifest.json")
    man = json.load(open(mpath, encoding="utf-8")) if os.path.exists(mpath) else {"cars": {}}
    srcs = ["carkit_abdur.py", "exotic_kit_abdur.py", "render_car_abdur.py", "build_exotic_batch.py"]
    shared = {s: v5["sha"](os.path.join(HERE, s)) for s in srcs}
    for cid in opt["cars"]:
        st = man["cars"].setdefault(cid, {"stages": {}})
        inputs = dict(shared, script=v5["sha"](os.path.join(HERE, CARS[cid][0])))
        same = st.get("inputs") == inputs
        cdir = os.path.join(out, cid)
        os.makedirs(cdir, exist_ok=True)
        try:
            if "build" in opt["stages"] and not (opt["resume"] and same and st["stages"].get("build") == "done"):
                st["spec"] = stage_build(cid)
                st["stages"] = {"build": "done"}
                log(f"{cid}: built + rendered")
            st["inputs"] = inputs
            spec = st.get("spec")
            if not spec:
                raise RuntimeError("no build yet")
            if "validate" in opt["stages"]:
                bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, f"{spec['NAME']}.blend"))
                v = stage_validate(cid, spec, cdir)
                st["stages"]["validate"] = "done"
                st["lod0_tris"], st["issues"] = v["lod0_tris"], v["issues"]
                log(f"{cid}: {v['lod0_tris']} tris, issues: {v['issues'] or 'none'}")
            if ("lod" in opt["stages"] or "export" in opt["stages"]) and not (
                    opt["resume"] and same and st["stages"].get("export") == "done"):
                st["lods"] = stage_lod_export(cid, spec, cdir)
                st["stages"]["lod"] = st["stages"]["export"] = "done"
                st["PASS_EXPORT"] = all(e["round_trip"]["length_check"] == "ok" for e in st["lods"].values())
                log(f"{cid}: LOD tris {[e['tris'] for e in st['lods'].values()]}")
            st["PASS_VISUAL"] = st.get("PASS_VISUAL", "pending human review")
            st["PASS_STUDIO"] = st.get("PASS_STUDIO", False)
            st["status"] = "STAGING_ONLY"
            st.pop("error", None)
        except Exception as exc:
            st["error"] = repr(exc)
            log(f"{cid}: FAILED {exc!r}")
        json.dump(man, open(mpath, "w", encoding="utf-8"), indent=1)
    if "mosaic" in opt["stages"]:
        stage_mosaic(out, man)
        log("contact sheet written")
    open(os.path.join(out, "batch.log"), "w", encoding="utf-8").write("\n".join(LOG) + "\n")
    print("EXOTIC_BATCH_DONE")


main()
