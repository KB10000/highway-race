import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); C=collections.Counter()
for o in bpy.context.scene.objects:
    if o.type=="MESH":
        t=o.data.attributes["tag"].data
        for p in o.data.polygons: C[T[t[p.index].value],o.name]+=len(p.vertices)-2
print("; ".join(f"{a}/{b} {n}" for (a,b),n in C.most_common(34)))
