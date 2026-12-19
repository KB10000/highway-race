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
def star(c,ax,r,w,h,part,ring=None,up=None):
    """Our own badge: a sharp M whose centre point plunges to the rim, plus an optional ring. (Name kept for the callers.)"""
    x,y,z=basis(ax); c=Vector(c); bm=BM()
    O=[(-.80,-.46),(-.46,-.46),(-.46,.10),(0,-.84),(.46,.10),(.46,-.46),(.80,-.46),(.66,.64),(.40,.64),(0,-.22),(-.40,.64),(-.66,.64)]
    top=[bm.verts.new(c+(x*a+y*b)*r+z*h) for a,b in O]; bot=[bm.verts.new(c+(x*a+y*b)*r) for a,b in O]
    for f in ((0,1,2,10,11),(2,3,9,10),(3,4,8,9),(4,5,6,7,8)):
        q=bm.faces.new([top[i] for i in f]); q.normal_update()
        if q.normal.dot(z)<0: q.normal_flip()
    for i in range(12):
        j=(i+1)%12; q=bm.faces.new((bot[i],bot[j],top[j],top[i])); q.normal_update(); e=Vector(top[j].co)-Vector(top[i].co)
        if q.normal.dot(e.cross(z))<0: q.normal_flip()
    add_bm(part,bm,False,5)
    if ring:
        r0,r1,d=ring; add_bm(part,lathe(c,ax,[(r0,-.002),(r0,d*.7),((r0+r1)/2,d),(r1,d*.7),(r1,-.002)],28),False,50)
def tess(d): return d
V=[];F=[]
for n in ("fender","door_F","door_R","quarter","hood","roof","trunk","bumper_F","lip","bumper_R","windshield","rearglass","glass_F","glass_R","lamp_F","lamp_R","lamp_B"):
    d=PD[n]; b=len(V); V+=d["v"]; F+=[tuple(i+b for i in t) for t in d["f"]]
SKIN=BVHTree.FromPolygons(V,F)
def outx(y,z):   # outside skin from the side
    h=SKIN.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0]; return h.x if h else None
def outz(x,y):
    h=SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0]; return h.z if h else None
TR_,RIMR,TW=.3175,.2286,.225; XO=.862; WY=(-1.38,1.38)
#---------------------------------------------------------------- dark backing behind every shut line
bm=BM()
for n in ("fender","door_F","door_R","quarter","hood","roof","trunk","bumper_F","bumper_R","lamp_F","lamp_R","lamp_B"):
    d=PD[n]
    for A,N in zip(d["loops"],d["ln"]):
        k=len(A)
        for i in range(k):
            a,b=A[i],A[(i+1)%k]; na,nb=N[i],N[(i+1)%k]
            if a[0]<1e-5 and b[0]<1e-5: continue
            e=b-a; L_=np.linalg.norm(e)
            if L_<1e-5: continue
            m=(a+b)/2; nm=na+nb; nm/=np.linalg.norm(nm); s=np.cross(e/L_,nm)
            if n=="hood" and .43<m[0]<.56 and m[1]<-1.93: continue   # the painted nose covers this stretch
            ok=0
            for sg in (1,-1):
                q=m+s*sg*.010; loc=SKIN.ray_cast(Vector(q+nm*.03),Vector(-nm),.06)[0]; ok+=loc is not None
            if ok<2: continue
            g=.0125; p=[a+s*.011-na*g,b+s*.011-nb*g,b-s*.011-nb*g,a-s*.011-na*g]
            vs=[bm.verts.new(x) for x in p]; f=bm.faces.new(vs); f.normal_update()
            if f.normal.dot(Vector(nm))<0: f.normal_flip()
bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=2e-5); add_bm("Trim",bm,True,40)
#---------------------------------------------------------------- hood nose: carry the paint down to the measured lower edge
hl_=max(PD["hood"]["loops"],key=len); hn_=PD["hood"]["ln"][int(np.argmax([len(l) for l in PD["hood"]["loops"]]))]
SF=Scan(W,"front",json.load(open(W+"/labels.json"))); hm=SF.mask("hood|paint"); lo_=[]
for i in range(len(SF.u)):
    k=np.where(hm[:,i])[0]
    if len(k)>3 and SF.v[k[0]]<.80:
        q=SF.pos(SF.u[i],SF.v[k[0]]+.0025,SF.r[min(k[0]+1,hm.shape[0]-1),i])
        if .436<q[0]<.80: lo_.append(q)
