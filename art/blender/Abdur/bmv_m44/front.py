# front.py (BMV M44 Gran): tall double grille (chrome frame, honeycomb with chrome pins), lower slats, side intakes with fins and bright blade, own mark, headlamp insides. Runs inside asm.py
exec(open(D+"/kitm.py").read())
tag("d_front")
BLs=sorted([np.array(l,float) for l in PD["bumper_F"]["loops"]],key=lambda l:-len(l)); BO,BH=BLs[0],BLs[1]
def run(P,a,b,pick=min):
    d=lambda q:int(np.hypot(P[:,0]-q[0],P[:,2]-q[1]).argmin()); i,j=d(a),d(b); n=len(P); f=[P[(i+k)%n] for k in range((j-i)%n+1)]; g=[P[(i-k)%n] for k in range((i-j)%n+1)]; L=lambda q:np.linalg.norm(np.diff(np.array(q),axis=0),axis=1).sum(); return np.array(pick((f,g),key=L))
# ---- big opening: V of the bumper above, bumper fingers beside, lip below
half=run(BO,(0,.222),(.383,.401)); half=np.vstack([half,run(BO,(.383,.401),(0,.619))]); half[0,0]=0; half[-1,0]=0
OP=ccw(relax(resample(full(half),150),1)); OY=ringy(OP,OP[:,1]); oi=inset(OP,.004)
YK0=lambda z:I_(z,[.22,.245,.30,.38,.46,.55,.60,.64,.69],[-2.236,-2.247,-2.256,-2.268,-2.281,-2.286,-2.284,-2.276,-2.258]); YK=lambda x,z:YK0(z)+.0215*min(1,abs(x)/.35)**1.7
frame("Trim",OP,OY,[(.0060,.030),(.0055,.0080),(.0010,.0062),(-.0030,.0080),(-.0040,.0200),(-.0044,.0900)],False,40)
YB=lambda x,z:YK(x,z)+.092+.02*max(0,abs(x)-.35)/.1
b=inset(OP,.0040).copy(); b[:,1]=[YB(p[0],p[2]) for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=YB)
for x in np.linspace(.052,.462,13):      # upright cooling flaps in the dark behind the honeycomb
    r=zspan(x-.012,oi); q=zspan(x+.012,oi)
    if r and q and min(r[1],q[1])-max(r[0],q[0])>.05: a,b_=max(r[0],q[0])+.004,min(r[1],q[1])-.004; add_bm("Trim",loft([[(x+u,YB(x,z)+d,z) for u,d in ((-.0135,-.004),(-.0135,-.012),(.0125,-.022),(.0135,-.020),(.0135,-.004))] for z in np.linspace(a,b_,7)]),True,30)
for z in (.318,.462,.606): e=xspan(z,oi)[1]-.004; add_bm("Trim",loft([[(x,YB(x,z)-.004,z-.010),(x,YB(x,z)-.030,z-.006),(x,YB(x,z)-.032,z),(x,YB(x,z)-.030,z+.006),(x,YB(x,z)-.004,z+.010)] for x in np.linspace(-e,e,21)]),False,34)
# ---- chrome frame of one kidney: ring between the measured inner and outer outline
KI=[(.100,.6675),(.062,.634),(.0335,.598),(.0195,.560),(.0165,.46),(.0195,.36),(.0235,.292),(.036,.267),(.066,.2560),(.17,.2510),(.235,.2620),(.280,.2920),(.316,.338),(.3315,.396),(.3320,.46),(.3305,.600),(.3230,.633),(.300,.6545),(.270,.6655),(.17,.6685)]
KO=np.array([(0,0,.6065),(.030,0,.627),(.060,0,.655),(.092,0,.680),(.120,0,.6855),(.17,0,.6860),(.24,0,.6835),(.28,0,.6750),(.318,0,.6590),(.340,0,.6290),(.3485,0,.600),(.3510,0,.46),(.3490,0,.400),(.3360,0,.340),(.3140,0,.300),(.2800,0,.2660),(.2350,0,.2460),(.17,0,.2370),(.03,0,.2430),(0,0,.2450)],float)
ki=ccw(relax(resample(rnd([(x,0,z) for x,z in KI],1,.012,.20),70),1)); ko=ccw(relax(resample(np.vstack([rnd(KO,2,.012,.22,False),[(0,0,z) for z in np.linspace(.260,.595,14)]]),118),1)); ko[:,0]=np.maximum(ko[:,0],0)
def hit2(p,n,P):      # distance along n to a loop
    A_=P[:,[0,2]]; B_=np.roll(A_,-1,0); d=B_-A_; w=A_-p; c=n[0]*d[:,1]-n[1]*d[:,0]; c=np.where(abs(c)<1e-12,1e-12,c); t=(w[:,0]*d[:,1]-w[:,1]*d[:,0])/c; s=(w[:,0]*n[1]-w[:,1]*n[0])/c; ok=(t>1e-4)&(s>=-.001)&(s<=1.001); return t[ok].min() if ok.any() else .02
