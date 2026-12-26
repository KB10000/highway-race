# cabin.py : S5 Sportback cabin, own parts placed from measured slices (crays.py). Driver sits on +x, nose is -y.
exec(open(D+"/cabkit.py").read())
XS=.364
def beltz(y): return float(np.interp(y,[-.70,-.60,-.45,-.30,-.10,.05,.20,.45,.60,.80,.95,1.10],[.932,.938,.942,.946,.957,.961,.968,.977,.986,.994,1.001,1.007]))
def inner(y,z=None):
    y=min(max(y,-.66),1.05); return (outx(y,beltz(y)-.05 if z is None else z) or .80)
UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1))
tag('dash')
#================================================================ DASH
LP=[(-.70,-.541),(-.60,-.529),(-.50,-.518),(-.36,-.510),(-.24,-.510),(-.16,-.519),(-.05,-.532),(.05,-.543),(.16,-.555),(.24,-.560),(.50,-.558),(.60,-.551),(.70,-.543)]
TIP=[(-.70,.800),(-.50,.808),(-.27,.812),(-.17,.780),(.17,.780),(.25,.792),(.50,.795),(.70,.790)]
def dash0(x):
    l=ip(x,LP); e=ip(abs(x),[(0,0),(.20,.004),(.36,.010),(.50,.017),(.62,.024),(.70,.030)]); t=ip(x,TIP); q=(t-.780)/.032; q=min(1,max(0,q)); k=-.664; tl=l+.040-.008*q
    return [(-.905+.085*max(0,(abs(x)-.38)/.32),.982-1.3*e),(-.80,.985-e),(l-.17,.985-e),(l-.095,.975-e),(l-.063,.963-e),(l-.033,.949-.9*e),(l-.013,.931-.6*e),(l-.002,.914-.3*e),(l,.902),(l-.002,.890),(l+.001,.878),(l+.007,.862),(l+.016,.848),(l+.0165,.8435),(l+.021,.8415),
            (l+.029,.820-.002*q),(tl,t),(tl-.004,t-.009),(tl-.016,t-.020),(tl-.030+(k-tl)*.18,t-.040),(k*.55+(tl-.03)*.45,.62+(t-.62)*.42),(k,.625),(k-.030,.596),(-.80,.585),(-1.00,.575)]
HX0,HX1=.214,.518   # the driver's instruments sit in a recess behind the edge of the pad
def dashr(x,rec):
    P=dash0(x)
    if rec:
        for i in range(3,11): P[i]=(-.640,[.968,.962,.950,.930,.910,.890,.878,.868][i-3])
        P[11]=(P[11][0],.8665)
    return P
DX=[(.70,0),(.69,0),(.65,0),(.60,0),(HX1+.0004,0),(HX1,1),(.44,1),(.366,1),(.29,1),(HX0,1),(HX0-.0004,0),(.17,0),(.10,0),(.03,0),(-.04,0),(-.11,0),(-.17,0),(-.21,0),(-.27,0),(-.36,0),(-.45,0),(-.54,0),(-.62,0),(-.67,0),(-.69,0),(-.70,0)]
en=lambda x,q:q if abs(x)>.695 else 0
_R=[[(x,y-en(x,.008),z-en(x,.005)) for y,z in dashr(x,r)] for x,r in DX]
add_bm("Trim",loft([r[:13] for r in _R]),False,38)        # soft pad
add_bm("InteriorDetail" if "InteriorDetail" in ms else "Interior",loft([r[12:] for r in _R]),False,34)
def fy(x,z): d=dash0(x)[8:22]; return float(np.interp(-z,[-q[1] for q in d],[q[0] for q in d]))
def fband(part,z0,z1,l0,l1,X,ang=30): add_bm(part,loft([[(x,fy(x,z0)+l0,z0),(x,fy(x,z0)+l1,z0),(x,fy(x,z1)+l1,z1),(x,fy(x,z1)+l0,z1)] for x in X]),False,ang)
def fpatch(part,X,Z,l,ang=40): skin(part,[[(x,fy(x,z)+l,z) for z in Z] for x in X],BKV,ang)
XP=[-.672,-.60,-.52,-.44,-.36,-.27,-.21,-.17,-.11,-.04,.03,.10,.17,.208]; XD=[.524,.56,.60,.64,.672]; XF=[-.688,-.65,-.60,-.54,-.45,-.36,-.30,-.24,-.19,-.155]; XG=[.165,.20,.25,.30,.366,.44,.50,.54,.60,.65,.688]
# full-width air band: dark slot, fine slats, bright lower lip, real outlets with vanes and sliders
for X in (XP,XD):
    fband("Shadow",.8650,.8990,-.004,.0010,X); fband("InteriorTrim",.8610,.8640,-.002,.0060,X); fband("Trim",.8990,.9020,-.002,.0050,X)
    for z in (.8715,.8795,.8875): fband("Trim",z,z+.0022,0,.0052,X)
for x0,x1 in ((.545,.662),(.075,.155),(-.110,-.030),(-.662,-.545)):
    for x in np.linspace(x0,x1,8): rbox((x,fy(x,.882)+.0024,.882),(.0020,.0030,.032),0,"Interior")
    x=(x0+x1)/2; rbox((x,fy(x,.8805)+.0075,.8805),(.018,.0065,.0085),.002,"InteriorTrim")
# inlay: brushed strip with a thin bright frame, passenger side and driver side
for X,za,zb in ((XF,lambda x:ip(x,TIP)+.0045,lambda x:.8400),(XG,lambda x:ip(x,TIP)+.0045,lambda x:.8400)):
    Z=lambda x:np.linspace(za(x),zb(x),4); skin("InteriorTrim",[[(x,fy(x,z)+.0012,z) for z in Z(x)] for x in X],BKV,40)
    for f0 in (za,zb): skin("Chrome",[[(x,fy(x,f0(x)+d)+l,f0(x)+d) for d,l in ((-.0014,.0008),(0,.0026),(.0014,.0008))] for x in X],BKV,70)
skin("Ambient",[[(x,fy(x,ip(x,TIP)+d)+.0014,ip(x,TIP)+d) for d in (-.0040,-.0018)] for x in XF],BKV,60); skin("Ambient",[[(x,fy(x,ip(x,TIP)+d)+.0014,ip(x,TIP)+d) for d in (-.0040,-.0018)] for x in XG],BKV,60)
#---- climate panel between the inlays: two dials with little screens, touch strip, key row
CX=[-.150,-.10,-.05,0,.05,.10,.158]
skin("Trim",[[(x,fy(x,z)+.0016,z) for z in np.linspace(.7815,.8415,5)] for x in CX],BKV,40)
def cp(x,z,l): return Vector((x,fy(x,z)+.0016+l*.94,z+l*.34))
CN=Vector((0,.94,.34)).normalized()
for x in (-.118,.126):
    c=cp(x,.8125,0); add_bm("InteriorTrim",lathe(tuple(c),tuple(CN),[(.0205,-.004),(.0205,.0030),(.0185,.0045)],24,False,False),False,40); add_bm("Trim",lathe(tuple(c),tuple(CN),[(.0180,.0035),(.0175,.0150),(.0160,.0165)],24,False,False),False,40); add_bm("Screens",lathe(tuple(c),tuple(CN),[(.0160,.0165),(.0150,.0160),(0,.0160)],24,False,False),False,40)
    for k in (-1,0,1): rbox(tuple(c+CN*.0162+Vector((k*.0042,0,.0012*(1-abs(k))))),(.0014,.0012,.0050),0,"Ambient" if k==0 else "InteriorTrim",32,-.35)
def ptile(part,x0,x1,z0,z1,l=.0014,g=.0009): Q=rcorner([(x0+g,z0+g),(x1-g,z0+g),(x1-g,z1-g),(x0+g,z1-g)],.0030,2); add_bm(part,loft([[tuple(cp(x,z,-.001)) for x,z in Q],[tuple(cp(x,z,l)) for x,z in Q]]),False,30)
ptile("Screens",-.088,.096,.8080,.8380,.0010)
for k,x in enumerate((-.066,-.033,.004,.041,.074)): ptile("Ambient" if k==2 else "InteriorTrim",x-.0065,x+.0065,.8215,.8245,.0018,0); ptile("InteriorTrim",x-.0040,x+.0040,.8155,.8172,.0018,0)
for k in range(6): a=-.088+.184*k/6; ptile("Interior",a,a+.184/6,.7860,.8050,.0034); ptile("Accents" if k==0 else "InteriorTrim",a+.0100,a+.0200,.7945,.7965,.0040,0)
#---- toggle bar under the climate panel (drive mode, parking, hazard, traction)
B_=lambda x:-.12*x
R=[]
for x in (-.118,-.112,-.04,.04,.112,.118):
    e=.004 if abs(x)>.115 else 0; y=-.500+B_(x); R.append([(x,y-.060,.7050+e),(x,y-.012,.7050+e),(x,y-.002-e,.7120),(x,y-.004-e,.7220-e),(x,y-.045,.7360-e),(x,y-.060,.7360-e)])
add_bm("InteriorTrim",loft(R),False,30)
bu=Vector((0,-.041,.0140)).normalized(); bn=Vector((0,.0140,.041)).normalized()
for k in range(6):
    x=-.090+.036*k; o=Vector((x,-.523+B_(x),.7288)); q=[(-.0155,-.0125),(.0155,-.0125),(.0155,.0125),(-.0155,.0125)]; add_bm("Accents" if k==3 else "Trim",loft([[tuple(o+Vector((a*m,0,0))+bu*b*m+bn*h) for a,b in q] for h,m in ((-.002,1),(.0022,1),(.0034,.88))]),False,30)
    skin("InteriorTrim",[[tuple(o+Vector((a,0,0))+bu*b+bn*.0037) for a in (-.0055,.0055)] for b in (-.0008,.0010)],UPV,60)
#================================================================ INSTRUMENTS
tag('display')
KX=.366; sy=lambda z:-.612-(z-.87)*.10
KO=lambda e:rcorner([(KX-.108+e,.8745+e),(KX+.108-e,.8745+e),(KX+.128-e*1.3,.916),(KX+.098-e*1.1,.9860-e),(KX-.098+e*1.1,.9860-e),(KX-.128+e*1.3,.916)],.018,4)
def flat(part,P,f,d,out=BKV):   # flat face with an even fan of strips
    zs=sorted({round(p[1],5) for p in P}); zs[0]+=1e-5; zs[-1]-=1e-5; zs=[zs[0]]+[z for z in zs[1:-1] if z-zs[0]>.002 and zs[-1]-z>.002]+[zs[-1]]; R=[]
    for z in zs:
        x=[]
        for (a,b),(c_,e) in zip(P,P[1:]+P[:1]):
            if (b-z)*(e-z)<=0 and abs(b-e)>1e-9: x.append(a+(c_-a)*(z-b)/(e-b))
        if x: R.append([f(min(x),z,d),f(max(x),z,d)])
    skin(part,R,out,60)