lo_=np.array(lo_)[::6]; F_=[]
for q in lo_:
    best=None
    for a,b,na in zip(hl_,np.roll(hl_,-1,0),hn_):
        if (a[0]-q[0])*(b[0]-q[0])<=0 and abs(a[0]-b[0])>1e-6 and a[1]<-1.6 and b[1]<-1.6:
            p=a+(b-a)*(q[0]-a[0])/(b[0]-a[0])
            if best is None or p[2]<best[0][2]: best=(p,na)
    if best is not None and best[0][2]-q[2]>.0015: F_.append((best[0]+np.array([0,0,.0015]),q,best[1]))
say("hood skirt",len(F_),[(round(a[0],3),round(a[2],3),round(b[2],3),round(a[1]-b[1],3)) for a,b,_ in F_][::3])
if len(F_)>1:
    n_=np.array([c for _,_,c in F_]); A_=np.array([a for a,_,_ in F_]); B_=np.array([b for _,b,_ in F_]); k=len(F_)
    s_=np.cross(np.gradient(A_,axis=0),B_-A_); s_*=np.where(s_[:,1]>0,-1,1)[:,None]; s_/=np.linalg.norm(s_,axis=1)[:,None]+1e-12
    C_=B_-s_*.012+np.array([0,.0,.002]); v_=np.vstack([A_,B_,C_]); f_=[];nn_=[]
    for i in range(k-1):
        if A_[i+1][0]-A_[i][0]>.05: continue
        for (p,q,r_,t_),m0,m1 in (((i,i+1,k+i+1,k+i),s_[i],s_[i+1]),((k+i,k+i+1,2*k+i+1,2*k+i),np.array([0,0,-1.]),np.array([0,0,-1.]))):
            g=np.cross(v_[q]-v_[p],v_[t_]-v_[p]); o_=[(p,m0),(q,m1),(r_,m1),(t_,m0)]
            if (g*m0).sum()<0: o_=o_[::-1]
            f_.append(tuple(x for x,_ in o_)); nn_+=[tuple(m) for _,m in o_]
    ms["Body"].add(v_,nn_,f_,True)
#---------------------------------------------------------------- wheel wells and floor
for wy in WY:
    ri=.372; seg=28; A0,A1=-.32,pi+.32; bm=BM()
    arc=[(wy+ri*math.cos(A0+(A1-A0)*i/seg),TR_+ri*math.sin(A0+(A1-A0)*i/seg)) for i in range(seg+1)]
    def lim(y,z):
        x=outx(y,max(z,.24)+.02); return min((x or .86)-.016,.868)
    o=[bm.verts.new((lim(y,z),y,max(z,.2))) for y,z in arc]; i_=[bm.verts.new((.585,y,max(z,.2))) for y,z in arc]
    for a in range(seg): bm.faces.new((o[a],o[a+1],i_[a+1],i_[a]))
    bm.faces.new(i_)
    c=Vector((.72,wy,TR_))
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(c-f.calc_center_median())<0: f.normal_flip()
    add_bm("Trim",bm,True,40)
for y0,y1,x in ((-1.97,-1.76,.60),(-1.76,-1.00,.585),(-1.00,1.00,.80),(1.00,1.76,.585)):
    add_bm("Trim",loft([[(-x,y0,z),(x,y0,z),(x,y1,z),(-x,y1,z)] for z in (.185,.205)]))
