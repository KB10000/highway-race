# isl.py D blend tag,tag.. : islands (x>=0 half unless crossing) of the tags with box and tris
import bpy,sys,collections
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"]); W=set(A[2].split(","))
for o in bpy.data.objects:
    if o.type!="MESH": continue
    me=o.data; tg=me.attributes["tag"].data; K=[tuple(round(c,4) for c in v.co) for v in me.vertices]; par={}
    def f(a):
        while par.setdefault(a,a)!=a: par[a]=par[par[a]]; a=par[a]
        return a
    P=[p for p in me.polygons if T[tg[p.index].value] in W]
    for p in P:
        for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
    G=collections.defaultdict(list)
    for p in P: G[(f(K[p.vertices[0]]),T[tg[p.index].value])].append(p)
    for (k,t),ps in sorted(G.items(),key=lambda q:(q[0][1],-len(q[1]))):
        q=[me.vertices[i].co for p in ps for i in p.vertices]; b=[(min(v[j] for v in q),max(v[j] for v in q)) for j in range(3)]
        if b[0][1]<.02: continue
        print(t,o.name,len(ps),"x%.3f..%.3f y%.3f..%.3f z%.3f..%.3f"%(*b[0],*b[1],*b[2]))