sf=lambda x,z,d:(x,sy(z)+d,z+.10*d)
flat("Trim",KO(-.004),sf,-.001); flat("Screens",KO(.0035),sf,.0010)
# funnel from the screen to the lip of the hood
HO=rcorner([(KX-.128,.8690),(KX+.128,.8690),(KX+.1455,.912),(KX+.112,1.0040),(KX-.112,1.0040),(KX-.1455,.912)],.026,4)
fy2=lambda z:-.566+.36*(z-.869) if z<.94 else -.540
KC=Vector((KX,-.58,.93)); skin("Trim",[[sf(x,z,-.001) for x,z in KO(-.004)],[(x,-.580+.6*(fy2(z)+.580),z) for x,z in [tuple(np.array(a)*.55+np.array(b)*.45) for a,b in zip(HO,KO(-.004))]],[(x,fy2(z),z) for x,z in HO]],lambda c:Vector((KC.x-c.x,.0,KC.z-c.z)),40,True)
DT=lambda x:float(np.interp(x,[.19,.25,.30,.366,.45,.50,.54],[.9785,.977,.9745,.971,.966,.9615,.957]))   # top of the dash at the back end of the hood
R=[]   # hood
for t in (-1,-.965,-.89,-.76,-.55,-.28,0,.28,.55,.76,.89,.965,1):
    u=max(0,1-abs(t)**3.0)**.62; x=KX+.166*t; zt=.905+.133*u; lip=-.560+.046*u; b=.868 if abs(t)>.9 else .868
    zi=min(zt-.018,.880+.131*u); R.append([(x,-.850,DT(x)+.0012),(x,-.780,.955+.034*u),(x,-.715,min(zt-.004,.950+.070*u)),(x,lip-.060,zt-.0015),(x,lip-.012,zt),(x,lip-.002,zt-.004),(x,lip,zt-.011),(x,lip-.004,zi+.002),(x,lip-.014,zi),(x,-.606,zi-.002),(x,-.640,zi-.004),(x,-.850,DT(x)-.0025)])
add_bm("Trim",loft(R),False,46)
skin("InteriorTrim",[[(q[4][0],q[4][1]-.0035+e,q[4][2]+.0008-.0002*abs(e)/.001) for e in (-.0010,.0010)] for q in R[2:-2]],UPV,60)   # stitch line
def dq(part,Q,f,d): skin(part,[[f(*Q[0],d),f(*Q[1],d)],[f(*Q[3],d),f(*Q[2],d)]],BKV,60)
def dline(part,a,b,w,f,d):
    e=np.array([b[0]-a[0],b[1]-a[1]]); e=e/np.linalg.norm(e)*w/2; n=(-e[1],e[0]); dq(part,[(a[0]-n[0],a[1]-n[1]),(b[0]-n[0],b[1]-n[1]),(b[0]+n[0],b[1]+n[1]),(a[0]+n[0],a[1]+n[1])],f,d)
def dial(cx_,cz__,r,n,frac,f,d):
    A_=lambda t:math.radians(225-270*t)
    for i in range(n+1):
        a=A_(i/n); big=i%2==0; dline("Accents" if i/n>.80 else "InteriorTrim",(cx_-r*(.80 if big else .87)*math.cos(a),cz__+r*(.80 if big else .87)*math.sin(a)),(cx_-r*math.cos(a),cz__+r*math.sin(a)),.0021 if big else .0011,f,d)
    Q=[A_(t) for t in np.linspace(0,1,17)]
    for a,b in zip(Q,Q[1:]): dq("Accents" if a<A_(.80) else "InteriorTrim",[(cx_-r*1.05*math.cos(a),cz__+r*1.05*math.sin(a)),(cx_-r*1.05*math.cos(b),cz__+r*1.05*math.sin(b)),(cx_-r*1.09*math.cos(b),cz__+r*1.09*math.sin(b)),(cx_-r*1.09*math.cos(a),cz__+r*1.09*math.sin(a))],f,d)
    a=A_(frac); dline("Accents",(cx_-r*.30*math.cos(a),cz__+r*.30*math.sin(a)),(cx_-r*.76*math.cos(a),cz__+r*.76*math.sin(a)),.0024,f,d+.0004)
