# cab_dash.py (Mersedez C3): straight dash, arched hood over three deep dials, flat outlets at the ends, glove box with a barrel handle
tag('dash')
CL0,CL1=XS-.1580,XS+.1580; de=lambda x:.012*max(0,(abs(x)-.35)/.33)**1.5
def prof(x,rec=0):
    e=de(x); f=.150*max(0,(abs(x)-.42)/.255)**1.5
    P=[(-.868+f,.932-e),(-.790+f*.55,.955-e),(-.690+f*.2,.968-e),(-.600,.970-e),(-.545,.963-e),(-.514,.948-e*.8),(-.490,.922-e*.5),(-.470,.895),(-.449,.868),(-.431,.840),(-.420,.814),(-.417,.804),(-.424,.798),(-.426,.790)]
    if rec: P[2:12]=[(-.6300,.966),(-.6280,.955),(-.6260,.940),(-.6240,.926),(-.6220,.912),(-.6200,.898),(-.6180,.884),(-.6100,.866),(-.5900,.845),(-.4900,.822)]
    P=[(y,under_(WST,min(abs(x),.70),y,z,.020)) for y,z in P[:6]]+P[6:]
    return P+[(-.4230,.776),(-.4270,.756),(-.4370,.734),(-.4550,.704),(-.4760,.678),(-.4960,.658),(-.5400,.624),(-.6200,.590),(-.7200,.566),(-.7350,.536)]
DX=[(.6630,0),(.655,0),(.62,0),(.57,0),(CL1+.0004,0),(CL1,1),(.46,1),(XS,1),(.29,1),(CL0,1),(CL0-.0004,0),(.14,0),(.07,0),(0,0)]+[(-x,0) for x in (.07,.14,.21,.28,.35,.42,.49,.56,.62,.655,.6700)]
_R=[[(x if i<16 else max(-.660,min(.660,x)),y,z) for i,(y,z) in enumerate(prof(x,r))] for x,r in DX]
add_bm("Trim",loft([r[:14] for r in _R],False,False,False),False,36); skin("Interior",[r[13:] for r in _R],lambda c:Vector((0,1,-.4)),40)
for s,r in ((1,_R[0]),(-1,_R[-1])):
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in r]); f.normal_update(); f.normal.x*s<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Interior",bm,False,30)
def low(x,z,d=0.):
    P=prof(x)[13:]; y=float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P])); return (x,y+d*.95,z-d*.25)
def upf(x,z,d=0.):      # the upper face between pad and lip
    P=prof(x)[4:12]; return (x,float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P]))+d*.90,z+d*.40)
def pad(x,y,d=0.):
    P=prof(x)[:6]; return (x,y+d*.25,float(np.interp(y,[p[0] for p in P],[p[1] for p in P]))+d)
for xa,xb in ((-.655,-.150),(CL1+.012,.655)):      # stitched line along the pad
    n=max(4,int((xb-xa)/.04)); skin("InteriorTrim",[[pad(x,-.5480+e,.0012) for e in (-.0010,.0010)] for x in np.linspace(xa,xb,n)],UPV,60)
# bright strip along the lip on the passenger side and outside the wheel
for xa,xb,n in ((-.655,-.150,14),(CL1+.010,.655,5)): add_bm("InteriorTrim",loft([[upf(x,z,d) for z,d in ((.8270,-.001),(.8285,.0030),(.8375,.0034),(.8390,-.001))] for x in np.linspace(xa,xb,n)]),False,34); skin("Ambient",[[upf(x,.8245+q,.0012) for q in (-.0008,.0008)] for x in np.linspace(xa,xb,n)],BKV,60)
#---- flat outlets at the ends
for s in (1,-1):
    x0,x1=.5520,.6480; P=[(s*x0,.8480),(s*x1,.8480),(s*x1,.8900),(s*(x0+.006),.8900)]; Q=rcorner(P,.006,4); I=rcorner(off(P,.0030),.005,4); add_bm("InteriorTrim",loft([[upf(x,z,d) for x,z in o] for o,d in ((Q,-.002),(Q,.0060),(I,.0064),(I,.0010))],False,False),False,34); quad("Shadow",s*(x0+.0045),s*(x1-.0025),.8505,.8875,upf,.0010,BKV,2)
    for k in range(5): z=.8545+.0070*k; add_bm("Trim",loft([[upf(x,z+a,d) for a,d in ((-.0010,.0012),(-.0013,.0042),(.0009,.0048),(.0010,.0012))] for x in (s*(x0+.0052),s*(x1-.0030))]),False,30)
    add_bm("Interior",loft([[upf(s*.600+a,z,d) for a,d in ((-.0050,.0044),(-.0040,.0068),(.0040,.0068),(.0050,.0044))] for z in (.8640,.8730)]),False,30)
