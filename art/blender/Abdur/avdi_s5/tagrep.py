import bpy,sys,collections
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"]); R=collections.defaultdict(list)
for o in bpy.data.objects:
    if o.type!="MESH": continue
    c=collections.defaultdict(lambda:[0,9,-9,9,-9,9,-9]); a=o.data.attributes["tag"].data
    for p in o.data.polygons:
        q=c[T[a[p.index].value]]; q[0]+=len(p.vertices)-2; v=p.center
        for i,k in enumerate((abs(v.x),v.y,v.z)): q[1+2*i]=min(q[1+2*i],k); q[2+2*i]=max(q[2+2*i],k)
    for t,q in c.items(): R[t].append(f"{o.name} {q[0]} y{q[3]:.2f}..{q[4]:.2f}")
for t in R: print("TAG",t,"|",", ".join(R[t]))