dial(KX+.070,.930,.036,12,.28,sf,.0020); dial(KX-.070,.930,.036,12,.40,sf,.0020)
for a,b in (((KX+.026,.892),(KX+.006,.922)),((KX+.006,.922),(KX-.010,.965)),((KX+.006,.922),(KX-.028,.905))): dline("InteriorTrim",a,b,.0020,sf,.0020)
dline("Ambient",(KX+.026,.892),(KX+.006,.922),.0032,sf,.0024); dline("Ambient",(KX+.006,.922),(KX-.010,.965),.0032,sf,.0024)
for q in (-.040,-.013,.013,.040): dq("InteriorTrim",[(KX+q+.009,.8810),(KX+q-.009,.8810),(KX+q-.009,.8832),(KX+q+.009,.8832)],sf,.0020)
#---- centre touch screen: thin free-standing tablet with an aluminium edge
ty=lambda x,z:-.5215-.12*x-(z-.909)*.06
tf=lambda x,z,d:(x+.12*d,ty(x,z)+d,z+.05*d)
TO=lambda e:rcorner([(-.124+e,.9090+e),(.124-e,.9090+e),(.124-e,1.0440-e),(-.124+e,1.0440-e)],max(.003,.010-e),4)
plate3("InteriorTrim",[(TO(.004),-.0125),(TO(.0005),-.0100),(TO(0),-.0030),(TO(.0008),-.0008)],tf,35,True,False); flat("Trim",TO(.0012),tf,-.0002); flat("Screens",TO(.0065),tf,.0004)
rbox((0,-.543,.905),(.080,.020,.022),.003,"Trim")
dline("InteriorTrim",(-.108,1.0310),(.108,1.0310),.0010,tf,.0012)
for k in range(8):   # menu tiles
    x=.078-.052*(k%4); z=1.0020-.044*(k//4); dq(("Ambient","InteriorTrim","Accents","InteriorTrim","InteriorTrim","Ambient","InteriorTrim","InteriorTrim")[k],[(x+.0125,z-.0125),(x-.0125,z-.0125),(x-.0125,z+.0125),(x+.0125,z+.0125)],tf,.0012); dq("Screens",[(x+.0108,z-.0108),(x-.0108,z-.0108),(x-.0108,z+.0108),(x+.0108,z+.0108)],tf,.0016); dline("InteriorTrim",(x+.0055,z),(x-.0055,z),.0030,tf,.0020); dline("InteriorTrim",(x,z-.0055),(x,z+.0055),.0018,tf,.0022) if k%2 else None; dline("InteriorTrim",(x+.0095,z-.0180),(x-.0095,z-.0180),.0018,tf,.0012)
dline("InteriorTrim",(.040,.9200),(-.040,.9200),.0022,tf,.0012)
#================================================================ CONSOLE
tag('console')
KW=[(-.640,.118),(-.52,.116),(-.38,.112),(-.24,.107),(-.10,.101),(.02,.098),(.10,.098)]; KZ=[(-.640,.648),(-.52,.634),(-.45,.626),(-.38,.617),(-.31,.606),(-.24,.598),(-.17,.590),(-.05,.585),(.10,.585)]
kw=lambda y:ip(y,KW); kz=lambda y:ip(y,KZ)
def cstrip(Y,xa,xb,rim0,rim1,z0=None):
    """top of the console from xa(y) to xb(y); rim = rounded outer edge that runs down to the floor"""
    R=[]
    for y in Y:
        z=kz(y); a,b=xa(y),xb(y); L=[(a-.004,y,.255),(a,y,z-.030),(a+.0015,y,z+.004),(a+.006,y,z+.0085),(a+.013,y,z+.0085),(a+.018,y,z)] if rim0 else [(a,y,z-.05),(a,y,z)]
        M=[(b-.018,y,z),(b-.013,y,z+.0085),(b-.006,y,z+.0085),(b-.0015,y,z+.004),(b,y,z-.030),(b+.004,y,.255)] if rim1 else [(b,y,z),(b,y,z-.05)]
        R.append(L+M)
    add_bm("Interior",loft(R),False,42)
CX0,CX1=-.0885,-.0100   # cup holder strip
Yf=[-.640,-.58,-.52,-.45,-.38,-.3205]; Ym=[-.3200,-.26,-.19,-.13,-.0905]; Yr=[-.0900,-.04,.004]
cstrip(Yf,lambda y:-kw(y),kw,1,1); cstrip(Yr,lambda y:-kw(y),kw,1,1); cstrip(Ym,lambda y:CX1,kw,0,1)
R=[]
for y in Ym: a,z=-kw(y),kz(y); R.append([(a-.004,y,.255),(a,y,z-.030),(a+.0015,y,z+.004),(a+.005,y,z+.0085),(a+.010,y,z+.0085),(CX0-.003,y,z),(CX0,y,z),(CX0,y,z-.05)])
add_bm("Interior",loft(R),False,42)
cxm=(CX0+CX1)/2; cup=[]
for i in range(17): a=pi*i/16; cup.append((cxm+.0355*math.cos(a),-.143+.0355*math.sin(a)))
cup+=[(cxm-.0300,-.186),(cxm-.0275,-.205),(cxm-.0300,-.224)]
for i in range(17): a=pi+pi*i/16; cup.append((cxm+.0355*math.cos(a),-.267+.0355*math.sin(a)))
cup+=[(cxm+.0300,-.224),(cxm+.0275,-.205),(cxm+.0300,-.186)]
rim_=[(max(CX0,min(CX1,cxm+(x-cxm)*3.0)),max(-.3200,min(-.0905,-.205+(y+.205)*2.6))) for x,y in cup]
skin("Interior",[[(x,y,kz(y)) for x,y in rim_],[(x,y,kz(y)) for x,y in cup]],UPV,40,True)
off=lambda k:[(cxm+(x-cxm)*(1+k*8),-.205+(y+.205)*(1+k*2.6)) for x,y in cup]
skin("Chrome",[[(x,y,kz(y)+.0004) for x,y in off(.0045)],[(x,y,kz(y)+.0028) for x,y in off(.0010)],[(x,y,kz(y)+.0004) for x,y in off(-.0035)]],UPV,60,True)
CC_=Vector((cxm,-.205,.545)); skin("Trim",[[(x,y,kz(y)) for x,y in cup],[(cxm+(x-cxm)*.94,-.205+(y+.205)*.975,.505) for x,y in cup]],lambda c:Vector((cxm-c.x,0 if -.27<c.y<-.14 and abs(c.x-cxm)>.02 else CC_.y-c.y,0)),50,True)
bm=BM(); f=bm.faces.new([bm.verts.new((cxm+(x-cxm)*.94,-.205+(y+.205)*.975,.505)) for x,y in cup]); f.normal_update(); f.normal.z<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Trim",bm,False,40)
# front tray with a rubber mat, sockets, and the inlay frame along the console
zt=lambda x,y,d:(x,y,kz(y)+d)
plate3("Trim",[(rcorner([(-.090,-.600),(.090,-.600),(.088,-.455),(-.088,-.455)],.014,4),0),(rcorner([(-.0880,-.598),(.0880,-.598),(.0860,-.457),(-.0860,-.457)],.013,4),.0020)],zt,30)
for k in range(6): plate3("Interior",[([(-.070,-.585+.021*k),(.070,-.585+.021*k),(.070,-.580+.021*k),(-.070,-.580+.021*k)],.0018),([(-.0695,-.5845+.021*k),(.0695,-.5845+.021*k),(.0695,-.5805+.021*k),(-.0695,-.5805+.021*k)],.0032)],zt,25)
rbox((0,-.6460,.676),(.200,.012,.062),.003,"Trim")
for x in (-.045,.0,.045): rbox((x,-.6395,.676),(.022,.004,.013),.0015,"InteriorTrim"); rbox((x,-.6372,.676),(.014,.0015,.006),0,"Shadow")
#---- shifter plate, joystick lever, start button, round control dial
tag('shifter')
SO_=lambda e:rcorner([(-.0040+e,-.352+e),(.0880-e,-.352+e),(.0840-e,-.106-e),(-.0040+e,-.106-e)],.012,4)
SO_=lambda e:rcorner([(-.0040+e,-.440+e),(.0890-e,-.440+e),(.0790-e,-.104-e),(-.0040+e,-.104-e)],.012,4)
def zstrip(part,e0,d0,e1,d1): skin(part,[[zt(x,y,d0) for x,y in SO_(e0)],[zt(x,y,d1) for x,y in SO_(e1)]],UPV,50,True)
def zflat(part,P,d):
    ys=sorted({round(p[1],5) for p in P}); ys=sorted(set(ys+[round(y,5) for y in (-.38,-.31,-.24,-.17) if ys[0]<y<ys[-1]])); ys[0]+=1e-5; ys[-1]-=1e-5; R=[]; k=[ys[0]]
    for y in ys[1:-1]:
        if y-k[-1]>.0015: k.append(y)
    for y in k+[ys[-1]]:
        x=[a+(c_-a)*(y-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-y)*(e-y)<=0 and abs(b-e)>1e-9]
        if x: R.append([zt(min(x),y,d),zt(max(x),y,d)])
    skin(part,R,UPV,60)
zstrip("Chrome",0,0,.0010,.0030); zstrip("Chrome",.0010,.0030,.0030,.0024); zflat("Trim",SO_(.0030),.0024)
gx,gy=.034,-.292; gz=kz(gy)+.0024
def sh_(k,h,cy=0): return [(gx+.0215*k*math.copysign(abs(math.cos(a))**.6,math.cos(a)),gy+cy+.0330*k*math.copysign(abs(math.sin(a))**.6,math.sin(a)),gz+h-.10*(.0330*k*math.sin(a))) for a in np.linspace(0,2*pi,24,False)]
add_bm("InteriorTrim",loft([sh_(1.18,-.001),sh_(1.18,.0030),sh_(1.12,.0040)],False,True),False,35)
add_bm("Trim",loft([sh_(.62,.004),sh_(.56,.020),sh_(.60,.034,.002)],False,False),False,50)
add_bm("Trim",loft([sh_(.60,.034,.002),sh_(.86,.040,.004),sh_(1.0,.050,.006),sh_(1.02,.062,.008),sh_(.96,.071,.010),sh_(.80,.0765,.011),sh_(.45,.0785,.012)],False,True),False,58)
add_bm("Chrome",loft([sh_(1.005,.0500,.006),sh_(1.050,.0535,.0065),sh_(1.050,.0580,.0073),sh_(1.015,.0615,.008)],False,False),False,40)
rbox((gx,gy+.037,gz+.060),(.020,.010,.008),.002,"InteriorTrim",32,.1)
for k,p_ in enumerate((.0,.012,.024,.036)): rbox((.0715,gy-.022+p_,kz(gy)+.0030),(.0050,.0055,.0012),0,"Accents" if k==3 else "InteriorTrim")
c=Vector((.040,-.405,kz(-.405)+.0024)); un=Vector((0,.13,1)).normalized()
add_bm("Chrome",lathe(tuple(c),tuple(un),[(.0170,-.001),(.0170,.0028),(.0148,.0036)],24,False,False),False,40); add_bm("Accents",lathe(tuple(c),tuple(un),[(.0148,.0036),(.0135,.0018),(.0130,.0040),(0,.0046)],24,False,False),False,35)
c=Vector((.036,-.170,kz(-.170)+.0024)); un=Vector((0,.08,1)).normalized()   # control dial with a ring of keys
add_bm("Trim",lathe(tuple(c),tuple(un),[(.0330,-.001),(.0330,.0022),(.0310,.0032),(.0222,.0032)],28,False,False),False,35)
for k in range(4):
    a=pi/4+pi/2*k; o=c+un*.0036; skin("InteriorTrim",[[tuple(o+Vector((r*math.cos(a+q),r*math.sin(a+q),-.08*r*math.sin(a+q)))) for q in (-.22,0,.22)] for r in (.0256,.0272)],UPV,60)
add_bm("InteriorTrim",lathe(tuple(c),tuple(un),[(.0215,.0025),(.0215,.0150),(.0205,.0172),(.0190,.0180),(.0182,.0168)],28,False,False),False,35); add_bm("Screens",lathe(tuple(c),tuple(un),[(.0182,.0168),(0,.0172)],28,False,False),False,35)
#---- armrest with a stitched lid, rear end with outlets and a small climate screen
tag('console')
R=[]
for y,z,w in ((.0080,.612,.0800),(.0100,.628,.0855),(.0170,.6385,.0885),(.040,.6450,.0895),(.10,.6500,.0890),(.17,.6520,.0880),(.222,.6480,.0860),(.236,.6400,.0835),(.2410,.622,.0800)):
    R.append([(-w,y,.6050),(-w-.0010,y,z-.016),(-w+.0040,y,z-.0065),(-w+.0150,y,z-.0015),(-w*.45,y,z+.0006),(0,y,z+.0012),(w*.45,y,z+.0006),(w-.0150,y,z-.0015),(w-.0040,y,z-.0065),(w+.0010,y,z-.016),(w,y,.6050)])
add_bm("Seats",loft(R),False,48)
R=[]
for y,w,z in ((.0045,.098,.600),(.10,.098,.600),(.20,.096,.600),(.250,.094,.594),(.268,.094,.578),(.335,.096,.440),(.372,.098,.330),(.392,.100,.255)): R.append([(-w-.003,y,.250),(-w,y,z-.010),(-w+.006,y,z-.001),(w-.006,y,z-.001),(w,y,z-.010),(w+.003,y,.250)])
add_bm("Interior",loft(R),False,30)
for s in (1,-1): skin("InteriorTrim",[[(s*(ip(y,[(.01,.0862),(.04,.0905),(.17,.0890),(.236,.0845)])+.0006),y,z) for z in (.6200,.6218)] for y in (.018,.05,.10,.15,.20,.228)],lambda c:Vector((s,0,0)),60)
RN=Vector((0,.138,.067)).normalized(); RU=Vector((0,-.067,.138)).normalized()
def rq(x,t,l): o=Vector((x,.268,.578))+(Vector((x,.335,.440))-Vector((x,.268,.578)))*t; return o+RN*l
def rbx(part,x,t,w,h,l0,l1,r=.003): Q=rcorner([(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)],r,3); o=rq(x,t,0); add_bm(part,loft([[tuple(o+Vector((a,0,0))+RU*b+RN*l0) for a,b in Q],[tuple(o+Vector((a,0,0))+RU*b+RN*(l1-.001)) for a,b in Q],[tuple(o+Vector((a*.96,0,0))+RU*b*.96+RN*l1) for a,b in Q]]),False,30)
for x in (-.045,.045):
    rbx("Trim",x,.30,.080,.052,-.002,.0050)
    for k in range(5): rbx("InteriorTrim" if k==2 else "Interior",x,.30+(k-2)*.062,.070,.0026,.004,.0085,.0008)
    rbx("InteriorTrim",x,.30,.012,.010,.006,.0115,.002)
rbx("Trim",0,.76,.110,.034,-.002,.0045); rbx("Screens",0,.76,.056,.022,.003,.0052); [rbx("InteriorTrim",x,.76,.014,.018,.003,.0062) for x in (-.042,.042)]; rbx("Ambient",.012,.76,.012,.0030,.004,.0057,.0005); rbx("Accents",-.012,.76,.012,.0030,.004,.0057,.0005)
#================================================================ STEERING WHEEL: flat bottom, thumb grips, round pad, twin lower spokes
tag('wheel')
C=Vector((XS,-.358,.874)); N_=Vector((0,1,.50)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
RR=.1665
def rimr(a):   # centre line of the rim, softened towards the flat
    s=-math.sin(a); r=RR
    if s>.1: f=.1440/s; r=-(1/90)*math.log(math.exp(-90*RR)+math.exp(-90*f)) if f<RR*1.8 else RR
    return r
WN=48; R=[]
for i in range(WN):
    a=2*pi*i/WN; ca,sa=math.cos(a),math.sin(a); rr=rimr(a); e=ux*ca+uy*sa
    q0=math.degrees(math.asin(max(-1,min(1,sa)))); th=math.exp(-((q0-27)/9)**2); lo=math.exp(-((q0+16)/9)**2); gi=.0148+.0070*th+.0025*lo; go=.0155; gn=.0148+.0022*th
    R.append([tuple(C+e*(rr+(go if math.cos(b)>0 else gi)*math.cos(b))+N_*gn*math.sin(b)) for b in np.linspace(0,2*pi,12,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
def rring(part,a,w,l):
    Q=[]
    for q in (a-w,a+w): e=ux*math.cos(q)+uy*math.sin(q); Q.append([tuple(C+e*(rimr(q)+(.0155+l)*math.cos(b))+N_*(.0150+l)*math.sin(b)) for b in np.linspace(0,2*pi,14,False)])
    skin(part,Q,lambda c,m=C+(ux*math.cos(a)+uy*math.sin(a))*rimr(a):c-m,70,True)
for a0 in (58,122,-52,-128): rring("InteriorTrim",math.radians(a0),.006,.0010)
rring("Accents",math.radians(90),.020,.0010)
skin("InteriorTrim",[[P_(math.cos(a)*(rimr(a)-.0125),math.sin(a)*(rimr(a)-.0125),.0120+k) for k in (-.0007,.0007)] for a in np.linspace(math.radians(64),math.radians(116),9)],lambda c:N_,60)
cr=lambda r,n,m=32,cy=-.004:[P_(r*math.cos(q),cy+r*math.sin(q),n) for q in np.linspace(0,2*pi,m,False)]
add_bm("Interior",loft([cr(.0545,-.0335),cr(.0590,-.027),cr(.0600,-.004)],True,False),False,50); add_bm("Trim",loft([cr(.0600,-.004),cr(.0588,.0030),cr(.0565,.0030)],False,False),False,30)
add_bm("Interior",loft([cr(.0565,.0010),cr(.0560,.0062),cr(.0520,.0108),cr(.0420,.0150),cr(.0280,.0176),cr(.0120,.0186)],False,True),False,60)
# mark on the wheel: five linked rings in a row (Abdur 2026-12-25), lying on the curved hub
dome=lambda x,y:float(np.interp(math.hypot(x,y+.004),[0,.012,.028,.042,.052],[.0186,.0186,.0176,.0150,.0108]))
def OC(x0,r,h): return [P_(x,y,dome(x,y)+h) for x,y in ((x0+r*math.cos(q),-.002+r*math.sin(q)) for q in np.linspace(0,2*pi,18,False))]
for i_ in range(5): x0=(i_-2)*.0128; n0=.0003+.0009*(i_%2); skin("Chrome",[OC(x0,.0088,n0-.0012),OC(x0,.0083,n0+.0013),OC(x0,.0069,n0+.0013),OC(x0,.0064,n0-.0012)],lambda c:N_,30,True)
for s in (1,-1):
    pod=[(.0600,.0200),(.082,.0215),(.110,.0195),(.1290,.0150),(.1370,.0040),(.1340,-.0120),(.1200,-.0230),(.0960,-.0270),(.0740,-.0290),(.0585,-.0240)]; pd_=spl(pod+[pod[0]],30)[:-1]; cc_=(.098,-.004); sh=lambda k,n:[P_(s*(cc_[0]+(x-cc_[0])*k),cc_[1]+(y-cc_[1])*k,n) for x,y in pd_]
    add_bm("InteriorTrim",loft([sh(1,-.022),sh(1,-.0030),sh(.965,.0006),sh(.925,.0006)]),False,40)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.020),(h1,-.020),(h1,-.006),(h0,-.006))] for x,h0,h1 in ((.110,-.021,.014),(.1300,-.022,.015),(.1440,-.030,.026),(.1560,-.046,.044))]),False,35)
    def key_(part,Q,h=.0024,b=0): Q=rcorner(Q,.003,3); add_bm(part,loft([[P_(s*x,y,b) for x,y in Q],[P_(s*x,y,h) for x,y in Q]]),False,30)
    key_("Trim",[(.0660,-.0220),(.1180,-.0180),(.1260,-.0040),(.1240,.0080),(.1080,.0135),(.0660,.0150)],.0016)
    key_("Interior",[(.0690,.0020),(.0840,.0020),(.0840,.0125),(.0690,.0130)],.0034,.001); key_("Interior",[(.0690,-.0185),(.0840,-.0175),(.0840,-.0010),(.0690,-.0010)],.0034,.001)
    key_("Interior",[(.1010,.0015),(.1200,.0010),(.1190,.0060),(.1070,.0105),(.1010,.0110)],.0034,.001); key_("Interior",[(.1010,-.0160),(.1150,-.0145),(.1215,-.0030),(.1010,-.0025)],.0034,.001)
    add_bm("Chrome",loft([[P_(s*x,-.0025+.0105*math.cos(b),.0016+.0050*max(0,math.sin(b))) for b in np.linspace(0,pi,9)] for x in (.0875,.0975)]),False,40)
    for k in range(5): b=pi*(k+1)/6; add_bm("Trim",loft([[P_(s*x,-.0025+(.0108+q)*math.cos(b+w),.0016+(.0053+q)*math.sin(b+w)) for q,w in ((-.0010,-.05),(.0002,-.05),(.0002,.05),(-.0010,.05))] for x in (.0885,.0965)]),False,30)
    for x,y in ((.0765,.0075),(.0765,-.0060),(.0765,-.0135),(.1100,.0050),(.1090,-.0090)): skin("InteriorTrim",[[P_(s*(x+a),y+b,.0038) for a in (-.0032,.0032)] for b in (-.0008,.0008)],lambda c:N_,60)
    # lower spokes
    add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,n in ((a_,-.022),(b_,-.022),(b_,-.0060),(b_-.0022,-.0035),(a_+.0022,-.0035),(a_,-.0060))] for y,a_,b_ in ((-.046,.0230,.0420),(-.075,.0215,.0360),(-.105,.0215,.0345),(-.1300,.0230,.0400),(-.1420,.0230,.0470))]),False,35)
    # shift paddles behind the spokes
    pa=rcorner([(.082,.010),(.1240,.018),(.1330,.046),(.1220,.054),(.090,.036)],.006,3); add_bm("Trim",loft([[P_(s*x,y,n) for x,y in pa] for n in (-.0400,-.0350)]),False,30); skin("InteriorTrim",[[P_(s*(.1200+a),.034+b,-.0346) for a in (-.0045,.0045)] for b in (-.0010,.0010)],lambda c:N_,60)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((.000,-.042),(.016,-.042),(.016,-.034),(.000,-.034))] for x in (.050,.095)]),False,30)
