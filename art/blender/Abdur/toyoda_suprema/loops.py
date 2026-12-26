import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/s5_rig.blend")
def run(name,sel):
    me=bpy.data.objects[name].data; K=lambda i:tuple(round(c,4) for c in me.vertices[i].co); par={}
    def f(a):
        while par.setdefault(a,a)!=a: a=par[a]
        return a
    for p in me.polygons:
        for i in p.vertices[1:]: par[f(K(i))]=f(K(p.vertices[0]))
    G=collections.defaultdict(list)
    for p in me.polygons: G[f(K(p.vertices[0]))].append(p)
    for g in G.values():
        if len(g) not in sel: continue
        E=collections.Counter()
        for p in g:
            v=[K(i) for i in p.vertices]
            for a,b in zip(v,v[1:]+v[:1]): E[frozenset((a,b))]+=1
        nx=collections.defaultdict(list)
        for e,c in E.items():
            if c==1 and len(e)==2: a,b=e; nx[a].append(b); nx[b].append(a)
        seen=set()
        for s in list(nx):
            if s in seen: continue
            L=[s]; seen.add(s)
            while 1:
                n=[q for q in nx[L[-1]] if q not in seen]
                if not n: break
                L.append(n[0]); seen.add(n[0])
            print(name,len(g),"loop",len(L)," ".join("%.3f,%.3f,%.3f"%q for q in L if q[0]>-.01))
run("HatchDark",(126,64,16,60)); run("HatchLining",(42,32)); run("RearGlass",(240,)); run("Hatch",(30,))