#---------------------------------------------------------------- grille star, backing, intakes
c=(0,-2.140,.642); ax=(0,-1,.06)
add_bm("Trim",lathe(c,ax,[(.074,-.03),(.074,.004)],28,False,True),False,30)
star(Vector(c)+Vector((0,-.0045,0)),ax,.071,.0105,.011,"Chrome",(.0715,.0845,.020))
S_=Scan(W,"front",json.load(open(W+"/labels.json"))); bump=S_.mask("bumper_F_amg|paint")
def rad(u,z0,z1):
    i=int(round((u-S_.u[0])/S_.h)); a=int((z0-S_.v[0])/S_.h); b=int((z1-S_.v[0])/S_.h); q=S_.r[a:b,i][bump[a:b,i]]; return float(np.median(q)) if len(q) else None
def fsheet(part,us,rs,z0,z1,bars=0,d=.006):
    R=[S_.pos(np.array(us),np.full(len(us),z),np.array(rs)) for z in (z0,z1)]
    ms[part].add(*sheet(R))
    for k in range(bars):
        z=z0+(z1-z0)*(k+.5)/bars; q=[S_.pos(np.array(us),np.full(len(us),zz),np.array(rs)+dr) for zz,dr in ((z-.0035,.001),(z-.0035,.012),(z+.0035,.012),(z+.0035,.001))]
        rings=[[q[j][i] for j in range(4)] for i in range(len(us))]; bm=loft(rings,False,True); add_bm(part,bm,True,20)
def sheet(R):
    k=len(R[0]); v=[tuple(p) for r in R for p in r]; f=[];n=[]
    for i in range(k-1):
        a,b,c_,d=R[0][i],R[0][i+1],R[1][i+1],R[1][i]; m=np.cross(b-a,d-a); m/=np.linalg.norm(m)+1e-9; o=(a+c_)/2-np.array([0,-1.35,(a[2]+c_[2])/2]); t=(i,i+1,k+i+1,k+i)
        if (m*o).sum()<0: m=-m; t=t[::-1]
        f.append(t); n+=[tuple(m)]*4
    return v,n,f
us=list(np.linspace(0,.80,15)); rs=[(rad(u,.43,.50) or .70)-.085 for u in us]
fsheet("GrilleMesh",us,rs,.150,.455,0); u2=list(np.linspace(0,.46,10)); fsheet("GrilleMesh",u2,[r+.002 for r in np.interp(u2,us,rs)],.16,.40,8)
open(W+"/bars.py").read() and exec(open(W+"/bars.py").read())
# fog lamp in the middle of the outer intake
hole=min(PD["bumper_F"]["loops"],key=lambda l:np.ptp(l[:,2])); fc=hole.mean(0)
say("fog intake",fc.round(3).tolist(),"size",np.ptp(hole,axis=0).round(3).tolist())
FA=(.35,-1,0); FC=(.712,-1.925,.3075)
add_bm("Trim",lathe(FC,FA,[(.046,-.05),(.046,0),(.038,-.002)],22),True,40)
add_bm("Chrome",lathe(FC,FA,[(.038,-.002),(.034,.002),(.030,-.010),(.026,-.020)],22),True,40)
add_bm("Headlights",lathe(FC,FA,[(.026,-.020),(.018,-.013),(.006,-.010)],16,False,True),True,60)
#---------------------------------------------------------------- headlamps: bowl, projectors
d=PD["lamp_F"]; hl=Mesh();hl.v=ms["Headlights"].v[len(PD["lamp_F"]["v"]):];b_=len(PD["lamp_F"]["v"]);hl.n=ms["Headlights"].n[len(PD["lamp_F"]["n"]):];hl.f=[tuple(i-b_ for i in t) for t in ms["Headlights"].f[len(PD["lamp_F"]["f"]):]];ms["Headlights"]=hl; DEP=.095
v=np.array(d["v"]); nf=d["n"]; LB=BVHTree.FromPolygons([tuple(p) for p in v],d["f"])
A,N=d["loops"][0],d["ln"][0]; nsurf=d["nsurf"]; fs=d["f"][:nsurf]; o=0; acc=np.zeros_like(v)
for t in fs:
    for i in t: acc[i]+=nf[o]; o+=1
