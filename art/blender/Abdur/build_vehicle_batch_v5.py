"""V5 seven-car batch: build + render, validate, LODs, FBX export, round-trip check (Abdur, 2026-12-10).

Run headless (one Blender process for every car):
  blender-launcher.exe -b --factory-startup --python art/blender/Abdur/build_vehicle_batch_v5.py -- --all --resume
Options:
  --all | --vehicle ID [ID ...]   which cars (IDs below)
  --stage build|validate|lod|export|mosaic [...]   default: all stages in that order
  --resume                       skip a stage whose inputs (kit + car script hashes) are unchanged
  --output DIR                   candidate folder (default art/export/Abdur/V5); production FBXs are never touched
  --validate-only                open each saved .blend and re-validate; no build, LOD or export

Writes, per car, under DIR/<ID>/: <ID>_LOD0..3.fbx, validate.json; and DIR/manifest.json (hashes, per-stage status,
the checkpoint --resume reads), DIR/batch.log (deterministic: no timestamps), DIR/V5_contact_sheet.png.
Status flags follow the V5 brief: PASS_VISUAL is set by a person, never here; PASS_EXPORT when the FBX round-trips at
4 studs per metre; PASS_STUDIO only after a Studio test, so every candidate here is STAGING_ONLY.
"""

import hashlib
import json
import os
import runpy
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
STUDS_PER_M = 4.0
PART_LIMIT, PART_CUSHION, LOD0_MAX = 20000, 18000, 60000
LOD_MAX = {1: 30000, 2: 12000, 3: 3000}
# game id -> (car script, identity confirmed from art/reference/cars/<id>.webp, glass split Y (m) at the B-pillar)
CARS = {
    "ElantisN": ("elantis_n_v14_abdur.py", "2024 Hyundai Elantra N (CN7 facelift)", 0.66),
    "CivixR": ("civix_r_v1_abdur.py", "Honda Civic Type R FL5, 5-door hatch", 0.34),
    "MercC3": ("merc_c3_v1_abdur.py", "Mercedes-Benz C300 W206 sedan, AMG Line", 0.76),
    "TLS": ("tls_v4_abdur.py", "2024 Acura TLX A-Spec (facelift)", 0.50),
    "BmvM44": ("bmv_m44_v1_abdur.py", "BMW M440i Gran Coupe G26, 4-door (sheet: 'M44 Gran')", 0.76),
    "AvdiS5": ("avdi_s5_v1_abdur.py", "Audi S5 Sportback, 5-door fastback", 0.66),
    "KamriTRS": ("kamri_trs_v1_abdur.py", "Toyota Camry TRD (XV70), sheet: 'Kamri TRS'", 0.65),
}
STAGES = ["build", "validate", "lod", "export", "mosaic"]


def parse():
    a = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    opt = {"cars": [], "stages": [], "resume": False, "output": os.path.join(REPO, "art", "export", "Abdur", "V5"),
           "validate_only": False}
    key = None
    for t in a:
        if t == "--all":
            opt["cars"] = list(CARS)
        elif t == "--resume":
            opt["resume"] = True
        elif t == "--validate-only":
            opt["validate_only"] = True
        elif t in ("--vehicle", "--stage", "--output"):
            key = t
        elif key == "--vehicle":
            opt["cars"].append(t)
        elif key == "--stage":
            opt["stages"].append(t)
        elif key == "--output":
            opt["output"] = os.path.abspath(t)
            key = None
    opt["cars"] = opt["cars"] or list(CARS)
    opt["stages"] = ["validate"] if opt["validate_only"] else (opt["stages"] or STAGES)
    bad = [c for c in opt["cars"] if c not in CARS] + [s for s in opt["stages"] if s not in STAGES]
    if bad:
        raise SystemExit(f"unknown vehicle/stage: {bad}")
    return opt