# round red button on a short arm under the left thumb pad (nitro in the game)
add_bm("Trim",loft([[P_(x,y,n) for y,n in ((-.0400,-.020),(-.0300,-.020),(-.0300,-.0065),(-.0400,-.0065))] for x in (-.0900,-.0560)]),False,35)
_nb=[(k,n) for k,n in ((.0150,-.020),(.0150,-.0010),(.0138,.0004),(.0118,.0004))]; add_bm("InteriorTrim",loft([[P_(-.0930+r*math.cos(q),-.0400+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)] for r,n in _nb],True,False),False,40)
add_bm("Accents",loft([[P_(-.0930+r*math.cos(q),-.0400+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)] for r,n in ((.0114,.0000),(.0114,.0030),(.0100,.0042))],False,True),False,40)
tag('column')
add_bm("Interior",loft([[tuple(C-N_*d+ux*w*math.copysign(abs(math.cos(a))**.7,math.cos(a))+uy*(h*math.copysign(abs(math.sin(a))**.7,math.sin(a))-.014)) for a in np.linspace(0,2*pi,18,False)] for d,w,h in ((.0445,.046,.040),(.052,.056,.046),(.090,.062,.052),(.150,.068,.056),(.205,.070,.052))]),False,45)
for s in (1,-1):
    o=C-N_*.086+uy*.002; tube_("Trim",[tuple(o+ux*s*x-N_*(.10*max(0,x-.08))+uy*z) for x,z in ((.055,0),(.080,.003),(.115,.010),(.145,.015),(.168,.019),(.172,.0195))],[.0068,.0062,.0058,.0080,.0088,.0060],10)
    skin("InteriorTrim",[[tuple(o+ux*s*x+uy*.0268+N_*n) for n in (-.012,-.007)] for x in (.140,.158)],lambda c:uy,60)
#================================================================ SPORT SEATS: one-piece back with a built-in head restraint, diamond stitching
tag('seats')
SF_=[(.385,.128),(.45,.152),(.52,.183),(.60,.219),(.68,.258),(.76,.296),(.84,.330),(.90,.350),(.96,.362),(1.00,.363),(1.04,.354),(1.08,.350),(1.12,.356),(1.155,.372),(1.174,.392)]
SB_=[(.385,.262),(.45,.290),(.50,.310),(.60,.350),(.70,.391),(.80,.440),(.86,.464),(.92,.480),(1.00,.484),(1.05,.474),(1.10,.460),(1.155,.436),(1.174,.420)]
HW_=[(.385,.232),(.45,.243),(.55,.250),(.70,.252),(.80,.250),(.86,.243),(.90,.231),(.935,.210),(.965,.178),(.995,.150),(1.03,.133),(1.08,.124),(1.12,.115),(1.15,.103),(1.165,.088),(1.174,.056)]
BO_=[(.385,.030),(.47,.052),(.56,.064),(.70,.066),(.80,.056),(.88,.036),(.94,.018),(1.00,.006),(1.08,.002),(1.174,0)]
def st_(z):
    y0,yb,h,b=ip(z,SF_),ip(z,SB_),ip(z,HW_),ip(z,BO_); g=.15 if h>.22 else .15*(h/.22)**.9; m=(y0+yb)/2
    q=lambda f:g+(h-g)*f; hd=max(0,min(1,(z-.93)/.08)); r=.030*hd
    F=[(0,y0),(g*.955,y0-.002+r*.10),(q(.13),y0+.004-b*.12+r*.22),(q(.40),y0-b*.80+r*.40),(q(.66),y0-b+r*.75),(q(.92),y0-b*.55+.010+r*1.5),(h,(y0-b*.55+m)/2+.012+r*.8)]
    return F+[(0,yb),(g*.80,yb),(q(.22),yb-.008-r*.2),(q(.58),yb-.026-r*.3),(q(.90),yb-.052*(1-.4*hd)),(h,(yb-.052+m)/2+.006)]
SKN=[(-1.5,.06),(-1,.12),(-.5,.2),(0,.24),(.5,.2),(1,.12),(1.5,.06)]
def srow(z):
    g=min(.018,(z-.385)*.5,(1.174-z)*.5); T=[(st_(z+g*k),w) for k,w in SKN]; return [(sum(t[i][0]*w for t,w in T),sum(t[i][1]*w for t,w in T)) for i in range(13)]
