# front.py (RS3): grille, plate, slats, lip, side intakes, headlamp insides, own mark. Runs inside asm.py. Pixel positions = front chart (x*2.5 mm, (379-y)*2.5 mm + .10)
from mathutils.geometry import tessellate_polygon as _tess
I_=lambda x,a,b: float(np.interp(x,a,b))
def full(h): return np.vstack([h,(h[1:-1]*[-1,1,1])[::-1]])
def rnd(P,n=2,mn=.010,k=.24,closed=True):   # cut the corners of a loop n times
    P=np.asarray(P,float)
    for _ in range(n):
        Q=[] if closed else [P[0]]; m=len(P); R=range(m) if closed else range(m-1)
        for i in R:
            a,b=P[i],P[(i+1)%m]; Q+= [a*(1-k)+b*k,a*k+b*(1-k)] if np.linalg.norm(a-b)>mn else [(a+b)/2]
        P=np.array(Q if closed else Q+[P[-1]])
    return P
def inset(P,d):   # towards the inside of a loop that runs anticlockwise seen from the front
    a=np.roll(P,1,0)-P; b=np.roll(P,-1,0)-P; a=a[:,[0,2]]; b=b[:,[0,2]]; a/=np.linalg.norm(a,axis=1)[:,None]+1e-9; b/=np.linalg.norm(b,axis=1)[:,None]+1e-9
    n1=np.stack([a[:,1],-a[:,0]],1); n2=np.stack([-b[:,1],b[:,0]],1); m=n1+n2; m/=np.maximum((m*n2).sum(1),.55)[:,None]; Q=P.copy(); Q[:,0]+=m[:,0]*d; Q[:,2]+=m[:,1]*d; return Q
def ccw(P): return P if sum(p[0]*q[2]-q[0]*p[2] for p,q in zip(P,np.roll(P,-1,0)))>0 else P[::-1]
def bucket(part,P,prof,back="Shadow",ang=38,yb=None,mirror=False):
    R=[inset(P,d)+[0,y,0] for d,y in prof]
    if yb: R[-1][:,1]=[yb(p[0],p[2]) for p in R[-1]]
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    add_bm(part,bm,mirror,ang); bm=BM(); q=R[-1]; w=[bm.verts.new(p) for p in q]
    for t in _tess([[Vector((p[0],p[2],0)) for p in q]]):
        A_,B_,C_=(Vector(q[i]) for i in t); bm.faces.new([w[i] for i in (t if (B_-A_).cross(C_-A_).y<0 else t[::-1])])
    add_bm(back,bm,mirror,20); return R[-2]
def inside(p,P):
    x,z=p; c=False
    for a,b in zip(P,np.roll(P,-1,0)):
        if (a[2]>z)!=(b[2]>z) and x<(b[0]-a[0])*(z-a[2])/(b[2]-a[2])+a[0]: c=not c
    return c
def clampin(p,P):
    if inside(p,P): return p
    q=np.array(p); A_=P[:,[0,2]]; B_=np.roll(A_,-1,0); d=B_-A_; t=np.clip(((q-A_)*d).sum(1)/((d*d).sum(1)+1e-12),0,1); c=A_+d*t[:,None]; return tuple(c[np.linalg.norm(c-q,axis=1).argmin()])
def hs(z,P):   # half width of an opening at height z
    r=[a[0]+(b[0]-a[0])*(z-a[2])/(b[2]-a[2]) for a,b in zip(P,np.roll(P,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; r=[x for x in r if x>0]; return min(r) if r else 0
def ringsweep(part,path,sec,Y,clip=None,mirror=False,ang=34):   # closed ring: path [(x,z)] anticlockwise, section [(outwards, depth)]
    P=np.array([(x,0,z) for x,z in path],float); L=[inset(P,-o) for o,_ in sec]; bm=BM(); V_=[]
    for i in range(len(P)):
        r=[]
        for (o,h),l in zip(sec,L):
            x,z=l[i][0],l[i][2]; x,z=clampin((x,z),clip) if clip is not None else (x,z); r.append(bm.verts.new((x,Y(x,z)+h,z)))
        V_.append(r)
    k=len(sec)
    for a,b in zip(V_,V_[1:]+V_[:1]):
        for j in range(k-1): bm.faces.new([a[j],b[j],b[j+1],a[j+1]])
    bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]); bm.normal_update()
    t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.6); t>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,mirror,ang)
def hexpath(cx,cz,w,h,fl=.60,e=.30): return [(p[0],p[2]) for p in rnd([(cx+a*w,0,cz+b*h) for a,b in ((-fl,-1),(fl,-1),(1,-e),(1,e),(fl,1),(-fl,1),(-1,e),(-1,-e))],1,.006,.2)]
SECT=[(.0036,.042),(.0036,.0020),(.0020,0),(-.0016,0),(-.0032,.0018),(-.0036,.0120),(-.0062,.042)]
def block(part,cx,cz,hx,hz,Y,d0,d1,clip=None,bev=.0016,mirror=False,sl=0.):   # small bevelled block, front at depth d0
    R=[]
    for d,i in ((d1,0),(d0+bev,0),(d0,bev)):
        r=[]
        for a,b in ((-1,-1),(1,-1),(1,1),(-1,1)):
            x,z=cx+a*(hx-i)+sl*b,cz+b*(hz-i); x,z=clampin((x,z),clip) if clip is not None else (x,z); r.append((x,Y(x,z)+d,z))
        R.append(r)
    bm=loft(R,False,True); bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]); bm.normal_update(); t=[f for f in bm.faces if abs(f.normal.y)>.9]; t and max(t,key=lambda f:f.calc_area()).normal.y>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,mirror,20)