_T=np.roll(ki,-1,0)-np.roll(ki,1,0); _N=np.stack([_T[:,2],-_T[:,0]],1); _N/=np.linalg.norm(_N,axis=1)[:,None]
for _ in range(4): _N=.25*np.roll(_N,1,0)+.5*_N+.25*np.roll(_N,-1,0); _N/=np.linalg.norm(_N,axis=1)[:,None]
_w=np.array([min(.034,hit2(p[[0,2]],n,ko)) for p,n in zip(ki,_N)])
for _ in range(3): _w=.25*np.roll(_w,1)+.5*_w+.25*np.roll(_w,-1)
R=[]
for p,n,w in zip(ki,_N,_w):
    r=[]
    for f,d in ((-.10,.046),(-.04,.010),(0,.0040),(.10,.0004),(.30,-.0012),(.62,-.0008),(.86,.0026),(1.0,.0110),(1.02,.0420)):
        o=f*w if f>=0 else f*.012; x=max(0,p[0]+n[0]*o); z=p[2]+n[1]*o; r.append((x,YK(x,z)+d,z))
    R.append(r)
bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]
for a,b_ in zip(v,v[1:]+v[:1]):
    for j in range(8): bm.faces.new([a[j],b_[j],b_[j+1],a[j+1]])
bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]); bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Chrome",bm,True,36)
# ---- honeycomb: rows of chrome pins, slim ribs between the pin ends
kc=inset(ki,.0008); ZR=[.2800,.3120,.3465,.3785,.4160,.4465,.4810,.5110,.5455,.5755,.6100,.6405]; PX=.0675; HP=.0145
row0=lambda k:.0455 if k%2 else .0795-.0675      # shift of every second row
def seg_in(a,b,P,n=24):      # part of a segment inside a loop
    T=[t for t in np.linspace(0,1,n+1) if inside((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t),P)]
    return None if len(T)<4 else ((a[0]+(b[0]-a[0])*T[0],a[1]+(b[1]-a[1])*T[0]),(a[0]+(b[0]-a[0])*T[-1],a[1]+(b[1]-a[1])*T[-1]))
def rib(a,b,w=.0026,d0=.0050,d1=.036):
    s=seg_in(a,b,kc)
    if not s: return
    a,b=np.array(s[0]),np.array(s[1]); t=(b-a)/np.linalg.norm(b-a); n=np.array([-t[1],t[0]]); a=a-t*.0006; b=b+t*.0006
    add_bm("GrilleMesh",loft([[(p[0]+n[0]*o,YK(*p)+d,p[1]+n[1]*o) for o,d in ((-w*.7,d1),(-w,d0+.0030),(-w*.35,d0),(w*.35,d0),(w,d0+.0030),(w*.7,d1))] for p in (a,b)],False,False),True,30)
np_=0
for k,z in enumerate(ZR):
    for i in range(-1,6):
        x=row0(k)+PX*i
        e=[seg_in((x-HP,z),(x+HP,z),inset(ki,.0030))]
        if e[0] and e[0][1][0]-e[0][0][0]>.010 and not (.132-.083<x+HP and x-HP<.132+.083 and .2975<z<.3915):      # none behind the sensor cover
            a,b_=e[0][0][0],e[0][1][0]; cx,hw=(a+b_)/2,(b_-a)/2; np_+=1
            add_bm("Chrome",loft([[(cx+u,YK(cx+u,z)+d,z+w_) for u,w_ in rrect(hw-i_,.0042-i_,.0012,1)] for i_,d in ((0,.0200),(0,.0036),(.0010,.0022))],False,True),True,34)
        rib((x-HP,z),(x+HP,z),.0030,.0060)
        if k+1<len(ZR):
            for s in (-1,1): rib((x+s*.0098,z),(x+s*(PX/2-.0098),ZR[k+1]))
        if k==0:
            for s in (-1,1): rib((x+s*.0098,z),(x+s*(PX/2-.0098),z-.034))
        if k==len(ZR)-1:
            for s in (-1,1): rib((x+s*.0098,z),(x+s*(PX/2-.0098),z+.030))
