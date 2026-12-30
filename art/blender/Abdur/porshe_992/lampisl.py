import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"])
for n in ("Headlights","Taillights","TailLens","Amber","Chrome"):
    o=bpy.data.objects[n]; t=o.data.attributes["tag"].data; V=o.data.vertices; par={}
    def f(a):
        while par.setdefault(a,a)!=a: a=par[a]
        return a
    K=[tuple(round(c,4) for c in v.co) for v in V]
    for p in o.data.polygons:
        for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
    G=collections.defaultdict(list)
    for p in o.data.polygons: G[T[t[p.index].value],f(K[p.vertices[0]])].append(p)
    for (g,_),P in sorted(G.items(),key=lambda a:a[0][0]):
        if n=="Chrome" and g not in("d_front","d_rear"): continue
        q=[V[i].co for p in P for i in p.vertices]; b=[(min(v[k] for v in q),max(v[k] for v in q)) for k in range(3)]
        if b[0][1]<-.01: continue
        print("LI",n,g,len(P)," ".join("%.3f..%.3f"%c for c in b))
