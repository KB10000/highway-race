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
def star(c,ax,r,w,h,part,ring=None,up=None):
    """Three long points like the classic star, but with three short points between them: close in spirit, not a copy."""
    x,y,z=basis(ax); c=Vector(c); bm=BM(); top=bm.verts.new(c+z*h); P=[]
    for i in range(12):
        a=pi/2+pi*i/6; q=r*.97 if i%4==0 else r*.27 if i%4==2 else r*.155
        P.append(bm.verts.new(c+(x*math.cos(a)+y*math.sin(a))*q+z*(h*.10)))
    for i in range(12):
        f=bm.faces.new((top,P[i],P[(i+1)%12])); f.normal_update()
        if f.normal.dot(z)<0: f.normal_flip()
    add_bm(part,bm,False,5)
    if ring:
        r0,r1,d=ring; RINGS.append((tuple(c),tuple(z),r0,r1,d)); add_bm(part,lathe(c,ax,[(r0,-.002),(r0,d*.7),((r0+r1)/2,d),(r1,d*.7),(r1,-.002)],28),False,50)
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
LA_=max(PD["lamp_F"]["loops"],key=len); LN_=PD["lamp_F"]["ln"][int(np.argmax([len(l) for l in PD["lamp_F"]["loops"]]))]; LC_=LA_.mean(0)
def keepout(q):   # nothing behind the headlamp seal may show inside the lamp: push it back to just outside the rim
    q=np.array(q,float); B=np.roll(LA_,-1,0)-LA_; t=np.clip(((q-LA_)*B).sum(1)/((B*B).sum(1)+1e-12),0,1); n=LN_+(np.roll(LN_,-1,0)-LN_)*t[:,None]; n/=np.linalg.norm(n,axis=1)[:,None]
    e=q-(LA_+B*t[:,None]); e-=n*(e*n).sum(1)[:,None]; D=np.linalg.norm(e,axis=1); i=int(D.argmin())
    if D[i]>.04 or abs(((q-LA_[i])*n[i]).sum())>.06: return q
    s=np.cross(B[i],n[i]); s/=np.linalg.norm(s)+1e-12; s*=np.sign(((LC_-LA_[i])*s).sum()); w=float((e[i]*s).sum())
    return q-s*(w+.0012) if w>-.0012 else q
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
            for g in (.0125,.019,.027,.036):   # sink it further wherever it would show through a neighbouring panel
                p=[a+s*.011-na*g,b+s*.011-nb*g,b-s*.011-nb*g,a-s*.011-na*g]; low=1
                for q in p:
                    h=SKIN.ray_cast(Vector(q+nm*.06),Vector(-nm),.12)[0]
                    if h is not None and float(np.dot(np.array(h)-q,nm))<.004: low=0
                if low: break
            if not low: continue
            p=[keepout(q) for q in p]
            if np.linalg.norm(p[0]-p[3])+np.linalg.norm(p[1]-p[2])<.003: continue
            vs=[bm.verts.new(x) for x in p]; f=bm.faces.new(vs); f.normal_update()
            if f.normal.dot(Vector(nm))<0: f.normal_flip()
bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=2e-5); add_bm("Trim",bm,True,40)
bm=BM()   # rubber seal round every lamp: one even dark line instead of patchy folded edges
for n in ("lamp_F","lamp_R"):
    A=max(PD[n]["loops"],key=len); N=PD[n]["ln"][int(np.argmax([len(l) for l in PD[n]["loops"]]))]; hw_,dp_=(.0050,.0030) if n=="lamp_F" else (.0036,.0085); k=len(A); T_=np.roll(A,-1,0)-np.roll(A,1,0); T_/=np.linalg.norm(T_,axis=1)[:,None]; S1=np.cross(T_,N); v0=[bm.verts.new(p) for p in A+S1*hw_-N*dp_]; v1=[bm.verts.new(p) for p in A-S1*hw_-N*dp_]
    for i in range(k):
        j=(i+1)%k; f=bm.faces.new((v0[i],v0[j],v1[j],v1[i])); f.normal_update()
        if f.normal.dot(Vector(N[i]))<0: f.normal_flip()
