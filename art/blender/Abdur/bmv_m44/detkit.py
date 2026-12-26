# hand-built parts shared by the police cars. Runs inside asm.py.
from mathutils.bvhtree import BVHTree
pi=math.pi
def add_bm(part,bm,mirror=False,angle=32):
    bm.normal_update(); ca=math.cos(math.radians(angle)); v=[tuple(x.co) for x in bm.verts]; bm.verts.index_update(); f=[];n=[]
    for fc in bm.faces:
        f.append(tuple(x.index for x in fc.verts))
        for x in fc.verts:
            s=Vector()
            for g in x.link_faces:
                if g.normal.dot(fc.normal)>=ca: s+=g.normal*g.calc_area()
            n.append(tuple(s.normalized() if s.length>1e-12 else fc.normal))
    ms[part].add(v,n,f,mirror); bm.free()
def BM(): return bmesh.new()
def loft(rings,cap0=True,cap1=True,closed=True,bm=None):
    bm=bm or BM(); R=[[bm.verts.new(p) for p in r] for r in rings]; k=len(rings[0])
    for a,b in zip(R,R[1:]):
        for i in range(k if closed else k-1): j=(i+1)%k; bm.faces.new((a[i],a[j],b[j],b[i]))
    if cap0: bm.faces.new(list(reversed(R[0])))
    if cap1: bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return bm
def basis(ax):
    z=Vector(ax).normalized(); x=z.orthogonal().normalized()
    if abs(z.z)<.9: x=Vector((0,0,1)).cross(z).normalized()
    return x,z.cross(x),z
def lathe(c,ax,prof,seg=24,cap0=False,cap1=False):
    x,y,z=basis(ax); c=Vector(c); return loft([[c+z*h+(x*math.cos(2*pi*i/seg)+y*math.sin(2*pi*i/seg))*r for i in range(seg)] for r,h in prof],cap0,cap1)
def tube(P,r,seg=8,cap=True):
    P=[Vector(p) for p in P]; R=[]; up=None
    for i,p in enumerate(P):
        t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); x=t.orthogonal().normalized() if up is None else (up-t*up.dot(t)).normalized(); up=x; y=t.cross(x); R.append([p+(x*math.cos(2*pi*k/seg)+y*math.sin(2*pi*k/seg))*r for k in range(seg)])
    return loft(R,cap,cap)
def rrect(w,h,r,seg=2):
    P=[]
    for cx,cy,a0 in ((w-r,h-r,0),(-w+r,h-r,pi/2),(-w+r,-h+r,pi),(w-r,-h+r,1.5*pi)):
        for i in range(seg+1): a=a0+pi/2*i/seg; P.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    return P
def slab(part,c,hx,hy,hz,r=.01,bev=.004,mirror=False,tilt=0.):
    """rounded box: flat top and bottom, rounded in plan, small bevel."""
    R=[]; cs,sn=math.cos(tilt),math.sin(tilt)
    for z,i in ((-hz,bev),(-hz+bev,0),(hz-bev,0),(hz,bev)): R.append([(c[0]+x,c[1]+y*cs-z*sn,c[2]+y*sn+z*cs) for x,y in rrect(hx-i,hy-i,max(r-i,.001))])
    add_bm(part,loft(R),mirror,35)
RSCAN_=R      # chart axis distance, before any list called R is made
if os.path.exists(W+"/labels.json"): LB_=json.load(open(W+"/labels.json")); SF=Scan(W,"front",LB_); SR=Scan(W,"rear",LB_); SO=Scan(W,"over",LB_)
V_=[];F_=[]
for n,d in PD.items():
    b=len(V_); V_+=d["v"]; F_+=[tuple(i+b for i in t) for t in d["f"]]
for n,v,nv,f in globals().get("PATCH",[]): b=len(V_); V_+=v; F_+=[tuple(i+b for i in t) for t in f]
if not PD: V_=[(0,0,-9),(.01,0,-9),(0,.01,-9)]; F_=[(0,1,2)]
SKIN=BVHTree.FromPolygons(V_,F_)
def outx(y,z):
    h=SKIN.ray_cast(Vector((2,y,z)),Vector((-1,0,0))); return h[0].x if h[0] else None
def outz(x,y):
    h=SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1))); return h[0].z if h[0] else None
