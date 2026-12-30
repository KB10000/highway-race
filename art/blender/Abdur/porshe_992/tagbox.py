# tagbox.py D blend : per tag+material: tris, box (|x| max)
import bpy,sys,collections
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); T=list(bpy.context.scene["tags"]); G=collections.defaultdict(dict)
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data; V=o.data.vertices
    for p in o.data.polygons:
        g=G[T[t[p.index].value]].setdefault(o.name,[0,[9]*3,[-9]*3]); g[0]+=len(p.vertices)-2
        for i in p.vertices:
            for k in range(3): c=V[i].co[k]; g[1][k]=min(g[1][k],c); g[2][k]=max(g[2][k],c)
for t in T:
    print("TB",t,"; ".join("%s %d [%.2f %.2f|%.2f %.2f|%.2f %.2f]"%(n,q,a[0],b[0],a[1],b[1],a[2],b[2]) for n,(q,a,b) in G[t].items()))