def sha(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()[:16]


LOG = []


def log(msg):
    LOG.append(msg)
    print("[V5]", msg)


# ---------------------------------------------------------------- build (+ inspection renders)
def stage_build(car_id):
    script = CARS[car_id][0]
    argv = sys.argv
    sys.argv = ["blender", "--", script]
    try:  # render_car_abdur.py builds the car (saves <NAME>.blend + report) and renders colour + clay views
        ns = runpy.run_path(os.path.join(HERE, "render_car_abdur.py"), run_name="__main__")
    finally:
        sys.argv = argv
    kit = ns["kit"]
    spec = {k: kit[k] for k in ("NAME", "L", "W", "H", "WB", "TRACK_F", "TRACK_R", "TYRE_R", "TYRE_W", "FRONT_OH")}
    return spec


# ---------------------------------------------------------------- validate
def mesh_stats(o):
    me = o.data
    me.calc_loop_triangles()
    deg = sum(1 for p in me.polygons if p.area < 1e-10)
    edge_faces = {}
    for p in me.polygons:
        for ek in p.edge_keys:
            edge_faces[ek] = edge_faces.get(ek, 0) + 1
    open_edges = sum(1 for e in me.edges if edge_faces.get(e.key, 0) == 1)
    nonman = sum(1 for e in me.edges if edge_faces.get(e.key, 0) > 2)
    loose = len(me.vertices) - len({v for p in me.polygons for v in p.vertices})
    finite = all(all(np.isfinite(c) for c in v.co) for v in me.vertices)
    ngons = sum(1 for p in me.polygons if len(p.vertices) > 4)
    return {"tris": len(me.loop_triangles), "degenerate_faces": deg, "open_edges": open_edges,
            "nonmanifold_edges": nonman, "loose_verts": loose, "finite": finite, "ngons": ngons}


def bounds(objs):
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3):
                lo[i], hi[i] = min(lo[i], w[i]), max(hi[i], w[i])
    return lo, hi


def pct(a, b):
    return round(100.0 * (a - b) / b, 2)


def stage_validate(car_id, spec, outdir):
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    parts = {o.name: mesh_stats(o) for o in meshes}
    total = sum(p["tris"] for p in parts.values())
    body = bpy.data.objects.get("Body")
    blo, bhi = bounds([body])
    alo, ahi = bounds(meshes)
    wheels = bpy.data.objects.get("Wheels")
    measured = {"body_length": bhi.y - blo.y, "body_width": bhi.x - blo.x, "height": bhi.z - min(0.0, blo.z)}
    dims = {k: {"model_m": round(v, 4), "target_m": t, "diff_pct": pct(v, t)}
            for (k, v), t in zip(measured.items(), (spec["L"], spec["W"], spec["H"]))}
    wl, wh = bounds([wheels]) if wheels else (Vector(), Vector())
    issues = []
    for k, d in dims.items():
        if abs(d["diff_pct"]) > 1.0:
            issues.append(f"{k} off by {d['diff_pct']}%")
    if total > LOD0_MAX:
        issues.append(f"LOD0 {total} tris > {LOD0_MAX}")
    for n, p in parts.items():
        if p["tris"] > PART_CUSHION:
            issues.append(f"{n} {p['tris']} tris > {PART_CUSHION} cushion (Roblox limit {PART_LIMIT})")
        if p["degenerate_faces"] or p["loose_verts"] or not p["finite"]:
            issues.append(f"{n}: degenerate {p['degenerate_faces']}, loose {p['loose_verts']}, finite {p['finite']}")
    res = {
        "vehicle": car_id, "identity": CARS[car_id][1], "lod0_tris": total, "parts": parts, "dimensions": dims,
        "overall_bounds_m": {"min": [round(c, 4) for c in alo], "max": [round(c, 4) for c in ahi]},
        "wheel_envelope_width_m": round(wh.x - wl.x, 4) if wheels else None,
        "track_targets_m": [spec["TRACK_F"], spec["TRACK_R"]], "wheelbase_m": spec["WB"],
        "tyre_diameter_m": round(2 * spec["TYRE_R"], 4),
        "landmark_error": "unverified: no matched-pose landmark fit has been run",
        "open_shells_note": "trim/lamp/badge shells are intentional open single-sided parts wound outward",
        "issues": issues,
    }
    with open(os.path.join(outdir, "validate.json"), "w", encoding="utf-8") as fh:
        json.dump(res, fh, indent=1)
    return res