add_bm("Trim",bm,True,40)
#---------------------------------------------------------------- hood nose: carry the paint down to the measured lower edge
hl_=max(PD["hood"]["loops"],key=len); hn_=PD["hood"]["ln"][int(np.argmax([len(l) for l in PD["hood"]["loops"]]))]
SF=Scan(W,"front",json.load(open(W+"/labels.json"))); hm=SF.mask("hood|paint"); lo_=[]
for i in range(len(SF.u)):
    k=np.where(hm[:,i])[0]
    if len(k)>3 and SF.v[k[0]]<.80:
        q=SF.pos(SF.u[i],SF.v[k[0]]+.0025,SF.r[min(k[0]+1,hm.shape[0]-1),i])
        if .436<q[0]<.765: lo_.append(q)
F_=[]; q_=np.array(lo_); cy_,cz_=np.polyfit(q_[:,0],q_[:,1],3),np.polyfit(q_[:,0],q_[:,2],3)
for a,na in sorted(((a,na) for a,na in zip(hl_,hn_) if .430<a[0]<.765 and a[1]<-1.6),key=lambda t:t[0][0]):   # starts exactly on the hood's own edge, so no seam shows
    b=np.array([a[0],float(np.polyval(cy_,a[0])),float(np.polyval(cz_,a[0]))]); F_.append((a,b if a[2]-b[2]>.0015 else a-np.array([0,0,.0015]),na))
say("hood skirt",len(F_),[(round(a[0],3),round(a[2],3),round(b[2],3),round(a[1]-b[1],3)) for a,b,_ in F_][::3])
if len(F_)>1:
    bl=lambda a,b:(lambda m:m/np.linalg.norm(m))(a*.7+b*.3)
    F_=[(F_[0][0]+np.array([-.013,0,0]),F_[0][1]+np.array([-.013,0,-.004]),F_[0][2])]+F_
    n_=np.array([c for _,_,c in F_]); A_=np.array([a for a,_,_ in F_]); B_=np.array([b for _,b,_ in F_]); k=len(F_)
    s_=np.cross(np.gradient(A_,axis=0),B_-A_); s_*=np.where(s_[:,1]>0,-1,1)[:,None]; s_/=np.linalg.norm(s_,axis=1)[:,None]+1e-12
    C_=B_-s_*.012+np.array([0,.0,.002]); v_=np.vstack([A_,B_,C_]); f_=[];nn_=[]
    for i in range(k-1):
        if A_[i+1][0]-A_[i][0]>.05: continue
        for (p,q,r_,t_),m0,m1 in (((i,i+1,k+i+1,k+i),s_[i],s_[i+1]),((k+i,k+i+1,2*k+i+1,2*k+i),np.array([0,0,-1.]),np.array([0,0,-1.]))):
            g=np.cross(v_[q]-v_[p],v_[t_]-v_[p]); o_=[(p,n_[i] if p<k else m0),(q,n_[i+1] if p<k else m1),(r_,bl(n_[i+1],m1) if p<k else m1),(t_,bl(n_[i],m0) if p<k else m0)]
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
        f.append(t); n.append(m)
    vn=[n[0]]+[(a+b)/np.linalg.norm(a+b) for a,b in zip(n,n[1:])]+[n[-1]]; return v,[tuple(vn[q%k]) for t in f for q in t],f   # shaded smoothly along the sheet
us=list(np.linspace(0,.80,15)); rs=[(rad(u,.43,.50) or .70)-.085 for u in us]
rs=[r-.020 for r in rs]; fsheet("GrilleMesh",us,rs,.150,.455,0); us_f,rs_f=us,[r+.020 for r in rs]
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
bm=loft([rrect(*s,5) for s in spl(sec,12)]); lo=BM()
add_bm("Mirrors",bm,True,38)
add_bm("Trim",loft([rrect(x,y0+.012,y1-.004,z0-.010,z0+.030,.014) for x,y0,y1,z0,z1,r in spl(sec,12)[1:-1]]),True,40)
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
    for g in (.090,.135): pr+=[(TR_,xi+g-.004),(TR_-.006,xi+g-.003),(TR_-.006,xi+g+.003),(TR_,xi+g+.004)]
    pr+=[(TR_,XO-.032),(TR_-.010,XO-.012),(RIMR+.72*sw,XO-.003),(RIMR+.4*sw,XO-.001),(RIMR+.004,XO-.012)]
    add_bm("Wheels",lathe(c,X,pr,40),True,35)
    add_bm("Rims",lathe(c,X,[(RIMR-.002,xi+.013),(RIMR+.005,xi+.010),(RIMR+.005,xi+.018),(RIMR-.016,xi+.035),(RIMR-.022,XO-.050),(RIMR-.012,XO-.022),(RIMR+.003,XO-.0085),(RIMR+.007,XO-.0095),(RIMR+.007,XO-.015)],40),True,45)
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
    add_bm("Brakes",lathe(c,X,[(.075,hub-.083),(.163,hub-.083),(.163,hub-.058),(.075,hub-.058),(.070,hub-.045)],26,False,True),True,30)
    sg=1 if wy<0 else -1; bm=BM(); R=[]
    for i in range(7):
        a=(0 if sg>0 else pi)+sg*(-.10+.95*i/6); cu,su=math.cos(a),math.sin(a)
        R.append([(x,wy+r*cu,TR_+r*su) for r,x in ((.108,hub-.0565),(.185,hub-.0565),(.185,hub-.047),(.172,hub-.041),(.118,hub-.041))])
    add_bm("Calipers",loft(R),True,35)
