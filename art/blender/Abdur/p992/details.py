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
SKN=[n for n in ("hood","fender","door","handle","quarter","roof","bumper_F","bumper_R","deck","deck2","ecover","windshield","wborder","cowl","hatch","hborder","glass_D","glass_Q","pillar","lamp_F","lampR") if n in PD]
for n in SKN:
    d=PD[n]; b=len(V); V+=d["v"]; F+=[tuple(i+b for i in t) for t in d["f"]]
SKIN=BVHTree.FromPolygons(V,F)
def outx(y,z): h=SKIN.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0]; return h.x if h else None
def outz(x,y): h=SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0]; return h.z if h else None
def front_y(x,z): h=SKIN.ray_cast(Vector((x,-4,z)),Vector((0,1,0)))[0]; return h.y if h else -2.1
def rear_y(x,z): h=SKIN.ray_cast(Vector((x,4,z)),Vector((0,-1,0)))[0]; return h.y if h else 2.1
WH=((-1.225,.3443,.268,.915,.268),(1.225,.3629,.281,.944,.325)); WY=(-1.225,1.225)
LMP=np.vstack(PD["lamp_F"]["loops"])
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- dark backing behind every shut line
def dens(A): B=np.roll(A,-1,0); return np.vstack([A+(B-A)*t for t in (0,.2,.4,.6,.8)])
bm=BM()
for n in SKN:
    if n in("windshield","hatch","wborder","hborder","glass_D","glass_Q","pillar","lamp_F","lampR","house","cowl","ecover","deck2"): continue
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
            nm=na+nb; nm/=np.linalg.norm(nm); s=np.cross(e/L_,nm); ok=0
            for sg in (1,-1):
                q=m+s*sg*.011; loc=SKIN.ray_cast(Vector(q+nm*.03),Vector(-nm),.06)[0]; ok+=loc is not None
            if ok<2: continue
            if n=="fender" and np.linalg.norm(LMP-m,axis=1).min()<.045: continue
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
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- wheel wells and floor
for wy,TR_,RIMR,XO,TW in WH:
    ri=.404 if wy<0 else .420; seg=22; A0,A1=-.30,pi+.30; bm=BM(); cz=.350
    arc=[(wy+ri*math.cos(A0+(A1-A0)*i/seg),cz+ri*math.sin(A0+(A1-A0)*i/seg)) for i in range(seg+1)]
    def lim(y,z): x=outx(y,max(z,.26)+.015); return min((x or .90)-.018,.930)
    o=[bm.verts.new((lim(y,z),y,max(z,.19))) for y,z in arc]; i_=[bm.verts.new((.450 if wy<0 else .575,y,max(z,.19))) for y,z in arc]
    for a in range(seg): bm.faces.new((o[a],o[a+1],i_[a+1],i_[a]))
    bm.faces.new(i_); c=Vector((.75,wy,cz))
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(c-f.calc_center_median())<0: f.normal_flip()
    add_bm("Trim",bm,True,40)
