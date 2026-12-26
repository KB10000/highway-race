# cab_dash.py (Suprema): low wide dash, angular driver cowl, free-standing centre screen, one slim outlet line
exec(open(D+"/cab_util.py").read())
tag('dash')
CL0,CL1=.2145,.5095; de=lambda x:.010*max(0,(abs(x)-.35)/.33)**1.5
def prof(x,rec=0):
    e=de(x); f=.150*max(0,(abs(x)-.42)/.265)**1.5
    P=[(-.548+f*1.0,.878-e),(-.460+f*.45,.892-e),(-.400+f*.2,.892-e),(-.345,.880-e),(-.283,.860-e),(-.236,.841-e*.8),(-.208,.829-e*.6),(-.199,.8215),(-.197,.814),(-.203,.8065),(-.226,.8030),(-.2325,.790),(-.2325,.7600),(-.2240,.7525)]
    if rec: P[1:13]=[(-.4560,.888),(-.4540,.880),(-.4520,.868),(-.4500,.856),(-.4480,.844),(-.4460,.832),(-.4440,.820),(-.4420,.808),(-.4390,.796),(-.4300,.786),(-.3300,.7700),(-.2420,.7600)]
    return P+[(-.186,.7480),(-.1725,.7390),(-.1680,.7200),(-.1690,.7020),(-.1760,.6820),(-.1950,.6610),(-.2230,.6360),(-.2650,.5980),(-.3260,.5420),(-.3700,.5240),(-.4400,.5180),(-.6400,.5180)]
DX=[(.6850,0),(.670,0),(.64,0),(.58,0),(CL1+.0004,0),(CL1,1),(.43,1),(XS,1),(.29,1),(CL0,1),(CL0-.0004,0),(.14,0),(.07,0),(0,0)]+[(-x,0) for x in (.07,.14,.21,.28,.35,.42,.49,.56,.62,.650,.670,.6850)]
_R=[[(x,y,z) for y,z in prof(x,r)] for x,r in DX]
add_bm("Trim",loft([r[:14] for r in _R],False,False,False),False,36); add_bm("Interior",loft([r[13:] for r in _R],False,False,False),False,40)
for s,r in ((1,_R[0]),(-1,_R[-1])):      # closed ends
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in r]); f.normal_update(); f.normal.x*s<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Interior",bm,False,30)
def low(x,z,d=0.):
    P=prof(x)[14:]; y=float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P])); return (x,y+d*.95,z-d*.25)
def pad(x,y,d=0.):
    P=prof(x)[:8]; return (x,y+d*.25,float(np.interp(y,[p[0] for p in P],[p[1] for p in P]))+d)
# red double stitch along the pad edge, bright strip under the lip that runs round into the doors
for o in (.018,.0255): skin("Accents",[[pad(x,-.236-o+e,.0010) for e in (-.0011,.0011)] for x in np.linspace(-.680,CL0-.012,20)],UPV,60); skin("Accents",[[pad(x,-.236-o+e,.0010) for e in (-.0011,.0011)] for x in np.linspace(CL1+.012,.680,6)],UPV,60)
def strip(x0,x1,n):
    R=[]
    for x in np.linspace(x0,x1,n): R.append([(x,-.2010,.7545),(x,-.1850,.7500),(x,-.1815,.7525),(x,-.1840,.7575),(x,-.2020,.7605)])
    add_bm("InteriorTrim",loft(R),False,30)