#---------------------------------------------------------------- depth pass: exhaust, diffuser, lamps, grille, intakes
def sq(a,b,y,c,e=2.7,seg=28):
    P=[]
    for i in range(seg):
        t=2*pi*i/seg; cu,su=math.cos(t),math.sin(t); P.append((c[0]+a*math.copysign(abs(cu)**(2/e),cu),y,c[1]+b*math.copysign(abs(su)**(2/e),su)))
    return P
ea,eb,ee=.0570,.0325,3.8
def tip(part,rows,ang): add_bm(part,loft([sq(ea-a_,eb-a_,y,ec,ee,26) for a_,y in rows],False,False),True,ang)
tip("Chrome",((.006,2.1720),(.0004,2.2220),(0,2.3330)),50)            # outer wall
tip("Chrome",((0,2.3330),(.0012,2.3385)),50); tip("Chrome",((.0012,2.3385),(.0060,2.3385)),50)   # hard-edged lip: chamfer, then a flat face
tip("Chrome",((.0060,2.3385),(.0078,2.3170),(.0086,2.2340)),50)     # bore
add_bm("Trim",loft([sq(ea-.0088,eb-.0088,y,ec,ee,26) for y in (2.2345,2.2435)],False,True),True)
xs_=np.linspace(ec[0]-.070,ec[0]+.070,9); fy_=np.polyfit(xs_,[rear_y(x,ec[1]+.060) for x in xs_],2); say("exhaust frame y",[round(float(np.polyval(fy_,x)),3) for x in xs_[::4]])
add_bm("Trim",loft([[(x,float(np.polyval(fy_,x))+dy_,z) for x,_,z in sq(ea+g,eb+g,0,ec,ee,26)] for g,dy_ in ((.0165,-.045),(.0165,.003),(.0140,.0065),(.0016,.0065),(.0012,-.040))],False,False),True,24)   # black frame, slanted with the bumper
add_bm("Chrome",loft([[(ec[0]+x,y,z) for x,y in ((-.0022,2.2450),(-.0022,2.3020),(.0022,2.3020),(.0022,2.2450))] for z in (ec[1]-.0236,ec[1]+.0236)]),True,20)   # splits the tip into twin pipes
# diffuser: solid black panel with fins, tucked under the painted bumper
ud=list(np.linspace(0,.53,10)); DR=[]; edge=[]
for u in ud:
    i=int(round((u-SR.u[0])/SR.h)); jj=np.where(rb[:,i])[0]; z0=float(SR.v[jj.min()]); rl=float(np.median(SR.r[jj.min()+3:jj.min()+12,i])); edge.append((z0,rl))
zs_=np.polyval(np.polyfit(ud,[a for a,_ in edge],3),ud); rs_=np.polyval(np.polyfit(ud,[b for _,b in edge],3),ud)
def rp(u,z,r): return tuple(SR.pos(np.array(u),np.array(z),np.array(r)))
for u,z0,rl in zip(ud,zs_,rs_): DR.append([rp(u,z,r) for z,r in ((z0+.016,rl-.050),(z0+.010,rl-.018),(z0-.020,rl-.022),(z0-.070,rl-.055),(.200,rl-.115),(.200,rl-.150))])
add_bm("Trim",loft([[(-x,y,z) for x,y,z in r] for r in DR[:0:-1]]+DR),False,30)
for u in (.085,.215,.345,.465):
    z0=float(np.interp(u,ud,zs_)); rl=float(np.interp(u,ud,rs_)); R=[]
    for z,ri,ro in ((z0-.004,rl-.050,rl-.012),(z0-.045,rl-.060,rl-.014),(.196,rl-.140,rl-.040)): R.append([rp(u-.0035,z,ri),rp(u-.0025,z,ro),rp(u+.0025,z,ro),rp(u+.0035,z,ri)])
    add_bm("Trim",loft(R),True,30)