#---- light switch and starter slot beside the column
def rosette(x,z,r,p): c=low(x,z,.0010); n_=(0,1,.12); add_bm("Chrome",lathe(c,n_,[(r,-.004),(r,.0032),(r*.92,.0046)],26),False,38); add_bm(p,lathe(c,n_,[(r*.92,.0046),(r*.80,.0050),(r*.76,.0120),(r*.70,.0132),(0,.0135)],26,False,True),False,38)
rosette(.6000,.7550,.0230,"Trim"); skin("InteriorTrim",[[low(.6000+a,.7550+b,.0150) for a in (-.0010,.0010)] for b in (.0050,.0150)],BKV,60)
c=low(.2050,.7450,.0010); add_bm("Chrome",lathe(c,(0,1,.12),[(.0200,-.004),(.0200,.0034),(.0180,.0046),(.0120,.0030)],24),False,38); add_bm("Shadow",lathe(c,(0,1,.12),[(.0120,.0030),(0,.0026)],24),False,38)
#---- arched hood
AR=[(0,1.0300),(.40,1.0270),(.66,1.0150),(.84,.9960),(.945,.9720),(1,.9400)]; R=[]
for t in (-1,-.985,-.965,-.93,-.88,-.80,-.70,-.50,-.25,0,.25,.50,.70,.80,.88,.93,.965,.985,1):
    a=abs(t); x=XS+.1720*t; z=ip(a,AR); y=-.4520-.034*a**4; b=.9560; q=lambda f:b+(z-b)*f if z>b else z; C_=lambda y,z:(x,y,under_(WST,abs(x),y,z,.016))
    R.append([C_(-.7000,min(b,z)),C_(-.6500,q(.40)),C_(-.5950,q(.78)),C_(-.5350,q(.95)),(x,y-.012,z),(x,y-.0025,z-.0008),(x,y,z-.0040),(x,y-.0030,z-.0090),(x,y-.0300,z-.0120),C_(-.5900,min(z-.0150,1.0050)),C_(-.6340,min(z-.0170,.9780)),C_(-.7000,min(z-.0190,b-.012))])
add_bm("Trim",loft(R),False,34); skin("InteriorTrim",[[(q[4][0],q[4][1]-.0030+e,q[4][2]+.0006) for e in (-.0010,.0010)] for q in R[4:-4]],UPV,60)
for s in (1,-1):
    x0=XS+s*.1540; bm=loft([[(x0+s*a,-.6200,.8420),(x0+s*a,-.4320,.8380),(x0+s*a,-.4290,.8560),(x0+s*a,-.4620,.9080),(x0+s*a,-.4860,.9480),(x0+s*a,-.6200,.9640)] for a in (-.0045,.0120)][::s]); add_bm("Trim",bm,False,30)
