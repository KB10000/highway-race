# cab_dash.py (Mersedez C63): deep pad with a cowl over two dials, free-standing screen, three round outlets above the sloping stack, one at each end
tag('dash')
CL0,CL1=XS-.1500,XS+.1500; de=lambda x:.010*max(0,(abs(x)-.35)/.33)**1.5
def prof(x,rec=0):
    e=de(x); f=.130*max(0,(abs(x)-.42)/.255)**1.5
    P=[(-.850+f,.912-e),(-.765+f*.55,.946-e),(-.660+f*.2,.968-e),(-.560,.975-e),(-.512,.970-e),(-.484,.956-e*.8),(-.470,.930-e*.5),(-.461,.900),(-.447,.872),(-.430,.846),(-.415,.828),(-.409,.815),(-.412,.800),(-.422,.790)]
    if rec: P[2:12]=[(-.6000,.962),(-.5980,.950),(-.5960,.936),(-.5940,.922),(-.5920,.908),(-.5900,.894),(-.5880,.880),(-.5840,.866),(-.5700,.845),(-.5000,.818)]
    return P+[(-.4235,.776),(-.4280,.760),(-.4400,.738),(-.4620,.712),(-.4860,.686),(-.5060,.668),(-.5600,.642),(-.6700,.606),(-.7350,.575),(-.7480,.545)]
DX=[(.6630,0),(.655,0),(.62,0),(.57,0),(CL1+.0004,0),(CL1,1),(.42,1),(XS,1),(.27,1),(CL0,1),(CL0-.0004,0),(.14,0),(.07,0),(0,0)]+[(-x,0) for x in (.07,.14,.21,.28,.35,.42,.49,.56,.62,.655,.6700)]
_R=[[(x if i<16 else max(-.644,min(.644,x)),y,z) for i,(y,z) in enumerate(prof(x,r))] for x,r in DX]
add_bm("Trim",loft([r[:14] for r in _R],False,False,False),False,36); skin("Interior",[r[13:] for r in _R],lambda c:Vector((0,1,-.4)),40)
for s,r in ((1,_R[0]),(-1,_R[-1])):
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in r]); f.normal_update(); f.normal.x*s<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Interior",bm,False,30)
def low(x,z,d=0.):
    P=prof(x)[13:]; y=float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P])); return (x,y+d*.95,z-d*.25)
def upf(x,z,d=0.):      # the upper face between pad and lip
    P=prof(x)[4:12]; return (x,float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P]))+d*.90,z+d*.40)
def pad(x,y,d=0.):
    P=prof(x)[:6]; return (x,y+d*.25,float(np.interp(y,[p[0] for p in P],[p[1] for p in P]))+d)
for xa,xb in ((-.660,CL0-.012),(CL1+.012,.660)):
    n=max(4,int((xb-xa)/.04))
    for o in (-.5200,-.5270): skin("InteriorTrim",[[pad(x,o+e,.0010) for e in (-.0010,.0010)] for x in np.linspace(xa,xb,n)],UPV,60)
# passenger side: slim bright line that sweeps along the face, gloss band under it
FX=lambda x:.898+.018*ip(abs(x),[(.16,0),(.40,.6),(.66,1)])
skin("InteriorTrim",[[upf(x,FX(x)+q,.0012) for q in (-.0016,.0016)] for x in np.linspace(-.170,-.525,14)],BKV,60); skin("InteriorTrim",[[upf(x,.8330+q,.0012) for q in (-.0012,.0012)] for x in np.linspace(-.170,-.655,16)],BKV,60)
skin("Ambient",[[upf(x,.8270+q,.0012) for q in (-.0008,.0008)] for x in np.linspace(-.170,-.655,16)],BKV,60)
skin("Screens",[[upf(x,z,.0010) for z in (.8370,.848,.860,.872,.884,FX(x)-.004)] for x in np.linspace(-.172,-.523,12)],BKV,60)
#---- round outlets
def vent(c,ax,r,cr_=True):
    ax=Vector(ax).normalized(); c=Vector(c); x_,y_,z_=basis(tuple(ax)); up=Vector((0,0,1)); u=up.cross(ax).normalized(); v=ax.cross(u)
    add_bm("InteriorTrim",lathe(tuple(c),tuple(ax),[(r,-.016),(r,.0060),(r*.975,.0085),(r*.925,.0085),(r*.900,.0060)],32),False,34); add_bm("Trim",lathe(tuple(c),tuple(ax),[(r*.900,.0060),(r*.870,-.0020),(r*.860,-.0110)],32),False,40); add_bm("Shadow",lathe(tuple(c),tuple(ax),[(r*.862,-.0108),(0,-.0108)],32),False,40)
    P=lambda a,b,d:tuple(c+u*a+v*b+ax*d)
    for b in (-.50,-.17,.17,.50): h=r*.862*math.sqrt(1-b*b); add_bm("Trim",loft([[P(q*h,b*r*.862+e,d) for e,d in ((-.0012,-.0100),(-.0012,-.0030),(.0012,-.0022),(.0014,-.0100))] for q in (-1,1)]),False,34)
    for a in (-.45,.45): h=r*.862*math.sqrt(1-a*a); add_bm("Interior",loft([[P(a*r*.862+e,q*h,d) for e,d in ((-.0009,-.0108),(-.0009,-.0070),(.0009,-.0070),(.0009,-.0108))] for q in (-1,1)]),False,34)
    add_bm("Trim",lathe(P(0,0,0),tuple(ax),[(.0078,-.0090),(.0078,.0030),(.0066,.0044)],14,False,True),False,35); add_bm("Chrome",lathe(P(0,0,0),tuple(ax),[(.0046,.0044),(.0040,.0052)],12,False,True),False,35)