say("grille pins",np_)
# radar cover, low in one kidney, and a small round camera in the middle post
P=[(.052+u*.0,0,0) for u in ()]; R=[]
for i_,d in ((0,.020),(0,-.0004),(.0030,-.0028),(.0100,-.0034)): R.append([(-.1320+a*(1-.10*max(0,-b/.045)),YK(.132,.345)+d,.3445+b) for a,b in rrect(.0820-i_,.0440-i_,.016,3)])
add_bm("Trim",loft(R,False,True),False,40)
add_bm("Trim",lathe((0,YK0(.5835)-.0008,.5835),(0,-1,0),[(.0095,-.004),(.0095,.0010),(.0080,.0022),(.0056,.0022),(.0050,.0008),(0,.0016)],20),False,35)
# trim that joins both frames below, down to the lip
R=[]
for x in np.linspace(-.306,.306,29):
    r=zspan(x,oi); zt=I_(abs(x),[0,.012,.03,.06,.17,.235,.28,.306],[.2900,.2600,.2435,.2400,.2380,.2475,.2675,.2900]); zb=r[0]; y=YK(x,zt); R.append([(x,y+.030,zt),(x,y+.0085,zt),(x,(y+OY(x,zb))/2+.004,(zt+zb)/2),(x,OY(x,zb)+.0060,zb+.0006),(x,OY(x,zb)+.030,zb+.0006)])
add_bm("Trim",loft(R),False,34)
# slats beside the kidneys
KE=lambda z:I_(z,[.23,.246,.266,.300,.340,.400,.42],[.20,.2350,.2800,.3140,.3360,.3490,.350])
for z,hh in ((.3920,.0045),(.3420,.0055),(.2940,.0055),(.2520,.0050)):
    x0,x1=KE(z)+.0015,xspan(z,oi)[1]-.0010; R=[]
    for x in np.linspace(x0,x1,9): y=I_((x-x0)/(x1-x0),[0,1],[YK(x0,z)+.030,OY(x1,z)+.0150]); R.append([(x,y+.040,z+hh),(x,y+.004,z+hh*.9),(x,y,z+hh*.3),(x,y+.0015,z-hh*.6),(x,y+.012,z-hh),(x,y+.040,z-hh)])
    if x1-x0>.02: add_bm("Trim",loft(R),True,34)
# ---- own mark on the nose
_ax=Vector((0,-.74,.67)).normalized(); _c=Vector((0,0,.687)); h=SKIN.ray_cast(_c+Vector((0,-2.2,0))+_ax*.3,-_ax); say("nose",h[0]); mark_=h[0] if h[0] else Vector((0,-2.226,.687))
def roundel(c,ax,r,h=.0050):      # own mark: ring with BMV and a six-part disc (the real one has four quarters)
    c=Vector(c); ax=Vector(ax).normalized(); x,y,z=basis(ax); up=Vector((0,0,1))-z*z.z; up.normalize(); rt=up.cross(z)
    add_bm("Chrome",lathe(c,ax,[(r,-.012),(r,h*.60),(r*.975,h),(r*.935,h),(r*.920,h*.70)],48),False,34); add_bm("Trim",lathe(c,ax,[(r*.922,h*.70),(r*.62,h*.74)],48),False,40); add_bm("Chrome",lathe(c,ax,[(r*.625,h*.60),(r*.615,h*1.02),(r*.575,h*1.02),(r*.565,h*.70)],40),False,34); add_bm("Trim",lathe(c,ax,[(r*.57,h*.72),(0,h*.76)],36),False,40)
    P=lambda q,a,l:c+(rt*math.sin(a)+up*math.cos(a))*q+z*l
    for k in range(0,6,2):      # three bright sectors
        a0,a1=pi/3*k+.03,pi/3*(k+1)-.03; Q=[(r*.05,(a0+a1)/2)]+[(r*.555,a0+(a1-a0)*t) for t in np.linspace(0,1,9)]; top_=[P(q,a,h*.92) for q,a in Q]; bot=[P(q,a,h*.70) for q,a in Q]; add_bm("Chrome",loft([bot,top_],False,True),False,20)
    def surf(a,b,am): t=am+a/(r*.77); q=r*.77+b; return tuple(P(q,t,h*.74)),tuple(z)
    for ch,am in zip("BMV",(-.80,0,.80)): text3("Chrome",ch,lambda a,b,am=am:surf(a,b,am),r*.20,r*.185,0,r*.045,h*.18)
