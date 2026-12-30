# slice.py D blend axis value tol xmin..: section through chosen plane: segments per object:tag
import bpy,sys
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); ax={"x":0,"y":1,"z":2}[A[2]]; v=float(A[3]); B=[float(q) for q in A[4].split(",")]; T=list(bpy.context.scene.get("tags",[]))
import collections; R=collections.defaultdict(list); o_=[i for i in range(3) if i!=ax]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes.get("tag")
    for p in o.data.polygons:
        q=[o.data.vertices[i].co for i in p.vertices]; s=[]
        for a,b in zip(q,q[1:]+q[:1]):
            if (a[ax]-v)*(b[ax]-v)<0: m=a.lerp(b,(v-a[ax])/(b[ax]-a[ax])); s.append((round(m[o_[0]],3),round(m[o_[1]],3)))
        if len(s)==2 and any(B[0]<=k[0]<=B[1] and B[2]<=k[1]<=B[3] for k in s): R[o.name+":"+(T[t.data[p.index].value] if t else "")].append(s)
for k,l in sorted(R.items()):
    # chain
    P=sorted({q for s in l for q in s}); print("SL",k,len(l),P if len(P)<40 else P[::len(P)//30])
