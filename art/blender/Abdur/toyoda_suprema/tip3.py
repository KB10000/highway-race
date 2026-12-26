import bpy,sys,bmesh
from collections import defaultdict
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/suprema_rig.blend")
for n in("Body","Shadow","Trim","Accents","InteriorTrim","GrilleMesh"):
    o=bpy.data.objects.get(n)
    if not o: continue
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=2e-5)
    E=[e for e in bm.edges if e.is_boundary and all(.70<v.co.x<.86 and 1.9<v.co.y<2.25 and .33<v.co.z<.42 for v in e.verts)]
    print("T3",n,len(E))
    for e in E[:40]: print("T3  ",[tuple(round(c,4) for c in v.co) for v in e.verts])