roundel(mark_-_ax*.0008,_ax,.0405)
# ---- side intakes
FP=ccw(relax(resample(BH,92),1)); FY=ringy(FP,FP[:,1]); FS=spany(FP); fi=inset(FP,.0045)
frame("Trim",FP,FY,[(.0070,.032),(.0065,.0085),(.0020,.0060),(-.0030,.0074),(-.0045,.0150),(-.0050,.0800)],True)
YD=lambda x,z:FS(*clampin((x,z),fi))+.085
b=fi.copy(); b[:,1]=[YD(p[0],p[2]) for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=YD,mirror=True)
YF_=lambda x,z:I_(x,[.53,.60,.65,.75,.79],[-2.128,-2.120,-2.100,-2.034,-2.004])+.055*(.40-z)*(z<.40)
XB=lambda z:I_(z,[.22,.30,.45,.52],[.7850,.7855,.7855,.7860])      # inner side of the bright blade
def fin(za,zb,hh,off=0.,x1=None):      # one slat: za at its inner end, zb at the blade
    zs=lambda x:za+(zb-za)*((x-.53)/.255); X=[x for x in np.linspace(.528,.784,40) if (lambda r:r and r[0]+hh<zs(x)<r[1]-hh)(zspan(x,fi))]
    if len(X)<4: return
    X=np.linspace(X[0],X[-1],15); R=[]
    for x in X: z=zs(x); y=max(YF_(x,z)+off,FS(*clampin((x,z),fi))+.010); R.append([(x,y+.062,z+hh*1.6),(x,y+.010,z+hh),(x,y+.0015,z+hh*.7),(x,y,z),(x,y+.0025,z-hh*.7),(x,y+.012,z-hh),(x,y+.062,z-hh*.2)])
    add_bm("Trim",loft(R),True,34)
fin(.4180,.4620,.0050); fin(.3860,.3940,.0055); fin(.3270,.3360,.0055); fin(.2760,.2820,.0050)
R=[]      # closed plate at the top of the intake
for x in np.linspace(.590,.784,13):
    r=zspan(x,fi); z0=.418+.044*(x-.53)/.255; 
    if r and r[1]-z0>.004: y=YF_(x,z0)+.012; R.append([(x,y+.018,z0),(x,y,z0+.002),(x,max(y-.002,FS(x,r[1]-.001)+.009),r[1]-.0010),(x,y+.018,r[1]-.0010)])
add_bm("Trim",loft(R),True,34)
R=[]      # solid plate between the two upper slats, a little further in, with a leaning edge next to the blade
for x in np.linspace(.560,.784,13):
    z0=.386+.008*(x-.53)/.255+.004; z1=.418+.044*(x-.53)/.255-.003; r=zspan(x,fi)
    if r and r[1]>z1 and z1-z0>.006: y=YF_(x,(z0+z1)/2)+.024-.013*I_(x,[.560,.735,.768,.784],[0,0,1,1]); R.append([(x,y+.016,z0-.003),(x,y,z0-.003),(x,y,z1+.003),(x,y+.016,z1+.003)])