acc/=np.linalg.norm(acc,axis=1)[:,None]+1e-9
used=sorted({i for t in fs for i in t}); mp={i:k for k,i in enumerate(used)}
bv=v[used]-acc[used]*DEP; bf=[tuple(mp[i] for i in t) for t in fs]; bn=[tuple(acc[i]) for t in fs for i in t]
ms["Trim"].add(bv,bn,bf,True)
ctr=A.mean(0); bm=BM(); k=len(A)
t0=[bm.verts.new(p) for p in A-N*.001]; t1=[bm.verts.new(p) for p in A-N*DEP]
for i in range(k):
    j=(i+1)%k; f=bm.faces.new((t0[i],t0[j],t1[j],t1[i])); f.normal_update()
    if f.normal.dot(Vector(ctr)-f.calc_center_median())<0: f.normal_flip()
add_bm("Chrome",bm,True,50)
for (cx,cz,r) in ((.531,.614,.050),(.655,.640,.058)):
    h=LB.ray_cast(Vector((cx,-3,cz)),Vector((0,1,0)))[0]; ax=Vector((.10,-1,0)).normalized()
    # sit the bezel just behind the cover, checked all round its rim
    fy=max((LB.ray_cast(Vector((cx+math.cos(a)*r*1.04,-3,cz+math.sin(a)*r*1.04)),Vector((0,1,0)))[0] or h).y for a in np.linspace(0,2*pi,12,False))+.006
    C=Vector((cx,fy,cz)); say("projector",(cx,round(fy,3),cz))
    add_bm("Chrome",lathe(C,ax,[(r,-.075),(r,-.004),(r*.95,0),(r*.84,-.002),(r*.76,-.016),(r*.62,-.018)],24),True,40)
    add_bm("Headlights",lathe(C,ax,[(r*.62,-.018),(r*.55,-.010),(r*.36,-.003),(r*.11,.001)],20,False,True),True,60)
# side marker / indicator at the outer corner
#---------------------------------------------------------------- tail: star, plate, exhausts
def rear_y(x,z):
    h=SKIN.ray_cast(Vector((x,4,z)),Vector((0,-1,0)))[0]; return h.y if h else 2.3
z=.985; y=rear_y(0,z); ax=(0,1,(rear_y(0,z-.02)-rear_y(0,z+.02))/.04)
star(Vector((0,y+.003,z)),ax,.030,.0045,.004,"Chrome",(.030,.0355,.008))
zp=.790; yp=max(rear_y(x,zz) for x in (-.2,0,.2) for zz in (zp-.045,zp,zp+.045))+.003
add_bm("InteriorTrim",loft([[(-.235,yy,zp-.054),(.235,yy,zp-.054),(.235,yy,zp+.054),(-.235,yy,zp+.054)] for yy in (yp-.008,yp+.004)]))
add_bm("Trim",loft([[(-.215,yy,zp-.030),(.215,yy,zp-.030),(.215,yy,zp+.030),(-.215,yy,zp+.030)] for yy in (yp+.003,yp+.005)])) if False else None
def oval(a,b,y,c,seg=20): return [(c[0]+a*math.cos(2*pi*i/seg),y,c[1]+b*math.sin(2*pi*i/seg)) for i in range(seg)]
ec=(.569,.317); 
add_bm("Chrome",loft([oval(.052,.029,2.12,ec),oval(.058,.034,2.17,ec),oval(.059,.035,2.318,ec),oval(.056,.032,2.321,ec),oval(.053,.029,2.315,ec),oval(.052,.028,2.22,ec)],True,False),True,40)
add_bm("Trim",loft([oval(.0525,.0285,2.215,ec),oval(.052,.028,2.222,ec)]),True)
# rear valance backing
SR=Scan(W,"rear",json.load(open(W+"/labels.json"))); rb=SR.mask("bumper_RAMG|paint"); us=list(np.linspace(0,.74,13)); rr=[]
for u in us:
    i=int(round(u/SR.h)); a=int((.46-SR.v[0])/SR.h); b=int((.56-SR.v[0])/SR.h); rr.append(float(np.median(SR.r[a:b,i]))-.10)
zb=[]
for u in us:
    i=int(round(u/SR.h)); zb.append(float(SR.v[np.where(rb[:,i])[0].min()])+.02)