def sface(cx,dx,z,l=0.): P=srow(z)[:7]; y=float(np.interp(abs(dx),[p[0] for p in P],[p[1] for p in P])); return (cx+dx,y-l*.92,z+l*.38)
FO=lambda c:Vector((0,-1,.35))
CU=[(-.352,.420,.420,.418,.420,.428,.430,.405),(-.342,.452,.451,.448,.452,.462,.463,.430),(-.328,.472,.470,.466,.472,.484,.486,.450),(-.300,.481,.479,.475,.486,.502,.505,.466),(-.255,.482,.480,.476,.492,.510,.513,.474),(-.20,.473,.471,.466,.484,.503,.506,.470),(-.14,.456,.454,.449,.468,.488,.492,.458),(-.08,.434,.432,.427,.447,.468,.472,.440),(-.02,.410,.408,.403,.423,.446,.450,.420),(.04,.386,.384,.379,.398,.420,.424,.396),(.10,.362,.360,.355,.368,.386,.390,.366),(.150,.345,.343,.340,.346,.356,.360,.345)]
XC=(0,.150,.164,.180,.203,.236,.2510)
def cz2(x,y): return float(np.interp(abs(x),XC,[float(np.interp(y,[q[0] for q in CU],[q[k+1] for q in CU])) for k in range(7)]))
def sportseat(cx):
    Z=[.385,.40,.43,.47,.51,.56,.62,.68,.74,.80,.84,.88,.91,.935,.96,.985,1.01,1.04,1.07,1.10,1.125,1.145,1.160,1.169,1.174]; R=[]
    for z in Z: P=srow(z); f,b=P[:7],P[7:]; R.append([(cx-x,y,z) for x,y in f[:0:-1]]+[(cx+x,y,z) for x,y in f]+[(cx+x,y,z) for x,y in b[::-1]]+[(cx-x,y,z) for x,y in b[1:]])
    add_bm("Seats",loft(R),False,78)
    for s in (1,-1):   # piping along the bolsters, seam of the head restraint
        skin("InteriorTrim",[[sface(cx,s*(srow(z)[1][0]+.0035+e),z,.0018) for e in (-.0014,.0014)] for z in (.47,.52,.58,.64,.70,.76,.82,.88,.915,.94,.965)],FO,60)
    skin("InteriorTrim",[[sface(cx,x,.972+e,.0018) for x in np.linspace(-.118,.118,9)] for e in (-.0011,.0011)],FO,60)
    # diamonds: two families of fine stitched lines, kept inside the centre insert
    zb0,zb1,hwq=.50,.93,.128; sl=1.45; st=.082
    def diag(f,u0,u1,lim,sg):
        for k in range(-8,9):
            c0=k*st; T=[]
            for t in np.linspace(u0,u1,49):
                x=sg*((t-u0)/sl)+c0
                if abs(x)<=lim: T.append((x,t))
            if len(T)>5: T=[T[i] for i in sorted({int(round(q)) for q in np.linspace(0,len(T)-1,7)})]; f(T)
    for sg in (1,-1):
        diag(lambda T:skin("InteriorTrim",[[sface(cx,x+e,z,.0012) for e in (-.0009,.0009)] for x,z in T],FO,60),zb0,zb1,hwq,sg)
        diag(lambda T:skin("InteriorTrim",[[(cx+x+e,y,cz2(x+e,y)+.0010) for e in (-.0009,.0009)] for x,y in T],UPV,60),-.300,.04,hwq,sg)
    # small raised blank tag in the head restraint, hard back shell with map net frame
    skin("Accents",[[sface(cx,x,z,.0020) for x in (-.015,0,.015)] for z in (1.058,1.068)],FO,60)
    Rb=[]
    for z in (.47,.51,.56,.62,.68,.74,.80,.84,.88): q=srow(z)[7:11]; Rb.append([(cx+e*x,y+.0035,z) for e,W_ in ((-1,q[:0:-1]),(1,q)) for x,y in W_])
    skin("Trim",Rb,lambda c:Vector((0,1,0)),50)
    byo=lambda x,z:float(np.interp(abs(x),[p[0] for p in srow(z)[7:]],[p[1] for p in srow(z)[7:]]))+.0030
    tube_("Interior",[(cx+x,byo(x,z)+.0045,z) for x,z in ((-.150,.500),(-.155,.60),(-.148,.700),(-.120,.716),(0,.720),(.120,.716),(.148,.700),(.155,.60),(.150,.500))],.0042,6)
    skin("Interior",[[(cx+x,byo(x,z)+.0030,z) for x in np.linspace(-.146,.146,7)] for z in (.500,.57,.64,.712)],lambda c:Vector((0,1,0)),60)
    R=[]
    for q in CU:
        y,h=q[0],q[1:]; k=ip(y,[(-.352,.40),(-.30,.72),(-.22,.92),(-.14,1)]); wx_=lambda x:x if x<.15 else .15+(x-.15)*k; f=[(wx_(x),z) for x,z in zip(XC,h)]; lo=.325 if y>-.335 else .352; b=[(wx_(.2505),lo+.020),(wx_(.236),lo),(.12,lo-.004)]
        R.append([(cx-x,y,z) for x,z in f[:0:-1]]+[(cx+x,y,z) for x,z in f]+[(cx+x,y,z) for x,z in b]+[(cx-x,y,z) for x,z in b[::-1]])
    add_bm("Seats",loft(R),False,56)
    for s in (1,-1): skin("InteriorTrim",[[(cx+s*(.1500+e),y,cz2(.1500,y)+.0010) for e in (-.0014,.0014)] for y in (-.332,-.30,-.255,-.20,-.14,-.08,-.02,.04,.09)],UPV,60)
    skin("InteriorTrim",[[(cx+x,y,cz2(x,y)+.0010) for x in np.linspace(-.146,.146,5)] for y in (-.3015,-.2995)],UPV,60)
for s in (1,-1):
    cx=s*XS; sportseat(cx)
    for q in (-.175,.175): rbox((cx+q,-.070,.2700),(.036,.480,.024),.004,"InteriorTrim"); rbox((cx+q,-.070,.2900),(.022,.430,.020),0,"Trim"); [rbox((cx+q,y,.2620),(.050,.034,.012),.003,"Trim") for y in (-.300,.160)]
    add_bm("Trim",loft([[(cx+x,y,z) for x,z in ((-.196,.302),(.196,.302),(.204,.3185),(-.204,.3185))] for y in (-.300,.170)]),False,30)
    add_bm("Trim",loft([[(s*(XS+.2515),y,z0),(s*(XS+.2640),y,z0+.004),(s*(XS+.2670),y,(z0+z1)/2),(s*(XS+.2620),y,z1-.004),(s*(XS+.2515),y,z1)] for y,z0,z1 in ((-.150,.342,.395),(-.125,.322,.425),(-.04,.318,.428),(.08,.322,.412),(.150,.340,.392))]),False,38)
    rbox((s*(XS+.2715),-.060,.392),(.009,.085,.014),.003,"InteriorTrim",32,-.10); rbox((s*(XS+.2715),.040,.395),(.009,.018,.046),.003,"InteriorTrim",32,-.25); button("InteriorTrim",(s*(XS+.2660),-.105,.358),(s,0,0),.0140,.0070,14)
    xb_=s*(XS-.262); add_bm("Trim",loft([[(xb_+a,y,z) for a,y in ((-.005,yy-.012),(.005,yy-.012),(.005,yy+.012),(-.005,yy+.012))] for z,yy in ((.330,.110),(.420,.100),(.440,.098))]),False,30); rbox((xb_,.0965,.4600),(.017,.034,.042),.003,"Trim"); rbox((xb_,.0965,.4817),(.012,.024,.0030),0,"Accents")
#================================================================ REAR BENCH (outer places sit lower, centre place narrower)
tag('bench')
RXY=[(0,0),(.098,0),(.107,.006),(.180,.004),(.196,-.010),(.222,.016),(.440,.016),(.468,-.012),(.545,-.018),(.558,-.004),(.600,-.030)]
def rc_(z): return ip(z,[(.46,.985),(.50,1.004),(.65,1.067),(.75,1.110),(.85,1.152),(.95,1.195),(1.005,1.219),(1.028,1.230),(1.040,1.250)])
def rrow(z): f=ip(z,[(.95,1),(1.02,.35),(1.04,.1)]); return [(min(x,.572-.0004*(10-i)),rc_(z)+d*f) for i,(x,d) in enumerate(RXY)]
R=[[(-x,1.045,z) for x,y in rrow(.5)[:0:-1]]+[(x,1.045,z) for x,y in rrow(.5)]+[(.572,1.318,z),(-.572,1.318,z)] for z in (.380,.4640)]
for z in (.4650,.50,.55,.60,.65,.70,.75,.80,.85,.90,.950,1.005,1.028,1.040): P=rrow(z); R.append([(-x,y,z) for x,y in P[:0:-1]]+[(x,y,z) for x,y in P]+[(.572,1.318,z-.004),(-.572,1.318,z-.004)])
add_bm("Seats",loft(R),False,38)
def rface(x,z,l): P=rrow(z); return (x,float(np.interp(abs(x),[p[0] for p in P],[p[1] for p in P]))-l*.92,z+l*.4)
RC=[(.570,.462,.460,.455,.455,.455,.450),(.577,.520,.518,.500,.500,.500,.492),(.592,.552,.550,.536,.534,.535,.530),(.620,.562,.560,.544,.540,.542,.548),(.670,.552,.550,.526,.520,.523,.544),(.740,.530,.528,.502,.494,.498,.534),(.820,.503,.501,.474,.465,.470,.520),(.900,.478,.476,.450,.440,.446,.506),(.960,.462,.460,.438,.428,.434,.496),(1.000,.460,.458,.440,.430,.436,.490),(1.040,.456,.454,.440,.432,.436,.480)]; XR=(0,.108,.168,.190,.500,.585)
XE=lambda y:.585 if y<.94 else .572
R=[[(-min(x,XE(q[0])),q[0],z) for x,z in list(zip(XR,q[1:]))[:0:-1]]+[(min(x,XE(q[0])),q[0],z) for x,z in zip(XR,q[1:])]+[(XE(q[0]),q[0],.335),(-XE(q[0]),q[0],.335)] for q in RC]; add_bm("Seats",loft(R),False,38)
def rcz(x,y): return float(np.interp(abs(x),XR,[float(np.interp(y,[q[0] for q in RC],[q[k+1] for q in RC])) for k in range(6)]))
def diamonds(put,out,cx,lim,u0,u1,st=.088,sl=1.45,m=7):
    for sg in (1,-1):
        for k in range(-7,8):
            T=[(sg*((t-u0)/sl)+k*st,t) for t in np.linspace(u0,u1,49)]; T=[q for q in T if abs(q[0])<=lim]
            if len(T)<6: continue
            T=[T[i] for i in sorted({int(round(q)) for q in np.linspace(0,len(T)-1,m)})]; skin("InteriorTrim",[[put(cx+x+e,t) for e in (-.0009,.0009)] for x,t in T],out,60)
for s in (1,-1):
    skin("InteriorTrim",[[rface(s*(.200+e),z,.0014) for e in (-.0012,.0012)] for z in (.52,.60,.70,.80,.90,.945)],FO,60); skin("InteriorTrim",[[rface(s*(.463+e),z,.0014) for e in (-.0012,.0012)] for z in (.52,.60,.70,.80,.90,.945)],FO,60)
    skin("InteriorTrim",[[rface(s*x,.945+e,.0014) for x in np.linspace(.200,.463,6)] for e in (-.0012,.0012)],FO,60)
    diamonds(lambda x,z:rface(x,z,.0012),FO,s*.331,.106,.54,.935); diamonds(lambda x,y:(x,y,rcz(x,y)+.0010),UPV,s*.345,.142,.63,.96)
    skin("InteriorTrim",[[(s*(.176+e),y,rcz(.176+e,y)+.0012) for e in (-.0013,.0013)] for y in (.60,.64,.70,.76,.82,.88,.94,.98)],UPV,60)
    rbox((s*.150,1.004,.4750),(.020,.012,.050),.003,"Trim",32,-.35); rbox((s*.150,.9935,.5020),(.013,.0060,.0060),0,"Accents",32,-.35)
    # recess for the child seat hooks
    skin("Shadow",[[rface(s*.331+x,z,.0016) for x in (-.050,-.017,.017,.050)] for z in (.480,.492)],FO,60)
skin("Trim",[[rface(-.150+e,z,.0045) for e in (-.022,.022)] for z in (1.024,.95,.85,.75,.65,.56,.52)],FO,50); rbox(rface(-.150,.640,.0100),(.058,.0060,.024),.002,"InteriorTrim",32,-.35)
R=[]   # fold-down armrest outline in the centre place, with a pull loop
for a,b in (((-.090,.56),(-.090,.90)),((.090,.56),(.090,.90))): skin("Shadow",[[rface(a[0]+e,z,.0012) for e in (-.0014,.0014)] for z in np.linspace(a[1],b[1],7)],FO,60)
skin("Shadow",[[rface(x,.900+e,.0012) for x in (-.090,0,.090)] for e in (-.0014,.0014)],FO,60); rbox(rface(.0,.890,.0060),(.050,.0070,.016),.002,"Trim",32,-.40)
def head_(x,z0,z1,w,yc,d):
    R=[]; m=14
    for t in (-1,-.965,-.88,-.70,-.35,0,.35,.70,.88,.965,1):
        e=max(.34,(1-abs(t)**6)**.5); R.append([(x+w*t,yc+d*(.55+.45*e)*math.copysign(abs(math.cos(a))**.7,math.cos(a))+.034*math.sin(a),(z0+z1)/2-(z1-z0)/2*(1-e)*.55+(z1-z0)/2*e*math.copysign(abs(math.sin(a))**.65,math.sin(a))) for a in np.linspace(0,2*pi,m,False)])
    add_bm("Seats",loft(R),False,58)
    for q in (-.045,.045): tube_("Chrome",[(x+q,yc,z0+.014),(x+q,yc,z0-.016)],.0045,8,60,False); add_bm("Trim",lathe((x+q,yc,z0-.0165),(0,0,1),[(.0095,0),(.0095,.004)],10,False,True),False,40)
