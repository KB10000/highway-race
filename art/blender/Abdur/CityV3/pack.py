"""Everything in one FBX, so it is a single upload/import: blender --background --python pack.py -- OUTDIR
Groups stand 400 apart on x; manifest.json holds each mesh's centre and size in its group's own space
(Roblox axes: -x, z, y), which is what the installer uses, so the spacing does not matter."""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa
import kit, city_v3, props

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
reset()
for f in city_v3.ALL.values():
    f()
for f in props.ALL:
    f()
man, slot = [], {}
for grp, name, ob, _, _ in kit.PARTS:
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    key = grp if grp != "Props" else (name[:-4] if name.endswith("Glow") else name)
    slot.setdefault(key, len(slot) * 400)
    c, s = [(a + b) / 2 for a, b in zip(lo, hi)], [b - a for a, b in zip(lo, hi)]
    loose = {k for e in ob.data.edges for k in ()}
    zero = sum(1 for p in ob.data.polygons if p.area < 1e-7)
    man.append(dict(group=key, part=name, mesh=ob.name, tris=tris(ob), centre=[round(-c[0], 4), round(c[2], 4), round(c[1], 4)],
                    size=[round(s[0], 4), round(s[2], 4), round(s[1], 4)], flat=zero, coloured=len(ob.data.color_attributes)))
    ob.location = (slot[key], 0, 0)
for o in list(bpy.data.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
export(os.path.join(out, "CITY_PACK.fbx"))
json.dump(man, open(os.path.join(out, "manifest.json"), "w"), indent=0)
for m in man:
    print("PACK", m["mesh"], m["tris"], m["size"], "flat", m["flat"], "col", m["coloured"])
print("PACKTOTAL", len(man), sum(m["tris"] for m in man), max(m["tris"] for m in man))
