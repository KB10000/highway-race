# isec.py D "name|p1,p2|axis|v1,v2,..|ox,oy,oz|tol|a0,a1" ... : outline of pieces in planes axis=v seen from a point inside (rays fanned round the point), thinned to tol m
import bpy,sys,numpy as np,math
from mathutils import Vector; from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend"); C={}
def tree(ps):
    if ps in C: return C[ps]
    V=[];F=[]
    for n in ps.split(","):
        o=bpy.data.objects.get(n)
        if not o: print("missing",n); continue
        k=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+k for i in p.vertices] for p in o.data.polygons]
    C[ps]=BVHTree.FromPolygons(V,F); return C[ps]
def rdp(P,t):
    if len(P)<3: return P
    a,b=P[0],P[-1]; d=b-a; n=np.linalg.norm(d); q=np.abs(np.cross(np.append(d,0),np.c_[P-a,np.zeros(len(P))])[:,2])/n if n>1e-9 else np.linalg.norm(P-a,axis=1); i=int(q.argmax())
    return np.array([a,b]) if q[i]<t else np.concatenate([rdp(P[:i+1],t)[:-1],rdp(P[i:],t)])
for q in A[1:]:
    nm,ps,ax,vs,o,tol,rg=q.split("|"); T=tree(ps); k="xyz".index(ax); O=[i for i in range(3) if i!=k]; o=[float(x) for x in o.split(",")]; a0,a1=[math.radians(float(x)) for x in rg.split(",")]
    print("##",nm,"("+"xyz"[O[0]]+","+"xyz"[O[1]]+") mm")
    for v in vs.split(","):
        P=[];S=[]
        for a in np.linspace(a0,a1,900):
            d=[0,0,0]; d[O[0]]=math.cos(a); d[O[1]]=math.sin(a); s=list(o); s[k]=float(v); h=T.ray_cast(Vector(s),Vector(d),2.5)[0]
            if h is None:
                if P: S.append(P); P=[]
                continue
            p=np.array([h[O[0]],h[O[1]]])
            P.append(p)
        if P: S.append(P)
        print(ax,v,"  /  ".join(" ".join(f"{p[0]*1000:.0f},{p[1]*1000:.0f}" for p in rdp(np.array(s),float(tol))) for s in S if len(s)>4))