say("diffuser edge",[round(float(a),3) for a in zs_],[round(float(a),3) for a in rs_])
def chart_hit(T,S,u,z):
    o,d=S.fn(np.array(u),np.array(z)); h=T.ray_cast(Vector(o+d*3),Vector(-d),3)[0]; return None if h is None else float(np.dot(np.array(h)-o,d))
def strip_on(T,S,part,U,zf,hw,lift,sink=.002,ang=30,mir=True,fit=0):
    """A raised blade that follows a measured surface."""
    R=[]; U=list(U)
    if fit: c_=np.polyfit(U,[max(chart_hit(T,S,u,zf(u)+q) for q in (-hw,0,hw)) for u in U],fit)
    for u in U:
        z=zf(u); r=[chart_hit(T,S,u,z+q) for q in (-hw,hw)]
        if None in r: continue
        k=hw*.72; m=float(np.polyval(c_,u)) if fit else sum(r)/2; R.append([tuple(S.pos(np.array(u),np.array(zz),np.array(rr_))) for zz,rr_ in ((z-hw,r[0]-sink),(z-k,m+lift),(z+k,m+lift),(z+hw,r[1]-sink))])
    if len(R)>1: add_bm(part,loft(R),mir,ang)
    return len(R)
TL=BVHTree.FromPolygons([tuple(p) for p in PD["lamp_R"]["v"]],PD["lamp_R"]["f"][:PD["lamp_R"]["nsurf"]])
for off,ua,ub in ((.050,.47,.93),(.080,.45,.93),(-.047,.52,.86)):
    zf=lambda u:.782+.03*(u-.6)+off; G=[u for u in np.linspace(ua-.1,ub+.1,120) if chart_hit(TL,SR,u,zf(u)-.006) is not None and chart_hit(TL,SR,u,zf(u)+.006) is not None]
    if G: say("tail rib",off,strip_on(TL,SR,"Trim",np.linspace(min(G)+.004,max(G)-.004,9),zf,.0026,.0032,.004,30,True,4))
BT=BVHTree.FromPolygons([tuple(p) for p in PD["bumper_R"]["v"]],PD["bumper_R"]["f"][:PD["bumper_R"]["nsurf"]])
say("reflector",strip_on(BT,SR,"Trim",np.linspace(.520,.715,6),lambda u:.418,.0135,.0030,.010,30,True,2),strip_on(BT,SR,"Taillights",np.linspace(.527,.708,6),lambda u:.418,.0090,.0052,.004,30,True,2))
for s_,x0,x1,z0,z1 in ((0,-.243,.243,zp+.054,zp+.061),(1,-.243,.243,zp-.061,zp-.054),(2,.235,.243,zp-.054,zp+.054),(3,-.243,-.235,zp-.054,zp+.054)):   # black plate frame stands proud of the plate
    add_bm("Trim",loft([[(x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1)] for y in (yp-.008,yp+.0085)]),False,30)
# front: ribs behind the bars, deep blades in the intakes, splitter, light signature
def blade(part,U,zf,rf,h,d0,d1,mir_mid=True):
    R=[[tuple(S_.pos(np.array(u),np.array(zf(u)+z),np.array(rf(u)+d))) for z,d in ((-h,d0),(-h*.8,d1-.003),(0,d1),(h*.8,d1-.003),(h,d0))] for u in U]; add_bm(part,loft(R,not mir_mid,True),True,30)
