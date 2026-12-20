# Hand-built parts, sized from the measured reference pieces. Runs inside assemble.py.
from mathutils import Matrix
from mathutils.bvhtree import BVHTree
pi=math.pi
def add_bm(part,bm,mirror=False,angle=32):
    """bmesh -> part soup; corner normals average only across edges flatter than `angle`."""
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
    z=Vector(ax).normalized(); x=z.orthogonal().normalized(); 
    if abs(z.z)<.9: x=Vector((0,0,1)).cross(z).normalized()
    return x,z.cross(x),z
def lathe(c,ax,prof,seg=24,cap0=False,cap1=False,bm=None):
    """prof: (radius, distance along ax)."""
    x,y,z=basis(ax); c=Vector(c)
    return loft([[c+z*h+(x*math.cos(2*pi*i/seg)+y*math.sin(2*pi*i/seg))*r for i in range(seg)] for r,h in prof],cap0,cap1,bm=bm)
RINGS=[]
S_=Scan(W,"front",json.load(open(W+"/labels.json"))); SR=Scan(W,"rear",json.load(open(W+"/labels.json")))
V=[];F=[]
SKN=[n for n in ("fender","door","door_L","door_T","sill","quarter","hood","roof","duck","bumper_F","bumper_R","bumper_S","windshield","wborder","hatch","hborder","glass_D","glass_Q","pillar","ditch","lamp_F","lamp_R") if n in PD]
for n in SKN:
    d=PD[n]; b=len(V); V+=d["v"]; F+=[tuple(i+b for i in t) for t in d["f"]]
SKIN=BVHTree.FromPolygons(V,F)
def outx(y,z): h=SKIN.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0]; return h.x if h else None
def outz(x,y): h=SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0]; return h.z if h else None
def front_y(x,z): h=SKIN.ray_cast(Vector((x,-4,z)),Vector((0,1,0)))[0]; return h.y if h else -2.1
def rear_y(x,z): h=SKIN.ray_cast(Vector((x,4,z)),Vector((0,-1,0)))[0]; return h.y if h else 2.1
TR_,RIMR,TW=.331,.2445,.285; XO=.952; WY=(-1.235,1.235)
#---------------------------------------------------------------- dark backing behind every shut line
def dens(A): B=np.roll(A,-1,0); return np.vstack([A+(B-A)*t for t in (0,.2,.4,.6,.8)])
DL_={q:np.vstack([dens(A) for A in PD[q]["loops"]]) for q in ("door","door_L","door_T")}
bm=BM()
for n in SKN:
    if n in("windshield","hatch","wborder","glass_D","glass_Q","hborder","pillar","lamp_F","lamp_R"): continue
    d=PD[n]
    for A,N in zip(d["loops"],d["ln"]):
        if len(A)>24: q_=4 if len(A)>70 else 2; A,N=A[::q_],N[::q_]
        k=len(A)
        for i in range(k):
            a,b=A[i],A[(i+1)%k]; na,nb=N[i],N[(i+1)%k]
            if a[0]<1e-5 and b[0]<1e-5: continue
            e=b-a; L_=np.linalg.norm(e)
            if L_<1e-5: continue
            m=(a+b)/2; 
            if n.startswith("door") and min(np.linalg.norm(DL_[q]-m,axis=1).min() for q in DL_ if q!=n)<.022: continue   # a fold in the same door, not a shut line
            nm=na+nb; nm/=np.linalg.norm(nm); s=np.cross(e/L_,nm); ok=0
            for sg in (1,-1):
                q=m+s*sg*.011; loc=SKIN.ray_cast(Vector(q+nm*.03),Vector(-nm),.06)[0]; ok+=loc is not None
            if ok<2: continue
            for g in (.0125,.019,.027,.036):
                p=[a+s*.012-na*g,b+s*.012-nb*g,b-s*.012-nb*g,a-s*.012-na*g]; low=1
                for q in p:
                    h=SKIN.ray_cast(Vector(q+nm*.06),Vector(-nm),.12)[0]
                    if h is not None and float(np.dot(np.array(h)-q,nm))<.004: low=0
                if low: break
            if not low: continue
            f=bm.faces.new([bm.verts.new(x) for x in p]); f.normal_update()
            if f.normal.dot(Vector(nm))<0: f.normal_flip()
bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=2e-5); add_bm("Trim",bm,True,40)
exec(open(W+"/foldback.py").read())
bm=BM()   # dark rubber seal between the side glass and its frame
for n in ("pillar",):
    for A,N in zip(PD[n]["loops"],PD[n]["ln"]):
        if len(A)<8 or np.ptp(A[:,1])>1.3: continue
        k=len(A); T_=np.roll(A,-1,0)-np.roll(A,1,0); T_/=np.linalg.norm(T_,axis=1)[:,None]+1e-12; S1=np.cross(T_,N); v0=[bm.verts.new(p) for p in A+S1*.012-N*.0026]; v1=[bm.verts.new(p) for p in A-S1*.012-N*.0026]
        for i in range(k):
            j=(i+1)%k; f=bm.faces.new((v0[i],v0[j],v1[j],v1[i])); f.normal_update()
            if f.normal.dot(Vector(N[i]))<0: f.normal_flip()
add_bm("Trim",bm,True,40)
#---------------------------------------------------------------- wheel wells and floor
for wy in WY:
    ri=.392; seg=24; A0,A1=-.25,pi+.25; bm=BM()
    arc=[(wy+ri*math.cos(A0+(A1-A0)*i/seg),TR_+ri*math.sin(A0+(A1-A0)*i/seg)) for i in range(seg+1)]
    def lim(y,z): x=outx(y,max(z,.26)+.015); return min((x or .90)-.018,.915)
    o=[bm.verts.new((lim(y,z),y,max(z,.2))) for y,z in arc]; i_=[bm.verts.new((.535 if wy<0 else .610,y,max(z,.2))) for y,z in arc]
    for a in range(seg): bm.faces.new((o[a],o[a+1],i_[a+1],i_[a]))
    bm.faces.new(i_); c=Vector((.75,wy,TR_))
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(c-f.calc_center_median())<0: f.normal_flip()
    add_bm("Trim",bm,True,40)
for y0,y1,x,z0 in ((-2.02,-1.63,.60,.175),(-1.63,-.84,.534,.172),(-.84,.84,.80,.172),(.84,1.63,.609,.172),(1.63,1.80,.60,.215)):
    add_bm("Trim",loft([[(-x,y0,z),(x,y0,z),(x,y1,z),(-x,y1,z)] for z in (z0,z0+.015)]))
#---------------------------------------------------------------- wheels: 19 inch, ten slim ridged spokes, red calipers
X=(1,0,0); xi=XO-TW
for wy in WY:
    c=(0,wy,TR_); sw=TR_-RIMR; sg=1 if wy<0 else -1
    pr=[(RIMR+.003,xi+.012),(RIMR+.4*sw,xi+.001),(RIMR+.72*sw,xi+.003),(TR_-.010,xi+.012),(TR_,xi+.034)]
    for g in (.142,): pr+=[(TR_,xi+g-.005),(TR_-.006,xi+g-.004),(TR_-.006,xi+g+.004),(TR_,xi+g+.005)]
    pr+=[(TR_,XO-.034),(TR_-.010,XO-.012),(RIMR+.72*sw,XO-.003),(RIMR+.45*sw,XO),(RIMR+.003,XO-.010)]
    add_bm("Wheels",lathe(c,X,pr,30),True,35)
    add_bm("Rims",lathe(c,X,[(RIMR-.003,xi+.013),(RIMR+.005,xi+.010),(RIMR+.005,xi+.018),(RIMR-.016,xi+.035),(RIMR-.024,XO-.060),(RIMR-.020,XO-.030),(RIMR-.010,XO-.018),(RIMR+.002,XO-.0075),(RIMR+.006,XO-.0085),(RIMR+.006,XO-.015)],34),True,45)
    hub=XO-.046; lipx=XO-.0135; ex=Vector((1,0,0))
    for i in range(10):
        a=-pi/2+2*pi*i/10; er=Vector((0,math.cos(a),math.sin(a))); et=Vector((0,-math.sin(a),math.cos(a))); R=[]; lug=i%2==0
        for t in (0,.12,.30,.62,1):
            r=.030+(RIMR-.009-.030)*t; w=float(np.interp(t,[0,.10,.22,.45,.9,1],[.0075,.0105,.0135 if not lug else .0120,.0125,.0105,.0130])); x=float(np.interp(t,[0,.10,.22,.45,.7,.9,1],[hub+.004,hub+.006,hub+.011,hub+.019,hub+.0265,lipx-.002,lipx])); dp=float(np.interp(t,[0,.2,1],[.030,.034,.020]))
            if lug and t<.12: x-=.007
            q=Vector((0,wy,TR_))+er*r
            R.append([q+et*w*k+ex*(x+d) for k,d in ((-.75,-dp),(-1,-.012),(-.16,0),(.16,0),(1,-.012),(.75,-dp))])
        add_bm("Rims",loft(R),True,24)
    for i in range(5):
        b=-pi/2+2*pi*i/5; q=Vector((0,wy+.0545*math.cos(b),TR_+.0545*math.sin(b)))+ex*(hub+.0075)
        add_bm("Rims",lathe(q,X,[(.0170,-.026),(.0170,.004),(.0125,.004),(.0115,-.004)],8,False,False),True,35)
        add_bm("Chrome",lathe(q,X,[(.0095,-.010),(.0095,.0005),(.0060,.003)],6,False,True),True,20)
    add_bm("Rims",lathe(c,X,[(.085,hub-.034),(.083,hub-.016),(.0255,hub-.003),(.0250,hub+.0090),(.0225,hub+.0105)],20,False,True),True,35)
    rx=hub-.096; add_bm("Brakes",lathe(c,X,[(.088,rx),(.190,rx),(.190,rx+.028),(.098,rx+.028),(.092,rx+.044)],24,False,True),True,30)
    for i in range(12):
        a=2*pi*i/12
        for r,da in ((.126,0),(.158,.22)):
            y,z=wy+r*math.cos(a+da),TR_+r*math.sin(a+da); bm=BM(); f=bm.faces.new([bm.verts.new((rx+.0286,y+.0034*math.cos(q),z+.0034*math.sin(q))) for q in np.linspace(0,2*pi,5,False)]); add_bm("Trim",bm,True)
    R=[]; N_=9
    for i in range(N_):
        t=i/(N_-1); a=(0 if sg>0 else pi)+sg*(-.48+.98*t); cu,su=math.cos(a),math.sin(a); e=.82 if i in(0,N_-1) else 1; top=rx+.030+(.026 if 0<i<N_-1 else .020)
        R.append([(x,wy+r*cu,TR_+r*su) for r,x in ((.112,rx+.0292),(.213*e+.03*(1-e),rx+.0292),(.213*e+.03*(1-e),top-.010),(.200,top),(.130,top),(.112,top-.008))])
    add_bm("Calipers",loft(R),True,35)
