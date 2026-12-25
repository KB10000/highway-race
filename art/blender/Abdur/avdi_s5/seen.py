# seen.py (from pierce.py) D blend [min mm] : every pair of parts (by tag) that cuts through each other, ranked by how deep the smaller side goes through
import bpy,sys,collections,numpy as np
from mathutils.bvhtree import BVHTree
D,b,*r=sys.argv[sys.argv.index("--")+1:]; lim=float(r[0]) if r else 2.; bpy.ops.wm.open_mainfile(filepath=D+"/"+b); TG=list(bpy.context.scene["tags"]); G={}
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data
    for p in o.data.polygons:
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
# which cuts can be seen: rays from cameras around the car and from the seats to every cut point; glass is looked through
from mathutils import Vector
import math
V=[];F=[];GL=("Glass","RearGlass","LampCover","TailLens")
for o in bpy.data.objects:
    if o.type!="MESH" or any(g in o.name for g in GL): continue
    k=len(V); V+=[tuple(v.co) for v in o.data.vertices]; F+=[tuple(i+k for i in p.vertices) for p in o.data.polygons]
ALL=BVHTree.FromPolygons(V,F)
OUT=[(r*math.sin(a),-r*math.cos(a),z) for r,z in ((3.6,.5),(3.6,1.3),(3.4,2.4)) for a in np.linspace(0,2*math.pi,16,False)]
IN=[(s*.36,y,z) for s in (1,-1) for y in (.02,.18) for z in (1.10,1.18)]+[(s*.36,1.0,1.1) for s in (1,-1)]+[(0,.3,1.15),(0,.1,1.0)]
R=[]
for i,a in enumerate(K):
    for c in K[i+1:]:
        if (B[a][0]>B[c][1]).any() or (B[c][0]>B[a][1]).any(): continue
        ov=T[a].overlap(T[c])
        if not ov: continue
        va,fa=G[a]; vc,fc=G[c]; pts=[]; big=0
        for x,y in ov[:3000]:
            P=np.array([va[k] for k in fa[x][:3]]); Q=np.array([vc[k] for k in fc[y][:3]]); m=mtd(P,Q)*1000
            if m<lim: continue
            big=max(big,m)
            for A_,B_ in ((P,Q),(Q,P)):   # where the edges of one go through the other
                n=np.cross(B_[1]-B_[0],B_[2]-B_[0]); 
                for e in range(3):
                    p,q=A_[e],A_[(e+1)%3]; dp,dq=(p-B_[0])@n,(q-B_[0])@n
                    if dp*dq<0:
                        w=p+(q-p)*dp/(dp-dq); M=np.stack([B_[1]-B_[0],B_[2]-B_[0]],1); uv=np.linalg.lstsq(M,w-B_[0],rcond=None)[0]
                        if uv.min()>-.01 and uv.sum()<1.01: pts.append(w)
        if not pts: continue
        pts=np.array(pts); pts=pts[np.linspace(0,len(pts)-1,min(40,len(pts))).astype(int)]; so=si=0; ex=None
        for w in pts:
            for S,k in ((OUT,0),(IN,1)):
                hit=0
                for c_ in S:
                    d=Vector(w)-Vector(c_); L=d.length; h=ALL.ray_cast(Vector(c_),d.normalized(),L+.01)
                    if h[0] is None or h[3]>L-.0015: hit+=1; ex=(np.round(w,3).tolist(),[round(q,2) for q in c_])
                if k: si+=hit>0
                else: so+=hit>0
        if so+si: R.append((big,so,si,len(pts),a,c,ex))
R.sort(key=lambda r:-r[0]*(r[1]+r[2])/r[3]); print("SEEN",len(R))
for b_,so,si,n,a,c,e in R: print("S %5.1fmm out %d in %d of %d  %s:%s x %s:%s"%(b_,so,si,n,*a,*c),e)