def rib(part,u,z0,z1,r0,r1,w): add_bm(part,loft([[tuple(S_.pos(np.array(u+q),np.array(z),np.array(r))) for q,r in ((-w,r0),(-w*.8,r1),(w*.8,r1),(w,r0))] for z in (z0,z1)]),True,20)
for u in np.arange(.108,.50,.0285): rib("GrilleMesh",u,.512+.07*u,.688,rmid(u)-.078,rmid(u)-.034,.0016)
ri_=lambda u:float(np.interp(u,us_f,rs_f))
for z in (.253,.280,.307): blade("GrilleMesh",np.linspace(0,.455,9),lambda u:z,ri_,.0062,-.018,.026)
for u in np.arange(.035,.45,.0545): rib("GrilleMesh",u,.232,.326,ri_(u)-.018,ri_(u)+.012,.0022)
for z,u0 in ((.283,.668),(.313,.632),(.343,.606)): blade("Trim",np.linspace(u0,.728,4),lambda u:z,ri_,.0050,-.018,.030,False)
io=max(range(len(PD["bumper_F"]["loops"])),key=lambda i:len(PD["bumper_F"]["loops"][i])); OL,ON=PD["bumper_F"]["loops"][io],PD["bumper_F"]["ln"][io]; ka=int(np.argmin(np.linalg.norm(OL-[.581,-1.981,.238],axis=1))); kb=int(np.argmin(np.linalg.norm(OL-[.803,-1.898,.255],axis=1)))
nx=len(OL); p1=[(ka+i)%nx for i in range((kb-ka)%nx+1)]; p2=[(ka-i)%nx for i in range((ka-kb)%nx+1)]; pf=min((p1,p2),key=len); A_f,N_f=OL[pf],ON[pf]; cf=A_f.mean(0); bm=BM(); k=len(A_f); say("fog edge",k,A_f[:,2].max().round(3))   # the fog intake is open along the lip, so its edge is a stretch of the outer outline
di_=cf-A_f; di_-=N_f*(di_*N_f).sum(1)[:,None]; di_/=np.linalg.norm(di_,axis=1)[:,None]; t0=[bm.verts.new(p) for p in A_f-N_f*.0005+di_*.0015]; t1=[bm.verts.new(p) for p in A_f-N_f*.075+(cf-A_f)*.06]   # walls of the fog intake
for i in range(k-1):
    j=i+1; f=bm.faces.new((t0[i],t0[j],t1[j],t1[i])); f.normal_update()
    if f.normal.dot(Vector(cf)-f.calc_center_median())<0: f.normal_flip()
add_bm("Trim",bm,True,40)
lm=PANELS["lip"][2](S_); R=[]; ul=np.r_[np.linspace(0,.80,15),np.linspace(.825,.955,6)]; zl=[];rl_=[]
for u in ul:
    i=int(round((u-S_.u[0])/S_.h)); jj=np.where(lm[:,i])[0]; zl.append(float(S_.v[jj.min()]) if len(jj) else np.nan); rl_.append(float(np.median(S_.r[jj.min():jj.min()+6,i])) if len(jj) else np.nan)
say("lip edge",[round(a,3) for a in zl],[round(a,3) for a in rl_])
ok_=~np.isnan(zl); zl=np.interp(ul,ul[ok_],np.array(zl)[ok_]); rl_=np.interp(ul,ul[ok_],np.array(rl_)[ok_])
tp_=lambda u:float(np.clip((.975-u)/.12,.15,1))   # fades out into the arch
for u,z,r in zip(ul,zl,rl_): R.append([tuple(S_.pos(np.array(u),np.array(z+dz*(tp_(u) if dz<-.002 else 1)),np.array(r+(d*tp_(u) if d>0 else d)))) for dz,d in ((-.0015,-.050),(-.0015,.0015),(-.0050,.0055),(-.0095,.0040),(-.0110,-.050))])
add_bm("Trim",loft(R,False,True),True,30)
# black seal along the top of the painted lip: gives the intake one clean lower edge
us2=np.linspace(0,.490,10); rt=[]
for u in us2:
    i=int(round((u-S_.u[0])/S_.h)); jj=np.where(lm[:,i])[0]; rt.append(float(np.max(S_.r[jj.max()-8:jj.max()-1,i])))
