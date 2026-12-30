import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); B={}
for o in bpy.context.scene.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data; v=o.data.vertices
    for p in o.data.polygons:
        k=(T[t[p.index].value],o.name); b=B.setdefault(k,[9,-9,9,-9,9,-9,0])
        for i in p.vertices:
            c=v[i].co; x=abs(c.x)
            b[0]=min(b[0],x);b[1]=max(b[1],x);b[2]=min(b[2],c.y);b[3]=max(b[3],c.y);b[4]=min(b[4],c.z);b[5]=max(b[5],c.z)
        b[6]+=len(p.vertices)-2
S=collections.defaultdict(list)
for (t,o),b in B.items(): S[t].append(f"{o}[{b[0]:.2f}-{b[1]:.2f} {b[2]:.2f},{b[3]:.2f} {b[4]:.2f}-{b[5]:.2f}]{b[6]}")
for t in T:
    if t in S: print(t,"  ".join(S[t]))
