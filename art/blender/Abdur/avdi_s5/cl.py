import bpy,sys
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); TG=bpy.context.scene["tags"]; X=[float(q) for q in A[2:8]]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data; par={}
    def f(a):
        while par.setdefault(a,a)!=a: a=par[a]
        return a
    K=[tuple(round(c,4) for c in v.co) for v in o.data.vertices]
    for p in o.data.polygons:
        for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
    G={}
    for p in o.data.polygons: G.setdefault(f(K[p.vertices[0]]),[]).append(p)
    for ps in G.values():
        P=[o.data.vertices[i].co for p in ps for i in p.vertices]; b=[(min(q[k] for q in P),max(q[k] for q in P)) for k in range(3)]
        if all(b[k][0]<X[2*k+1] and b[k][1]>X[2*k] for k in range(3)): print("ISL",o.name,TG[t[ps[0].index].value],len(ps),[tuple(round(c,3) for c in e) for e in b])