for x in (-.350,.350): head_(x,1.0590,1.142,.098,1.2700,.040)
head_(0,1.0590,1.128,.090,1.2700,.036)
#================================================================ FLOOR, SHELF, PEDALS
tag('floor')
SHELF=[(1.3190,1.0400,.592),(1.360,1.0480,.590),(1.50,1.0480,.572),(1.70,1.0400,.545),(1.88,1.0200,.520),(1.960,1.0020,.500)]
add_bm("Interior",loft([[(-w,y,z-.015),(w,y,z-.015),(w,y,z),(-w,y,z)] for y,z,w in SHELF]),False,30)
def shz(y): return ip(y,[(q[0],q[1]) for q in SHELF])
for s in (1,-1): skin("InteriorTrim",[[(s*(ip(y,[(a,w) for a,_,w in SHELF])-.030+e),y,shz(y)+.0008) for e in (-.0010,.0010)] for y in (1.33,1.36,1.50,1.70,1.88,1.94)],UPV,60)
rbox((0,1.915,shz(1.915)+.0060),(.140,.030,.012),.003,"Trim")
rbox((0,.02,.235),(1.319,1.99,.020),0,"Trim")
for s in (1,-1): add_bm("Interior",loft([[(s*.660,y,.216),(s*.836,y,.226),(s*.832,y,.318),(s*.708,y,.322),(s*.694,y,.314),(s*.684,y,.250)] for y in (-.735,.930)]),False,28); add_bm("Interior",loft([[(s*.660,y,.216),(s*.770,y,.222),(s*.768,y,.318),(s*.708,y,.322),(s*.694,y,.314),(s*.684,y,.250)] for y in (-.960,-.735)]),False,28)
for s in (1,-1):
    rbox((s*.7600,-.300,.3235),(.068,.620,.0040),.0015,"InteriorTrim"); rbox((s*.7600,-.300,.3263),(.012,.160,.0022),0,"Ambient"); rbox((s*.7550,.580,.3235),(.054,.400,.0040),.0015,"InteriorTrim")
    for (y0,y1,x0,x1) in ((-.800,-.375,.170,.645),(.395,.560,.120,.625)):   # carpets with bound edge
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=.2452; mx,my=s*(x0+x1)/2,(y0+y1)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
        plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("InteriorTrim",[[(x,y,z+.0126) for x,y in q_(.965,.945)],[(x,y,z+.0126) for x,y in q_(.952,.925)]],UPV,60,True)
rbox((XS,-.560,.2590),(.180,.130,.0040),.0015,"Trim")
for k in range(5): rbox((XS,-.605+k*.0225,.2615),(.150,.0060,.0022),0,"InteriorTrim")
add_bm("Trim",loft([[(q*.6590,-.800,.244),(q*.6590,-.805,.252),(q*.6780,-.872,.3205),(q*.7025,-.8735,.3225),(q*.7025,-.940,.390),(q*.7025,-.975,.520),(q*.7025,-.985,.520),(q*.7025,-.950,.380)] for q in (-1,1)]),False,20)   # toe board
rbox((0,-.985,.5345),(1.405,.014,.069),0,"Trim")
def pedal(x,w,h,z,part="InteriorTrim"):
    c=Vector((x,-.840+(z-.44)*-.25,z)); M=Matrix.Rotation(.32,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b))))
    Q=rcorner([(-w/2,-h/2),(w/2,-h/2),(w/2*.92,h/2),(-w/2*.92,h/2)],.007,3); add_bm(part,loft([[f(a,b,-.006) for a,b in Q],[f(a,b,.003) for a,b in Q],[f(a*.94,b*.96,.005) for a,b in Q]]),False,35)
    n=max(2,int(h/.020))
    for i in range(n): b=-h/2+h*(i+.5)/n; Q=rcorner([(-w*.34,b-.0035),(w*.34,b-.0035),(w*.34,b+.0035),(-w*.34,b+.0035)],.003,2); add_bm("Trim",loft([[f(a,q,.004) for a,q in Q],[f(a,q,.0072) for a,q in Q]]),False,35)
    tube_("Trim",[f(0,h*.2,-.006),f(0,h*.45,-.022),f(.0,h/2+.045,-.045),f(.0,h/2+.130,-.055)],.0070,8)
tag('pedalB'); pedal(.340,.092,.060,.430); tag('pedalT'); pedal(.215,.050,.120,.420); tag('floor')
c=Vector((.585,-.890,.375)); M=Matrix.Rotation(.56,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b)))); Q=rcorner([(-.038,-.120),(.038,-.120),(.038,.105),(-.038,.105)],.012,3); add_bm("InteriorTrim",loft([[f(a,b,-.010) for a,b in Q],[f(a,b,.004) for a,b in Q],[f(a*.95,b*.98,.006) for a,b in Q]]),False,35)
for i in range(6): b=-.098+i*.036; Q=rcorner([(-.027,b-.005),(.027,b-.005),(.027,b+.005),(-.027,b+.005)],.004,2); add_bm("Trim",loft([[f(a,q,.005) for a,q in Q],[f(a,q,.0085) for a,q in Q]]),False,35)
#================================================================ lower dash: glove box, light switch, knee panel lines
tag('dash')
def onlow(x,k,l): d=dash0(x); a=np.array(d[int(k)]); b=np.array(d[int(k)+1]); y,z=a+(b-a)*(k-int(k)); t=(b-a)/np.linalg.norm(b-a); return (x,y-t[1]*l,z+t[0]*l)
DWN=lambda c:Vector((0,1,-.6))
def lowline(P,w=.0011):
    Q=[P[0]]
    for (x0,k0),(x1,k1) in zip(P,P[1:]): Q+=[(x0+(x1-x0)*(k-k0)/(k1-k0),k) for k in (range(int(k0)+1,int(k1)+1) if k1>k0 else []) if k0<k<k1]+[(x1,k1)]
    for (x0,k0),(x1,k1) in zip(Q,Q[1:]):
        m=max(2,int(abs(x1-x0)/.06)+1); hz=abs(x1-x0)>.02; skin("Shadow",[[onlow(x0+(x1-x0)*t+(0 if hz else e*w),k0+(k1-k0)*t+(e*w*18 if hz else 0),.0008) for e in (-1,1)] for t in np.linspace(0,1,m+1)],DWN,60)
lowline([(-.215,18.3),(-.590,18.3)]); lowline([(-.215,18.3),(-.235,20.8)]); lowline([(-.590,18.3),(-.570,20.8)]); lowline([(-.235,20.8),(-.570,20.8)])
skin("InteriorTrim",[[onlow(x,k,.0030) for x in np.linspace(-.445,-.355,5)] for k in (18.55,18.75)],DWN,40)
lowline([(.235,18.3),(.600,18.3)]); lowline([(.235,18.3),(.250,20.8)]); lowline([(.600,18.3),(.585,20.8)])
c=Vector((.618,fy(.618,.8165)+.0016,.8165)); add_bm("InteriorTrim",lathe(tuple(c),(0,.94,.34),[(.0195,-.003),(.0195,.0036),(.0175,.0050)],20,False,False),False,40); add_bm("Trim",lathe(tuple(c),(0,.94,.34),[(.0175,.0040),(.0165,.0120),(.0145,.0132),(0,.0135)],20,False,False),False,40); rbox(tuple(c+Vector((0,.0132,.0046))),(.0022,.0014,.0140),0,"Ambient",32,-.35)   # light switch
for m_ in ms.values():   # dash ends stay clear of the swinging door card
    m_.v[:]=[(math.copysign(.683,p[0]),p[1],p[2]) if .684<abs(p[0])<.7005 and -.662<p[1]<-.50 and .80<p[2]<.965 else p for p in m_.v]
#================================================================ DOOR CARDS
tag('card')
DF=[(-.640,[(.6900,.350),(.678,.440),(.672,.530),(.664,.610),(.668,.640),(.716,.655),(.722,.690),(.694,.800),(.687,.890),(.694,.914),(.730,.936)]),(-.520,[(.6900,.350),(.681,.440),(.676,.530),(.664,.615),(.667,.646),(.728,.662),(.736,.700),(.700,.810),(.688,.893),(.695,.918),(.738,.938)]),(-.400,[(.6900,.350),(.683,.450),(.677,.545),(.661,.622),(.664,.654),(.738,.670),(.748,.705),(.707,.815),(.692,.895),(.699,.920),(.742,.940)]),(-.280,[(.6900,.350),(.686,.460),(.678,.560),(.658,.632),(.661,.664),(.744,.680),(.750,.706),(.714,.815),(.702,.897),(.709,.923),(.744,.944)]),
    (-.160,[(.6900,.352),(.688,.465),(.680,.565),(.663,.638),(.667,.668),(.738,.684),(.746,.708),(.722,.812),(.707,.900),(.714,.928),(.744,.951)]),(-.040,[(.6900,.354),(.690,.470),(.684,.570),(.673,.645),(.677,.676),(.738,.690),(.744,.712),(.722,.815),(.7095,.902),(.717,.932),(.744,.957)]),(.080,[(.6920,.356),(.694,.470),(.690,.575),(.684,.655),(.688,.684),(.722,.698),(.733,.716),(.717,.818),(.7080,.905),(.716,.937),(.743,.962)]),(.215,[(.6950,.358),(.698,.470),(.694,.580),(.690,.668),(.693,.694),(.704,.707),(.709,.722),(.705,.820),(.7100,.910),(.717,.944),(.741,.968)])]