def front_y(x,z):
    h=SKIN.ray_cast(Vector((x,-4,z)),Vector((0,1,0))); return h[0].y if h[0] else None
def rear_y(x,z):
    h=SKIN.ray_cast(Vector((x,4,z)),Vector((0,-1,0))); return h[0].y if h[0] else None
#---- smooth quadratic surface through a labelled region of a chart
def qfit(sc,mask,deg=2,hi=1.):
    U,V=np.meshgrid(sc.u,sc.v); u,v,r=U[mask],V[mask],sc.r[mask]; ok=~np.isnan(r); u,v,r=u[ok],v[ok],r[ok]
    B=lambda u,v:np.stack([np.ones_like(u),u**2,hi*u**4,hi*u**6,v,v*v,v*u*u],-1); w=np.ones(len(r))
    for _ in range(12): c=np.linalg.lstsq(B(u,v)*w[:,None],r*w,rcond=None)[0]; e=r-B(u,v)@c; w=1/(1+(np.where(e<0,e*1.6,e)/.006)**2)
    return lambda u_,v_:B(np.asarray(u_,float),np.asarray(v_,float))@c
def colm(sc,mask,u0,u1,n=14,deg=3,even=False):
    """lower and upper edge of a region along u, as smooth curves."""
    U,V=np.meshgrid(sc.u,sc.v); e=np.linspace(u0,u1,n+1); K=[]
    for a,b in zip(e,e[1:]):
        q=mask&(U>=a)&(U<b)
        if q.sum()>3: K.append(((a+b)/2,np.percentile(V[q],3),np.percentile(V[q],97)))
    K=np.array(K)
    if even: lo=np.polyfit(K[:,0]**2,K[:,1],deg); hi=np.polyfit(K[:,0]**2,K[:,2],deg); return (lambda u:np.polyval(lo,u*u)),(lambda u:np.polyval(hi,u*u))
    lo=np.polyfit(K[:,0],K[:,1],deg); hi=np.polyfit(K[:,0],K[:,2],deg); return (lambda u:np.polyval(lo,u)),(lambda u:np.polyval(hi,u))
def ribbon(part,sc,surf,U,zlo,zhi,lift,th=.006,mirror=True):
    """thin raised strip following a chart surface between two height curves."""
    U=np.asarray(U,float); R=[]
    for u in U:
        a,b=float(zlo(u)),float(zhi(u)); R.append([tuple(sc.pos(np.array(u),np.array(v),np.array(float(surf(u,v))+g))) for v,g in ((a,lift-th),(a,lift),(b,lift),(b,lift-th))])
    add_bm(part,loft(R),mirror,30)
def skinr(sc):
    """radius of the finished skin in chart terms (falls back to the scan)."""
    def f(u,v):
        o,d=sc.fn(np.array(float(u)),np.array(float(v))); o,d=Vector(o),Vector(d); h=SKIN.ray_cast(o+d*3,-d,2.9); return (3-h[3]) if h[0] else float("nan")
    return f
