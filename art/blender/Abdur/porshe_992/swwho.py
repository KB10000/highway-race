# swwho.py D blend_tagged "x0,x1,y0,y1,z0,z1" : tags with faces centred in a box
import bpy,sys,collections
D,B,Q=sys.argv[sys.argv.index("--")+1:][:3]; q=[float(a) for a in Q.split(",")]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); T=list(bpy.context.scene["tags"]); C=collections.Counter()
for o in bpy.data.objects:
    if o.type=="MESH":
        for p in o.data.polygons:
            c=p.center
            if all(q[2*k]<=c[k]<=q[2*k+1] for k in range(3)): C[T[o.data.attributes["tag"].data[p.index].value],o.name]+=1
print("WHO",Q,dict(C))