for y0,y1,x,z0 in ((-1.98,-1.64,.52,.150),(-1.64,-.80,.445,.150),(-.80,.80,.80,.150),(.80,1.65,.570,.150),(1.65,2.12,.62,.185)):
    add_bm("Trim",loft([[(-x,y0,z),(x,y0,z),(x,y1,z),(-x,y1,z)] for z in (z0,z0+.015)]))
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- wheels: 20/21 inch, five twin spokes, centre lock, yellow calipers
X=(1,0,0)
for wy,TR_,RIMR,XO,TW in WH:
    c=(0,wy,TR_); sw=TR_-RIMR; sg=1 if wy<0 else -1; xi=XO-TW
    pr=[(RIMR+.003,xi+.012),(RIMR+.4*sw,xi+.001),(RIMR+.72*sw,xi+.003),(TR_-.010,xi+.012),(TR_,xi+.034)]
    for g in (TW*.5,): pr+=[(TR_,xi+g-.005),(TR_-.005,xi+g-.004),(TR_-.005,xi+g+.004),(TR_,xi+g+.005)]
    pr+=[(TR_,XO-.034),(TR_-.010,XO-.012),(RIMR+.72*sw,XO-.003),(RIMR+.45*sw,XO),(RIMR+.003,XO-.010)]
    add_bm("Wheels",lathe(c,X,pr,30),True,35)
    add_bm("Rims",lathe(c,X,[(RIMR-.003,xi+.013),(RIMR+.005,xi+.010),(RIMR-.022,xi+.045),(RIMR-.019,XO-.030),(RIMR-.004,XO-.0085),(RIMR+.004,XO-.0075),(RIMR+.005,XO-.015)],36),True,45)
    hub=XO-.052; lipx=XO-.013
    for i in range(5):
        a=-pi/2+2*pi*i/5; er=Vector((0,math.cos(a),math.sin(a))); et=Vector((0,-math.sin(a),math.cos(a))); ex=Vector((1,0,0)); O=Vector((0,wy,TR_))
        for sd in (1,-1):   # two arms that leave the hub together and open towards the rim
            R=[]
            for t in (0,.08,.30,.65,1):
                r=.066+(RIMR-.010-.066)*t; off=sd*float(np.interp(t,[0,.07,.25,.55,1],[.0125,.0215,.0270,.0345,.0455 if wy<0 else .0475])); w=float(np.interp(t,[0,.07,.25,.6,1],[.0125,.0085,.0070,.0062,.0078])); x=float(np.interp(t,[0,.07,.25,.55,.85,1],[hub+.003,hub+.007,hub+.015,hub+.026,lipx-.004,lipx])); dp=float(np.interp(t,[0,.3,1],[.034,.036,.022]))
                q=O+er*r+et*off; R.append([q+et*(w*k)+ex*(x+d) for k,d in ((-.70,-dp),(-1,-.0035),(-.72,0),(.72,0),(1,-.0035),(.70,-dp))])
            add_bm("Rims",loft(R),True,28)
        R=[]   # the solid foot that joins each pair at the hub
        for r,w,x in ((.040,.018,hub-.004),(.066,.0235,hub+.003),(.078,.0225,hub+.0035),(.084,.016,hub-.004)):
            q=O+er*r; R.append([q+et*(w*k)+ex*(x+d) for k,d in ((-1,-.032),(-1,-.003),(-.86,0),(.86,0),(1,-.003),(1,-.032))])
        add_bm("Rims",loft(R),True,28)
    add_bm("Rims",lathe(c,X,[(.070,hub-.036),(.064,hub-.014),(.0485,hub-.004),(.0475,hub+.011),(.0440,hub+.0125),(.0415,hub+.0115),(.0405,hub+.004)],24,False,False),True,35)
    add_bm("Trim",lathe(c,X,[(.0410,hub+.002),(.0400,hub+.0085),(.0340,hub+.0095),(.0325,hub+.0070)],20,False,True),True,35)
    rx=hub-.092; rb=.200 if wy<0 else .192
    add_bm("Brakes",lathe(c,X,[(rb,rx),(rb,rx+.028),(.104,rx+.028),(.098,rx+.042)],28,False,True),True,30)
    for i in range(14):
        a=2*pi*i/14
        for r,da in ((.130,0),(.152,.15),(.176,.30)):
            y,z=wy+r*math.cos(a+da),TR_+r*math.sin(a+da); bm=BM(); f=bm.faces.new([bm.verts.new((rx+.0286,y+.0036*math.cos(q),z+.0036*math.sin(q))) for q in np.linspace(0,2*pi,4,False)]); add_bm("Trim",bm,True)
    R=[]; N_=9; hs=.56 if wy<0 else .44
    for i in range(N_):
        t=i/(N_-1); a=(0 if sg>0 else pi)+sg*(-hs+2*hs*t)+.06*sg; cu,su=math.cos(a),math.sin(a); e=.80 if i in(0,N_-1) else 1; top=rx+.030+(.026 if 0<i<N_-1 else .019); ro=(rb+.026)
        R.append([(x,wy+r*cu,TR_+r*su) for r,x in ((.118,rx+.0292),(ro*e+.034*(1-e),rx+.0292),(ro*e+.034*(1-e),top-.010),(ro-.016,top),(.138,top),(.118,top-.008))])
    add_bm("Calipers",loft(R),True,35)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- badge: crest shield, with our own split and a diamond in the middle