R=[SR.pos(np.array(us),np.array(zz),np.array(rr)) for zz in (zb,[.50]*len(us))]; v_,n_,f_=sheet(R)
f2=[];n2=[]
for t in f_:
    p=[Vector(v_[i]) for i in t]; m=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
    if m.y<0: t=t[::-1]; m=-m
    f2.append(t); n2+=[tuple(m)]*4
ms["Trim"].add(v_,n2,f2,True)
#---------------------------------------------------------------- mirrors
def rrect(x,y0,y1,z0,z1,r,seg=4):
    P=[]
    for cy,cz,a0 in ((y1-r,z1-r,0),(y0+r,z1-r,pi/2),(y0+r,z0+r,pi),(y1-r,z0+r,1.5*pi)):
        for i in range(seg+1): a=a0+pi/2*i/seg; P.append((x,cy+r*math.cos(a),cz+r*math.sin(a)))
    return P
sec=[(.812,-.470,-.385,.952,1.066,.030),(.830,-.505,-.376,.944,1.082,.036),(.875,-.540,-.368,.938,1.096,.046),(.930,-.552,-.365,.938,1.100,.050),(.985,-.535,-.362,.945,1.092,.048),(1.015,-.500,-.362,.958,1.076,.040),(1.030,-.455,-.370,.980,1.052,.028)]
bm=loft([rrect(*s,6) for s in spl(sec,15)]); lo=BM()
add_bm("Mirrors",bm,True,38)
add_bm("Trim",loft([rrect(x,y0+.012,y1-.004,z0-.010,z0+.030,.014) for x,y0,y1,z0,z1,r in spl(sec,15)[2:-2]]),True,40)
H_=spl(sec,41); H_=[h for h in H_ if .842<=h[0]<=1.012]; R=[]
for i,(x,y0,y1,z0,z1,r) in enumerate(H_[::3]+[H_[-1]]):
    t=(x-.842)/.170; k=.72+.28*max(0.,1-abs(2*t-1)**5)**.5; m=(z0+z1)/2; h=((z1-z0)/2-r*.72)*k; R.append([(x,y1-.003,m-h),(x,y1-.003,m+h),(x,y1+.003,m+h-.003),(x,y1+.003,m-h+.003)])   # glass stays inside the flat back of the housing
add_bm("Chrome",loft(R),True,40)
# black corner plate that the mirror stands on, following the measured window frame
q_=np.vstack([l for n in ("frames","glass_F") for l in PD[n]["loops"]]); q_=q_[(q_[:,1]<-.30)&(q_[:,2]>.90)]
fx=np.linalg.lstsq(np.c_[np.ones(len(q_)),q_[:,1],q_[:,2],q_[:,2]**2],q_[:,0],rcond=None)[0]; sx=lambda y,z: float(fx@[1,y,z,z*z])
E_=[]
for a,b in (((-.424,1.108),(-.476,.914)),((-.476,.914),(-.716,.903)),((-.716,.903),(-.424,1.108))): E_+=[(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t) for t in np.linspace(0,1,6)[:-1]]
add_bm("Trim",loft([[(sx(y,z)+o,y+(-.53-y)*k,z+(.98-z)*k) for y,z in E_] for o,k in ((-.010,0),(.004,0),(.0065,.03))]),True,40)
ax_=outx(-.47,.955) or .80
add_bm("Trim",loft([[(x,-.50+q*.5,zz-h),(x,-.43+q,zz-h),(x,-.43+q,zz+h),(x,-.50+q*.5,zz+h)] for x,zz,h,q in ((ax_-.012,.930,.016,.0),(.80,.938,.015,0),(.850,.950,.013,0))]),True,30)
#---------------------------------------------------------------- door handles
for y0,y1,z0,z1 in ((.050,.262,.866,.872),(.986,1.198,.923,.929)):
    R=[];C_=[]
    for t in np.linspace(0,1,9):
        y=y0+(y1-y0)*t; z=z0+(z1-z0)*t; x=outx(y,z); lift=.003+.018*math.sin(pi*min(1,max(0,t)))**.55 if 0<t<1 else .001
        h=.0125 if 0<t<1 else .009; th=.010
        R.append([(x+lift+th*a,y,z+h*b) for a,b in ((-.9,-.8),(.3,-1),(1,-.45),(1,.45),(.3,1),(-.9,.8))])
    add_bm("Body",loft(R),True,45)
    yc,zc=(y0+y1)/2,(z0+z1)/2; v_=[(outx(yc,zc)+.0012,yc,zc)]; n_=[Vector((1,0,0))]
    for rr,tl in ((.55,.45),(1.,.75)):
        for i in range(20):
            a=2*pi*i/20; y=yc+.062*rr*math.cos(a); z=zc+.021*rr*math.sin(a); v_.append((outx(y,z)+.0012,y,z)); n_.append(Vector((1,-tl*math.cos(a)*.6,-tl*math.sin(a))).normalized())
    f_=[(0,1+i,1+(i+1)%20) for i in range(20)]+[(1+i,21+i,21+(i+1)%20,1+(i+1)%20) for i in range(20)]   # painted scoop: shaded hollow behind the grip
    g_=[]
    for t in f_:
        a,b,c_=[Vector(v_[i]) for i in t[:3]]; g_.append(t if (b-a).cross(c_-a).x>0 else t[::-1])
    ms["Body"].add(v_,[tuple(n_[i]) for t in g_ for i in t],g_,True)
