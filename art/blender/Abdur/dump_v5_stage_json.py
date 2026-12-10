"""Dump each V5 car's LOD0 parts (same prep as the FBX export: glass split, x4 studs) to compact JSON
for staging in a local Studio test place via EditableMesh (no asset upload)."""
import bpy, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "export", "Abdur", "V5", "_stage_json"))  # local only, not committed
src = open(os.path.join(HERE, "build_vehicle_batch_v5.py"), encoding="utf-8").read().rsplit("\nmain()", 1)[0]
sys.argv = ["blender", "--"]
ns = {"__file__": os.path.join(HERE, "build_vehicle_batch_v5.py"), "__name__": "batch"}
exec(compile(src, "batch", "exec"), ns)
NAMES = {"ElantisN": "ElantisN_v14", "CivixR": "CivixR_v1", "MercC3": "MercC3_v1", "TLS": "TLS_v4",
         "BmvM44": "BmvM44_v1", "AvdiS5": "AvdiS5_v1", "KamriTRS": "KamriTRS_v1"}
index = {}
for cid, name in NAMES.items():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, name + ".blend"))
    ns["prepare_export_copy"](cid)
    os.makedirs(os.path.join(OUT, cid), exist_ok=True)
    parts = []
    for o in bpy.context.scene.objects:
        me = o.data
        me.calc_loop_triangles()
        try:
            cn = [tuple(v.vector) for v in me.corner_normals]
        except AttributeError:
            me.calc_normals_split()
            cn = [tuple(l.normal) for l in me.loops]
        pos = [(-v.co.x, v.co.z, v.co.y) for v in me.vertices]  # Blender studs -> Roblox (X, Y, Z)
        nidx, nrm, tris = {}, [], []
        for lt in me.loop_triangles:
            for li, vi in zip(lt.loops, lt.vertices):
                n = cn[li]
                key = (round(-n[0], 3), round(n[2], 3), round(n[1], 3))
                if key not in nidx:
                    nidx[key] = len(nrm)
                    nrm.append(key)
                tris += [vi, nidx[key]]
        data = {"p": [round(c, 3) for p in pos for c in p], "n": [c for k in nrm for c in k], "t": tris}
        with open(os.path.join(OUT, cid, o.name + ".json"), "w") as fh:
            json.dump(data, fh, separators=(",", ":"))
        parts.append({"name": o.name, "tris": len(me.loop_triangles), "verts": len(pos)})
    index[cid] = parts
    print("DUMPED", cid, len(parts))
with open(os.path.join(OUT, "index.json"), "w") as fh:
    json.dump(index, fh)
