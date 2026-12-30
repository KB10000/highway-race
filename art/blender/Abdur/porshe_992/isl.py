import bpy,sys,collections
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"])
for q in A[1:]:
    t,o=q.split("/"); me=bpy.data.objects[o].data; tg=me.attributes["tag"].data; par={}
    def f(a):
        while par.setdefault(a,a)!=a: par[a]=par[par[a]]; a=par[a]
        return a
    K=[tuple(round(c,4) for c in v.co) for v in me.vertices]; ps=[p for p in me.polygons if T[tg[p.index].value]==t]
    for p in ps:
        for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
    G=collections.defaultdict(list)
    for p in ps: G[f(K[p.vertices[0]])]+= [K[i] for i in p.vertices]
    print("#",q)
    for P in G.values():
        b=[(min(p[k] for p in P),max(p[k] for p in P)) for k in range(3)]
        if b[0][0]+b[0][1]>=-1e-6: print(" ".join(f"{a:.3f},{c:.3f}" for a,c in b),len(P)//3)