ct=np.polyfit(us2,rt,3); say("lip top r",[round(x,3) for x in rt])
R=[[tuple(S_.pos(np.array(u),np.array(float(lipline(u))+dz),np.array(float(np.polyval(ct,u))+d))) for dz,d in ((-.001,-.050),(-.001,.0005),(.002,.0030),(.0105,.0010),(.0185,-.050))] for u in us2]
add_bm("Trim",loft(R,False,True),True,30)
I_=[i for i in range(len(A)) if ((ctr-A[i])/np.linalg.norm(ctr-A[i]))[2]<-.30 and .50<A[i][0]<.80]; I_=sorted(I_,key=lambda i:A[i][0])
I_=[i for i in I_ if A[i][0]<.735]
if len(I_)>3:
    B_=[]
    for i in I_:
        d_=ctr-A[i]; d_=d_-N[i]*(d_@N[i]); d_/=np.linalg.norm(d_); B_.append(A[i]-N[i]*.016+d_*.020)
    B_=np.array(B_); cy_,cz_=np.polyfit(B_[:,0],B_[:,1],2),np.polyfit(B_[:,0],B_[:,2],2); R=[]
    for x in np.linspace(B_[:,0].min(),B_[:,0].max(),10):
        y,z=float(np.polyval(cy_,x)),float(np.polyval(cz_,x)); R.append([(x,y+.006,z+.0035),(x,y-.001,z+.0028),(x,y-.001,z-.0028),(x,y+.006,z-.0035)])
    add_bm("Headlights",loft(R),True,40)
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
GLY=dict(M=[[(.1,0),(.1,1)],[(.14,.93),(.5,.40),(.86,.93)],[(.9,1),(.9,0)]],Z=[[(.04,.925),(.90,.925),(.10,.075),(.96,.075)]],
 R=[[(.1,0),(.1,.925),(.60,.925),(.80,.86),(.89,.72),(.80,.57),(.60,.50),(.19,.50)],[(.50,.50),(.88,0)]],
 C=[[(.90,.76),(.78,.89),(.55,.93),(.30,.88),(.13,.70),(.10,.50),(.13,.30),(.30,.12),(.55,.07),(.78,.11),(.90,.24)]])
GLY.update({"3":[[(.10,.80),(.25,.91),(.50,.93),(.75,.88),(.86,.73),(.74,.57),(.42,.52)],[(.42,.52),(.76,.47),(.90,.28),(.77,.12),(.50,.07),(.24,.09),(.08,.22)]],"7":[[(.04,.925),(.90,.925),(.60,.50),(.38,0)]]," ":[]})
def text(part,s,x0,z0,px,py,yf,lift):
    """Stroked letters read from behind the car (they run from +x to -x), with mitred corners."""
    bm=BM(); n=len(s)*6-1; ox=x0+n*px/2; w=px*.56
    for c_,ch in enumerate(s):
        for L in GLY[ch]:
            P=[np.array([(c_*6+a*5)*px,(b-.5)*7*py]) for a,b in L]; D=[(q-p)/np.linalg.norm(q-p) for p,q in zip(P,P[1:])]; row=[]
            for i,p in enumerate(P):
                a=D[max(i-1,0)]; b=D[min(i,len(D)-1)]; na,nb=np.array([-a[1],a[0]]),np.array([-b[1],b[0]]); m=na+nb; m=m/max((m*na).sum(),.55)
                row.append([bm.verts.new((ox-q[0],yf(ox-q[0],z0+q[1])+lift,z0+q[1])) for q in (p+m*w,p-m*w)])
            for u,v in zip(row,row[1:]):
                f=bm.faces.new((u[0],u[1],v[1],v[0])); f.normal_update()
                if f.normal.y<0: f.normal_flip()
    add_bm(part,bm,False,5)
text("Trim","MRZ 737",0,zp,.0092,.0098,lambda x,z:yp+.004,.003)
text("Chrome","C3",-.43,.955,.0078,.0066,rear_y,.0035)
for (cx,cz,r) in ((.750,.668,.026),):
    pts_=[LB.ray_cast(Vector((cx+math.cos(a)*r*1.05,-3,cz+math.sin(a)*r*1.05)),Vector((0,1,0)))[0] for a in np.linspace(0,2*pi,12,False)]
    if all(pts_):
        C=Vector((cx,max(p.y for p in pts_)+.005,cz)); say("turn lamp",[round(v,3) for v in C])
        add_bm("Chrome",lathe(C,(.35,-1,0),[(r,-.020),(r,-.002),(r*.92,0),(r*.80,-.004),(r*.40,-.014),(r*.22,-.006)],18,False,True),True,40)
    else: say("turn lamp: no cover there")
