import bpy,sys,numpy as np,collections
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/suprema_test.blend"); T=list(bpy.context.scene["tags"]); o=bpy.data.objects["Body"]; t=o.data.attributes["tag"].data; v=o.data.vertices; k=T.index("p_door"); E=collections.Counter()
F=[p for p in o.data.polygons if t[p.index].value==k and p.center.x>0]
K=lambda i:tuple(round(c,5) for c in v[i].co)
for p in F:
    q=[K(i) for i in p.vertices]
    for a,b in zip(q,q[1:]+q[:1]): E[(a,b)]+=1
B=[e for e in E if (e[1],e[0]) not in E]; nx=collections.defaultdict(list)
for a,b in B: nx[a].append(b)
seen=set()
for s in list(nx):
    if s in seen: continue
    st=[s];c=[]
    while st:
        p=st.pop()
        if p in seen: continue
        seen.add(p); c.append(p); st+=nx[p]
    c=np.array(c); print("L",len(c),c.min(0).round(3).tolist(),c.max(0).round(3).tolist())
D=[(e,E[e]) for e in E if E[e]>1]; print("L dup",len(D))
pt=max((l for l in [[k for k in nx]]),key=len); s=min(nx,key=lambda p:p[2]); c=[s]; 
while True:
    n=[q for q in nx[c[-1]] if q not in c]
    if not n: break
    c.append(n[0])
print("L ring",len(c),[tuple(round(e,3) for e in q) for q in c])