# ---------------------------------------------------------------- export copies (LODs) + round trip
def split_glass(split_y):
    import bmesh

    glass = bpy.data.objects.get("Glass")
    if glass is None:
        return
    rear = glass.copy()
    rear.data = glass.data.copy()
    rear.name = rear.data.name = "RearGlass"
    bpy.context.scene.collection.objects.link(rear)
    for obj, keep_front in ((glass, True), (rear, False)):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        gone = [f for f in bm.faces if ((obj.matrix_world @ f.calc_center_median()).y < split_y) != keep_front]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(obj.data)
        bm.free()


def prepare_export_copy(car_id):
    """Operates on the open scene, which is already a throwaway copy (the .blend on disk is untouched)."""
    split_glass(CARS[car_id][2])
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    for o in bpy.context.scene.objects:
        o.data.transform(o.matrix_world)
        o.matrix_world.identity()
        o.data.transform(Matrix.Scale(STUDS_PER_M, 4))  # 1 m -> 4 studs, exactly once
        o.data.update()


KEEP_FULL = {"Wheels", "Glass", "RearGlass", "Headlights", "Taillights"}  # silhouette / signature parts


def decimate_to(target, passes=3):
    total = 0
    for _ in range(passes):  # protected parts make one pass overshoot; repeat until under the cap
        total = _decimate_once(target * 0.97)
        if total <= target:
            break
    return total


def _decimate_once(target):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in objs:
        o.data.calc_loop_triangles()
    tri = {o.name: len(o.data.loop_triangles) for o in objs}
    total = sum(tri.values())
    if total <= target:
        return total
    ratio = target / total
    for o in objs:
        r = min(1.0, ratio * (1.6 if o.name in KEEP_FULL and ratio > 0.2 else 1.0))
        if r >= 0.999 or tri[o.name] < 40:
            continue
        m = o.modifiers.new("LOD", "DECIMATE")
        m.decimate_type, m.ratio, m.use_collapse_triangulate = "COLLAPSE", r, True
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
    for o in objs:
        o.data.calc_loop_triangles()
    return sum(len(o.data.loop_triangles) for o in objs)


def write_fbx(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(  # identical settings to export_real_cars_abdur.py / tools/blender/export_fbx.py
        filepath=path, use_selection=False, object_types={"MESH"}, global_scale=1.0, apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y", bake_space_transform=True,
        use_mesh_modifiers=True, mesh_smooth_type="FACE", add_leaf_bones=False, path_mode="COPY", embed_textures=True)


def round_trip(path, expect_len_studs):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path, axis_forward="-Z", axis_up="Y")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo, hi = bounds(meshes)
    names = sorted(o.name for o in meshes)
    tris = 0
    for o in meshes:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    size = hi - lo
    ok = abs(size.y - expect_len_studs) / expect_len_studs < 0.02 and size.z < size.y
    return {"size_xyz": [round(size.x, 3), round(size.y, 3), round(size.z, 3)], "parts": names, "tris": tris,
            "length_check": "ok" if ok else "MISMATCH"}


def stage_lod_export(car_id, spec, outdir, do_lod, do_export):
    blend = os.path.join(HERE, f"{spec['NAME']}.blend")
    res = {}
    for lod in (0, 1, 2, 3):
        if lod and not do_lod:
            continue
        bpy.ops.wm.open_mainfile(filepath=blend)
        prepare_export_copy(car_id)
        tris = decimate_to(LOD_MAX[lod]) if lod else decimate_to(LOD0_MAX)
        path = os.path.join(outdir, f"{car_id}_LOD{lod}.fbx")
        entry = {"tris": tris}
        if do_export:
            write_fbx(path)
            entry["fbx"] = os.path.relpath(path, REPO).replace("\\", "/")
            entry["sha"] = sha(path)
            entry["round_trip"] = round_trip(path, spec["L"] * STUDS_PER_M)
        res[f"LOD{lod}"] = entry
    return res


