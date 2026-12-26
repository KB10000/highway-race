# rim.py D blend obj:tag[:side] ... : outline (border edges) of a panel's outer sheet as ordered points
import bpy,sys,collections
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"])
for a in A[2:]:
    n,t=a.split(":")[:2]; me=bpy.data.objects[n].data; tg=me.attributes["tag"].data; K=[tuple(round(c,4) for c in v.co) for v in me.vertices]; E=collections.Counter()
    for p in me.polygons:
        if T[tg[p.index].value]==t and p.center.x>-.02:
            q=[K[i] for i in p.vertices]
            for u,v in zip(q,q[1:]+q[:1]):
                if u!=v: E[frozenset((u,v))]+=1
    N=collections.defaultdict(set)
    for e,c in E.items():
        if c==1: u,v=tuple(e); N[u].add(v); N[v].add(u)
    seen=set()
    for s in list(N):
        if s in seen: continue
        L=[s]; seen.add(s); c=s
        while True:
            m=[q for q in N[c] if q not in seen]
            if not m: break
            c=m[0]; seen.add(c); L.append(c)
        if len(L)>8: print("RIM",a,len(L)," ".join("%.3f,%.3f,%.3f"%q for q in L[::max(1,len(L)//46)]))
