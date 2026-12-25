# Quality gate for a finished .blend (cars, props).  Headless:
#   blender.exe -b --factory-startup --python-exit-code 1 --python modelcheck.py -- model.blend [--limit 60000] [--json out.json]
# Prints per-object triangles, overall size in metres, symmetry error, loose verts, non-manifold edges, and
# overlaps between objects (tri pairs, rough depth). Fails on: too many tris, a mesh over 20k, or a moving part
# (wheels, rims, brakes) touching a fixed part. Fixed-part overlaps are listed for review, not failed.
# Options: --moving Wheels,Rims  --ignore Glass:Interior,Trim:Body  --json out.json
import bpy, bmesh, sys, json
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

A = sys.argv[sys.argv.index("--") + 1:]
path = A[0]
LIMIT = int(A[A.index("--limit") + 1]) if "--limit" in A else 60000
OUT = A[A.index("--json") + 1] if "--json" in A else None
IGNORE = set(A[A.index("--ignore") + 1].split(",")) if "--ignore" in A else set()  # pairs like Glass:Interior
bpy.ops.wm.open_mainfile(filepath=path)
dg = bpy.context.evaluated_depsgraph_get()

rep = dict(file=path.replace("\\", "/").split("/")[-1], objects={}, overlaps=[], fails=[])
bms, bvh, tot = {}, {}, 0
lo, hi = [1e9] * 3, [-1e9] * 3
for o in bpy.context.scene.objects:
    if o.type != "MESH" or o.hide_render:
        continue
    bm = bmesh.new(); bm.from_object(o, dg); bm.transform(o.matrix_world)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    n = len(bm.faces); tot += n
    for v in bm.verts:
        for i in range(3):
            lo[i] = min(lo[i], v.co[i]); hi[i] = max(hi[i], v.co[i])
    nm = sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary)
    loose = sum(1 for v in bm.verts if not v.link_faces)
    # symmetry: mean distance from each mirrored (x -> -x) vertex to the nearest vertex, in mm
    kd = KDTree(len(bm.verts))
    for i, v in enumerate(bm.verts):
        kd.insert(v.co, i)
    kd.balance()
    step = max(1, len(bm.verts) // 3000); d = [kd.find((-v.co.x, v.co.y, v.co.z))[2] for v in list(bm.verts)[::step]]
    sym = 1000 * sorted(d)[int(len(d) * .9)] if d else 0
    rep["objects"][o.name] = dict(tris=n, nonmanifold=nm, loose=loose, sym90_mm=round(sym, 1))
    bms[o.name] = bm; bvh[o.name] = BVHTree.FromBMesh(bm)
rep["tris"] = tot
rep["size_m"] = [round(hi[i] - lo[i], 3) for i in range(3)]
rep["min"] = [round(x, 3) for x in lo]
names = list(bvh)
MOVING = set(A[A.index("--moving") + 1].split(",")) if "--moving" in A else {"Wheels", "Rims", "Brakes", "Calipers", "Tyres", "Tires"}
DEPTH = float(A[A.index("--depth") + 1]) if "--depth" in A else 6.0  # mm a fixed part may sink into another
def depth_mm(a, b, hits):
    # how far a's triangle corners go behind b's surface (sampled), in mm; seated/touching parts give ~0
    fa = bms[a].faces; fa.ensure_lookup_table(); best = 0.0; at = None
    for ia, _ in hits[:: max(1, len(hits) // 400)]:
        for v in fa[ia].verts:
            loc, nrm, _, d = bvh[b].find_nearest(v.co)
            if loc is not None and (v.co - loc).dot(nrm) < 0 and d * 1000 > best:
                best, at = d * 1000, v.co
    return best, at
for i, a in enumerate(names):
    for b in names[i + 1:]:
        if f"{a}:{b}" in IGNORE or f"{b}:{a}" in IGNORE:
            continue
        hits = bvh[a].overlap(bvh[b])
        if not hits:
            continue
        d1, p1 = depth_mm(a, b, hits); d2, p2 = depth_mm(b, a, [(y, x) for x, y in hits])
        d, p = (d1, p1) if d1 >= d2 else (d2, p2)
        mv = (a in MOVING) != (b in MOVING)
        bad = mv  # depth is a rough guide only (open meshes fool it); fixed parts are reviewed in the pictures
        rep["overlaps"].append(dict(a=a, b=b, tri_pairs=len(hits), depth_mm=round(d, 1), moving=mv, bad=bad,
                                    at=[round(x, 3) for x in p] if p else None))
rep["overlaps"].sort(key=lambda r: (not r["bad"], -r["depth_mm"]))
if tot > LIMIT:
    rep["fails"].append(f"triangles {tot} > {LIMIT}")
bad = [r for r in rep["overlaps"] if r["bad"]]
if bad:
    rep["fails"].append(f"{len(bad)} moving-part overlaps (wheels, rims or brakes touching a fixed part)")
for k, v in rep["objects"].items():
    if v["tris"] > 20000:
        rep["fails"].append(f"{k}: {v['tris']} tris > 20000 per-mesh Roblox limit")
print("MODELCHECK " + json.dumps(rep, indent=1))
if OUT:
    json.dump(rep, open(OUT, "w"), indent=1)
print("MODELCHECK", "PASS" if not rep["fails"] else "FAIL: " + "; ".join(rep["fails"]))
sys.exit(1 if rep["fails"] else 0)