#---------------------------------------------------------------- chrome belt strip under the side glass
fl=max(PD["frames"]["loops"],key=lambda l:np.ptp(l[:,1])); 
def belt(y):
    z=[]
    for a,b in zip(fl,np.roll(fl,-1,0)):
        if (a[1]-y)*(b[1]-y)<=0 and abs(a[1]-b[1])>1e-6: z.append(a[2]+(b[2]-a[2])*(y-a[1])/(b[1]-a[1]))
    return min(z) if z else None
ys=[y for y in np.linspace(fl[:,1].min()+.02,fl[:,1].max()-.02,26)]; R=[]
for y in ys:
    z=belt(y); x=outx(y,z-.004)
    if x is None: continue
    R.append([(x-.002,y,z-.009),(x+.0035,y,z-.0075),(x+.0045,y,z-.003),(x+.0035,y,z+.0015),(x-.003,y,z+.003)])
add_bm("Chrome",loft(R),True,50)
#---------------------------------------------------------------- wheels: 18 inch, five twin spokes
def xr(p,s=1): return p
for wy in WY:
    c=(0,wy,TR_); X=(1,0,0); xi=XO-TW
    sw=TR_-RIMR; pr=[(RIMR+.004,xi+.012),(RIMR+.4*sw,xi+.001),(RIMR+.72*sw,xi+.003),(TR_-.010,xi+.012),(TR_,xi+.032)]
    for g in (.075,.1125,.150): pr+=[(TR_,xi+g-.004),(TR_-.006,xi+g-.003),(TR_-.006,xi+g+.003),(TR_,xi+g+.004)]
    pr+=[(TR_,XO-.032),(TR_-.010,XO-.012),(RIMR+.72*sw,XO-.003),(RIMR+.4*sw,XO-.001),(RIMR+.004,XO-.012)]
    add_bm("Wheels",lathe(c,X,pr,48),True,35)
    add_bm("Rims",lathe(c,X,[(RIMR-.002,xi+.013),(RIMR+.005,xi+.010),(RIMR+.005,xi+.018),(RIMR-.016,xi+.035),(RIMR-.022,XO-.050),(RIMR-.012,XO-.022),(RIMR+.003,XO-.0085),(RIMR+.007,XO-.0095),(RIMR+.007,XO-.015)],48),True,45)
    # inner side of the barrel is seen through the spokes: single surface facing the axle
    hub=XO-.040; lipx=XO-.020
    for i in range(5):
        a=pi/2+2*pi*i/5; er=Vector((0,math.cos(a),math.sin(a))); et=Vector((0,-math.sin(a),math.cos(a))); ex=Vector((1,0,0))
        for s in (1,-1):
            R=[]
            for t in np.linspace(0,1,6):
                r=.050+(RIMR-.013-.050)*t; off=s*(.0200+.0270*t**1.15); w=.0150-.0020*t; x=hub+(lipx-hub)*(t**1.4)+.004*math.sin(pi*t); dp=.030-.008*t
                q=Vector((0,wy,TR_))+er*r+et*off
                R.append([q+et*(w)*a1+ex*(x+dx) for a1,dx in ((-.8,-dp),(-1,-.006),(-.62,0),(.62,0),(1,-.006),(.8,-dp))])
            add_bm("Rims",loft(R),True,30)
        # lug bolts between the spoke pairs
        b=a+pi/5; q=Vector((hub-.005,wy+.054*math.cos(b),TR_+.054*math.sin(b)))
        add_bm("Trim",lathe(q,X,[(.0075,-.004),(.0075,.005)],6,False,True),True,20)
    add_bm("Rims",lathe(c,X,[(.072,hub-.040),(.072,hub-.010),(.066,hub-.005),(.036,hub-.003),(.034,hub+.004),(.030,hub+.006)],25,False,True),True,35)
    star((hub+.0062,wy,TR_),X,.026,.004,.003,"Chrome"); 
    v0=len(ms["Chrome"].v)
    star((-hub-.0062,wy,TR_),(-1,0,0),.026,.004,.003,"Chrome")
    add_bm("Brakes",lathe(c,X,[(.075,hub-.083),(.163,hub-.083),(.163,hub-.058),(.075,hub-.058),(.070,hub-.045)],36,False,True),True,30)
    sg=1 if wy<0 else -1; bm=BM(); R=[]
    for i in range(7):
        a=(0 if sg>0 else pi)+sg*(-.10+.95*i/6); cu,su=math.cos(a),math.sin(a)
        R.append([(x,wy+r*cu,TR_+r*su) for r,x in ((.108,hub-.0565),(.185,hub-.0565),(.185,hub-.047),(.172,hub-.041),(.118,hub-.041))])
    add_bm("Calipers",loft(R),True,35)
