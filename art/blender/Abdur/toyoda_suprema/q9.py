import bpy,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/suprema_test.blend"); T=list(bpy.context.scene["tags"]); D={}
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data; v=o.data.vertices
    for p in o.data.polygons:
        k=(o.name,T[t[p.index].value]); q=np.array([v[i].co for i in p.vertices]); a=D.setdefault(k,[q.min(0),q.max(0),0]); a[0]=np.minimum(a[0],q.min(0)); a[1]=np.maximum(a[1],q.max(0)); a[2]+=len(p.vertices)-2
for k,(a,b,n) in sorted(D.items(),key=lambda e:e[0][1]):
    print("BB",k[1],k[0],n,a.round(2).tolist(),b.round(2).tolist())
