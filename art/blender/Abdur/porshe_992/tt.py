import bpy,sys
from collections import Counter
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/p992_test.blend"); TG=list(bpy.context.scene["tags"]); C=Counter()
for o in bpy.data.objects:
    if o.type!="MESH": continue
    m=o.data; t=[0]*len(m.polygons); m.attributes["tag"].data.foreach_get("value",t)
    for p,k in zip(m.polygons,t): C[o.name+"/"+TG[k]]+=len(p.vertices)-2
for k,v in C.most_common(32): print("TT",k,v)