DR_=[(.325,[(.6950,.380),(.695,.460),(.689,.560),(.684,.655),(.687,.690),(.704,.704),(.709,.724),(.703,.830),(.7000,.912),(.707,.948),(.739,.972)]),(.450,[(.6920,.376),(.690,.470),(.682,.565),(.670,.640),(.674,.672),(.714,.688),(.724,.712),(.707,.830),(.6950,.912),(.703,.950),(.741,.977)]),(.560,[(.6900,.376),(.686,.480),(.678,.575),(.658,.645),(.661,.678),(.726,.692),(.732,.712),(.710,.835),(.6960,.913),(.704,.953),(.738,.983)]),(.680,[(.6880,.380),(.684,.490),(.676,.585),(.649,.650),(.652,.684),(.728,.698),(.733,.716),(.711,.838),(.6970,.912),(.705,.954),(.733,.988)]),(.800,[(.6860,.390),(.683,.500),(.677,.595),(.655,.655),(.658,.688),(.724,.702),(.729,.720),(.709,.840),(.6965,.910),(.705,.955),(.728,.994)]),(.925,[(.6840,.420),(.682,.520),(.678,.605),(.668,.660),(.671,.692),(.710,.706),(.716,.724),(.701,.842),(.6940,.908),(.702,.955),(.719,1.000)])]
def dpt(y,k,l,T,s):
    P=table(y,T); i=min(int(k),len(P)-2); a,b=np.array(P[i]),np.array(P[i+1]); p=a+(b-a)*(k-i); d=(b-a)/np.linalg.norm(b-a); n=np.array((-d[1],d[0])); n=n if n[0]<0 or abs(n[0])<.15 and n[1]>0 else -n; return (s*(p[0]+n[0]*l),y,p[1]+n[1]*l)
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.25))
    for T,Y in ((DF,[-.640,-.58,-.52,-.46,-.40,-.34,-.28,-.22,-.16,-.10,-.04,.02,.08,.15,.215]),(DR_,[.325,.39,.45,.50,.56,.62,.68,.74,.80,.86,.925])):
        F=T is DF; R=[]
        for y in Y:
            P=list(table(y,T)); o=(outx(y,P[-1][1]-.004) or .80); xe=min(P[-1][0],o-.017); P[-1]=(xe,P[-1][1]); R.append([(s*(P[0][0]+.030),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(xe+.010),y,P[-1][1]+.0015),(s*(xe+.010),y,P[-1][1]-.030)])
        skin("DoorCards",R,INW,34); y0,y1=Y[0],Y[-1]
        for e in (y0,y1):
            P=table(e,T); bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,.90)),bm.verts.new((s*.768,e,.70)),bm.verts.new((s*(P[0][0]+.03),e,P[0][1]))]); f.normal_update(); (f.normal.y*(e-(y0+y1)/2)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
        yy=lambda a,b,m:np.linspace(a,b,m)
        # inlay strip that carries on from the dash, bright line and ambient line
        skin("InteriorTrim",[[dpt(y,k,.0014,T,s) for k in (7.10,7.45,7.80)] for y in yy(y0+.02,y1-.02,10)],INW,60)
        for k0,k1,p_ in ((7.80,7.87,"Chrome"),(7.03,7.10,"Chrome"),(6.94,7.00,"Ambient")): skin(p_,[[dpt(y,k,.0026,T,s) for k in (k0,k1)] for y in yy(y0+.02,y1-.02,10)],INW,60)
        for k in (8.55,8.62): skin("InteriorTrim",[[dpt(y,k+e,.0010,T,s) for e in (0,.022)] for y in yy(y0+.03,y1-.03,9)],INW,60)
        # pull cup with a frame, window switches, opener
        ya,yb=(-.200,-.090) if F else (.660,.760); skin("Shadow",[[dpt(y,k,.0012,T,s) for k in (4.20,4.80)] for y in yy(ya,yb,4)],UPV,60)
        for k0,k1 in ((4.10,4.20),(4.80,4.90)): skin("InteriorTrim",[[dpt(y,k,.0024,T,s) for k in (k0,k1)] for y in yy(ya-.006,yb+.006,4)],UPV,60)
        for y,m in ([(-.345,2),(-.300,2)] if F and s>0 else [(-.300,1)] if F else [(.590,1)]):
            for j in range(m):
                k0,k1=(4.16+.36*j,4.44+.36*j) if m==2 else (4.30,4.62); b0=[dpt(y+a,k,l,T,s) for a,k,l in ((-.016,k0,0),(.016,k0,0),(.016,k1,0),(-.016,k1,0))]; U=[dpt(y+a,k,l,T,s) for a,k,l in ((-.014,k0+.03,.0062),(.014,k0+.03,.0026),(.014,k1-.03,.0026),(-.014,k1-.03,.0062))]; add_bm("InteriorTrim",loft([b0,U]),False,25)
        if F and s>0: add_bm("InteriorTrim",lathe(dpt(-.410,4.5,0,T,s),(0,0,1),[(.013,0),(.013,.005),(.009,.0085)],14,False,True),False,40)
        yh=-.420 if F else .470; skin("Shadow",[[dpt(y,k,.0012,T,s) for k in (6.10,6.45,6.80)] for y in yy(yh-.055,yh+.055,5)],INW,60)
        R=[]
        for t in np.linspace(-1,1,9): y=yh+.056*t; h_=.0130*(1-t**4)+.0020; a=Vector(dpt(y,6.48,h_,T,s)); w=Vector((-s,0,0)); R.append([tuple(a+w*p+Vector((0,0,q))) for p,q in ((-.0028,-.0075),(.0024,-.0070),(.0036,0),(.0024,.0070),(-.0028,.0075))])
        add_bm("Chrome",loft(R),False,45)
        # slanted grab bar from the armrest to the front, like the real door
        pa,pb=(-.405,-.500) if F else (.420,.345)
        A0=Vector(dpt(pa,4.2,0,T,s)); A1=Vector(dpt(pb,7.0,0,T,s)); w=Vector((-s,0,0)); TB=[A0+Vector((0,.030,.002)),A0+Vector((0,.004,.012))+w*.004,A0.lerp(A1,.35)+w*.020,A0.lerp(A1,.70)+w*.022,A1+w*.010,A1-w*.004]
        tube_("InteriorTrim",spl([tuple(q) for q in TB],12),[.0070]+[.0085]*10+[.0070],8,60)
        # speaker with pierced grille, tweeter, map pocket
        ys,zs=(-.545,.468) if F else (.440,.480); P=table(ys,T); c=Vector(dpt(ys,ip(zs,[(p[1],i) for i,p in enumerate(P[:4])]),0,T,s)); n=(Vector((-s,0,-.10))).normalized(); r=.068 if F else .054
        add_bm("InteriorTrim",lathe(tuple(c),tuple(n),[(r,-.022),(r,.0045),(r-.004,.0070)],26,False,False),False,35); add_bm("Trim",lathe(tuple(c),tuple(n),[(r-.004,.0070),(r-.010,.0050),(0,.0050)],26,False,False),False,35); a1=n.orthogonal().normalized(); a2=n.cross(a1)
        for rr,m in ((.012,5),(.025,10),(.038,16),(.050,20))[:4 if F else 3]:
            for i in range(m): a=2*pi*i/m; o=c+n*.0056+(a1*math.cos(a)+a2*math.sin(a))*rr; skin("InteriorTrim",[[tuple(o+a1*p+a2*q) for p in (-.0022,.0022)] for q in (-.0022,.0022)],lambda c:n,60)
        ya,yb=(-.440,.150) if F else (.530,.890); R=[]
        for t in np.linspace(0,1,9): y=ya+(yb-ya)*t; d=.034*min(1,5*t+.12,5*(1-t)+.12); P=table(y,T); xi=float(np.interp(.455,[P[0][1],P[1][1],P[2][1]],[P[0][0],P[1][0],P[2][0]])); xo=P[0][0]; R.append([(s*(xo+.004),y,P[0][1]+.002),(s*(xi-d*.75),y,P[0][1]+.010),(s*(xi-d),y,.462),(s*(xi-d+.0035),y,.469),(s*(xi-d+.0070),y,.462),(s*(xi+.012),y,.410)])
        skin("DoorCards",R,lambda c,s=s:Vector((-s,0,.4)),40)
        if F: c=Vector(dpt(-.478,8.9,0,T,s)); n2=Vector((-s,0,.4)).normalized(); add_bm("InteriorTrim",lathe(tuple(c),tuple(n2),[(.0190,-.010),(.0190,.0035),(.0170,.0050),(.0155,.0035)],20,False,False),False,35); add_bm("Trim",lathe(tuple(c),tuple(n2),[(.0155,.0030),(.0070,.0050),(0,.0055)],20,False,False),False,50)
#================================================================ CENTRE PILLAR (leans back with the glass), belts
tag('pillar')
PC=[(.330,.270),(.93,.272),(.975,.300),(1.04,.318),(1.12,.335),(1.20,.355),(1.268,.365)]
for s in (1,-1):
    zz=[.330,.55,.76,.90,.975,1.04,1.12,1.20,1.268]; X=[.695,.692,.682,.676,.672,.664,.643,.615,.585]; HW=[.050,.050,.050,.048,.058,.062,.061,.056,.052]
    FL=lambda x,y,z:max(.012,min(.062,(outx(y,z) or .80)-.030-x))
    add_bm("Interior",loft([[(s*(x+.003),yc-h,z),(s*(x-.003),yc-h+.007,z),(s*(x-.003),yc+h-.007,z),(s*(x+.003),yc+h,z),(s*(x+FL(x,yc,z)),yc+h+.004,z),(s*(x+FL(x,yc,z)),yc-h-.004,z)] for x,z,h in zip(X,zz,HW) for yc in (ip(z,PC),)]),False,40)
    BL=[(.691,.262,.395),(.6830,.262,.640),(.6700,.268,.900),(.6640,.290,1.000),(.6440,.328,1.090),(.6200,.350,1.160)]
    add_bm("Trim",loft([[(s*(x-.0075),y-.022,z),(s*(x-.0075),y+.022,z),(s*(x-.0092),y+.022,z),(s*(x-.0092),y-.022,z)] for x,y,z in BL]),False,30)
    xg=ip(1.170,list(zip(zz,X))); yg=ip(1.170,PC); rbox((s*(xg-.0150),yg,1.170),(.012,.048,.080),.004,"Trim",32); rbox((s*(xg-.0250),yg,1.172),(.012,.056,.012),.003,"InteriorTrim"); button("InteriorTrim",(s*(xg-.021),yg,1.145),(-s,0,.35),.0075,.0040,12)
    xt=ip(.80,[(q[2],q[0]) for q in BL]); rbox((s*(xt-.0135),.262,.800),(.0050,.058,.026),.002,"InteriorTrim"); rbox((s*(xt-.0165),.262,.782),(.0030,.030,.020),.001,"Chrome")
    rbox((s*.6830,.262,.3780),(.018,.056,.044),.004,"Trim")
    skin("Trim",[[rface(s*(x+e),z,.0045) for e in (-.022,.022)] for x,z in ((.5300,1.024),(.5310,.95),(.5320,.85),(.5330,.75),(.5335,.65),(.5340,.56),(.5340,.52))],FO,50); rbox(rface(s*.5330,.640,.0100),(.054,.0060,.024),.002,"InteriorTrim",32,-.35)
rbox((.6780,-.735,.460),(.012,.050,.020),.003,"InteriorTrim")
#================================================================ ROOF LINING around the glass panel, sun visors, console, handles, mirror
tag('roofin')
def undr(x,y):
    h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else None
def lzz(x,y):
    z=[q for q in (undr(x+a,y+b) for a in (-.02,0,.02) for b in (-.02,0,.02)) if q]; return (min(z) if z else 1.30)-.0155
DN=lambda c:Vector((0,0,-1)); XX=list(np.linspace(-1,1,15))
yfr=lambda x:ip(abs(x),[(0,-.297),(.25,-.288),(.42,-.266),(.50,-.250),(.55,-.245)])+.004; ysf=lambda x:ip(abs(x),[(0,-.086),(.30,-.076),(.45,-.059),(.55,-.044)])-.002
YR=[.676,.75,.82,.90,.98,1.06,1.13,1.19,1.25,1.2502,1.31,1.36,1.402]; WR_=lambda y:ip(y,[(.69,.536),(.95,.543),(1.15,.549),(1.25,.546),(1.2502,.503),(1.31,.493),(1.40,.478)])
skin("Interior",[[(x*WR_(y),y,min(lzz(x*WR_(y),y),lzz(x*WR_(y),max(y,.71)))) for x in XX] for y in YR],DN,50)
skin("Interior",[[(lambda X,Y:(X,Y,lzz(X,Y)))(x*ip(t,[(0,.545),(1,.532)]),yfr(x*.545)+(ysf(x*.532)-yfr(x*.545))*t) for x in XX] for t in (0,.2,.45,.7,1)],DN,50)
# upright lip round the opening of the glass panel
for Y,o in ((lambda x:ysf(x),1),(lambda x:.676,-1)): skin("Interior",[[(x*.532,Y(x*.532),min(lzz(x*.532,Y(x*.532)),lzz(x*.532,.71 if o<0 else -.11))),(x*.532,Y(x*.532),(undr(x*.532,Y(x*.532)+.012*o) or 1.33)-.004)] for x in XX],lambda c,o=o:Vector((0,o,0)),50)
#---- one trim for windscreen pillar, roof edge and rear pillar
_A=[Vector(p) for p in ((.690,-.850,.960),(.676,-.750,1.004),(.659,-.625,1.072),(.644,-.562,1.105),(.631,-.499,1.139),(.618,-.437,1.172),(.604,-.373,1.204),(.590,-.310,1.235),(.562,-.250,1.267),(.545,-.150,1.300),(.534,-.045,1.330),(.541,.08,1.343),(.534,.23,1.355),(.530,.457,1.358),(.530,.62,1.354),(.538,.75,1.341),(.543,.95,1.318),(.549,1.15,1.287),(.546,1.275,1.261),(.512,1.41,1.243),(.486,1.516,1.207),(.491,1.636,1.169),(.494,1.755,1.129),(.490,1.87,1.090))]
_B=[Vector(p) for p in ((.752,-.665,.932),(.749,-.605,.980),(.729,-.569,1.030),(.716,-.509,1.063),(.703,-.451,1.094),(.691,-.392,1.124),(.678,-.334,1.155),(.665,-.275,1.182),(.653,-.213,1.206),(.642,-.151,1.227),(.630,-.06,1.250),(.6185,.10,1.272),(.6145,.24,1.282),(.614,.46,1.281),(.6155,.62,1.274),(.618,.75,1.261),(.624,.93,1.238),(.643,1.10,1.196),(.652,1.25,1.165),(.655,1.36,1.134),(.667,1.435,1.097),(.690,1.50,1.050),(.676,1.68,1.026),(.640,1.84,1.006))]
_cab=lambda c:Vector((0,min(max(c.y,-.2),1.0),.95)); RT=[]
for k,(a,b) in enumerate(zip(_A,_B)):
    e=(b-a).normalized(); m=(a+b)/2; t=_cab(m)-m; n=(t-e*t.dot(e)).normalized(); RT.append([a-e*.006+n*.015,a.lerp(b,.33)+n*.0185,a.lerp(b,.67)+n*.0185,b+e*.004+n*.013,b+e*.003+n*.003])
for _ in range(3):
    q=[[p.copy() for p in r] for r in RT]
    for i in range(1,len(RT)-1):
        for j in range(4): RT[i][j]=q[i][j]*.5+(q[i-1][j]+q[i+1][j])*.25
for r in RT:   # room for the lid to swing
    q_=ip(r[0].y,[(1.05,0),(1.18,1),(1.45,1),(1.55,0)])
    for j in range(2): r[j].z-=.0075*q_; r[j].x-=.004*q_
for r in RT[:9]:   # foot and windscreen side stay under the glass and its surround
    for p in r:
        h=SKIN.ray_cast(Vector((p.x,p.y,p.z-.10)),Vector((0,0,1)),.3)
        if h[0] and p.z>h[0].z-.0140: p.z=h[0].z-.0140
for r in RT[9:]:   # stay behind the outer skin
    for j in range(5):
        h=SKIN.ray_cast(Vector((.25,r[j].y,r[j].z)),Vector((1,0,0)),1)
        if h[0] and r[j].x>h[0].x-.0095: r[j].x=h[0].x-.0095
_li=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
for s in (1,-1):
    INC=lambda c:_cab(c)-c; skin("Interior",[[(s*p.x,p.y,p.z) for p in r] for r in RT],INC,55)
    # joint to the lining (closed upwards), rear quarter pillar, sail panel, side walls
    skin("Interior",[[(s*r[0].x,r[0].y,r[0].z),(s*(r[0].x-.001),r[0].y,max(r[0].z+.0015,min(r[0].z+.05,(undr(r[0].x-.004,r[0].y) or r[0].z+(.0075 if r[0].y<-.60 else .02))-.006-.012*ip(r[0].y,[(1.05,0),(1.16,1)]))))] for r in RT],lambda c:Vector((-s,0,0)),55)
    skin("Interior",[[(s*(x0-.012),y0,z),(s*(x0-.017),(y0+y1)/2,z),(s*(x1-.012),y1,z)] for z,x0,y0,x1,y1 in ((1.205,.640,1.028,.642,1.140),(1.156,.663,1.052,.661,1.137),(1.109,.687,1.076,.683,1.158),(1.060,.708,1.096,.704,1.182),(1.016,.722,1.110,.716,1.200))],lambda c:Vector((-s,0,0)),50)
    skin("Interior",[[(s*x,y,z) for z in (.3215,.55,.80,.948 if y>-.75 else .940 if y>-.85 else .845)] for x,y in ((.712,-.6435),(.705,-.672),(.703,-.72),(.7035,-.80),(.7035,-.975))],lambda c:Vector((-s,0,0)),40)
    skin("Interior",[[(s*.7035,y,min(.946,z1+.002)),(s*(x1),y,z1)] for y,x1,z1 in ((-.835,.715,.930),(-.76,.735,.942),(-.66,.750,.941),(-.6425,.752,.939))],UPV,40)
    xr=.688; skin("Interior",[[(s*x,y,z) for z in (.3215,.60,1.000)] for x,y in ((.738,.9270),(xr+.004,.9285),(xr-.006,.950),(.655,.990),(.576,1.004),(.576,1.330))],lambda c:Vector((-s,-.6,0)),40)
    skin("Interior",[[(s*a,y,1.000),(s*b,y2,1.004)] for a,y,b,y2 in ((.735,.9270,.738,.9270),(.690,.9290,.734,.932),(.680,.950,.722,.960),(.655,.988,.722,1.01),(.576,1.004,.720,1.05),(.576,1.330,.716,1.12))],UPV,40)
    skin("Interior",[[(s*.574,y,z0),(s*b,y2,z2)] for y,z0,b,y2,z2 in ((1.30,1.0010,.717,1.10,1.005),(1.325,1.041,.713,1.22,1.018),(1.40,1.0495,.700,1.32,1.024),(1.50,1.0495,.687,1.46,1.036),(1.70,1.0415,.672,1.68,1.027),(1.85,1.0245,.640,1.84,1.008))],UPV,50)
    skin("Interior",[[(s*((outx(y,beltz(y)-.010) or .775)-.0045-(.004 if y>.80 else 0)),y,beltz(y)-.024),(s*((outx(y,beltz(y)-.010) or .775)-.0045-(.004 if y>.80 else 0)),y,beltz(y)-.0105-(.005 if y>.80 else 0))] for y in list(np.linspace(-.615,.187,10))+list(np.linspace(.325,.940,8))],lambda c:Vector((-s,0,0)),40)
    for y0,y1 in ((-.02,.17),(.56,.75)):   # grab handles on the roof edge
        P=[]
        for t in np.linspace(0,1,11):
            y=y0+(y1-y0)*t; i=max(0,min(len(RT)-2,next((k for k in range(len(RT)-1) if RT[k][1].y<=y<=RT[k+1][1].y),0))); f=(y-RT[i][1].y)/(RT[i+1][1].y-RT[i][1].y); p=RT[i][1].lerp(RT[i+1][1],f); q=min(1,6*t,6*(1-t)); d=Vector((-.62,0,-.78)); p=p+d*(.002+.030*math.sin(q*pi/2)); P.append((s*p.x,p.y,p.z))
        tube_("Interior",P,[.0110 if i in(0,10) else .0082 for i in range(11)],8)
#---- roof console, visors
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y): h=_l2.ray_cast(Vector((x,y,1.15)),Vector((0,0,1)),.3)[0]; return h.z if h else lzz(x,y)
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_+(x-cx_)*k,cy_+(y-cy_)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
_za,_zb=min(lz(x,-.275) for x in (0,.05,.09)),min(lz(x,-.095) for x in (0,.05,.1)); lc=lambda x,y:_za+(_zb-_za)*(y+.275)/.180
rplate("Interior",rcorner([(-.088,-.278),(.088,-.278),(.100,-.092),(-.100,-.092)],.022,5),-.006,.018,zf=lc)
for s in (1,-1):
    rplate("InteriorTrim",rcorner([(s*.024,-.262),(s*.070,-.262),(s*.074,-.212),(s*.024,-.212)],.008,3),.017,.0202,.96,zf=lc); rplate("InteriorTrim",rcorner([(s*.026,-.200),(s*.062,-.200),(s*.062,-.182),(s*.026,-.182)],.004,2),.017,.0215,.92,zf=lc)
