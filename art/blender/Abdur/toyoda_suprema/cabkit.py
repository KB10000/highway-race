# cabkit.py : cabin helpers (own code, first written for the Elantis N)
from mathutils import Matrix
if "Lining" not in ms: ms["Lining"]=Mesh()
def rbox(c,s,r=.008,part="Interior",ang=32,rot=None):
    """Box with rounded edges along its long faces."""
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); 
    for v in bm.verts: v.co=Vector((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))
    if r: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=min(r,min(s)*.45),segments=1,affect="EDGES",profile=.5)
    if rot: bmesh.ops.transform(bm,matrix=Matrix.Rotation(rot,4,"X"),verts=bm.verts[:])
    bmesh.ops.translate(bm,vec=Vector(c),verts=bm.verts[:]); add_bm(part,bm,False,ang)
UF=(-1,-.97,-.88,-.74,-.62,-.565,-.51,-.26,0,.26,.51,.565,.62,.74,.88,.97,1); UB=(.94,.5,-.5,-.94)
def pillow(cx,hw,rows,bol):
    """Upholstered panel. rows: (y,z, ny,nz, width, front depth, back depth, bolster, pleat). Seams sit at the edge of the centre insert."""
    R=[]
    for y,z,ny,nz,wk,tf,tb,bk,pl in rows:
        r=[]
        for u in UF:
            a=abs(u); d=tf*max(0,1-a**7)**.5
            if .60<a<.99: d+=bol*bk*math.sin(pi*(a-.60)/.40)**.8*(1 if a<.80 else .9)
            if abs(a-.565)<.01: d-=.007
            if a<.52: d+=pl
            r.append((cx+hw*wk*u,y+ny*d,z+nz*d))
        for u in UB: d=-tb*(1-abs(u)**5)**.5; r.append((cx+hw*wk*u,y+ny*d,z+nz*d))
        R.append(r)
    add_bm("Interior",loft(R),False,62)
    for sd in (-1,1):   # light piping laid in the seam
        bm=BM(); row=[]
        for y,z,ny,nz,wk,tf,tb,bk,pl in rows[2:-1]:
            d=tf*(1-.565**7)**.5+.0012; x=cx+hw*wk*.565*sd; row.append([bm.verts.new((x+e,y+ny*(d+l),z+nz*(d+l))) for e,l in ((-.0034,-.002),(0,.0022),(.0034,-.002))])
        for p,q in zip(row,row[1:]):
            for k in (0,1):
                f=bm.faces.new((p[k],p[k+1],q[k+1],q[k])); f.normal_update()
                if f.normal.dot(Vector((0,rows[4][2],rows[4][3])))<0: f.normal_flip()
        add_bm("InteriorTrim",bm,False,60)
def lerp(t,xs,ys_): return float(np.interp(t,xs,ys_))
def soft(t,xs,ys_): return float(np.mean([np.interp(np.clip(t+q,0,1),xs,ys_) for q in (-.16,-.12,-.08,-.04,0,.04,.08,.12,.16)]))
SX,SY=zip(*spl([(0,.90),(.15,.975),(.45,1.),(.70,.945),(.86,.855),(.95,.74),(1.,.60)],60))
#================================================================ helpers for measured sections
def ip(t,T): xs,ys_=zip(*T); return float(np.interp(t,xs,ys_))
def table(t,T):
    """row of points at t, blended between the measured stations (same number of points everywhere)"""
    K=[k for k,_ in T]
    if t<=K[0]: return [tuple(p) for p in T[0][1]]
    if t>=K[-1]: return [tuple(p) for p in T[-1][1]]
    i=next(i for i in range(len(K)-1) if K[i]<=t<=K[i+1]); f=(t-K[i])/(K[i+1]-K[i]); return [tuple(a+(b-a)*f for a,b in zip(p,q)) for p,q in zip(T[i][1],T[i+1][1])]
def smooth_row(P,keep,n):
    """rounds a measured outline between its sharp corners"""
    out=[]; K=[0]+[k for k in keep if 0<k<len(P)-1]+[len(P)-1]
    for a,b,m in zip(K,K[1:],n): out+=(spl(P[a:b+1],m)[:-1] if b-a>1 else [tuple(np.array(P[a])+(np.array(P[b])-np.array(P[a]))*q/m) for q in range(m)])
    return out+[P[-1]]
def skin(part,R,out,ang=35,close=False):
    """open sheet through rows of points, facing the direction out(centre)"""
    bm=BM(); V=[[bm.verts.new(p) for p in r] for r in R]
    for a,b in zip(V,V[1:]):
        for i in range(len(a)-(0 if close else 1)):
            j=(i+1)%len(a); q=[]
            for v in (a[i],b[i],b[j],a[j]):
                if all((v.co-w.co).length>1e-5 for w in q): q.append(v)
            if len(q)<3: continue
            f=bm.faces.new(q); f.normal_update(); (f.normal.dot(out(f.calc_center_median()))<0) and f.normal_flip()
    add_bm(part,bm,False,ang)
def tube_(part,P,r,n=8,ang=60,cap=True):
    P=[Vector(p) for p in P]; R=[]; up=None
    for i,p in enumerate(P):
        d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); up=(up-d*up.dot(d)).normalized() if up else d.orthogonal().normalized(); w=d.cross(up); q=r[i] if isinstance(r,(list,tuple)) else r
        R.append([tuple(p+(up*math.cos(a)+w*math.sin(a))*q) for a in np.linspace(0,2*pi,n,False)])
    add_bm(part,loft(R,cap,cap),False,ang)
def button(part,c,n,r,h,m=16,ch=.0012): add_bm(part,lathe(tuple(c),tuple(n),[(r,-.004),(r,h-ch),(r-ch,h)],m,False,True),False,40)
def rcorner(P,r,m=4):
    out=[]; n=len(P)
    for i in range(n):
        p=np.array(P[i]); a=np.array(P[i-1])-p; b=np.array(P[(i+1)%n])-p; q=min(r,np.linalg.norm(a)*.4,np.linalg.norm(b)*.4); a=a/np.linalg.norm(a)*q; b=b/np.linalg.norm(b)*q
        for t in np.linspace(0,1,m): out.append(tuple(p+a*(1-t)**2+b*t**2))
    return out
def plate3(part,O,f,ang=30,cap=True,cap0=True):
    """loft of outlines given as [(list of (u,v)), depth]; f(u,v,d) gives the point"""
    add_bm(part,loft([[f(u,v,d) for u,v in o] for o,d in O],cap0,cap),False,ang)
