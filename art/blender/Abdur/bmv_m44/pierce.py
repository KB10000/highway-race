# pierce.py D blend [min mm] : every pair of parts (by tag) that cuts through each other, ranked by how deep the smaller side goes through
import bpy,sys,collections,numpy as np
from mathutils.bvhtree import BVHTree
D,b,*r=sys.argv[sys.argv.index("--")+1:]; lim=float(r[0]) if r else 2.; bpy.ops.wm.open_mainfile(filepath=D+"/"+b); TG=list(bpy.context.scene["tags"]); G={}
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data
    for p in o.data.polygons:
        if p.center.x<-.03: continue
        v,f=G.setdefault((o.name,TG[t[p.index].value]),([],[])); k=len(v); v+=[tuple(o.data.vertices[i].co) for i in p.vertices]; f.append(tuple(range(k,len(v))))
K=list(G); T={k:BVHTree.FromPolygons(*G[k]) for k in K}; B={k:(np.min(G[k][0],0),np.max(G[k][0],0)) for k in K}; R=[]
def side(P,Q):   # how far triangle P sticks through the plane of Q on its shorter side
    n=np.cross(Q[1]-Q[0],Q[2]-Q[0]); l=np.linalg.norm(n)
    if l<1e-12: return 0.
    d=(P-Q[0])@(n/l); return min(max(d.max(),0),max(-d.min(),0))
def mtd(P,Q):      # smallest move that takes the two triangles apart
    m=min(side(P,Q),side(Q,P))
    for i in range(3):
        for j in range(3):
            x=np.cross(P[(i+1)%3]-P[i],Q[(j+1)%3]-Q[j]); l=np.linalg.norm(x)
            if l<1e-9: continue
            p=P@(x/l); q=Q@(x/l); m=min(m,max(0.,min(p.max()-q.min(),q.max()-p.min())))
    return m
for i,a in enumerate(K):
    for c in K[i+1:]:
        if (B[a][0]>B[c][1]).any() or (B[c][0]>B[a][1]).any(): continue
        ov=T[a].overlap(T[c])
        if not ov: continue
        va,fa=G[a]; vc,fc=G[c]; e=[]
        for x,y in ov[:6000]:
            P=np.array([va[k] for k in fa[x][:3]]); Q=np.array([vc[k] for k in fc[y][:3]]); e.append((mtd(P,Q),tuple(P.mean(0) if np.ptp(P,0).sum()<np.ptp(Q,0).sum() else Q.mean(0))))
        big=[q for q in e if q[0]*1000>lim]
        if big: m=max(big); C=np.array([q[1] for q in big]); R.append((m[0]*1000,len(big),len(ov),a,c,m[1],C.min(0),C.max(0)))
R.sort(key=lambda r:-r[0]); print("PAIRS deeper than",lim,"mm:",len(R))
for m,n,t,a,c,p,l,h in R: print("P %5.1fmm n%4d/%4d  %s:%s  x  %s:%s  at"%(m,n,t,*a,*c),np.round(p,3).tolist()," box",np.round(l,2).tolist(),np.round(h,2).tolist())