# ---------------------------------------------------------------- mosaic
def stage_mosaic(outdir, ids):
    tiles = []
    for cid in ids:
        name = MANIFEST["cars"].get(cid, {}).get("spec", {}).get("NAME")
        row = []
        for view in ("front34", "side", "rear34"):
            p = os.path.join(HERE, "previews", f"{name}_{view}.png")
            if not name or not os.path.exists(p):
                row.append(np.full((400, 600, 4), 0.5, dtype=np.float32))
                continue
            im = bpy.data.images.load(p)
            w, h = im.size
            row.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2])
            bpy.data.images.remove(im)
        tiles.append(np.concatenate(row, axis=1))
    grid = np.concatenate(tiles[::-1], axis=0)  # Blender images are bottom-up: first car ends on top
    img = bpy.data.images.new("V5Sheet", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel().tolist()
    img.filepath_raw = os.path.join(outdir, "V5_contact_sheet.png")
    img.file_format = "PNG"
    img.save()


# ---------------------------------------------------------------- main
MANIFEST = {}


def main():
    opt = parse()
    out = opt["output"]
    os.makedirs(out, exist_ok=True)
    mpath = os.path.join(out, "manifest.json")
    MANIFEST.update(json.load(open(mpath, encoding="utf-8")) if os.path.exists(mpath) else {"cars": {}})
    MANIFEST["kit_sha"] = kit_sha = sha(os.path.join(HERE, "carkit_abdur.py"))
    MANIFEST["render_sha"] = sha(os.path.join(HERE, "render_car_abdur.py"))
    for cid in opt["cars"]:
        script, ident, _ = CARS[cid]
        st = MANIFEST["cars"].setdefault(cid, {"stages": {}})
        st["identity"] = ident
        inputs = {"kit": kit_sha, "script": sha(os.path.join(HERE, script)),
                  "reference": sha(os.path.join(REPO, "art", "reference", "cars", f"{cid}.webp"))}
        same = st.get("inputs") == inputs
        cdir = os.path.join(out, cid)
        os.makedirs(cdir, exist_ok=True)
        try:
            if "build" in opt["stages"] and not (opt["resume"] and same and st["stages"].get("build") == "done"):
                st["spec"] = stage_build(cid)
                st["stages"] = {"build": "done"}  # downstream stages are stale after a rebuild
                log(f"{cid}: built + rendered")
            elif "build" in opt["stages"]:
                log(f"{cid}: build skipped (inputs unchanged)")
            st["inputs"] = inputs
            spec = st.get("spec")
            if not spec:
                raise RuntimeError("no build yet: run the build stage first")
            if "validate" in opt["stages"]:
                bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, f"{spec['NAME']}.blend"))
                v = stage_validate(cid, spec, cdir)
                st["stages"]["validate"] = "done"
                st["lod0_tris"], st["issues"] = v["lod0_tris"], v["issues"]
                log(f"{cid}: validated, {v['lod0_tris']} tris, issues: {v['issues'] or 'none'}")
            want_lod, want_exp = "lod" in opt["stages"], "export" in opt["stages"]
            if (want_lod or want_exp) and not (opt["resume"] and same and st["stages"].get("export") == "done"):
                st["lods"] = stage_lod_export(cid, spec, cdir, want_lod, want_exp)
                st["stages"]["lod" if want_lod else "lod0"] = "done"
                if want_exp:
                    st["stages"]["export"] = "done"
                    ok = all(e.get("round_trip", {}).get("length_check") == "ok" for e in st["lods"].values())
                    st["PASS_EXPORT"] = ok
                log(f"{cid}: LOD tris {[e['tris'] for e in st['lods'].values()]}")
            st["PASS_VISUAL"] = st.get("PASS_VISUAL", "pending human review")
            st["PASS_STUDIO"] = False
            st["status"] = "STAGING_ONLY"
        except Exception as exc:  # one car failing never blocks the others
            st["error"] = repr(exc)
            log(f"{cid}: FAILED {exc!r}")
        with open(mpath, "w", encoding="utf-8") as fh:
            json.dump(MANIFEST, fh, indent=1)
    if "mosaic" in opt["stages"]:
        stage_mosaic(out, list(CARS))
        log("contact sheet written")
    with open(os.path.join(out, "batch.log"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(LOG) + "\n")
    print("V5_BATCH_DONE")


main()