strip(-.6840,CL0-.004,14); strip(CL1+.004,.6840,4)
#---- outlet line: dark slot, two rows of slats, upright vanes, sliders
wall=lambda x,z,d:(x,-.2325+d,z)
def outlet(x0,x1,knob):
    n=max(2,int(abs(x1-x0)/.09)); X=np.linspace(x0,x1,n); skin("Shadow",[[wall(x,z,.0014) for x in X] for z in (.7630,.8000)],BKV,60)
    for z in (.7690,.7765,.7860,.7930): add_bm("Trim",loft([[wall(x,z,.0010),wall(x,z+.0010,.0170),wall(x,z+.0030,.0176),wall(x,z+.0026,.0010)] for x in (x0,x1)]),False,34)
    add_bm("InteriorTrim",loft([[wall(x,.7808,.0010),wall(x,.7808,.0210),wall(x,.7834,.0210),wall(x,.7834,.0010)] for x in (x0,x1)]),False,30)
    for x in np.linspace(x0,x1,max(3,int(abs(x1-x0)/.017)))[1:-1]:
        if min(abs(x-k) for k in knob)>.022: add_bm("Interior",loft([[wall(x+a,z,d) for a,d in ((-.0009,.001),(.0009,.001),(.0009,.0125),(-.0009,.0125))] for z in (.7635,.7995)]),False,30)
    for x in (x0,x1): add_bm("Trim",loft([[wall(x+a,z,d) for a,d in ((-.0020,.001),(.0020,.001),(.0020,.0250),(-.0020,.0250))] for z in (.7605,.8020)]),False,30)
    for x in knob: add_bm("Trim",loft([[wall(x+a*k,.7821+b*k,d) for a,b in rcorner([(-.0150,-.0070),(.0150,-.0070),(.0150,.0070),(-.0150,.0070)],.0040,3)] for k,d in ((1,.004),(1,.0250),(.90,.0275))]),False,32); skin("Chrome",[[wall(x+a,.7814+b,.0282) for a in (-.0080,.0080)] for b in (0,.0014)],BKV,60)
outlet(-.6700,-.4300,(-.5500,)); outlet(-.1330,-.0060,(-.0700,)); outlet(.0060,.1330,(.0700,)); outlet(.5300,.6700,(.6000,))
skin("InteriorTrim",[[wall(x,z,.0014) for x in np.linspace(-.4200,-.1430,5)] for z in (.7630,.8000)],BKV,60); skin("Trim",[[wall(x,z,.0040) for x in np.linspace(-.4180,-.1450,5)] for z in (.7650,.7980)],BKV,60)
#---- light keys right of the cowl
for k in range(3): x=.660-.040*k; skin("Interior",[[low(x+a,z,.0030) for a in (-.0170,.0170)] for z in (.7060,.7290)],BKV,60); skin("Ambient" if k==1 else "InteriorTrim",[[low(x+a,z,.0036) for a in (-.0060,.0060)] for z in (.7170,.7188)],BKV,60)
#---- driver cowl: flat top, sloping shoulders
AR=[(0,.9330),(.50,.9315),(.74,.9240),(.88,.9040),(.955,.8830),(1,.8500)]; R=[]
for t in (-1,-.975,-.955,-.92,-.88,-.80,-.74,-.50,-.25,0,.25,.50,.74,.80,.88,.92,.955,.975,1):
    a=abs(t); x=XS+.1660*t; z=ip(a,AR); y=-.3060-.030*a**4; b=.876; q=lambda f:b+(z-b)*f if z>b else z
    R.append([(x,-.4900,min(b,z)),(x,-.4500,q(.42)),(x,-.4050,q(.80)),(x,-.3560,q(.97)),(x,y-.012,z),(x,y-.0025,z-.0008),(x,y,z-.0040),(x,y-.0030,z-.0085),(x,y-.0300,z-.0110),(x,-.4200,min(z-.0135,.9100)),(x,-.4540,min(z-.0150,.8900)),(x,-.4900,min(z-.0170,b-.012))])
add_bm("Trim",loft(R),False,34); skin("Accents",[[(q[4][0],q[4][1]-.0030+e,q[4][2]+.0006) for e in (-.0010,.0010)] for q in R[4:-4]],UPV,60)
for s in (1,-1):    # cheeks from the cowl down beside the instruments
    x0=XS+s*.1475; bm=loft([[(x0+s*a,-.4540,.7600),(x0+s*a,-.2450,.7560),(x0+s*a,-.2420,.7750),(x0+s*a,-.2900,.8380),(x0+s*a,-.3220,.8780),(x0+s*a,-.4540,.8860)] for a in (-.0045,.0120)][::s]); add_bm("Trim",bm,False,30)