def loopstrip(part,d,i0,i1,lift=.008,sym=True,k=0,th=.010,step=1):
    """lit strip that runs inside the outline of a lamp, i0..i1 metres in from the edge."""
    A=max(d["loops"],key=len); N=d["ln"][[len(x) for x in d["loops"]].index(len(A))]
    if sym: s=int(np.argmax([(a[0]<1e-5)*1. and (np.roll(A,-1,0)[i][0]>1e-5)*1. for i,a in enumerate(A)])); A=np.roll(A,-s,0); N=np.roll(N,-s,0); e=[i for i in range(1,len(A)) if A[i][0]<1e-5]; m=(e[0]+1) if e else len(A); A,N=A[:m],N[:m]
    c=A.mean(0); n=len(A); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A,axis=0),axis=1))]; q=np.linspace(0,L[-1],max(10,int(L[-1]/.035))); A=np.stack([np.interp(q,L,A[:,j]) for j in range(3)],1); N=np.stack([np.interp(q,L,N[:,j]) for j in range(3)],1); n=len(A)
    for _ in range(3): A[1:-1]=.25*A[:-2]+.5*A[1:-1]+.25*A[2:]
    def ins(x):
        T=np.gradient(A,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; S=np.cross(T,N)
        if sym and x: S[0,0]=S[-1,0]=0
        g=A+S*x; g2=A-S*x; P=g if np.linalg.norm(g-c,axis=1).mean()<np.linalg.norm(g2-c,axis=1).mean() else g2; return P
    I0,I1=ins(i0),ins(i1)
    if sym: I0[[0,-1],0]=0; I1[[0,-1],0]=0
    for _ in range(4):
        for I in (I0,I1): I[1:-1]=.25*I[:-2]+.5*I[1:-1]+.25*I[2:]
    R=[[I0[i]+N[i]*(lift-th),I0[i]+N[i]*lift,I1[i]+N[i]*lift,I1[i]+N[i]*(lift-th)] for i in range(0,n,step)]
    add_bm(part,loft(R,not sym,not sym),True,40)
#---- wheel wells, floor, liners
def wells(open_r,ri,xin):
    for (wy,cz),o_r,xin in zip(WHL,open_r,xin if isinstance(xin,tuple) else (xin,xin)):
        seg=16; A0,A1=-.34,pi+.34; bm=BM(); arc=[(wy+o_r*math.cos(A0+(A1-A0)*i/seg),cz+o_r*math.sin(A0+(A1-A0)*i/seg)) for i in range(seg+1)]
        def lim(y,z):
            x=[outx(y+(y-wy)/o_r*k,z+(z-cz)/o_r*k) for k in (.012,.03)]; x=[q for q in x if q]; return (min(x) if x else .9)-.012
        o=[bm.verts.new((lim(y,z),y,z)) for y,z in arc]; i_=[bm.verts.new((xin,y,z)) for y,z in arc]; c=Vector((.8,wy,cz))
        for a in range(seg): bm.faces.new((o[a],o[a+1],i_[a+1],i_[a]))
        bm.faces.new(i_)
        for f in bm.faces:
            f.normal_update()
            if f.normal.dot(c-f.calc_center_median())<0: f.normal_flip()
        add_bm("Trim",bm,True,40)
def liner(sc,v0,v1,u1,dep,lab,n=12):
    us=np.linspace(0,u1,n); m=sc.mask(*lab); U,V=np.meshgrid(sc.u,sc.v); rr=[]
    for u in us:
        q=m&(np.abs(U-u)<.02)&(V>v0)&(V<v1); rr.append(np.percentile(sc.r[q],25) if q.sum()>5 else np.nan)
    rr=np.array(rr); ok=~np.isnan(rr); rr=np.interp(us,us[ok],rr[ok]); rr=np.polyval(np.polyfit(us,rr,3),us)-dep; bm=BM(); R=[[bm.verts.new(tuple(sc.pos(np.array(u),np.array(v),np.array(r)))) for u,r in zip(us,rr)] for v in (v0,v1)]
    for i in range(n-1):
        f=bm.faces.new((R[0][i],R[0][i+1],R[1][i+1],R[1][i])); f.normal_update(); c=f.calc_center_median()
        if f.normal.y*c.y<0: f.normal_flip()
    add_bm("Trim",bm,True,60); return lambda u,v=0:float(np.interp(u,us,rr))+dep
def floor(rows):
    for y0,y1,x,z0 in rows: add_bm("Trim",loft([[(-x,y0,z),(x,y0,z),(x,y1,z),(-x,y1,z)] for z in (z0,z0+.02)]))
#---- pursuit steel wheels
def sheet_(part,sc,surf,U,zlo,zhi,lift,rows=5):
    bm=BM(); R=[[bm.verts.new(tuple(sc.pos(np.array(u),np.array(v),np.array(float(surf(u,v))+lift)))) for v in np.linspace(float(zlo(u)),float(zhi(u)),rows)] for u in U]
    for a,b in zip(R,R[1:]):
        for i in range(rows-1):
            f=bm.faces.new((a[i],b[i],b[i+1],a[i+1])); f.normal_update(); (f.normal.y*f.calc_center_median().y<0) and f.normal_flip()
    add_bm(part,bm,True,60)
def wheels(TR,RR,XO,TW,nweb,webw,holes):
    X=(1,0,0)
    for wy,cz in WHL:
        c=(0,wy,cz); sw=TR-RR; xi=XO-TW
        add_bm("Wheels",lathe(c,X,[(RR,xi+.015),(RR+.45*sw,xi),(TR-.014,xi+.012),(TR,xi+.036),(TR,XO-.036),(TR-.014,XO-.012),(RR+.5*sw,XO),(RR+.12*sw,XO-.004),(RR,XO-.014)],28),True,38)
        add_bm("Rims",lathe(c,X,[(RR+.002,XO-.016),(RR+.004,XO-.006),(RR-.010,XO-.005),(RR-.020,XO-.018),(RR-.030,XO-.060),(RR-.034,XO-.085)],30),True,40)
        add_bm("Rims",lathe(c,X,[(RR-.030,XO-.200),(.02,XO-.200)],20,False,True),True,40)   # dark disc behind
        f0=XO-.070; r0,r1=holes; add_bm("Rims",lathe(c,X,[(RR-.026,XO-.075),(r1+.012,f0-.004),(r1,f0+.002),(r1-.002,f0-.030)],30),True,35)
        add_bm("Rims",lathe(c,X,[(r0+.002,f0-.030),(r0,f0+.012),(r0-.020,f0+.022),(.085,f0+.016),(.070,f0+.004),(.05,f0+.002)],30,False,True),True,35)
        for i in range(nweb):
            a=2*pi*i/nweb+pi/2; er=Vector((0,math.cos(a),math.sin(a))); et=Vector((0,-math.sin(a),math.cos(a))); ex=Vector((1,0,0)); O=Vector(c); R=[]
            for r,x,w in ((r0-.004,f0+.011,webw*(.85 if nweb>8 else 1.25)),((r0+r1)/2,f0+.010,webw*.8),(r1+.004,f0+.001,webw*(1.15 if nweb>8 else 1.2))): q=O+er*r; R.append([q+et*(w*k)+ex*(x+d) for k,d in ((-1,-.03),(-.85,0),(.85,0),(1,-.03))])
            add_bm("Rims",loft(R,False,False),True,30)
        add_bm("Hubs",lathe(c,X,[(.062,f0+.002),(.060,f0+.022),(.050,f0+.034),(.028,f0+.040)],18,False,True),True,32)
        for i in range(5):
            a=2*pi*i/5; add_bm("Hubs",lathe((0,wy+.075*math.cos(a),cz+.075*math.sin(a)),X,[(.0085,f0+.005),(.0085,f0+.026),(.006,f0+.029)],6,False,True),True,30)
#---- roof light bar: black base and spine, red and blue lens halves
def lightbar(y,z,hw,hy=.145,h=.092):
    slab("Bar",(0,y,z+.010),hw,hy,.010,.05,.004); slab("Bar",(0,y,z+h-.006),hw-.012,hy-.016,.007,.045,.004); slab("Bar",(0,y,z+h*.5),.052,hy+.002,h*.5-.012,.02,.004)
    for part,s in (("LightLeft",1),("LightRight",-1)):
        for a,b in ((.060,.060+(hw-.075)*.48),(.060+(hw-.075)*.52,hw-.010)):
            R=[]; r=.045 if b>hw-.02 else .008
            for zz,i in ((z+.0205,.006),(z+.030,0),(z+h-.022,0),(z+h-.0135,.006)): R.append([(s*((a+b)/2+x),y+yy,zz) for x,yy in rrect((b-a)/2-i,hy-.006-i,max(r-i,.002),3)])
            add_bm(part,loft(R),False,35)
    for s in (1,-1):   # feet
        x=s*(hw-.10); zr=outz(x,y); add_bm("Bar",loft([[(x+a*.05,y+b*.07,q) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for q in (zr-.004,z+.004)]),False,30)
#---- block letters laid on a surface
GLY={"P":[[(.12,0),(.12,.91),(.70,.91),(.88,.80),(.88,.55),(.70,.43),(.12,.43)]],"O":[[(.5,.09),(.26,.09),(.12,.22),(.12,.78),(.26,.91),(.74,.91),(.88,.78),(.88,.22),(.74,.09),(.49,.09)]],"L":[[(.12,1),(.12,.09),(.90,.09)]],"I":[[(.12,0),(.12,1)]],
 "C":[[(.90,.28),(.88,.20),(.74,.09),(.26,.09),(.12,.22),(.12,.78),(.26,.91),(.74,.91),(.88,.80),(.90,.72)]],"E":[[(.90,.09),(.12,.09),(.12,.91),(.90,.91)],[(.12,.5),(.80,.5)]],"S":[[(.10,.24),(.24,.09),(.76,.09),(.88,.20),(.88,.40),(.76,.50),(.24,.50),(.12,.60),(.12,.80),(.24,.91),(.76,.91),(.90,.76)]],
 "W":[[(.06,1),(.27,0)],[(.27,0),(.50,.82)],[(.50,.82),(.73,0)],[(.73,0),(.94,1)]],"A":[[(.06,0),(.06,.0),(.42,.95),(.58,.95),(.94,0)],[(.20,.30),(.80,.30)]],"T":[[(.5,0),(.5,.91)],[(.02,.91),(.98,.91)]],".":[[(.12,.0),(.12,.17)]]}
def lettering(part,txt,uc,z0,h,sw,put,asp=.62,gap=.20):
    """txt centred on uc; put(u,z)->point on the surface (already lifted)."""
    W_=[(.24 if c in "I." else 1.18 if c=="W" else 1.)*h*asp for c in txt]; tot=sum(W_)+gap*h*(len(txt)-1); u=uc-tot/2; hw=sw*h/2
    for c,w in zip(txt,W_):
        for st in GLY[c]:
            P=[np.array([u+(p[0] if c not in "I." else .5)*w,z0+p[1]*h]) for p in st]; P=[P[0]]+[q for p_,q in zip(P,P[1:]) if np.hypot(*(q-p_))>1e-6]; D=[(b-a)/np.hypot(*(b-a)) for a,b in zip(P,P[1:])]; row=[]
            for i,p in enumerate(P):
                a=D[max(i-1,0)]; b=D[min(i,len(D)-1)]; na,nb=np.array([-a[1],a[0]]),np.array([-b[1],b[0]]); m=na+nb; m=m/max((m*na).sum(),.6); row.append((p+m*hw,p-m*hw))
            bm=BM(); prev=None
            for (a0,a1),(b0,b1) in zip(row,row[1:]):
                k=max(1,int(math.ceil(np.hypot(*(b0-a0))/.07)))
                for t in range(k+1):
                    if t==0 and prev: cur=prev
                    else: q0,q1=a0+(b0-a0)*t/k,a1+(b1-a1)*t/k; cur=(bm.verts.new(put(*q0)),bm.verts.new(put(*q1)))
                    if t: f=bm.faces.new((prev[0],prev[1],cur[1],cur[0])); f.normal_update(); n_=f.normal.copy(); o=f.calc_center_median(); (n_.dot(Vector((o.x if abs(o.x)>.5 else 0,o.y if abs(o.x)<=.5 else 0,0)))<0) and f.normal_flip()
                    prev=cur
            add_bm(part,bm,False,30)
        u+=w+gap*h
def sideput(s,lift=.004):
    def f(u,z):
        y=u*s; x=max([outx(y+d,z) or 0 for d in (-.016,0,.016)]) or .9; return (s*(x+lift),y,z)
    return f
#---- handles, mirrors, push bar, cabin
def handle(y,z,hl,part="Trim"):
    R=[]
    for t in np.linspace(-1,1,7):
        yy=y+t*hl; zz=z+.004*t; x=outx(yy,zz) or .95; e=.006+.026*(1-abs(t)**4); h=.014-.004*abs(t)**3; R.append([(x+d,yy,zz+q*h) for d,q in ((-.004,-1),(e*.8,-1),(e,-.3),(e,.4),(e*.8,1),(-.004,1))])
    add_bm(part,loft(R),True,38)
def mirror_(x0,x1,y,z0,z1,depth,foot):
    S=[]
    for t,k,d in ((0,.72,.6),(.10,.95,.92),(.5,1,1),(.85,.94,.86),(1,.70,.45)):
        x=x0+(x1-x0)*t; zc=(z0+z1)/2+.004; hz=(z1-z0)/2*k; hy=depth/2*d; S.append([(x,y+.05*t+a*hy,zc+b*hz) for a,b in ((1,-.9),(1,.9),(.7,1),(-.5,.9),(-1,.45),(-1,-.45),(-.5,-.9),(.7,-1))])
    add_bm("Trim",loft(S),True,42)
    fx,fy,fz=foot; add_bm("Trim",loft([[(x,yy+a*.035,zz+b*.016) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for x,yy,zz in ((fx-.01,fy,fz),(x0+.03,y,(z0*.6+z1*.4)))]),True,40)
    S=[(x0+(x1-x0)*t,y+.05*t+depth/2+.002,(z0+z1)/2+.004+b*(z1-z0)/2*.74*k) for b in (1,-1) for t,k in ((.10,1),(.86,.92))]; bm=BM(); v=[bm.verts.new(S[i]) for i in (0,1,3,2)]; f=bm.faces.new(v); f.normal_update(); (f.normal.y<0) and f.normal_flip(); add_bm("Hubs",bm,True)
def pushbar(xu,hw,path,cross,th=.028,arms=()):
    """two shaped uprights and cross tubes that stand clear of the bumper."""
    R=[]; P=spl(path,11)
    for i,(y,z) in enumerate(P):
        a=P[max(i-1,0)]; b=P[min(i+1,len(P)-1)]; t=np.array([b[0]-a[0],b[1]-a[1]]); t/=np.hypot(*t); n=np.array([-t[1],t[0]]); w=hw*(1 if 0<i<len(P)-1 else .8); R.append([(xu+s*w,y+n[0]*d,z+n[1]*d) for s,d in ((-1,-th),(-.8,-th-.006),(.8,-th-.006),(1,-th),(1,th),(.8,th+.006),(-.8,th+.006),(-1,th))])
    add_bm("PushBar",loft(R),True,35); yz=lambda z:float(np.interp(z,[q[1] for q in P],[q[0] for q in P]))
    for z,r in cross: add_bm("PushBar",lathe((-xu,yz(z),z),(1,0,0),[(r,0),(r,2*xu)],10),False,40)
    for z in arms:
        y=front_y(xu,z) or -2.3
        for s in (1,-1): add_bm("PushBar",loft([[(s*(xu+a*.018),q,z+b*.03) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for q in (yz(z)+.01,y+.02)]),False,30)
    return yz
def cabin(ys,zs,zd,yd,hw,rear_y_,zr,drv=1):
    """seats, dash, wheel, screen between driver and prisoner bench."""
    I="Interior"
    def seat(x,y,z,w):
        add_bm(I,loft([[(x+a*w,y+b,z+q+c) for a,b,c in ((-1,-.26,-.02),(1,-.26,-.02),(1,.22,-.04),(-1,.22,-.04))] for q in (-.10,.03)]),False,30)
        add_bm(I,loft([[(x+a*w*k,y+.20+dy+b*.055,z+h) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for h,dy,k in ((0,0,.95),(.30,.05,1),(.56,.11,.82))]),False,30); add_bm(I,loft([[(x+a*.12,y+.325+b*.04,z+h) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for h in (.58,.74)]),False,30)
    seat(.38*hw/.75,ys,zs,.24); seat(-.38*hw/.75,ys,zs,.24)
    add_bm(I,loft([[(-hw*k,y,z),(hw*k,y,z),(hw*k,y,z-d),(-hw*k,y,z-d)] for y,z,d,k in ((yd-.42,zd-.01,.10,.80),(yd-.12,zd+.02,.30,1),(yd,zd-.02,.34,1),(yd+.02,zd-.10,.22,.98))]),False,30)
    add_bm(I,loft([[(-.11,y,zs-.05),(.11,y,zs-.05),(.11,y,z),(-.11,y,z)] for y,z in ((yd,zd-.14),(ys+.25,zs+.12))]),False,30)
    hb=min(hw,.665); add_bm(I,loft([[(-hb,y,zs-.14),(hb,y,zs-.14),(hb,y,z),(-hb,y,z)] for y,z in ((rear_y_-.55,zs+.02),(rear_y_-.08,zs+.0),(rear_y_-.05,zs+.50),(rear_y_+.08,zs+.52))]),False,30)
    for s in (1,-1): add_bm(I,loft([[(s*(hw+.035),y,zs-.14),(s*(hw+.05),y,zs-.14),(s*(hw+.05),y,zr),(s*(hw+.035),y,zr)] for y in (yd-.1,WHL[1][0]-.44)]),False,30)
    x=drv*.38*hw/.75; c=Vector((x,yd+.16,zd+.02)); ax=Vector((0,.88,.48)).normalized(); a1,a2,_=basis(ax); add_bm(I,tube([c+(a1*math.cos(q)+a2*math.sin(q))*.175 for q in np.linspace(0,2*pi,17)],.014,5,False),False,60); add_bm(I,lathe(c-ax*.06,ax,[(.05,0),(.055,.04),(.03,.055)],8,True,True),False,40); add_bm(I,tube([c-ax*.05,c-ax*.24],.03,6),False,40)
    for s in (1,-1): add_bm(I,loft([[c+a1*(s*q)+a2*w+ax*d for w,d in ((-.018,-.02),(.018,-.02),(.018,-.008),(-.018,-.008))] for q in (.03,.17)]),False,30)
    yc=ys+.46   # cage
    for z in (zs+.30,zd+.02): add_bm(I,loft([[(-hw+.02,yc+a,z+b) for a,b in ((-.012,-.012),(.012,-.012),(.012,.012),(-.012,.012))],[(hw-.02,yc+a,z+b) for a,b in ((-.012,-.012),(.012,-.012),(.012,.012),(-.012,.012))]]),False,30)
    for q in np.linspace(-hw+.04,hw-.04,9): add_bm(I,loft([[(q+a,yc+b,z) for a,b in ((-.006,-.006),(.006,-.006),(.006,.006),(-.006,.006))] for z in (zs+.1,zr+.28)]),False,30)
    say("driver seat",round(x,3),round(ys,3),round(zs+.03,3))

def clear_wheels(TR,xi):
    """no trim inside the space a tyre needs."""
    tag(TAGS[CUR[0]]); m=ms["Trim"]; F=[];N=[];G=[];o=0;c=0
    for f,g_ in zip(m.f,m.t):
        P=[m.v[i] for i in f]; bad=any(abs(p[0])>xi-.01 and min(math.hypot(p[1]-w[0],p[2]-w[1]) for w in WHL)<TR+.012 for p in P)
        if bad: c+=1
        else: F.append(f); G.append(g_); N+=list(m.n[o:o+len(f)])
        o+=len(f)
    m.f=F; m.n=N; m.t=G; say("cleared",c)
SFR=Scan(W,"fr0",LB_); SRR=Scan(W,"re0",LB_)
def yfit(sc,mask,sgn,deg=2,sym=True):      # smooth y(x,z) through a labelled region seen straight from the front (sgn -1) or back (+1)
    U,V=np.meshgrid(sc.u,sc.v); Y=sgn*(1.1+sc.r); u,v,y=U[mask],V[mask],Y[mask]; ok=np.isfinite(y); u,v,y=u[ok],v[ok],y[ok]
    B=(lambda u,v:np.stack([u*0+1,u**2,v,v*v,v*u*u],-1)) if sym else (lambda u,v:np.stack([u*0+1,u,u*u,v,v*v,u*v],-1)); w=np.ones(len(u))
    for _ in range(10): c=np.linalg.lstsq(B(u,v)*w[:,None],y*w,rcond=None)[0]; e=y-B(u,v)@c; w=1/(1+(e/.006)**2)
    return lambda x,z:float(B(np.array(abs(x),float),np.array(z,float))@c)
def near(sc,mask,sgn):      # y of the nearest measured pixel of a region
    jj,ii=np.where(mask&np.isfinite(sc.r)); q=np.stack([sc.u[ii],sc.v[jj]],1); r=sgn*(1.1+sc.r[jj,ii])
    def f(x,z): d=((q-[abs(x),z])**2).sum(1); k=np.argsort(d)[:7]; return float(np.median(r[k]))
    return f
def loopof(n,i=0): L=sorted(PD[n]["loops"],key=lambda l:-len(l)); L=[(np.array(l,float),np.array(PD[n]["ln"][[id(x) for x in PD[n]["loops"]].index(id(l))],float)) for l in L]; return L[i]
def resample(P,m,closed=True):
    P=np.asarray(P,float); Q=np.vstack([P,P[:1]]) if closed else P; t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; q=np.linspace(0,t[-1],m+1)[:-1] if closed else np.linspace(0,t[-1],m); return np.stack([np.interp(q,t,Q[:,k]) for k in range(Q.shape[1])],1)
def relax(P,n=3,closed=True):
    P=np.array(P,float)
    for _ in range(n):
        if closed: P=(np.roll(P,1,0)+2*P+np.roll(P,-1,0))/4
        else: P[1:-1]=(P[:-2]+2*P[1:-1]+P[2:])/4
    return P
def low_(p,n,dep):      # dep behind the lens edge, but always behind whatever skin lies there
    h=SKIN.ray_cast(Vector(p+n*.05),Vector(-n),.12); return p-n*max(dep,(h[3]-.05+.004) if h[0] is not None else dep)
def underlay(part,n,wo=.022,wi=.012,dep=.012,i=0):      # dark band behind the edge of a panel
    P,N=loopof(n,i); N=N/np.linalg.norm(N,axis=1)[:,None]; T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]+1e-9; O=np.cross(T,N); O/=np.linalg.norm(O,axis=1)[:,None]+1e-9; c=P.mean(0); O*=np.sign((O*(P-c)).sum(1).sum()); bm=BM(); a=[bm.verts.new(low_(p,q,dep)) for p,q in zip(P+O*wo,N)]; b=[bm.verts.new(p) for p in P-O*wi-N*dep]; k=len(P)
    for q in range(k):
        r=(q+1)%k
        if P[q][0]<1e-5 and P[r][0]<1e-5: continue
        f=bm.faces.new((a[q],a[r],b[r],b[q])); f.normal_update(); f.normal.dot(Vector(N[q]))<0 and f.normal_flip()
    add_bm(part,bm,True,60)
def outdir(n,l,ln):
    d=PD[n]; P=np.array(l,float); N=np.array(ln,float); N/=np.linalg.norm(N,axis=1)[:,None]+1e-12; C_=P*np.array([0,.8,0])+np.array([0,0,.5]); N=N*np.where(((P-C_)*N).sum(1)<0,-1,1)[:,None]; T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]+1e-12
    O=np.cross(T,N); O/=np.linalg.norm(O,axis=1)[:,None]+1e-12; V=np.array(d["v"]); s=0
    for i in range(0,len(P),max(1,len(P)//24)): s+=np.sign(np.linalg.norm(V-(P[i]+O[i]*.012),axis=1).min()-np.linalg.norm(V-(P[i]-O[i]*.012),axis=1).min())
    return P,N,O*(1 if s>=0 else -1)
def skirt(n,cond,w,dp,part="Shadow",lap=.004,which=None):
    """dark or painted flap that carries a panel on behind its neighbour, w wide, dp deeper than the skin"""
    d=PD[n]; c=0
    for li,(l,ln) in enumerate(zip(d["loops"],d["ln"])):
        if which is not None and li!=which: continue
        P,N,O=outdir(n,l,ln); m=len(P); K=[bool(cond(p,o)) for p,o in zip(P,O)]
        for _ in range(4): O=(np.roll(O,1,0)+2*O+np.roll(O,-1,0))/4
        O/=np.linalg.norm(O,axis=1)[:,None]+1e-12; v=[];f=[];nv=[]
        for i in range(m):
            j=(i+1)%m
            if not(K[i] and K[j]): continue
            g=lambda k,a,b:P[k]+O[k]*a-N[k]*b
            for a0,b0,a1,b1 in ((-lap,dp,w*.4,dp),(w*.4,dp,w,dp+w*.12)):
                r=[g(i,a0,b0),g(j,a0,b0),g(j,a1,b1),g(i,a1,b1)]; nr=[N[i],N[j],N[j],N[i]]
                for q in r: q[0]=max(q[0],0)
                x=np.cross(r[1]-r[0],r[2]-r[0])
                if x@N[i]<0: r=r[::-1]; nr=nr[::-1]
                b=len(v); v+=[tuple(q) for q in r]; nv+=[tuple(q) for q in nr]; f.append((b,b+1,b+2,b+3))
        if f: ms[part].add(v,nv,f,True); c+=len(f)
    say("skirt",n,c)
def edge_at(n,xs,k,pick,ax=0,tol=.02):
    """loop points of a panel at given x: pick highest or lowest z"""
    out=[]; L=[(a,b) for l in PD[n]["loops"] for a,b in zip(np.array(l),np.roll(np.array(l),-1,0))]
    for x in xs:
        c=[]
        for a,b in L:
            if (a[ax]-x)*(b[ax]-x)<=0 and abs(a[ax]-b[ax])>1e-9: t=(x-a[ax])/(b[ax]-a[ax]); c.append(a+(b-a)*t)
        c=[p for p in c if k(p)]; out.append(pick(c,key=lambda p:p[2]) if c else None)
    return out