#---- instruments: two dials and a middle field
tag('display'); KX=XS; sf=lambda x,z,d:(x,-.6020-(z-.915)*.16+d,z+.16*d)
KO=rcorner([(KX-.1440,.8600),(KX+.1440,.8600),(KX+.1480,.9460),(KX+.1080,.9690),(KX+.0600,.9860),(KX-.0600,.9860),(KX-.1080,.9690),(KX-.1480,.9460)],.010,3)
flatp("Trim",KO,sf,.0010)
def dq(part,Q,f,d): skin(part,[[f(*Q[0],d),f(*Q[1],d)],[f(*Q[3],d),f(*Q[2],d)]],BKV,60)
def dial(kx,kz,r,l,a_,n=12,red=2):      # deep tube with a bright rim, face, marks and needle
    f=lambda q,a,d:sf(kx+q*math.cos(a),kz+q*math.sin(a),d); W=np.linspace(0,2*pi,33); ring_=lambda q,d:[f(q,a,d) for a in W[:-1]]
    add_bm("Trim",loft([ring_(r+.0040,.0015),ring_(r+.0040,l-.0015),ring_(r+.0025,l),ring_(r,l-.0015),ring_(r-.0030,.0030)],False,False),False,38); skin("Chrome",[ring_(r+.0036,l+.0002),ring_(r+.0028,l+.0010),ring_(r+.0008,l-.0002)],BKV,50,True)
    add_bm("Screens",loft([ring_(r-.0025,.0028),ring_(r*.5,.0030)],False,True),False,40); skin("InteriorTrim",[[f(q,a,.0040) for a in W] for q in (r*.60,r*.615)],BKV,60)
    for i in range(n+1):
        a=math.radians(225-270*i/n); e=(math.cos(a),math.sin(a)); w=.0009 if i%2==0 else .0005; dq("Accents" if i>n-red else "InteriorTrim",[(kx-e[0]*q-e[1]*k,kz+e[1]*q-e[0]*k) for q,k in ((r*.72,-w),(r*.88,-w),(r*.88,w),(r*.72,w))],sf,.0040)
    a=math.radians(a_); e=(math.cos(a),math.sin(a)); dq("Accents",[(kx-e[0]*q-e[1]*k,kz+e[1]*q-e[0]*k) for q,k in ((r*.12,-.0010),(r*.82,-.0005),(r*.82,.0005),(r*.12,.0010))],sf,.0052); add_bm("Trim",lathe(sf(kx,kz,.0040),(0,1,.16),[(r*.14,0),(r*.13,.0022),(0,.0026)],14,False,True),False,40)
dial(KX,.9260,.0480,.0420,210,16,2); dial(KX+.0960,.9240,.0370,.0340,150,8,1); dial(KX-.0960,.9240,.0370,.0340,200,12,2)
quad("Screens",KX-.0170,KX+.0170,.8965,.9080,sf,.0046); [quad("Ambient" if k else "InteriorTrim",KX-.0110,KX+.0110,.8990+.0045*k,.9000+.0045*k,sf,.0052) for k in range(2)]; tag('dash')
#---- glove box, knee panel
def lline(P,w=.0011,part="Shadow",d=.0012):
    for a,b in zip(P,P[1:]+P[:1]):
        a,b=np.array(a),np.array(b); L=np.linalg.norm(b-a); e=(b-a)/L; n=np.array((-e[1],e[0]))*w; zz=sorted({0.,1.}|{(z-a[1])/(b[1]-a[1]) for z in (.776,.760,.738,.712,.686,.668,.642,.606) if abs(b[1]-a[1])>1e-6 and min(a[1],b[1])<z<max(a[1],b[1])}|(set(np.linspace(0,1,7)) if L>.1 else set()))
        skin(part,[[low(*(a+(b-a)*t-n),d),low(*(a+(b-a)*t+n),d)] for t in zz],lambda c:Vector((0,1,-.4)),60)
lline(rcorner([(-.1650,.7860),(-.1700,.6500),(-.6250,.6500),(-.6400,.7860)],.012,3)); lline(rcorner([(.4900,.7180),(.4860,.6550),(.6400,.6550),(.6450,.7180)],.012,3))
def lplate(part,P,ds): add_bm(part,loft([[low(x,z,d) for x,z in q] for q,d in ds],False,True),False,34)
HD=[(-.2400,.7560),(-.3550,.7560),(-.3550,.7240),(-.2400,.7240)]; lplate("Shadow",HD,[(rcorner(HD,.012,4),-.002),(rcorner(HD,.012,4),.0014)]); H2=[(-.2780,.7530),(-.3520,.7530),(-.3520,.7270),(-.2780,.7270)]; lplate("InteriorTrim",H2,[(rcorner(H2,.009,4),0),(rcorner(H2,.009,4),.0055),(rcorner(off(H2,.002),.008,4),.0072)])
c=low(-.2590,.7400,.0014); add_bm("Chrome",lathe(c,(0,1,.12),[(.0090,-.001),(.0090,.0030),(.0076,.0040),(0,.0042)],18,False,True),False,38)