for s in (1,-1): vent((s*.5880,-.4400,.8960),(-s*.10,1,.18),.0420)
#---- keys right of the wheel end
for k in range(3): x=.640-.036*k; skin("Interior",[[low(x+a,z,.0030) for a in (-.0155,.0155)] for z in (.7180,.7360)],BKV,60); skin("Ambient" if k==1 else "InteriorTrim",[[low(x+a,z,.0036) for a in (-.0055,.0055)] for z in (.7265,.7282)],BKV,60)
#---- cowl
AR=[(0,1.0200),(.50,1.0185),(.74,1.0110),(.88,.9950),(.955,.9790),(1,.9500)]; R=[]
for t in (-1,-.975,-.955,-.92,-.88,-.80,-.74,-.50,-.25,0,.25,.50,.74,.80,.88,.92,.955,.975,1):
    a=abs(t); x=XS+.1640*t; z=ip(a,AR); y=-.4820-.030*a**4; b=.9640; q=lambda f:b+(z-b)*f if z>b else z
    R.append([(x,-.6700,min(b,z)),(x,-.6300,q(.42)),(x,-.5850,q(.80)),(x,-.5360,q(.97)),(x,y-.012,z),(x,y-.0025,z-.0008),(x,y,z-.0040),(x,y-.0030,z-.0085),(x,y-.0300,z-.0110),(x,-.5900,min(z-.0135,.9980)),(x,-.6340,min(z-.0150,.9780)),(x,-.6700,min(z-.0170,b-.012))])
add_bm("Trim",loft(R),False,34); skin("InteriorTrim",[[(q[4][0],q[4][1]-.0030+e,q[4][2]+.0006) for e in (-.0010,.0010)] for q in R[4:-4]],UPV,60)
for s in (1,-1):
    x0=XS+s*.1460; bm=loft([[(x0+s*a,-.6000,.8420),(x0+s*a,-.4260,.8380),(x0+s*a,-.4230,.8560),(x0+s*a,-.4660,.9200),(x0+s*a,-.4960,.9640),(x0+s*a,-.6000,.9720)] for a in (-.0045,.0120)][::s]); add_bm("Trim",bm,False,30)
#---- instruments: two dials and a middle field
tag('display'); KX=XS; sf=lambda x,z,d:(x,-.5640-(z-.915)*.16+d,z+.16*d)
KO=lambda e:rcorner([(KX-.112+e,.8700+e),(KX+.112-e,.8700+e),(KX+.128-e,.9080),(KX+.114-e,.9680-e),(KX-.114+e,.9680-e),(KX-.128+e,.9080)],.010,4)
flatp("Trim",KO(-.008),sf,.0010); flatp("Screens",KO(.0030),sf,.0030); skin("InteriorTrim",[[sf(x,z,.0032) for x,z in KO(.0008)],[sf(x,z,.0032) for x,z in KO(.0020)]],BKV,60,True)
def dq(part,Q,f,d): skin(part,[[f(*Q[0],d),f(*Q[1],d)],[f(*Q[3],d),f(*Q[2],d)]],BKV,60)
ZD=.9180
for s in (1,-1):
    kx=KX+s*.0640
    for r0,r1,p in ((.0400,.0414,"InteriorTrim"),(.0250,.0257,"Ambient")): skin(p,[[sf(kx+r*math.cos(a),ZD+r*math.sin(a),.0042) for a in np.linspace(0,2*pi,33)] for r in (r0,r1)],BKV,60)
    for i in range(13):
        a=math.radians(225-270*i/12); e=(math.cos(a),math.sin(a)); w=.0010 if i%2==0 else .0006; dq("Accents" if i>10 else "InteriorTrim",[(kx-e[0]*r-e[1]*k,ZD+e[1]*r-e[0]*k) for r,k in ((.0320,-w),(.0385,-w),(.0385,w),(.0320,w))],sf,.0042)
    a=math.radians(210 if s>0 else 170); e=(math.cos(a),math.sin(a)); dq("Accents",[(kx-e[0]*r-e[1]*k,ZD+e[1]*r-e[0]*k) for r,k in ((.0060,-.0011),(.0300,-.0005),(.0300,.0005),(.0060,.0011))],sf,.0048)