rplate("Screens",rcorner([(-.058,-.165),(.058,-.165),(.058,-.130),(-.058,-.130)],.006,3),.017,.0192,.98,zf=lc); rplate("Accents",rcorner([(-.010,-.154),(.010,-.154),(.010,-.141),(-.010,-.141)],.003,2),.0185,.0212,.92,zf=lc)
for s in (1,-1):
    Q=rcorner([(s*.130,-.262),(s*.480,-.232),(s*.480,-.095),(s*.130,-.110)],.018,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.305+(x-s*.305)*.985,-.175+(y+.175)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35)
    Q=rcorner([(s*.235,-.232),(s*.375,-.222),(s*.375,-.150),(s*.235,-.154)],.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
    tube_("InteriorTrim",[(s*.132,-.240,vz(s*.132,-.240)-.0085),(s*.114,-.240,vz(s*.114,-.240)-.0085),(s*.108,-.240,vz(s*.108,-.240)-.002)],.0042,8)
tag('mirrorin')
MCc=Vector((0,-.405,1.1850)); Q=rcorner([(-.110,-.027),(.110,-.027),(.119,.027),(-.119,.027)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
rbox(tuple(MCc+Vector((0,.0045,-.0285))),(.040,.009,.005),.001,"InteriorTrim")
gzz=lambda y:ip(y,[(-.60,1.156),(-.50,1.205),(-.40,1.251),(-.30,1.295)])
tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.040,.020))),(0,-.445,gzz(-.445)-.022)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0045),(1,.0045),(.86,d),(-.86,d))] for y,w,d in ((-.485,.030,.020),(-.445,.046,.026),(-.385,.056,.028),(-.322,.058,.022))]),False,35)
yg=lambda x:ip(abs(x),[(0,2.035),(.25,2.027),(.37,1.997),(.43,1.973),(.474,1.931),(.50,1.885)]); xg_=np.linspace(-.50,.50,17)   # foot of the rear window
skin("Interior",[[(x,min(1.955,yg(x)-.045),shz(min(1.955,yg(x)-.045))+.0005),(x,yg(x)-.018,1.040),(x,yg(x)-.010,1.0585)] for x in xg_],lambda c:Vector((0,-1,1)),50)