def badge(O,ax,up,h,surf=None,t=.0022,lift=.0030,full=True):
    z=Vector(ax).normalized(); y=(Vector(up)-z*Vector(up).dot(z)).normalized(); x=y.cross(z); O=Vector(O)
    def put(p,q,d):
        P=O+x*p*h+y*q*h
        if surf: P=surf(P)
        return tuple(P+z*d)
    SH=[(0,-1.),(.30,-.80),(.56,-.46),(.70,-.02),(.74,.42),(.72,.80),(.38,.90),(0,.93),(-.38,.90),(-.72,.80),(-.74,.42),(-.70,-.02),(-.56,-.46),(-.30,-.80)]
    def flat(part,pts,d):
        bm=BM(); f=bm.faces.new([bm.verts.new(put(*p,d)) for p in pts]); f.normal_update()
        if f.normal.dot(z)<0: f.normal_flip()
        bmesh.ops.triangulate(bm,faces=bm.faces[:]); add_bm(part,bm,False,60)
    def band(pts,tk,part="Chrome",lf=lift):
        n=len(pts); R=[]
        for i in range(n):
            a,b,c=Vector(pts[i-1]),Vector(pts[i]),Vector(pts[(i+1)%n]); g=(c-a).normalized(); m=Vector((-g.y,g.x)); R.append([put(*(b+m*tk/h*k),d) for k,d in ((-1,-.001),(-.5,lf),(.5,lf),(1,-.001))])
        bm=loft(R+[R[0]],False,False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        if sum((f.normal.dot(z)*f.calc_area() for f in bm.faces))<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
        add_bm(part,bm,False,50)
    flat("Trim",SH,.0012); band(SH,t)
    if full:
        for s in(1,-1):   # two striped quarters, swapped from the usual side
            for k in (0,1): flat("Accent",[(s*.10,.62-k*.30),(s*.62,.62-k*.30),(s*.62,.48-k*.30),(s*.10,.48-k*.30)] if s>0 else [(s*.08,-.16-k*.28),(s*.60+.06*k,-.16-k*.28),(s*.56+.14*k,-.30-k*.28),(s*.08,-.30-k*.28)],.0020)
    flat("Chrome",[(0,.34),(.26,.02),(0,-.36),(-.26,.02)],.0026)
def onf(P): return Vector((P.x,front_y(P.x,P.z),P.z))
def onh(P): return Vector((P.x,P.y,outz(P.x,P.y)))
yb=-2.050; zb=outz(0,yb); nb=Vector((0,-(outz(0,yb+.02)-outz(0,yb-.02))/.04,1)).normalized(); badge((0,yb,zb),nb,(0,1,0),.036,surf=onh)
for s in(1,-1):
    for wy,TR_,RIMR,XO,TW in WH: badge((s*(XO-.052+.0075),wy,TR_),(s,0,0),(0,0,1),.020,t=.0013,lift=.0022,full=False)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- front intakes: dark backing, radiator bars, vanes, camera box
def sheet(R):
    k=len(R[0]); v=[tuple(p) for r in R for p in r]; f=[];n=[]
    for i in range(k-1):
        a,b,c_,d=R[0][i],R[0][i+1],R[1][i+1],R[1][i]; m=np.cross(b-a,d-a); m/=np.linalg.norm(m)+1e-9; o=(a+c_)/2-np.array([0,-1.35,(a[2]+c_[2])/2]); t=(i,i+1,k+i+1,k+i)
        if (m*o).sum()<0: m=-m; t=t[::-1]
        f.append(t); n.append(m)
    vn=[n[0]]+[(a+b)/np.linalg.norm(a+b) for a,b in zip(n,n[1:])]+[n[-1]]; return v,[tuple(vn[q%k]) for t in f for q in t],f
bump=S_.mask("shell","black2250")
def rad(u,z0,z1):
    i=int(round((u-S_.u[0])/S_.h)); a=int((z0-S_.v[0])/S_.h); b=int((z1-S_.v[0])/S_.h); q=S_.r[a:b,i][bump[a:b,i]]; return float(np.median(q)) if len(q) else None
us=np.linspace(0,.98,18); rt_=[rad(u,.20,.235) for u in us]; ok_=[i for i,r in enumerate(rt_) if r]; RF=np.interp(us,us[ok_],[rt_[i] for i in ok_]); ri_=lambda u:float(np.interp(u,us,RF)); say("front radius",[round(float(r),3) for r in RF[::4]])
DEP=.115; ms["Trim"].add(*sheet([S_.pos(us,np.full(len(us),z),RF-DEP) for z in (.150,.490)]))
for za,zb_ in ((.232,.225),(.470,.480)):   # floor and roof of the duct
    v0=S_.pos(us,np.full(len(us),za),RF-.012); v1=S_.pos(us,np.full(len(us),za),RF-DEP); bm=BM(); A=[bm.verts.new(p) for p in v0]; B=[bm.verts.new(p) for p in v1]
    for i in range(len(us)-1):
        f=bm.faces.new((A[i],A[i+1],B[i+1],B[i])); f.normal_update()
        if (f.normal.z>0)!=(za<.3): f.normal_flip()
    add_bm("Trim",bm,True,40)
def blade(part,U,zf,rf,h,d0,d1,mirror=True): add_bm(part,loft([[tuple(S_.pos(np.array(u),np.array(zf(u)+z),np.array(rf(u)+d))) for z,d in ((-h,d0),(-h*.7,d1-.003),(0,d1),(h*.7,d1-.003),(h,d0))] for u in U],True,True),mirror,30)
for k in range(6): blade("GrilleMesh",np.linspace(.075,.262,5),lambda u:.272+.0165*k,ri_,.0022,-.075,-.060)
for u0 in (.110,.155,.200,.245): add_bm("GrilleMesh",loft([[tuple(S_.pos(np.array(u0+w),np.array(z),np.array(ri_(u0)+d))) for w,d in ((-.0014,-.075),(-.0014,-.062),(.0014,-.062),(.0014,-.075))] for z in (.262,.366)]),True,30)
for z in (.268,.302,.336,.370): blade("Trim",np.linspace(.410 if z>.31 else .432 if z>.28 else .470,.838,10),lambda u:z,ri_,.0062,-.075,-.020)
for u0 in (.665,): add_bm("Trim",loft([[tuple(S_.pos(np.array(u0+w),np.array(z),np.array(ri_(u0)+d))) for w,d in ((-.009,-.085),(-.006,-.034),(.006,-.034),(.009,-.085))] for z in (.240,.400)]),True,30)
yc=float(S_.pos(np.array(0.),np.array(.3),np.array(ri_(0)))[1])
def rq(cx,cz,w,h,y,c=.22):   # chamfered rectangle
    c=min(w,h)*2*c; return [(cx+a,y,cz+b) for a,b in ((-w+c,-h),(w-c,-h),(w,-h+c),(w,h-c),(w-c,h),(-w+c,h),(-w,h-c),(-w,-h+c))]
add_bm("Trim",loft([rq(0,.304,.060,.050,yc+dy) for dy in (.100,.030,.026)]),False,30); add_bm("Screens",loft([rq(0,.300,.036*k,.030*k,yc+dy) for k,dy in ((1,.0265),(1,.0235),(.9,.022))]),False,30)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- headlamps: black bowl, round projector, four light blades
d=PD["lamp_F"]; v=np.array(d["v"]); LB=BVHTree.FromPolygons([tuple(p) for p in v],d["f"]); A,N=max(zip(d["loops"],d["ln"]),key=lambda t:len(t[0]))
ms["Headlights"]=Mesh(); ms["LampCover"].add(d["v"],d["n"],d["f"],False)
US,VS=np.meshgrid(S_.u,S_.v)
for c0_,c1_ in ((.425,.50),(.36,.425)):   # the two daytime strips in the bumper
    mk=S_.mask("drl")&(VS>c0_)&(VS<c1_)
    if mk.sum()<60: say("strip missing",c0_); continue
    u0,u1=US[mk].min()+.014,US[mk].max()-.004; e_=np.linspace(u0,u1,13); K=[]
    for a,b in zip(e_,e_[1:]):
        q=mk&(US>=a)&(US<b)
        if q.sum()>3: K.append(((a+b)/2,np.mean([VS[q].min(),VS[q].max()]),np.ptp(VS[q])/2,np.percentile(S_.r[q],70)))
    K=np.array(K); fz=np.polyfit(K[:,0],K[:,1],2); fr_=np.polyfit(K[:,0],K[:,3],2); hw=float(np.median(K[:,2])); say("strip",K[:,0].min().round(3),K[:,0].max().round(3),"half",round(hw,4)); R=[]
    for u in np.linspace(u0,u1,9):
        e=min(1,(min(u-u0,u1-u)/.02)+.45); z=float(np.polyval(fz,u)); r=float(np.polyval(fr_,u)); R.append([tuple(S_.pos(np.array(u),np.array(z+hw*e*b),np.array(r+g))) for b,g in ((-1,-.014),(-1,-.001),(-.5,.0025),(.5,.0025),(1,-.001),(1,-.014))])
    add_bm("Headlights",loft(R),True,50)
ctr=A.mean(0); nz=N.mean(0); nz/=np.linalg.norm(nz); ux=np.cross([0,0,1.],nz); ux/=np.linalg.norm(ux); uy=np.cross(nz,ux); k=len(A); say("lamp centre",ctr.round(3),"axis",nz.round(3),"size",np.ptp((A-ctr)@ux).round(3),np.ptp((A-ctr)@uy).round(3))
out_=A-ctr; out_-=np.outer(out_@nz,nz); ol=np.linalg.norm(out_,axis=1)[:,None]; on_=out_/ol
bm=BM(); rows=[A+on_*.016-N*.0200,A+on_*.003-N*.0085,A-N*.003]+[ctr+out_*s+nz*((A-ctr)@nz)[:,None]*s-nz*dp for s,dp in ((.95,.022),(.90,.052),(.66,.085))]; Rg=[[bm.verts.new(p) for p in r] for r in rows]
for a,b in zip(Rg,Rg[1:]):
    for i in range(k): j=(i+1)%k; bm.faces.new((a[i],a[j],b[j],b[i]))
bm.faces.new(Rg[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
if sum(f.normal.dot(Vector(nz))*f.calc_area() for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
add_bm("Trim",bm,True,45)
ax=Vector((.16,-1,.12)).normalized(); c0=Vector(ctr-nz*.056)+Vector((.012,0,.040))
def lampring(part,c,prof,seg,ang=40,**kw): add_bm(part,lathe(c,ax,prof,seg,**kw),True,ang)
hit=LB.ray_cast(c0,ax)[3] or .08; ph=min([h-.012 for h in [LB.ray_cast(c0+Vector((0,0,1))*(.047*math.sin(q))+Vector((1,0,0))*(.047*math.cos(q)),ax)[3] for q in np.linspace(0,6.28,16)] if h]+[hit-.018,.060]); say("projector room",round(hit,3))
lampring("Trim",c0,[(.056,-.045),(.052,ph-.026),(.046,ph-.010)],16,30)
lampring("Chrome",c0,[(.047,ph-.010),(.046,ph),(.041,ph+.003),(.0375,ph-.002),(.0365,ph-.010)],22)
lampring("Headlights",c0,[(.0370,ph-.009),(.030,ph-.001),(.016,ph+.004)],18,60,cap1=True)
bx,by,bz=basis(ax); by=by if by.z>0 else -by; bx=by.cross(bz)
for sx in (1,-1):
    for sy in (1,-1):   # four-point signature
        R=[]
        for t in np.linspace(0,1,5):
            x=sx*(.030+.048*t); y=sy*(.066-.010*t*t); P=c0+bx*x+by*y; h=LB.ray_cast(P,ax)[3]; 
            if h is None: continue
            dd=min(h-.010,.072); w=.0062*(1-.35*t); R.append([tuple(P+by*(w*a)+ax*(dd+b)) for a,b in ((-1,-.012),(-1,-.002),(0,0),(1,-.002),(1,-.012))])
        if len(R)>2: add_bm("Headlights",loft(R),True,40)
        else: say("drl blade has no room",sx,sy)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- tail: one smooth light bar, lettering, third brake light
R=3.0; names_=json.load(open(W+"/labels.json")); T_=Scan(W,"trunk",names_); DK=Scan(W,"deck",names_); U_,V_=grid(T_); m_=T_.mask("lampB"); Pm=T_.pos(U_[m_],V_[m_],T_.r[m_]); an=np.arctan2(Pm[:,0],Pm[:,1]-1.30); rr=np.hypot(Pm[:,0],Pm[:,1]-1.30)
edg=np.linspace(0,an.max()-.004,30); ce=[];rm=[];zm=[];zh=[]
for a,b in zip(edg,edg[1:]):
    q=(an>=a)&(an<b)
    if q.sum()<5: continue
    ce.append((a+b)/2); rm.append(np.percentile(rr[q],80)); zm.append((np.percentile(Pm[q,2],4)+np.percentile(Pm[q,2],96))/2); zh.append(np.ptp(np.percentile(Pm[q,2],[4,96]))/2)
ce=np.array(ce); say("light bar half height",np.round(zh[::5],4),"z",np.round(zm[::5],3)); pr_=np.polyfit(ce**2,rm,4); pz=np.polyfit(ce**2,zm,3); hh=float(np.median(zh)); R=[]
for a in np.linspace(-ce[-1],ce[-1],41):
    r=float(np.polyval(pr_,a*a)); z=float(np.polyval(pz,a*a)); e=min(1,(ce[-1]-abs(a))/.035+.35); w=hh*e; R.append([(math.sin(a)*(r+d),1.30+math.cos(a)*(r+d),z+w*b) for b,d in ((-1,-.020),(-1,-.003),(-.55,.0015),(.55,.0015),(1,-.003),(1,-.020))])
add_bm("Taillights",loft(R),False,40)
Pz=T_.pos(U_[T_.mask("lampR")],V_[T_.mask("lampR")],T_.r[T_.mask("lampR")]); Pa=np.vstack([Pm,Pz]); aa=np.arctan2(Pa[:,0],Pa[:,1]-1.30); ra=np.hypot(Pa[:,0],Pa[:,1]-1.30); Pl=[]
for a,b in zip(np.linspace(0,aa.max()-.02,19),np.linspace(0,aa.max()-.02,19)[1:]):   # dark wall behind the whole lamp band
    q=(aa>=a)&(aa<b)
    if q.sum()>4: zq=Pa[q,2]; Pl.append(((a+b)/2,np.percentile(ra[q],15)-.024,min(zq.min(),.728 if a>.45 else .742)-.016,.808 if a<.75 else zq.max()+.006))
bm=BM(); lo=[bm.verts.new((math.sin(a)*r,1.30+math.cos(a)*r,z)) for a,r,z,_ in Pl]; hi=[bm.verts.new((math.sin(a)*r,1.30+math.cos(a)*r,z)) for a,r,_,z in Pl]
lo=[bm.verts.new((-.0001,lo[0].co.y,lo[0].co.z))]+lo; hi=[bm.verts.new((-.0001,hi[0].co.y,hi[0].co.z))]+hi
for i in range(len(lo)-1):
    f=bm.faces.new((lo[i],lo[i+1],hi[i+1],hi[i])); f.normal_update()
    if f.normal.dot(f.calc_center_median()-Vector((0,1.3,.75)))<0: f.normal_flip()
add_bm("Trim",bm,True,60)
bm3=T_.mask("brake3"); P3=T_.pos(U_[bm3],V_[bm3],T_.r[bm3]); y3=np.polyfit(P3[:,0]**2,P3[:,1],2); z3=np.polyfit(P3[:,0]**2,P3[:,2],2); x3=P3[:,0].max(); say("brake light",P3.min(0).round(3),P3.max(0).round(3)); R=[]
for x in np.linspace(-x3,x3,21):
    y=float(np.polyval(y3,x*x))+.003; z=float(np.polyval(z3,x*x)); w=.0062; R.append([(x,y-.030,z-w),(x,y-.003,z-w),(x,y,z-w*.5),(x,y,z+w*.5),(x,y-.003,z+w),(x,y-.030,z+w)])
add_bm("Taillights",loft(R),False,40)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
Wl=np.vstack(PD["wing"]["loops"]); Dl=np.vstack(PD["deck"]["loops"]); W_=BVHTree.FromPolygons([tuple(p) for p in PD["wing"]["v"]],PD["wing"]["f"]); XX=np.linspace(0,.46,12); R0=[];R1=[]
for x in XX:   # dark wall between the deck and the wing
    a=Wl[np.abs(Wl[:,0]-x)<.05]; b=Dl[(np.abs(Dl[:,0]-x)<.05)&(Dl[:,2]>.84)]; a=a[a[:,1].argmax()]; b=b[b[:,2].argmax()]; R0.append(b); R1.append(a)
R0,R1=np.array(R0),np.array(R1); f_=lambda A,k:np.polyval(np.polyfit(XX**2,A[:,k],2),XX**2); bm=BM()
TP=np.clip((XX-.36)/.10,0,1)
B0=[bm.verts.new((x,y-.016,z-.012)) for x,y,z in zip(XX,f_(R0,1)*(1-TP)+f_(R1,1)*TP,f_(R0,2)*(1-TP)+(f_(R1,2)+.006)*TP)]; B1=[bm.verts.new((x,y-.020,z-.004)) for x,y,z in zip(XX,f_(R1,1),f_(R1,2))]; say("under wing",np.round([f_(R0,1)[0],f_(R0,2)[0],f_(R1,1)[0],f_(R1,2)[0]],3))
for i in range(11):
    f=bm.faces.new((B0[i],B0[i+1],B1[i+1],B1[i])); f.normal_update()
    if f.normal.y<0: f.normal_flip()
add_bm("Trim",bm,True,60)
#---------------------------------------------------------------- engine cover slats
EC=BVHTree.FromPolygons([tuple(p) for p in PD["ecover"]["v"]],PD["ecover"]["f"])
def ecz(u,v,lift=0.):
    o,dv=DK.fn(np.array(float(u)),np.array(float(v))); h=EC.ray_cast(Vector(o+dv*2),Vector(-dv)); return None if h[0] is None else tuple(h[0]+Vector(dv)*lift)
def vend(u): return float(np.interp(abs(u),[0,.25,.45],[.655,.665,.690])),float(np.interp(abs(u),[0,.25,.45],[.375,.385,.405]))
def strip(part,pts,w,h,axis):
    R=[]
    for u,v in pts:
        q=[ecz(u+(a*w if axis==0 else 0),v+(a*w if axis==1 else 0),l) for a,l in ((-1,-.001),(-.75,h),(.75,h),(1,-.001))]
        if None in q: continue
        R.append(q)
    if len(R)>1: add_bm(part,loft(R),True,30)
for i in range(11):
    u=.0215+.0435*i; v1,v0=vend(u); strip("Trim",[(u,v) for v in np.linspace(v0,v1,4)],.0062,.0095,0)
for j in range(5):
    t=.14+.18*j; strip("Screens",[(u,vend(u)[1]+(vend(u)[0]-vend(u)[1])*t) for u in np.linspace(.0,.455,7)],.0045,.0035,1)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- twin oval exhausts
ec=(.418,.329); yo=2.268
def oval(y,k,dx=0,dz=0,w=.0680,h=.0500,seg=26): return [(ec[0]+dx+w*k*math.cos(2*pi*i/seg),y,ec[1]+dz+h*k*math.sin(2*pi*i/seg)) for i in range(seg)]
def oring(part,rows,**kw): add_bm(part,loft([oval(y,k,**kw) for y,k in rows],False,False),True,40)
bm=loft([oval(y,k) for y,k in ((2.130,.97),(2.180,1.0),(yo-.004,1.0),(yo,.975),(yo,.915),(yo-.005,.885),(2.150,.860))],False,False); add_bm("Chrome",bm,True,40)
add_bm("Trim",loft([oval(2.158,.870),oval(2.156,.30)],False,True),True,40)
for dx,w in ((-.018,.031),(.030,.020)):
    kw=dict(dx=dx,w=w,h=w,seg=16); add_bm("Chrome",loft([oval(y,k,**kw) for y,k in ((2.160,1),(2.208,1),(2.210,.94),(2.206,.88),(2.165,.86))],False,False),True,40)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- plate and lettering
zp=.556; pw,ph_=.150,.074; yp=max(rear_y(x,zz) for x in(0,.07,.14) for zz in(zp-.06,zp,zp+.06))+.004
add_bm("InteriorTrim",loft([rq(0,zp,pw,ph_,y,.06) for y in(yp-.006,yp+.003)]),False,30)
add_bm("Trim",loft([rq(0,zp,pw+.006,ph_+.006,yp-.006,.06),rq(0,zp,pw+.006,ph_+.006,yp+.006,.06),rq(0,zp,pw-.001,ph_-.001,yp+.006,.06),rq(0,zp,pw-.001,ph_-.001,yp+.002,.06)],False,False),False,30)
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
GLY.update({"O":[[(.5,.07),(.22,.12),(.09,.34),(.09,.66),(.22,.88),(.5,.93),(.78,.88),(.91,.66),(.91,.34),(.78,.12),(.5,.07),(.49,.07)]],"H":[[(.1,0),(.1,1)],[(.9,0),(.9,1)],[(.14,.5),(.86,.5)]],"T":[[(.5,0),(.5,.90)],[(.02,.925),(.98,.925)]],"B":[[(.1,.075),(.1,.925),(.62,.925),(.84,.85),(.86,.65),(.66,.50),(.89,.36),(.86,.14),(.62,.075),(.1,.075)],[(.15,.50),(.62,.50)]],"2":[[(.10,.74),(.24,.90),(.50,.95),(.78,.88),(.88,.70),(.76,.48),(.10,.075),(.92,.075)]]})
text("Trim","992 T",0,zp,.0062,.0105,lambda x,z:yp+.003,.0015)
wr=np.array(Pl); wall=lambda x:1.30+math.sqrt(max(float(np.interp(math.atan2(abs(x),.86),wr[:,0],wr[:,1]))**2-x*x,0))
zl=.7600
for i,ch in enumerate("PORSHE"): text("Chrome",ch,(2.5-i)*.094,zl,.0084,.0029,lambda x,z:wall(x),.0040,.38)
text("Trim","TURBO S",0,.704,.0046,.0040,rear_y,.0022,.62,.005)
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- mirrors: teardrop painted cap, black lower shell, glass
def rr(x,y0,y1,z0,z1,r,seg=4):
    P=[]; r=min(r,(y1-y0)/2.02,(z1-z0)/2.02)
    for cy,cz,a0 in ((y1-r,z1-r,0),(y0+r,z1-r,pi/2),(y0+r,z0+r,pi),(y1-r,z0+r,1.5*pi)):
        for i in range(seg+1): a=a0+pi/2*i/seg; P.append((x,cy+r*math.cos(a),cz+r*math.sin(a)))
    return P
sec=[(x-.012,y0-.195,y1-.195,z0-.055,z1-.055,r) for x,y0,y1,z0,z1,r in [(.826,-.205,-.118,.934,1.030,.022),(.834,-.226,-.106,.924,1.045,.030),(.850,-.234,-.099,.920,1.051,.036),(.890,-.216,-.090,.920,1.047,.038),(.930,-.193,-.070,.922,1.039,.038),(.970,-.168,-.052,.926,1.029,.036),(1.000,-.142,-.042,.932,1.014,.032),(1.016,-.118,-.042,.940,.998,.024),(1.023,-.095,-.052,.952,.984,.014)]]
S1=spl(sec,12); bm=loft([rr(*s,4) for s in S1])
add_bm("Mirrors",bm,True,38)
add_bm("Trim",loft([rr(x,y0+.006,y1-.003,z0-.019+(x-.83)*.03,z0+.012,.012) for x,y0,y1,z0,z1,r in S1[1:-1]]),True,40)
H_=[h for h in spl(sec,41) if .830<=h[0]<=.992]; R=[]
for i,(x,y0,y1,z0,z1,r) in enumerate(H_[::3]+[H_[-1]]):
    t=(x-.830)/.162; k=.70+.30*max(0.,1-abs(2*t-1)**5)**.5; m=(z0+z1)/2; h=((z1-z0)/2-r*.62)*k; R.append([(x,y1-.003,m-h),(x,y1-.003,m+h),(x,y1+.0025,m+h-.003),(x,y1+.0025,m-h+.003)])
add_bm("Chrome",loft(R),True,40)
def foot():
    R=[]
    for t in (0,.35,.7,1):
        x=.800+.062*t; y=-.415+.055*t; z=.850+.040*t; w=.052-.010*t; h=.034-.012*t
        R.append([(x,y+a*w,z+b*h-.004*(abs(a)>.9)) for a,b in ((-1,-.5),(-.5,-1),(.6,-1),(1,-.3),(.9,.7),(0,1),(-.8,.7))])
    add_bm("Trim",loft(R),True,45)
foot()
say("T@",ms["Trim"].ntri(),sum(m.ntri() for m in ms.values()))
#---------------------------------------------------------------- wipers
def onglass(x,y,dz): return (outz(x,y) or .95)+dz
wl=max(PD["windshield"]["loops"],key=len); wq=wl[wl[:,1]<-.62]; wp=np.polyfit(np.r_[wq[:,0],-wq[:,0]],np.r_[wq[:,1],wq[:,1]],4); GY=lambda x:float(np.polyval(wp,x)); say("glass lower edge",[round(GY(x),3) for x in(0,.2,.4,.55)])
for x0,x1,xp in ((.55,.03,.50),(-.05,-.54,-.04)):
    R=[]
    for x in np.linspace(x0,x1,9): y=GY(x)+.014; R.append([(x,y-.006,onglass(x,y-.006,.004)),(x,y+.006,onglass(x,y+.006,.004)),(x,y+.004,onglass(x,y+.004,.013)),(x,y-.004,onglass(x,y-.004,.013))])
    add_bm("Trim",loft(R),False,40); xm=(x0+x1)/2; R=[]
    for t in np.linspace(0,1,6):
        x=xp+(xm-xp)*t; y=GY(xp)-.030+(GY(xm)+.014-GY(xp)+.030)*t; w=.010-.005*t; z0=.0155+.006*math.sin(pi*t); R.append([(x,y-w,onglass(x,y-w,z0)),(x,y+w,onglass(x,y+w,z0)),(x,y+w*.6,onglass(x,y+w*.6,z0+.008)),(x,y-w*.6,onglass(x,y-w*.6,z0+.008))])
    add_bm("Trim",loft(R),False,40)
if os.path.exists(W+"/cabin.py"): exec(open(W+"/cabin.py").read())