for k in range(3): dq(("InteriorTrim","Ambient","InteriorTrim")[k],[(KX+.0140,.9020+.0130*k),(KX-.0140,.9020+.0130*k),(KX-.0140,.9050+.0130*k),(KX+.0140,.9050+.0130*k)],sf,.0042)
#---- centre screen
TX=0.; tf=lambda x,z,d:(x,-.4330-(z-.960)*.16+d,z+.16*d); TQ=lambda e:rcorner([(TX-.1210+e,.9170+e),(TX+.1210-e,.9170+e),(TX+.1210-e,1.0060-e),(TX-.1210+e,1.0060-e)],.007,4)
add_bm("Trim",loft([[tf(x,z,d) for x,z in TQ(e)] for e,d in ((.012,-.0180),(.002,-.0140),(0,-.0095),(0,-.0015),(.0012,0))],True,True),False,34)
flatp("Screens",TQ(.0045),tf,.0008); skin("InteriorTrim",[[tf(x,z,.0006) for x,z in TQ(.0012)],[tf(x,z,.0006) for x,z in TQ(.0022)]],BKV,60,True)
for k in range(8):
    x=TX+.076-.0507*(k%4); z=.9790-.0370*(k//4); quad(("Ambient","InteriorTrim","Accents","InteriorTrim","InteriorTrim","Ambient","InteriorTrim","Accents")[k],x+.0130,x-.0130,z-.0130,z+.0130,tf,.0018); quad("Screens",x+.0114,x-.0114,z-.0114,z+.0114,tf,.0026); quad("InteriorTrim",x+.0058,x-.0058,z-.0012,z+.0012,tf,.0034)
quad("InteriorTrim",TX+.105,TX-.105,.9985,.9994,tf,.0016); tag('dash')
add_bm("Trim",loft([[(a*w,y,z) for a,y in ((-1,-.5200),(1,-.5200),(1,-.4460),(-1,-.4460))] for w,z in ((.066,.9200),(.058,.9780))]),False,30)
#---- glove box, knee panel
def lline(P,w=.0011,part="Shadow",d=.0012):
    for a,b in zip(P,P[1:]+P[:1]):
        a,b=np.array(a),np.array(b); L=np.linalg.norm(b-a); e=(b-a)/L; n=np.array((-e[1],e[0]))*w; zz=sorted({0.,1.}|{(z-a[1])/(b[1]-a[1]) for z in (.776,.760,.738,.712,.686,.668,.642,.606) if abs(b[1]-a[1])>1e-6 and min(a[1],b[1])<z<max(a[1],b[1])}|(set(np.linspace(0,1,7)) if L>.1 else set()))
        skin(part,[[low(*(a+(b-a)*t-n),d),low(*(a+(b-a)*t+n),d)] for t in zz],lambda c:Vector((0,1,-.4)),60)
lline(rcorner([(-.1750,.7820),(-.1800,.6500),(-.6250,.6500),(-.6350,.7820)],.012,3)); lline(rcorner([(.4700,.7080),(.4660,.6500),(.6250,.6500),(.6350,.7080)],.012,3))
def lplate(part,P,ds): add_bm(part,loft([[low(x,z,d) for x,z in q] for q,d in ds],False,True),False,34)
HD=[(-.3500,.7650),(-.4600,.7650),(-.4520,.7390),(-.3580,.7390)]; lplate("Shadow",HD,[(rcorner(HD,.005,3),-.002),(rcorner(HD,.005,3),.0014)]); H2=[(-.3550,.7625),(-.4550,.7625),(-.4500,.7470),(-.3600,.7470)]; lplate("InteriorTrim",H2,[(rcorner(H2,.004,3),0),(rcorner(H2,.004,3),.0055),(rcorner(off(H2,.002),.004,3),.0072)])