#---------------------------------------------------------------- badge: the familiar three ovals with a pointed middle one, so it is close but ours
def badge(O,ax,up,w,h,part="Chrome",t=.0042,lift=.005,surf=None,seg=32):
    z=Vector(ax).normalized(); y=(Vector(up)-z*Vector(up).dot(z)).normalized(); x=y.cross(z); O=Vector(O)
    def put(p,q,d):
        P=O+x*p+y*q
        if surf: P=surf(P)
        return P+z*d
    def band(pts,tk):
        n=len(pts); R=[]
        for i in range(n):
            a,b,c=Vector(pts[i-1]),Vector(pts[i]),Vector(pts[(i+1)%n]); g=(c-a).normalized(); m=Vector((-g.y,g.x)); R.append([put(*(b+m*tk*k),d) for k,d in (((-1,-.002),(0,lift),(1,-.002)) if seg<20 else ((-1,-.002),(-.75,lift*.75),(0,lift),(.75,lift*.75),(1,-.002)))])
        bm=loft(R+[R[0]],False,False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        if sum((f.normal.dot(z)*f.calc_area() for f in bm.faces))<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
        add_bm(part,bm,False,50)
    A_=np.linspace(0,2*pi,seg,False); band([(w*math.cos(a),h*math.sin(a)) for a in A_],t)
    band([(w*.60*math.cos(a),h*.40+h*.40*math.sin(a)) for a in A_[::2]],t*.8)
    band([(0,h*.70),(w*.17,h*.30),(w*.255,-h*.12),(w*.13,-h*.55),(0,-h*.95),(-w*.13,-h*.55),(-w*.255,-h*.12),(-w*.17,h*.30)],t*.8)   # pointed centre piece instead of the oval
def slope(fy,z,s): d=(fy(0,z+.02)-fy(0,z-.02))/.04; return Vector((0,s,-s*d)).normalized()
def onf(P): return Vector((P.x,front_y(P.x,P.z),P.z))
def onr(P): return Vector((P.x,rear_y(P.x,P.z),P.z))
zf_=.608; badge((0,front_y(0,zf_),zf_),slope(front_y,zf_,-1),(0,0,1),.066,.044,surf=onf)
zr_=.873; badge((0,rear_y(0,zr_),zr_),slope(rear_y,zr_,1),(0,0,1),.058,.039,surf=onr)
for s in(1,-1):
    for wy in WY: badge((s*(XO-.046+.0106),wy,TR_),(s,0,0),(0,0,1),.0175,.0120,t=.0015,lift=.0016,seg=14)
#---------------------------------------------------------------- intakes: dark backing, mesh, carbon-style frame blades
bump=S_.mask("bumper","shell")
def rad(u,z0,z1):
    i=int(round((u-S_.u[0])/S_.h)); a=int((z0-S_.v[0])/S_.h); b=int((z1-S_.v[0])/S_.h); q=S_.r[a:b,i][bump[a:b,i]]; return float(np.median(q)) if len(q) else None
def sheet(R):
    k=len(R[0]); v=[tuple(p) for r in R for p in r]; f=[];n=[]
    for i in range(k-1):
        a,b,c_,d=R[0][i],R[0][i+1],R[1][i+1],R[1][i]; m=np.cross(b-a,d-a); m/=np.linalg.norm(m)+1e-9; o=(a+c_)/2-np.array([0,-1.35,(a[2]+c_[2])/2]); t=(i,i+1,k+i+1,k+i)
        if (m*o).sum()<0: m=-m; t=t[::-1]
        f.append(t); n.append(m)
    vn=[n[0]]+[(a+b)/np.linalg.norm(a+b) for a,b in zip(n,n[1:])]+[n[-1]]; return v,[tuple(vn[q%k]) for t in f for q in t],f
us=np.linspace(0,1.02,18); rt_=[rad(u,.46,.53) for u in us]; ok_=[i for i,r in enumerate(rt_) if r]; rs=np.interp(us,us[ok_],[rt_[i] for i in ok_])-.120; say("intake depth",[round(float(r),3) for r in rs])
ri_=lambda u:float(np.interp(u,us,rs))
R=[S_.pos(us,np.full(len(us),z),rs) for z in (.150,.475)]; ms["Trim"].add(*sheet(R))
def hexmesh(part,ua,ub,z0,z1,dr,s=.0155,w=.0021):
    """honeycomb: one thin raised bar per cell side"""
    H=s*3**.5; seen=set()
    for i in range(int((ub-ua)/(1.5*s))+2):
        for j in range(int((z1-z0)/H)+2):
            cu=ua+1.5*s*i; cz=z0+H*(j+(i%2)/2)
            for k in range(3):
                P=[(cu+s*math.cos(pi/3*q),cz+s*math.sin(pi/3*q)) for q in (k,k+1)]
                if any(not(ua<=p[0]<=ub and z0<=p[1]<=z1) for p in P): continue
                key=tuple(sorted((round(p[0],4),round(p[1],4)) for p in P))
                if key in seen or all(SKIN.ray_cast(Vector((float(q0[0]),-4,float(q0[2]))),Vector((0,1,0)),4+float(q0[1])-.012)[0] is not None for q0 in (S_.pos(np.array(a),np.array(b),np.array(ri_(a)+dr)) for a,b in P)): continue
                seen.add(key); d=np.array(P[1])-P[0]; m=np.array([-d[1],d[0]])/np.linalg.norm(d)*w
                q=[S_.pos(np.array(a),np.array(b),np.array(ri_(a)+dr)) for a,b in (P[0]-m,P[1]-m,P[1]+m,P[0]+m)]; bm=BM(); f=bm.faces.new([bm.verts.new(x) for x in q]); f.normal_update()
                if f.normal.y>0: f.normal_flip()
                add_bm(part,bm,True)
hexmesh("GrilleMesh",.0001,.30,.205,.455,.030,.0262,.0029); hexmesh("GrilleMesh",.335,.86,.215,.455,.030,.0262,.0029)
def blade(part,U,zf,rf,h,d0,d1): add_bm(part,loft([[tuple(S_.pos(np.array(u),np.array(zf(u)+z),np.array(rf(u)+d))) for z,d in ((-h,d0),(-h*.8,d1-.003),(0,d1),(h*.8,d1-.003),(h,d0))] for u in U],True,True),True,30)
blade("Trim",np.linspace(.001,.275,8),lambda u:.300,ri_,.010,-.01,.062)
blade("Trim",np.linspace(.40,.80,9),lambda u:.335-.05*(u-.4),ri_,.008,-.01,.060)
#---------------------------------------------------------------- headlamps: bowl, six projectors, light signature
d=PD["lamp_F"]; b_=len(d["v"]); DEP=.130; v=np.array(d["v"]); nf=d["n"]; LB=BVHTree.FromPolygons([tuple(p) for p in v],d["f"])
A,N=max(zip(d["loops"],d["ln"]),key=lambda t:len(t[0])); nsurf=d["nsurf"]; fs=d["f"][:nsurf]; o=0; acc=np.zeros_like(v)
ms["Headlights"]=Mesh(); ms["LampCover"].add(d["v"],d["n"],d["f"],False)
for t in fs:
    for i in t: acc[i]+=nf[o]; o+=1
half=sorted({i for t in fs for i in t}); acc[half]/=np.linalg.norm(acc[half],axis=1)[:,None]+1e-9
fr=[t for t in fs if v[list(t)][:,0].min()>0]; off=0; used=sorted({i for t in fr for i in t}); mp={i:k for k,i in enumerate(used)}
bv=v[used]-acc[used]*DEP; ms["Trim"].add(bv,[tuple(acc[i]) for t in fr for i in t],[tuple(mp[i] for i in t) for t in fr],True)
ctr=A.mean(0); bm=BM(); k=len(A); t0=[bm.verts.new(p) for p in A-N*.002]; t1=[bm.verts.new(p) for p in A-N*DEP]
for i in range(k):
    j=(i+1)%k; f=bm.faces.new((t0[i],t0[j],t1[j],t1[i])); f.normal_update()
    if f.normal.dot(Vector(ctr)-f.calc_center_median())<0: f.normal_flip()
add_bm("Trim",bm,True,50)
def cover(x,z): h=LB.ray_cast(Vector((x,-3,z)),Vector((0,1,0)))[0]; return h.y if h else None
def rq(cx,cz,w,h,y,c=.22):   # chamfered rectangle
    c=min(w,h)*2*c; return [(cx+a,y,cz+b) for a,b in ((-w+c,-h),(w-c,-h),(w,-h+c),(w,h-c),(w-c,h),(-w+c,h),(-w,h-c),(-w,-h+c))]
for cx,dz in ((.572,0),(.650,.006),(.726,.014)):
    for cz,sh in ((.600+dz,-.010),(.6425+dz,.002)):
        x0=cx+sh; w,h=.0285,.0160; ys_=[cover(x0+a,cz+b) for a in(-w,0,w) for b in(-h,0,h)]
        if None in ys_: say("projector outside cover",x0,cz); ys_=[q for q in ys_ if q is not None]
        if not ys_: continue
        y=max(ys_)+.007; sk=lambda r:r
        add_bm("Chrome",loft([rq(x0,cz,w*k1,h*k2,y+dy_) for k1,k2,dy_ in ((1,1,.040),(1,1,0),(.95,.92,-.002),(.84,.75,0),(.74,.60,.014))],False,False),True,30)
        add_bm("Headlights",loft([rq(x0,cz,w*k1,h*k2,y+dy_) for k1,k2,dy_ in ((.745,.605,.014),(.55,.45,.007),(.2,.16,.004))],False,True),True,60)
# light strip: follows the lower and outer edge of the lamp, just inside the rim
ang=np.arctan2(A[:,2]-ctr[2],A[:,0]-ctr[0]); L_=[]
P_=np.array(A)
Q_=[]
for x in np.linspace(P_[:,0].min()+.10,P_[:,0].max()-.030,16):
    zs=[a[2]+(b[2]-a[2])*(x-a[0])/(b[0]-a[0]) for a,b in zip(P_,np.roll(P_,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and abs(a[0]-b[0])>1e-7]
    if len(zs)>1: Q_.append((x,min(zs)+.0165))
Q_=[(x,z) for x,z in Q_]; zc_=np.polyfit([q[0] for q in Q_],[q[1] for q in Q_],3); R=[]; yy_=[(x,cover(x,float(np.polyval(zc_,x)))) for x,_ in Q_]; yy_=[(x,y) for x,y in yy_ if y is not None]; yc3=np.polyfit([a for a,_ in yy_],[b for _,b in yy_],3); lo_=max(b-float(np.polyval(yc3,a)) for a,b in yy_)
for x,_ in Q_:
    z=float(np.polyval(zc_,x)); y=float(np.polyval(yc3,x))+max(0,lo_)*.15
    R.append([(x,y+.016,z-.0045),(x,y+.008,z-.0035),(x,y+.008,z+.0035),(x,y+.016,z+.0045)])
if len(R)>2: add_bm("Headlights",loft(R),True,40)
#---------------------------------------------------------------- tail lamp: lens rolls forward under the bodywork so there is no dark slot above it
LR_=max(PD["lamp_R"]["loops"],key=len); LR_=np.array(LR_); m_=LR_.mean(0); n_=len(LR_)
V_=[];F_=[]
for q_ in ("quarter","duck","hatch","hborder"):
    b_=len(V_); V_+=PD[q_]["v"]; F_+=[tuple(i+b_ for i in t) for t in PD[q_]["f"]]
SKL=BVHTree.FromPolygons(V_,F_)
def lampshoulder():
    E=np.roll(LR_,-1,0)-np.roll(LR_,1,0); O=np.stack([E[:,2],-E[:,0]],1); O/=np.linalg.norm(O,axis=1)[:,None]+1e-9
    if ((LR_[:,[0,2]]-m_[[0,2]])*O).sum()<0: O=-O
    ker=np.array([1,2,3,2,1.])/9; O=np.stack([sum(np.roll(O[:,k],j-2)*ker[j] for j in range(5)) for k in(0,1)],1); O/=np.linalg.norm(O,axis=1)[:,None]+1e-9
    use=(O[:,1]>.12)|((O[:,0]>.5)&(O[:,1]>-.25)); d=np.full(n_,.045)
    for i in np.where(use)[0]:
        o=Vector((O[i,0],0,O[i,1]))
        for dy in(-.004,-.012,-.022,-.034,-.05):
            h=SKL.ray_cast(Vector(LR_[i])+Vector((0,dy,0))-o*.002,o,.05)
            if h[0] is not None: d[i]=min(d[i],h[3]-.002)
    idx=np.where(use)[0]; st=[i for i in idx if not use[i-1]]; run=[(st[0]+k)%n_ for k in range(len(idx))]; dr=d[run]; s_=np.r_[0,np.cumsum(np.linalg.norm(np.diff(LR_[run],axis=0),axis=1))]; hit=dr<.020
    dr=np.interp(s_,s_[hit],dr[hit]); raw_=dr.copy()
    for _ in range(3): dr=np.minimum(raw_+.001,np.r_[dr[0],(dr[:-2]+2*dr[1:-1]+dr[2:])/4,dr[-1]])
    d[:]=0; d[run]=np.clip(dr-.002,.001,.014); say("runs",len(st),"hit",int(hit.sum()))
    rows=[LR_]+[LR_+np.stack([O[:,0]*d*k,np.full(n_,y),O[:,1]*d*k],1) for k,y in((.35,-.004),(.75,-.014),(1.0,-.034),(1.0,-.060))]
    bm=BM(); V=[[bm.verts.new(p) for p in r] for r in rows]
    for a,b in zip(V,V[1:]):
        for i in range(n_):
            j=(i+1)%n_
            if use[i] and use[j]: bm.faces.new((a[i],a[j],b[j],b[i]))
    for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
    if sum(f.normal.z for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    k_=np.argsort(-LR_[:,0])[:6]; say("lamp outer",[tuple(np.round(LR_[q],3)) for q in k_])
    say("lamp shoulder pts",int(use.sum()),"gap mm",np.round(d[use][::6]*1000,1).tolist())
    add_bm("TailLens",bm,True,60)
lampshoulder()
exec(open(W+"/tailsig.py").read())
#---------------------------------------------------------------- fender tip over the tail lamp, up to the boot-lid seam
bm=BM(); tp=[bm.verts.new(p) for p in ((.706,1.892,.8120),(.675,1.911,.825),(.654,1.919,.836),(.643,1.920,.842),(.607,1.918,.852),(.5895,1.936,.8455),(.5800,1.9475,.8215),(.625,1.936,.8185),(.672,1.916,.8170))]
for q in ((0,1,8),(1,2,7,8),(2,3,7),(3,4,5,7),(5,6,7)): bm.faces.new([tp[k] for k in q])
bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
if sum(f.normal.z+f.normal.y for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
add_bm("Body",bm,True,60)
#---------------------------------------------------------------- exhausts
ec=(.5225,.309)
def ring(part,rows,ang=40,seg=26): add_bm(part,lathe((ec[0],0,ec[1]),(0,1,0),rows,seg),True,ang)
exec(open(W+"/aero.py").read())
ring("Chrome",[(.046,1.930),(.0475,1.960),(.0475,2.0960),(.0462,2.1000),(.0425,2.1000),(.0405,2.0940),(.0395,1.980)])
add_bm("Trim",lathe((ec[0],0,ec[1]),(0,1,0),[(.0400,1.982),(.0150,1.990)],26,False,True),True)

#---------------------------------------------------------------- plate
zp=.598; pw,ph=.152,.076; yp=max(rear_y(x,zz) for x in(0,.07,.14) for zz in(zp-.06,zp,zp+.06))+.004
add_bm("InteriorTrim",loft([rq(0,zp,pw,ph,y,.06) for y in(yp-.006,yp+.003)]),False,30)
bm=loft([rq(0,zp,pw+.006,ph+.006,yp-.006,.06),rq(0,zp,pw+.006,ph+.006,yp+.006,.06),rq(0,zp,pw-.001,ph-.001,yp+.006,.06),rq(0,zp,pw-.001,ph-.001,yp+.002,.06)],False,False); add_bm("Trim",bm,False,30)
GLY=dict(A=[[(.02,0),(.5,.96),(.98,0)],[(.20,.32),(.80,.32)]],F=[[(.1,0),(.1,.925),(.90,.925)],[(.1,.50),(.74,.50)]],S=[[(.88,.80),(.72,.91),(.46,.93),(.20,.86),(.13,.71),(.24,.57),(.74,.44),(.87,.29),(.78,.13),(.52,.07),(.26,.10),(.09,.23)]],U=[[(.1,1),(.1,.28),(.25,.11),(.5,.07),(.75,.11),(.9,.28),(.9,1)]],
 P=[[(.1,0),(.1,.925),(.62,.925),(.82,.85),(.89,.70),(.82,.54),(.62,.45),(.19,.45)]],R=[[(.1,0),(.1,.925),(.60,.925),(.80,.86),(.89,.72),(.80,.57),(.60,.50),(.19,.50)],[(.50,.50),(.88,0)]],
 E=[[(.90,.925),(.1,.925),(.1,.075),(.90,.075)],[(.18,.50),(.78,.50)]],M=[[(.1,0),(.1,1)],[(.14,.93),(.5,.40),(.86,.93)],[(.9,1),(.9,0)]],
 C=[[(.90,.76),(.78,.89),(.55,.93),(.30,.88),(.13,.70),(.10,.50),(.13,.30),(.30,.12),(.55,.07),(.78,.11),(.90,.24)]])
GLY.update({"9":[[(.86,.55),(.70,.44),(.42,.44),(.18,.56),(.14,.73),(.26,.88),(.52,.93),(.78,.86),(.87,.68),(.84,.40),(.70,.17),(.34,.06)]],"1":[[(.22,.74),(.56,.95),(.56,0)]]," ":[]})
def text(part,s,x0,z0,px,py,yf,lift,wt=.56,slant=0):
    bm=BM(); n=len(s)*6-1; ox=x0+n*px/2; w=px*wt
    for c_,ch in enumerate(s):
        for L in GLY[ch]:
            P=[np.array([(c_*6+a*5)*px+(b-.5)*slant,(b-.5)*7*py]) for a,b in L]; D=[(q-p)/np.linalg.norm(q-p) for p,q in zip(P,P[1:])]; row=[]
            for i,p in enumerate(P):
                a=D[max(i-1,0)]; b=D[min(i,len(D)-1)]; na,nb=np.array([-a[1],a[0]]),np.array([-b[1],b[0]]); m=na+nb; m=m/max((m*na).sum(),.55)
                row.append([bm.verts.new((ox-q[0],yf(ox-q[0],z0+q[1])+lift,z0+q[1])) for q in (p+m*w,p-m*w)])
            for u,v_ in zip(row,row[1:]):
                f=bm.faces.new((u[0],u[1],v_[1],v_[0])); f.normal_update()
                if f.normal.y<0: f.normal_flip()
    add_bm(part,bm,False,5)
text("Trim","R91",0,zp,.0068,.0105,lambda x,z:yp+.003,.0015)
text("Trim","SUPREMA",0,.752,.0058,.0046,rear_y,.0030,.58,.006)
#---------------------------------------------------------------- mirrors: swept painted cap, black lower shell, glass
def rr(x,y0,y1,z0,z1,r,seg=4):
    P=[]; r=min(r,(y1-y0)/2.02,(z1-z0)/2.02)
    for cy,cz,a0 in ((y1-r,z1-r,0),(y0+r,z1-r,pi/2),(y0+r,z0+r,pi),(y1-r,z0+r,1.5*pi)):
        for i in range(seg+1): a=a0+pi/2*i/seg; P.append((x,cy+r*math.cos(a),cz+r*math.sin(a)))
    return P
sec=[(.826,-.205,-.118,.934,1.030,.022),(.834,-.226,-.106,.924,1.045,.030),(.850,-.234,-.099,.920,1.051,.036),(.890,-.216,-.090,.920,1.047,.038),(.930,-.193,-.070,.922,1.039,.038),(.970,-.168,-.052,.926,1.029,.036),(1.000,-.142,-.042,.932,1.014,.032),(1.016,-.118,-.042,.940,.998,.024),(1.023,-.095,-.052,.952,.984,.014)]
S1=spl(sec,12); bm=loft([rr(*s,4) for s in S1])
add_bm("Mirrors",bm,True,38)
add_bm("Trim",loft([rr(x,y0+.006,y1-.003,z0-.019+(x-.83)*.03,z0+.012,.012) for x,y0,y1,z0,z1,r in S1[1:-1]]),True,40)
H_=[h for h in spl(sec,41) if .842<=h[0]<=1.004]; R=[]
for i,(x,y0,y1,z0,z1,r) in enumerate(H_[::3]+[H_[-1]]):
    t=(x-.842)/.162; k=.70+.30*max(0.,1-abs(2*t-1)**5)**.5; m=(z0+z1)/2; h=((z1-z0)/2-r*.62)*k; R.append([(x,y1-.003,m-h),(x,y1-.003,m+h),(x,y1+.0025,m+h-.003),(x,y1+.0025,m-h+.003)])
add_bm("Chrome",loft(R),True,40)
ax_=outx(-.27,.875) or .80; say("mirror foot x",round(ax_,3))
add_bm("Trim",loft([[(x,y0,z0),(x,y1,z0),(x,y1+.006,(z0+z1)/2),(x,y1,z1),(x,y0,z1),(x,y0-.010,(z0+z1)/2)] for x,y0,y1,z0,z1 in ((ax_-.015,-.325,-.225,.852,.912),(ax_+.015,-.300,-.200,.860,.912),(.822,-.262,-.160,.878,.918),(.850,-.228,-.128,.894,.926))]),True,40)
#---------------------------------------------------------------- door handles: shaded scoop with a grip bar over it
y0,y1=.508,.722; zc=lambda y:.760+.018*(y-.615); yc=(y0+y1)/2
v_=[(outx(yc,zc(yc))+.0012,yc,zc(yc))]; n_=[Vector((1,0,0))]
for rr_,tl in ((.60,.35),(1.,.60)):
    for i in range(26):
        a=2*pi*i/26; y=yc+.110*rr_*math.cos(a); z=zc(y)+.034*rr_*math.sin(a); v_.append((outx(y,z)+.0012,y,z)); n_.append(Vector((1,-tl*math.cos(a)*.5,-tl*math.sin(a))).normalized())
f_=[(0,1+i,1+(i+1)%26) for i in range(26)]+[(1+i,27+i,27+(i+1)%26,1+(i+1)%26) for i in range(26)]; g_=[]
for t in f_:
    a,b,c_=[Vector(v_[i]) for i in t[:3]]; g_.append(t if (b-a).cross(c_-a).x>0 else t[::-1])
ms["Body"].add(v_,[tuple(n_[i]) for t in g_ for i in t],g_,True); R=[]
for t in np.linspace(0,1,11):
    y=y0+.006+(y1-y0-.012)*t; z=zc(y)-.003; x=outx(y,z); e=max(0.,1-abs(2*t-1)**4)**.5; lift=.002+.019*e; h=.0070+.0085*e; th=.004+.007*e
    R.append([(x+lift+th*a,y,z+h*b) for a,b in ((-.9,-.8),(.3,-1),(1,-.45),(1,.45),(.3,1),(-.9,.8))])
add_bm("Body",loft(R),True,45)
#---------------------------------------------------------------- wipers, aerial fin
def onglass(x,y,dz): return (outz(x,y) or .95)+dz
wl=max(PD["windshield"]["loops"],key=len); wq=wl[wl[:,1]<-.30]; wp=np.polyfit(np.r_[wq[:,0],-wq[:,0]],np.r_[wq[:,1],wq[:,1]],4); GY=lambda x:float(np.polyval(wp,x)); say("glass lower edge",[round(GY(x),3) for x in(0,.2,.4,.6)])
for x0,x1,xp in ((.56,.04,.53),(-.06,-.52,-.04)):
    R=[]
    for x in np.linspace(x0,x1,9): y=GY(x)+.020; R.append([(x,y-.006,onglass(x,y-.006,.004)),(x,y+.006,onglass(x,y+.006,.004)),(x,y+.004,onglass(x,y+.004,.013)),(x,y-.004,onglass(x,y-.004,.013))])
    add_bm("Trim",loft(R),False,40); xm=(x0+x1)/2; R=[]
    for t in np.linspace(0,1,6):
        x=xp+(xm-xp)*t; y=GY(xp)-.030+(GY(xm)+.020-GY(xp)+.030)*t; w=.010-.005*t; z0=.0155+.006*math.sin(pi*t); R.append([(x,y-w,onglass(x,y-w,z0)),(x,y+w,onglass(x,y+w,z0)),(x,y+w*.6,onglass(x,y+w*.6,z0+.008)),(x,y-w*.6,onglass(x,y-w*.6,z0+.008))])
    add_bm("Trim",loft(R),False,40)
R=[]
for y,h,w in ((.700,.004,.004),(.735,.020,.014),(.775,.042,.019),(.810,.056,.017),(.830,.052,.011),(.840,.030,.006)):
    zb_=(outz(.001,y) or 1.28)-.003; R.append([(-w,y,zb_),(w,y,zb_),(w*.45,y,zb_+h*.33),(0,y,zb_+h*.47),(-w*.45,y,zb_+h*.33)])
add_bm("Body",loft(R),False,50)
if os.path.exists(W+"/cabin.py"): exec(open(W+"/cabin.py").read())