#---- instruments: round centre dial between two angular fields
tag('display'); KX=XS; sf=lambda x,z,d:(x,-.4360-(z-.84)*.16+d,z+.16*d)
KO=lambda e:rcorner([(KX-.108+e,.7960+e),(KX+.108-e,.7960+e),(KX+.128-e,.8260),(KX+.112-e,.8860-e),(KX-.112+e,.8860-e),(KX-.128+e,.8260)],.010,4)
flatp("Trim",KO(-.008),sf,.0010); flatp("Screens",KO(.0030),sf,.0030); skin("InteriorTrim",[[sf(x,z,.0032) for x,z in KO(.0008)],[sf(x,z,.0032) for x,z in KO(.0020)]],BKV,60,True)
def dq(part,Q,f,d): skin(part,[[f(*Q[0],d),f(*Q[1],d)],[f(*Q[3],d),f(*Q[2],d)]],BKV,60)
ZD=.8415
for r0,r1,p,d in ((.0425,.0440,"InteriorTrim",.0042),(.0290,.0298,"Ambient",.0042)): skin(p,[[sf(KX+r*math.cos(a),ZD+r*math.sin(a),d) for a in np.linspace(0,2*pi,33)] for r in (r0,r1)],BKV,60)
for i in range(17):
    a=math.radians(225-270*i/16); e=(math.cos(a),math.sin(a)); w=.0011 if i%2==0 else .0006; dq("Accents" if i>12 else "InteriorTrim",[(KX-e[0]*r-e[1]*k,ZD+e[1]*r-e[0]*k) for r,k in ((.0345,-w),(.0410,-w),(.0410,w),(.0345,w))],sf,.0042)
for s in (1,-1):
    for k in range(7): z=.8180+.0072*k; w=.010+.0022*k; dq("Accents" if k>4 else "InteriorTrim",[(KX+s*(.098-.0008*k),z),(KX+s*(.098-.0008*k-w),z),(KX+s*(.098-.0008*k-w),z+.0042),(KX+s*(.098-.0008*k),z+.0042)],sf,.0042)
