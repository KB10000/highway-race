import bpy,sys,pickle,numpy as np
W=sys.argv[sys.argv.index("--")+1]
P=lambda n:pickle.load(open(W+"/cache/%s.pkl"%n,"rb"))
bpy.ops.wm.open_mainfile(filepath=W+"/suprema_test.blend"); T=list(bpy.context.scene["tags"])
for n in ("door","door_T","glass_D","duck","hborder","hatch","pillar","quarter"):
    for l in sorted(P(n)["loops"],key=len)[-1:]:
        l=np.array(l); k=max(1,len(l)//30); print("OL",n,len(l),[tuple(q.round(3).tolist()) for q in l[::k]])
# islands of tricky tags
import collections
for o in bpy.data.objects:
    if o.type!="MESH": continue
    me=o.data; t=me.attributes["tag"].data
    for tg in ("d_top","d_tail","d_rear","d_boot","p_lamp_R","d_headlamp","d_high","d_low","d_drl","d_signal","d_reverse","p_mark_F","p_mark_R","roofin","display","wheel","shifter","pillar"):
        if tg not in T: continue
        k=T.index(tg); fs=[p for p in me.polygons if t[p.index].value==k]
        if not fs: continue
        par={}
        def f(a):
            while par.setdefault(a,a)!=a: par[a]=par[par[a]]; a=par[a]
            return a
        K=[tuple(round(c,4) for c in v.co) for v in me.vertices]
        for p in fs:
            for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
        G=collections.defaultdict(list)
        for p in fs: G[f(K[p.vertices[0]])]+=[K[i] for i in p.vertices]
        B=sorted([(np.min(g,0).round(2).tolist(),np.max(g,0).round(2).tolist()) for g in G.values() if np.max(g,0)[0]>.001],key=str)
        print("IS",tg,o.name,len(B),B[:7] if tg in("d_tail","d_top","d_boot","d_reverse","d_rear","display","wheel","p_lamp_R") else "")
