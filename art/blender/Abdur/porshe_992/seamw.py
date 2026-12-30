import bpy,sys,numpy as np
from collections import defaultdict
D=sys.argv[sys.argv.index("--")+1]; f=sys.argv[sys.argv.index("--")+2]
bpy.ops.wm.open_mainfile(filepath=f"{D}/{f}"); TG=list(bpy.context.scene["tags"]); B={}
P_=[]
for nm in ("Body","TailLens","LampCover","Glass"):
    o=bpy.data.objects.get(nm)
    if not o: continue
    m=o.data; v=np.array([p.co for p in m.vertices]); tg=np.zeros(len(m.polygons),int); m.attributes["tag"].data.foreach_get("value",tg)
    ids={}; w=[ids.setdefault(tuple(np.round(p,5)),len(ids)) for p in v]; P=np.zeros((len(ids),3)); P[w]=v
    E=defaultdict(lambda:defaultdict(int))
    for p,t in zip(m.polygons,tg):
        k=[w[i] for i in p.vertices]
        for a,b in zip(k,k[1:]+k[:1]): E[t][(min(a,b),max(a,b))]+=1
    for t,c in E.items():
        if TG[t].startswith("p_"):
            e=np.array([k for k,x in c.items() if x==1]).reshape(-1,2)
            if len(e): B[TG[t]]=(P[e[:,0]],P[e[:,1]])
R=defaultdict(list)
for n,(A,C) in B.items():
    M=(A+C)/2; M=M[M[:,0]>-.01]
    for p in M:
        best=(9,None)
        for m,(a,b) in B.items():
            if m==n: continue
            d=b-a; t=np.clip(((p-a)*d).sum(1)/((d*d).sum(1)+1e-12),0,1); g=np.linalg.norm(a+d*t[:,None]-p,axis=1).min()
            if g<best[0]: best=(g,m)
        if best[0]<.06: R[n,best[1]].append((best[0]*1000,*p))
for k,q in sorted(R.items()):
    q=np.array(q); 
    if len(q)<4: continue
    s=" ".join("%.0f@%.2f,%.2f,%.2f"%tuple(x) for x in q[q[:,0].argsort()[::-1]][::max(1,len(q)//9)][:4]) if np.percentile(q[:,0],75)>6 else ""
    print("SW",k[0],k[1],len(q),"pct",np.round(np.percentile(q[:,0],[10,50,75,95]),1),s)