#---- centre screen on its own foot
TX=.0100; tf=lambda x,z,d:(x,-.1880-(z-.816)*.22+d,z+.22*d); TQ=lambda e:rcorner([(TX-.1180+e,.8330+e*.6),(TX-.1080+e,.8180+e),(TX+.1080-e,.8180+e),(TX+.1180-e,.8330+e*.6),(TX+.1180-e,.9430-e),(TX-.1180+e,.9430-e)],.006,4)
add_bm("Trim",loft([[tf(x,z,d) for x,z in TQ(e)] for e,d in ((.012,-.0200),(.002,-.0160),(0,-.0110),(0,-.0015),(.0012,0))],True,True),False,34)
flatp("Screens",TQ(.0045),tf,.0008); skin("InteriorTrim",[[tf(x,z,.0006) for x,z in TQ(.0012)],[tf(x,z,.0006) for x,z in TQ(.0022)]],BKV,60,True)
for k in range(8):
    x=TX+.076-.0507*(k%4); z=.9090-.046*(k//4); quad(("Ambient","InteriorTrim","Accents","InteriorTrim","InteriorTrim","Ambient","InteriorTrim","Accents")[k],x+.0150,x-.0150,z-.0150,z+.0150,tf,.0018); quad("Screens",x+.0132,x-.0132,z-.0132,z+.0132,tf,.0026); quad("InteriorTrim",x+.0065,x-.0065,z-.0014,z+.0014,tf,.0034)
quad("InteriorTrim",TX+.100,TX-.100,.9330,.9340,tf,.0016); tag('dash')
add_bm("Trim",loft([[(TX+a*w,y,z) for a,y in ((-1,-.2850),(1,-.2850),(1,-.2140),(-1,-.2140))] for w,z in ((.070,.8300),(.062,.8800))]),False,30)
#---- climate block
cf=lambda x,z,d:(x,-.1640+(.720-z)*(-.16)+d,z); CB_=[(.1360,.7420),(-.1360,.7420),(-.1240,.6240),(.1240,.6240)]; q0=rcorner(CB_,.006,3)
add_bm("Trim",loft([[cf(x,z,-.110) for x,z in q0],[cf(x,z,-.0020) for x,z in q0],[cf(x,z,0) for x,z in rcorner(off(CB_,.0022),.006,3)]],False,True),False,34)
quad("Screens",.0560,-.0560,.6990,.7290,cf,.0010); quad("Ambient",.0460,.0300,.7110,.7145,cf,.0016); quad("Accents",-.0300,-.0460,.7110,.7145,cf,.0016); [quad("InteriorTrim",x+.005,x-.005,.7110,.7140,cf,.0016) for x in (.014,0,-.014)]
_cn=Vector((0,1,-.16)).normalized()
for x in (-.0900,.0900):     # temperature dials with a knurled rim
    c=Vector(cf(x,.7130,0)); add_bm("InteriorTrim",lathe(tuple(c),tuple(_cn),[(.0205,-.001),(.0205,.0025),(.0185,.0035)],28,False,False),False,35); add_bm("Interior",lathe(tuple(c),tuple(_cn),[(.0180,.0020),(.0172,.0165),(.0150,.0182)],20,False,False),False,18); add_bm("Screens",lathe(tuple(c),tuple(_cn),[(.0150,.0182),(.0140,.0172),(0,.0172)],20,False,False),False,30); quad("Accents" if x<0 else "Ambient",x+.0060,x-.0060,.7122,.7140,cf,.0180)
for k in range(8):
    x=.0980-.0280*k; add_bm("Interior",loft([[cf(x+a,.6740+b,d) for a,b in ((-w,-h),(w,-h),(w,h),(-w,h))] for w,h,d in ((.0127,.0110,-.001),(.0127,.0110,.0032),(.0115,.0098,.0045))]),False,28); quad("Accents" if k==3 else "InteriorTrim",x+.0042,x-.0042,.6732,.6748,cf,.0052)
skin("Chrome",[[cf(x,z,.0012) for x in np.linspace(.1200,-.1200,5)] for z in (.6490,.6508)],BKV,60)
#---- glove box, knee panel
def lline(P,w=.0011,part="Shadow",d=.0012):
    for a,b in zip(P,P[1:]+P[:1]):
        a,b=np.array(a),np.array(b); L=np.linalg.norm(b-a); e=(b-a)/L; n=np.array((-e[1],e[0]))*w; zz=sorted({0.,1.}|{(z-a[1])/(b[1]-a[1]) for z in (.739,.720,.702,.682,.661,.636,.598) if abs(b[1]-a[1])>1e-6 and min(a[1],b[1])<z<max(a[1],b[1])}|(set(np.linspace(0,1,7)) if L>.1 else set()))
        skin(part,[[low(*(a+(b-a)*t-n),d),low(*(a+(b-a)*t+n),d)] for t in zz],lambda c:Vector((0,1,-.4)),60)
lline(rcorner([(-.1700,.7280),(-.1760,.5700),(-.6300,.5700),(-.6420,.7280)],.012,3)); lline(rcorner([(.4600,.6900),(.4560,.5760),(.6300,.5760),(.6420,.6900)],.012,3))
def lplate(part,P,ds): add_bm(part,loft([[low(x,z,d) for x,z in q] for q,d in ds],False,True),False,34)
HD=[(-.3560,.7100),(-.4640,.7100),(-.4560,.6840),(-.3640,.6840)]; lplate("Shadow",HD,[(rcorner(HD,.005,3),-.002),(rcorner(HD,.005,3),.0014)]); H2=[(-.3610,.7075),(-.4590,.7075),(-.4540,.6920),(-.3660,.6920)]; lplate("InteriorTrim",H2,[(rcorner(H2,.004,3),0),(rcorner(H2,.004,3),.0055),(rcorner(off(H2,.002),.004,3),.0072)])