exec(open(W+"/cabin.py").read())
add_bm("Trim",loft([[(-.60,1.76,z),(.60,1.76,z),(.50,2.16,z+.115),(-.50,2.16,z+.115)] for z in (.215,.235)]))
# chrome bar above the plate: one clean blade fitted to the measured strip
d=PD["strip"]; q=np.array(d["loops"][0]); ms["Chrome"]=ms["Chrome"]; hx=q[:,0].max()-.004; q=q[q[:,0]>.05]
zc=np.polyfit(q[:,0],q[:,2],1); yc_=np.polyfit(q[:,0],q[:,1],2); R=[]
for x in np.linspace(-hx,hx,17):
    a=abs(x); z=float(np.polyval(zc,a)); y=max(float(np.polyval(yc_,a)),rear_y(a,z))+.001; h=.0085 if a<hx-.001 else .006
    R.append([(x,y-.010,z-h),(x,y+.004,z-h),(x,y+.007,z-.4*h),(x,y+.007,z+.4*h),(x,y+.004,z+h),(x,y-.010,z+h)])
add_bm("Chrome",loft(R),False,30)
#---------------------------------------------------------------- wipers, fin, plate text, boot badge, turn lamps
GY=lambda x:float(np.interp(abs(x),[0,.125,.245,.365,.485,.605,.725],[-.905,-.900,-.890,-.873,-.850,-.818,-.780]))   # measured lower edge of the windshield
def onglass(x,y,dz): return outz(x,y)+dz
for x0,x1,xp in ((.62,.07,.60),(-.03,-.56,-.01)):
    R=[]
    for t in np.linspace(0,1,9):
        x=x0+(x1-x0)*t; y=GY(x)+.050; R.append([(x,y-.006,onglass(x,y-.006,.0035)),(x,y+.006,onglass(x,y+.006,.0035)),(x,y+.004,onglass(x,y+.004,.013)),(x,y-.004,onglass(x,y-.004,.013))])
    add_bm("Trim",loft(R),False,40)
    xm=(x0+x1)/2; R=[]
    for t in np.linspace(0,1,6):
        x=xp+(xm-xp)*t; y=GY(xp)+.016+(GY(xm)+.050-GY(xp)-.016)*t; w=.010-.005*t; z0=.0155+.006*math.sin(pi*t)
        R.append([(x,y-w,onglass(x,y-w,z0)),(x,y+w,onglass(x,y+w,z0)),(x,y+w*.6,onglass(x,y+w*.6,z0+.008)),(x,y-w*.6,onglass(x,y-w*.6,z0+.008))])
    add_bm("Trim",loft(R),False,40)