add_bm("Trim",loft(R),True,24)
comb("GrilleMesh",inset(FP,.0080),lambda x,z:YD(x,z)-.012,.0170,.0026,.010,True,0,.294)
# bright upright blade: a hollow frame
BO_=[(.7862,.2235),(.8200,.2255),(.8380,.2300),(.8462,.2520),(.8485,.330),(.8470,.440),(.8410,.4900),(.8310,.5130),(.8120,.5135),(.7862,.5060)]
BP=ccw(relax(resample(rnd([(x,0,z) for x,z in BO_],1,.010,.16),96),0)); BY=lambda x,z:I_(z,[.22,.30,.45,.52],[-1.976,-1.993,-2.0215,-2.030])+I_(x,[.785,.800,.834,.850],[0,.004,.026,.044])
ringsweep("Chrome",[(p[0],p[2]) for p in BP],[(0,.050),(0,.0060),(-.0014,.0012),(-.0040,0),(-.0086,.0004),(-.0110,.0030),(-.0118,.0090),(-.0122,.0420)],BY,None,True,34)
q=inset(BP,.0118); q[:,1]=[BY(p[0],p[2])+.040 for p in q]; bucket("Shadow",q,[(-.002,0),(-.002,.001)],yb=lambda x,z:BY(x,z)+.040,mirror=True)
# parking sensors, tow cover line
sk=lambda x,z:front_y(x,z)
for x,z in ((.690,.560),(.410,.470)):
    y=sk(x,z)
    if y: g=Vector(((sk(x+.006,z)-sk(x-.006,z))/.012,-1,(sk(x,z+.006)-sk(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
# ---- headlamps
underlay("Shadow","lamp_F",.011,-.0016,.010)
tag("d_headlamp")
d=PD["lamp_F"]; LB=BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:d["nsurf"]]); LPA,LNA=loopof("lamp_F")
def cover(x,z): h=LB.ray_cast(Vector((x,-3,z)),Vector((0,1,0))); return h[0].y if h[0] else None
LPc=ccw(resample(LPA,96)); _lin=inset(relax(LPc,2),.008); _yl=ringy(LPc,LPc[:,1]); cov=lambda x,z:cover(x,z) or _yl(x,z); FL=lambda x,z:cov(*clampin((x,z),_lin))
YH=lambda x:I_(x,[.40,.45,.50,.56,.62,.68,.74,.80,.84,.88],[-2.095,-2.030,-1.985,-1.950,-1.925,-1.880,-1.830,-1.765,-1.715,-1.675])
bm=BM(); rows=[]
for o,k in ((.0012,0),(.0035,1),(.0070,2),(.0100,3)):
    r=inset(relax(LPc,1),o); rows.append([bm.verts.new((p[0],q[1]+.003 if k==0 else FL(p[0],p[2])+.006 if k==1 else max(FL(p[0],p[2])+.008,(FL(p[0],p[2])+YH(p[0]))/2) if k==2 else max(YH(p[0]),FL(p[0],p[2])+.010),p[2])) for p,q in zip(r,LPc)])
for r in rows:
    for v in r:
        h=LB.find_nearest(v.co); n=h[1] if h[1].y<0 else -h[1]; e=(v.co-h[0]).dot(n)
        if e>-.0030 and (v.co-h[0]).length<.03: v.co-=n*(e+.0030)
for a,b in zip(rows,rows[1:]):
    for q in range(len(a)): bm.faces.new((a[q],a[(q+1)%len(a)],b[(q+1)%len(a)],b[q]))
mc=Vector((LPc[:,0].mean(),0,LPc[:,2].mean()))
for f in bm.faces: f.normal_update(); c=f.calc_center_median(); (f.normal.dot(Vector((mc.x-c.x,-.05,mc.z-c.z)))<0) and f.normal_flip()
add_bm("Trim",bm,True,45)
fl=inset(relax(LPc,1),.0095); x0_,x1_=fl[:,0].min()+.0004,fl[:,0].max()-.0004; bm=BM(); pr=None
for x in np.linspace(x0_,x1_,34):      # back wall
    a,b=zspan(x,fl); cur=[bm.verts.new((x,max(YH(x),FL(x,z)+.010),z)) for z in np.linspace(a,b,6)]
    if pr: [bm.faces.new((pr[k],cur[k],cur[k+1],pr[k+1])) for k in range(5)]
    pr=cur
bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y>0]; add_bm("Shadow",bm,True,15)
_nl=lambda x,z:(lambda h:(h[1] if h[1].y<0 else -h[1]))(LB.find_nearest(Vector((x,FL(x,z),z))))
fit=lambda x,y,z,g=.010:(x,max(y,FL(x,z)+g),z)
def pod(cx,cy,cz,w,h,r,lens="Headlights",deep=.050,lip=True):      # lens in a bright rim on a dark barrel, looks forward and a little out
    cy=max(cy,max(FL(cx+a*w,cz+b*h) for a in (-1,0,1) for b in (-1,0,1))+.009); sl=.35
    ring=lambda i,d:[(cx+a,cy+d+sl*a,cz+b) for a,b in rrect(w-i,h-i,max(r-i,.002),3)]
    _bk=[(p[0],max(p[1]-deep+.0060,min(p[1],YH(p[0])+.0012)),p[2]) for p in ring(-.0030,deep)]; add_bm("Trim",loft([_bk,ring(-.0030,.0040),ring(-.0018,.0024)],False,False),True,34)
    add_bm("Chrome",loft([ring(-.0020,.0040),ring(-.0018,-.0006),ring(-.0004,-.0016),ring(.0012,-.0004),ring(.0016,.0060)],False,False),True,34)
    add_bm(lens,loft([ring(.0014,.0050),ring(.0030,.0022),ring(min(w,h)*.45,.0006),ring(min(w,h)*.80,.0000)],False,True),True,60)
    for u,q in ((-.42,1),(0,1),(.42,1)) if w>.02 else ():      # cells of the lens
        bx=lambda a,b,d:(cx+a,cy+d+sl*a,cz+b); a=u*w; b=h*.70; add_bm("Trim",loft([[bx(a+s*.0007,t*b,d) for s,d in ((-1,.0030),(-1,-.0006),(1,-.0006),(1,.0030))] for t in (-1,1)]),True,30)
def lstrip(P,w,part="Headlights",g=.0075):      # folded light strip, square section, sharp corners eased
    Q=rnd(np.array(P,float),2,.008,.16,False); Q=resample(Q,20,False); T=np.gradient(Q,axis=0); R=[];K=[]
    for p,t in zip(Q,T):
        n=np.array([-t[2],0,t[0]]); n/=np.linalg.norm(n); f=lambda o,d:(lambda a:(a[0],max(a[1],FL(a[0],a[2])+g)+d,a[2]))(p+n*o); R.append([f(-w,.0040),f(-w,.0008),f(-w*.7,0),f(w*.7,0),f(w,.0008),f(w,.0040)]); K.append([f(-w-.0020,.030),f(-w-.0020,.0018),f(-w+.0005,.0030),f(w-.0005,.0030),f(w+.0020,.0018),f(w+.0020,.030)])
    add_bm(part,loft(R),True,34); add_bm("Trim",loft(K),True,34)
    for i in range(2,len(Q)-1,2):      # fine dark cuts between the light cells
        p,t=Q[i],T[i]/np.linalg.norm(T[i]); n=np.array([-t[2],0,t[0]]); n/=np.linalg.norm(n); c=lambda o,e,d:(lambda a:(a[0],max(a[1],FL(a[0],a[2])+g)+d,a[2]))(p+n*o+np.array([t[0],0,t[2]])*e); add_bm("Trim",loft([[c(o,e,d) for e,d in ((-.0006,.0020),(-.0006,-.0006),(.0006,-.0006),(.0006,.0020))] for o in (-w*.98,w*.98)]),True,30)
tag("d_high"); pod(.5800,-2.008,.6710,.0290,.0125,.0100); pod(.5820,-1.979,.6375,.0310,.0100,.0050)
tag("d_low"); pod(.7400,-1.898,.6850,.0290,.0125,.0100); pod(.7440,-1.869,.6515,.0350,.0110,.0050)
tag("d_drl"); lstrip([(.510,-2.060,.6270),(.546,-2.052,.6120),(.618,-2.016,.6150),(.648,-1.985,.6420),(.6600,-1.965,.6720),(.6420,-1.975,.6880)],.0054); lstrip([(.676,-1.900,.6350),(.712,-1.888,.6190),(.788,-1.838,.6270),(.812,-1.803,.6550),(.8270,-1.772,.6950),(.8100,-1.765,.7150)],.0056)
tag("d_headlamp"); pod(.4680,-2.052,.6470,.0125,.0115,.0030,"InteriorTrim",.030)
for cx,cy,cz,w in ((.578,-2.002,.6880,.037),(.738,-1.892,.7025,.037)):      # small shelf over each pair of lenses
    R=[]
    for u in np.linspace(-1,1,9): x=cx+u*w; z=cz+.0065*(u+1)*.5; y=max(cy+.35*u*w,FL(x,z)+.0085); R.append([(x,y+.040,z-.0012),(x,y+.0006,z-.0016),(x,y,z),(x,y+.0010,z+.0014),(x,y+.040,z+.0018)])
    add_bm("InteriorTrim",loft(R),True,34)
tag("d_signal"); R=[]      # amber strip in the outer corner
_ls=inset(relax(LPc,1),.0085); _xm=max(abs(float(p[0])) for p in _ls); say("lamp lens outer x",round(_xm,4)); _sp=[(x,zspan(x,_ls)) for x in np.linspace(_xm-.0185,_xm-.003,8)]; _sp=[(x,r) for x,r in _sp if r and r[1]-r[0]>.004]
for x,r in _sp: z=r[0]+(r[1]-r[0])*.50; h_=min(.0055,(r[1]-r[0])*.32); y=FL(x,z)+.0085; R.append([(x,y+.010,z-h_),(x,y+.0008,z-h_),(x,y,z-h_*.5),(x,y,z+h_*.5),(x,y+.0008,z+h_),(x,y+.010,z+h_)])
add_bm("Amber",loft(R),True,34)
tag("d_front")
