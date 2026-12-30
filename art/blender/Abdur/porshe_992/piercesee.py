# piercesee.py D blend [min mm] : pairs of pierce.py that can be SEEN (from outside or from the seats), with place and best eye
import sys,re
A=sys.argv; i=A.index("--"); src=open(A[i+1]+"/pierce.py").read(); src=src[:src.index("R.sort(")].replace("R.append((m[0]*1000,","R.append((e,m[0]*1000,")
if len(A)<i+4: A.append("4")
exec(src)
from mathutils import Vector
import math
V=[];F=[];N=[];GL=[]
for o in bpy.data.objects:
    if o.type!="MESH" or o.name in("Glass","LampCover"): continue
    k=len(V); V+=[v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append([k+a for a in p.vertices]); N.append(p.normal.copy())
t=BVHTree.FromPolygons(V,F); EY=[]
for az in range(0,360,20):
    for el in (-4,8,25,50): a,b_=math.radians(az),math.radians(el); EY.append(("out",Vector((4*math.sin(a)*math.cos(b_),4*math.cos(a)*math.cos(b_),max(.1,.6+4*math.sin(b_))))))
EY+=[("in",Vector(p)) for p in((.34,.10,1.13),(-.34,.10,1.13),(0,.45,1.12),(.34,-.05,1.05),(0,.0,1.05),(.2,.6,1.1))]
def sees(p,e):
    d=(p-e); L=d.length; d/=L; q=e
    for _ in range(14):
        h=t.ray_cast(q,d,L)
        if h[0] is None: return True
        if (h[0]-p).length<.0035: return N[h[2]].dot(d)<.2
        if N[h[2]].dot(d)<0: return False
        q=h[0]+d*1e-4; L=(p-q).length
        if L<.0035 or (p-q).dot(d)<0: return True
    return False
for e,m,n,tt,a,c,p,l,h in sorted(R,key=lambda r:-r[1]):
    P=[Vector(q[1]) for q in sorted(e,key=lambda q:-q[0]) if q[0]*1000>lim][:12]; best=(0,)
    for q in P:
        s=[k for k,(w,ey) in enumerate(EY) if sees(q,ey)]
        if len(s)>best[0]: best=(len(s),[round(x,3) for x in q],[EY[k][0]+str([round(x,1) for x in EY[k][1]]) for k in s[:2]])
    if best[0]: print("SEE %4.1fmm %s:%s x %s:%s"%(m,*a,*c),best)