R=[]
for y,h,w in ((1.000,.004,.004),(1.035,.020,.014),(1.075,.042,.019),(1.110,.056,.017),(1.130,.052,.011),(1.140,.030,.006)):
    zb_=(outz(.001,y) or 1.4)-.003; R.append([(-w,y,zb_),(w,y,zb_),(w*.45,y,zb_+h*.33),(0,y,zb_+h*.47),(-w*.45,y,zb_+h*.33)])
add_bm("Body",loft(R),False,50)
FONT=dict(M="10001 11011 10101 10101 10001 10001 10001",R="11110 10001 10001 11110 10100 10010 10001",Z="11111 00001 00010 00100 01000 10000 11111",C="01111 10000 10000 10000 10000 10000 01111",H="10001 10001 10001 11111 10001 10001 10001",Y="10001 10001 01010 00100 00100 00100 00100")
FONT.update({"3":"11110 00001 00001 01110 00001 00001 11110","7":"11111 00001 00010 00100 00100 00100 00100"," ":"00000 "*7})
def text(part,s,x0,z0,px,py,yf,lift):
    """Flat block letters read from behind the car (they run from +x to -x). Runs of pixels never overlap."""
    bm=BM(); n=len(s)*6-1; ox=x0+n*px/2
    for c_,ch in enumerate(s):
        rows=FONT[ch].split() if ch!=" " else ["00000"]*7; used=set()
        for r in range(7):
            i=0
            while i<5:
                if rows[r][i]=="1" and (r,i) not in used:
                    j=i
                    while j+1<5 and rows[r][j+1]=="1" and (r,j+1) not in used: j+=1
                    r2=r
                    if i==j:      # single pixels grow into tall strokes
                        while r2+1<7 and rows[r2+1][i]=="1" and (i==0 or rows[r2+1][i-1]=="0") and (i==4 or rows[r2+1][i+1]=="0"): r2+=1
                    used|={(a,b) for a in range(r,r2+1) for b in range(i,j+1)}
                    xa,xb=ox-(c_*6+i)*px,ox-(c_*6+j+1)*px; za,zb=z0+(3.5-r)*py,z0+(3.5-r2-1)*py
                    f=bm.faces.new([bm.verts.new((x,yf(x,z)+lift,z)) for x,z in ((xa,za),(xb,za),(xb,zb),(xa,zb))]); f.normal_update()
                    if f.normal.y<0: f.normal_flip()
                    i=j+1
                else: i+=1
    add_bm(part,bm,False,5)
text("Trim","MRZ 737",0,zp,.0092,.0098,lambda x,z:yp+.004,.003)
text("Chrome","C3",-.43,.955,.0078,.0066,rear_y,.0035)
for (cx,cz,r) in ((.750,.668,.026),):
    pts_=[LB.ray_cast(Vector((cx+math.cos(a)*r*1.05,-3,cz+math.sin(a)*r*1.05)),Vector((0,1,0)))[0] for a in np.linspace(0,2*pi,12,False)]
    if all(pts_):
        C=Vector((cx,max(p.y for p in pts_)+.005,cz)); say("turn lamp",[round(v,3) for v in C])
        add_bm("Chrome",lathe(C,(.35,-1,0),[(r,-.020),(r,-.002),(r*.92,0),(r*.80,-.004),(r*.40,-.014),(r*.22,-.006)],18,False,True),True,40)
    else: say("turn lamp: no cover there")
