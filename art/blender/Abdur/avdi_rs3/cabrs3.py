# cabrs3.py : the RS3's own dash, instruments, console and door cards. Own code, placed from measured heights (dsec.py, dsec2.py). True metres, driver on +x, nose -y.
# runs at the end of cabin.py, after the shared parts were narrowed
def off(P,d):   # convex or mildly concave outline moved inwards by d
    P=[np.array(p,float) for p in P]; n=len(P); A=sum(P[i][0]*P[(i+1)%n][1]-P[(i+1)%n][0]*P[i][1] for i in range(n)); sg=1 if A>0 else -1; out=[]
    for i in range(n):
        a,b,c=P[i-1],P[i],P[(i+1)%n]; u=(b-a)/np.linalg.norm(b-a); v=(c-b)/np.linalg.norm(c-b); m=np.array((-u[1],u[0]))*sg; k=np.array((-v[1],v[0]))*sg; q=1+m@k
        out.append(tuple(b+(m+k)/max(q,.35)*d))
    return out
def xspan(P,z):
    x=[a+(c_-a)*(z-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-z)*(e-z)<=0 and abs(b-e)>1e-9]; return (min(x),max(x)) if x else None
def flatp(part,P,f,d,out=BKV,ext=()):   # flat face as strips from bottom to top
    zs=sorted({round(p[1],5) for p in P}|{round(z,5) for z in ext if min(p[1] for p in P)<z<max(p[1] for p in P)}); zs[0]+=1e-5; zs[-1]-=1e-5; k=[zs[0]]
    for z in zs[1:-1]:
        if z-k[-1]>.0012 and zs[-1]-z>.0012: k.append(z)
    R=[[f(*(xspan(P,z)[0],z),d),f(xspan(P,z)[1],z,d)] for z in k+[zs[-1]]]; skin(part,R,out,60)
def quad(part,x0,x1,z0,z1,f,d,out=BKV,m=1): skin(part,[[f(x,z0,d),f(x,z1,d)] for x in np.linspace(x0,x1,m+1)],out,60)
#================================================================ DASH
tag('dash')
YL=[(-.70,-.527),(-.63,-.515),(-.49,-.503),(-.35,-.495),(-.21,-.499),(-.14,-.509),(-.07,-.521),(0,-.533),(.07,-.545),(.2,-.567),(.35,-.572),(.5,-.570),(.70,-.556)]
YN=[(-.70,-.488),(-.63,-.477),(-.49,-.468),(-.35,-.455),(-.21,-.450),(-.07,-.462),(0,-.474),(.07,-.487),(.14,-.499),(.25,-.518),(.45,-.516),(.56,-.505),(.70,-.494)]
yl=lambda x:ip(x,YL); yn=lambda x:ip(x,YN); de=lambda x:ip(abs(x),[(0,0),(.35,.002),(.5,.007),(.62,.014),(.70,.020)])
CL0,CL1=.2045,.4955     # between these the instruments sit in a deep recess
def prof(x,rec=0):
    l,n,e=yl(x),yn(x),de(x)
    P=[(-.910+.085*max(0,(abs(x)-.38)/.32),.970-1.4*e),(-.800,.970-e),(-.700,.961-e),(l-.120,.945-e),(l-.060,.932-e),(l-.025,.921-e*.8),(l-.006,.911-e*.5),(l,.902),(l-.003,.8965),(l-.012,.8945),(l-.034,.8925),(l-.036,.872),(l-.034,.845),(l-.030,.826),(n-.034,.808),(n-.014,.796),(n-.002,.788)]
    if rec:
        for i in range(2,14): P[i]=(-.662,[.950,.940,.930,.920,.911,.902,.8965,.8945,.8925,.872,.845,.826][i-2])
        P[14]=(-.640,.806)
    return P+[(n+.002,.779),(n-.004,.768),(n-.024,.760),(n-.038,.740),(n-.066,.700),(n-.105,.660),(n-.152,.620),(n-.205,.580),(n-.240,.560),(-.790,.553),(-.852,.5525)]
DX=[(.6665,0),(.650,0),(.62,0),(.56,0),(CL1+.0004,0),(CL1,1),(.42,1),(.35,1),(.28,1),(CL0,1),(CL0-.0004,0),(.14,0),(.07,0),(0,0),(-.07,0),(-.14,0),(-.21,0),(-.28,0),(-.35,0),(-.42,0),(-.49,0),(-.56,0),(-.62,0),(-.650,0),(-.6665,0)]
_R=[[(x,y,z) for y,z in prof(x,r)] for x,r in DX]
add_bm("Trim",loft([r[:15] for r in _R],False,False,False),False,36)
add_bm("Interior",loft([r[14:] for r in _R],False,False,False),False,36)
def low(x,z,d=0.):
    P=prof(x)[17:]; y=float(np.interp(-z,[-p[1] for p in P],[p[0] for p in P])); return (x,y+d*.93,z-d*.35)
def flush(x,z,d=0.):   # the tilted face that runs from the lip down to the ledge
    t=(z-.797)/.095; return (x,(yn(x)-.022)*(1-t)+(yl(x)-.010)*t+d*.90,z+d*.44)
def lip_(X,off_,w,part,out=BKV): skin(part,[[(x,yl(x)+off_,.902-w),(x,yl(x)+off_,.902+w)] for x in X],out,60)
# stitch line on the pad, thin bright line under the lip
for a,b in ((-.665,-.02),): skin("InteriorTrim",[[(x,yl(x)-.040+e,.9262-de(x)*.9+e*.33+.0010) for e in (-.0010,.0010)] for x in np.linspace(a,b,14)],UPV,60)
ZP=[.7975,.812,.830,.848,.866,.880,.8915]
def panel(xa,xb,wa,wb):
    """face between two edges xa(z), xb(z); w = the edge has a wall running back into the dash"""
    R=[]
    for z in ZP:
        a,b=xa(z),xb(z); X=list(np.linspace(a,b,9)); r=[flush(x,z) for x in X]
        if wa: r=[flush(a+.0014,z,-.046),flush(a+.0014,z,-.0016)]+r
        if wb: r=r+[flush(b-.0014,z,-.0016),flush(b-.0014,z,-.046)]
        R.append(r)
    skin("Trim",R,BKV,40)
xs=lambda z:-.1590-(z-.797)*.80      # slanted end of the driver panel
panel(lambda z:CL0-.0006,xs,0,1); panel(lambda z:.6660,lambda z:CL1+.0006,0,0); panel(lambda z:-.628-(.892-z)*.30,lambda z:-.6660,1,0)
for x in (CL0,CL1):   # walls beside the instruments
    s=1 if x==CL0 else -1; skin("Trim",[[flush(x,z),(x,-.600,z+.004),(x,-.662,z+.006)] for z in ZP],lambda c,s=s:Vector((s,0,0)),40)
# edge line of the slanted panel
skin("InteriorTrim",[[flush(xs(z)+.0040,z,.0008),flush(xs(z)+.0056,z,.0008)] for z in ZP],BKV,60)
#---- light and drive keys left of the wheel
for k in range(4): x=.640-.024*k; quad("Interior",x,x-.0215,.8140,.8400,flush,.0014); quad("Ambient" if k==1 else "InteriorTrim",x-.0070,x-.0145,.8262,.8280,flush,.0020)
for z in (.8120,.8412): quad("InteriorTrim",.643,.5465,z,z+.0010,flush,.0012,m=3)
#---- passenger recess: outlet band with slats, two sliders, engraved line
wall=lambda x,z,d:(x,yl(x)-.034+d,z)
XR=lambda z:-.6300-(.892-z)*.30
_sx=lambda z,m=8:np.linspace(xs(z)-.006,XR(z)+.004,m)
skin("Shadow",[[wall(x,z,.0030) for x in _sx(z)] for z in (.8420,.8880)],BKV,60)
for z in (.8440,.8515,.8665,.8740,.8815): add_bm("Trim",loft([[wall(x,z,.0010),wall(x,z+.0012,.0100),wall(x,z+.0034,.0106),wall(x,z+.0030,.0010)] for x in _sx(z)]),False,34)
add_bm("InteriorTrim",loft([[wall(x,.8580,.0010),wall(x,.8580,.0135),wall(x,.8606,.0135),wall(x,.8606,.0010)] for x in _sx(.8590)]),False,30)
for x in (-.3125,-.5440):
    add_bm("Trim",loft([[wall(x+a*k,.8593+b*k,d) for a,b in rcorner([(-.0215,-.0052),(.0215,-.0052),(.0215,.0052),(-.0215,.0052)],.0050,4)] for k,d in ((1,.004),(1,.0180),(.92,.0205))]),False,32); quad("Chrome",x-.0100,x+.0100,.8586,.8600,wall,.0211)
for x0,x1 in ((-.275,-.350),(-.507,-.581)):
    for x in np.linspace(x0,x1,8):
        if min(abs(x+.3125),abs(x+.5440))>.004: add_bm("Interior",loft([[wall(x+a,z,d) for a,d in ((-.0009,.001),(.0009,.001),(.0009,.0078),(-.0009,.0078))] for z in (.8430,.8870)]),False,30)
SHN=lambda x,z,d:(x,float(np.interp(z,[.796,.808,.826],[yn(x)-.014,yn(x)-.034,yl(x)-.030]))+d*.45,z+d*.9)
skin("Ambient",[[SHN(x,.8215,.0012),SHN(x,.8232,.0012)] for x in np.linspace(xs(.822)-.010,XR(.822)+.008,9)],UPV,60)
skin("InteriorTrim",[[SHN(x,.8118,.0010),SHN(x,.8136,.0010)] for x in np.linspace(-.2430,-.3180,4)],UPV,60)
#---- angular outlet pods on both sides of the instruments
PODO=[(.6290,.9025),(.5080,.8925),(.4975,.9480),(.5040,.9740),(.6350,.9660),(.6490,.9317)]; PODI=[(.1920,.9025),(.0540,.8935),(.0330,.9320),(.0625,.9690),(.2000,.9740),(.2035,.9400)]
fo=lambda x,z,d:(x,-.526-(.62-x)*.20-(.950-z)*.25+d,z); fi=lambda x,z,d:(x,-.546+(.18-x)*.20-(.950-z)*.25+d,z)
for Q,f,xc in ((PODO,fo,.5700),(PODI,fi,.1225)):
    q=rcorner(Q,.004,3); i1,i2,i3=[rcorner(off(Q,k),.004,3) for k in (.0025,.0085,.0100)]
    c=np.mean(Q,0); shr=[(c[0]+(x-c[0])*.94,c[1]+(z-c[1])*.80-.004) for x,z in q]
    add_bm("Trim",loft([[f(x,z,-.150) for x,z in shr],[f(x,z,-.0035) for x,z in q],[f(x,z,0) for x,z in i1],[f(x,z,0) for x,z in i2],[f(x,z,-.0150) for x,z in i3]],False,False,True),False,34)
    skin("InteriorTrim",[[f(x,z,-.0010) for x,z in i2],[f(x,z,.0010) for x,z in rcorner(off(Q,.0100),.004,3)]],BKV,60,True)
    flatp("Shadow",off(Q,.0095),f,-.0130)
    zm=.9345 if f is fo else .9330
    for dz in (-.0225,-.0150,-.0075,.0095,.0170,.0245):
        s=xspan(off(Q,.0095),zm+dz)
        if s: add_bm("Interior",loft([[f(x,zm+dz+b,d) for b,d in ((0,-.0130),(.0010,-.0040),(.0028,-.0036),(.0026,-.0130))] for x in s]),False,34)
    s=xspan(off(Q,.0095),zm); add_bm("InteriorTrim",loft([[f(x,zm+b,d) for b,d in ((-.0012,-.0130),(-.0012,-.0010),(.0014,-.0010),(.0014,-.0130))] for x in s]),False,34)
    add_bm("Trim",loft([[f(xc+a*k,zm+b*k,d) for a,b in rcorner([(-.0210,-.0055),(.0210,-.0055),(.0210,.0055),(-.0210,.0055)],.0050,4)] for k,d in ((1,-.008),(1,.0050),(.92,.0075))]),False,32); quad("Chrome",xc-.0095,xc+.0095,zm-.0007,zm+.0007,f,.0081)
    for k in (-.045,-.028,.028,.045):
        s1=xspan(off(Q,.012),zm+.022); s2=xspan(off(Q,.012),zm-.020)
        if s1 and s2 and max(s1[0],s2[0])<xc+k<min(s1[1],s2[1]): add_bm("Interior",loft([[f(xc+k+a,z,d) for a,d in ((-.0009,-.013),(.0009,-.013),(.0009,-.006),(-.0009,-.006))] for z in (zm-.020,zm+.022)]),False,30)
#================================================================ INSTRUMENTS
tag('display')
KX=.350; sy=lambda z:-.6440-(z-.90)*.12
KO=lambda e:rcorner([(KX-.120+e,.8580+e),(KX+.120-e,.8580+e),(KX+.128-e,.8900),(KX+.112-e,.9440-e),(KX-.112+e,.9440-e),(KX-.128+e,.8900)],.012,4)
sf=lambda x,z,d:(x,sy(z)+d,z+.12*d)
flatp("Trim",KO(-.012),sf,-.0010); flatp("Screens",KO(.0030),sf,.0010); skin("InteriorTrim",[[sf(x,z,.0012) for x,z in KO(.0008)],[sf(x,z,.0012) for x,z in KO(.0020)]],BKV,60,True)
def dq(part,Q,f,d): skin(part,[[f(*Q[0],d),f(*Q[1],d)],[f(*Q[3],d),f(*Q[2],d)]],BKV,60)
def dline(part,a,b,w,f,d):
    e=np.array([b[0]-a[0],b[1]-a[1]]); e=e/np.linalg.norm(e)*w/2; n=(-e[1],e[0]); dq(part,[(a[0]-n[0],a[1]-n[1]),(b[0]-n[0],b[1]-n[1]),(b[0]+n[0],b[1]+n[1]),(a[0]+n[0],a[1]+n[1])],f,d)
for s in (1,-1):   # angular rev and boost bars, as in the sport view
    for k in range(9): z=.870+.0072*k; w=.012+.0024*k; dq("Accents" if k>6 else "InteriorTrim",[(KX+s*(.100-.0010*k),z),(KX+s*(.100-.0010*k-w),z),(KX+s*(.100-.0010*k-w),z+.0042),(KX+s*(.100-.0010*k),z+.0042)],sf,.0020)
dline("Ambient",(KX+.045,.8680),(KX-.045,.8680),.0030,sf,.0020); dq("InteriorTrim",[(KX+.030,.885),(KX-.030,.885),(KX-.030,.9150),(KX+.030,.9150)],sf,.0020)
tag('dash')
R=[]   # cowl over the instruments: angular shoulders, thin lip
AR=[(0,1.0200),(.30,1.0180),(.55,1.0130),(.80,1.0030),(.93,.9860),(1,.9640)]
for t in (-1,-.93,-.86,-.80,-.68,-.55,-.30,0,.30,.55,.68,.80,.86,.93,1):
    a=abs(t); x=KX+.1500*t; z=ip(a,AR); y=-.5470-.14*(1.02-z)-.004*a; b=max(.9560,z-.050); ci=.9560-.020*a**3
    R.append([(x,-.860,.9640-.002*a),(x,-.780,b+.004),(x,-.700,max(b,z-.022)),(x,-.640,z-.008),(x,y-.014,z),(x,y-.003,z-.0008),(x,y,z-.0045),(x,y-.004,z-.0085),(x,y-.030,min(z-.012,1.000)),(x,-.6480,min(z-.014,ci)),(x,-.700,min(z-.016,ci-.004)),(x,-.860,.9540)])
add_bm("Trim",loft(R),False,34)
skin("InteriorTrim",[[(q[4][0],q[4][1]-.0040+e,q[4][2]+.0006) for e in (-.0010,.0010)] for q in R[3:-3]],UPV,60)
#---- the screen in the driver panel (this car has no tablet)
tag('display')
SQ=[(-.1330,.8020),(.1110,.8020),(.1110,.8880),(-.1420,.8880)]; SQ=rcorner(SQ,.006,4)
flatp("Screens",off(SQ,.0010),flush,.0022,ext=(.82,.84,.86)); skin("InteriorTrim",[[flush(x,z,.0006) for x,z in SQ],[flush(x,z,.0022) for x,z in off(SQ,.0012)]],BKV,60,True)
for k in range(8):
    x=.080-.058*(k%4); z=.8660-.034*(k//4); quad(("Ambient","InteriorTrim","Accents","InteriorTrim","InteriorTrim","Ambient","InteriorTrim","InteriorTrim")[k],x+.0110,x-.0110,z-.0110,z+.0110,flush,.0030); quad("Screens",x+.0095,x-.0095,z-.0095,z+.0095,flush,.0036); quad("InteriorTrim",x+.0050,x-.0050,z-.0012,z+.0012,flush,.0042)
tag('dash')
#---- climate block below: rockers, seven keys, bright foot
cf=lambda x,z,d:(x,-.4900-.19*x+(z-.757)*.05+d,z)
CB_=[(.1290,.7580),(-.1420,.7580),(-.1210,.6950),(.0980,.6950)]; q0=rcorner(CB_,.004,3)
add_bm("Trim",loft([[cf(x,z,-.075) for x,z in q0],[cf(x,z,-.0020) for x,z in q0],[cf(x,z,0) for x,z in rcorner(off(CB_,.0022),.004,3)]],False,True),False,34)
for s,xc in ((1,.0780),(-1,-.0980)):
    add_bm("Interior",loft([[cf(xc+a*k,.7465+b*k,d) for a,b in rcorner([(-.024,-.0062),(.024,-.0062),(.024,.0062),(-.024,.0062)],.002,3)] for k,d in ((1,-.001),(1,.0030),(.95,.0042))]),False,30); quad("Accents",xc+.017,xc+.011,.7458,.7472,cf,.0050); quad("Ambient",xc-.011,xc-.017,.7458,.7472,cf,.0050)
quad("Screens",.0440,-.0640,.7405,.7525,cf,.0010); [quad("InteriorTrim",x+.005,x-.005,.7455,.7475,cf,.0016) for x in (.030,.010,-.010,-.030,-.050)]
for k in range(7):
    x=.0930-.0300*k; w=.0137; add_bm("Interior",loft([[cf(x+a,.7215+b,d) for a,b in ((-w,-.0125),(w,-.0125),(w,.0125),(-w,.0125))] if d<.003 else [cf(x+a,.7215+b,d+(b>0)*.0020) for a,b in ((-w+.0010,-.0115),(w-.0010,-.0115),(w-.0010,.0115),(-w+.0010,.0115))] for d in (-.001,.0040)]),False,28)
    quad("Accents" if k==3 else "InteriorTrim",x+.0045,x-.0045,.7205,.7222,cf,.0058)
skin("Chrome",[[cf(x,.7010,.0012),cf(x,.7032,.0012)] for x in np.linspace(.0980,-.1190,5)],BKV,60)
#---- glove box, knee panel, handles
def lline(P,w=.0011,part="Shadow",d=.0010,closed=True):
    for a,b in zip(P,P[1:]+(P[:1] if closed else [])):
        a,b=np.array(a),np.array(b); e=(b-a)/np.linalg.norm(b-a); n=np.array((-e[1],e[0]))*w; zz=sorted({0.,1.}|{(z-a[1])/(b[1]-a[1]) for z in (.76,.74,.70,.66,.62,.58) if abs(b[1]-a[1])>1e-6 and min(a[1],b[1])<z<max(a[1],b[1])}|({t for t in np.linspace(0,1,9)} if abs(b[0]-a[0])>.1 else set()))
        skin(part,[[low(*(a+(b-a)*t-n),d),low(*(a+(b-a)*t+n),d)] for t in zz],lambda c:Vector((0,1,-.6)),60)
lline(rcorner([(-.1750,.7540),(-.1880,.5930),(-.6350,.5930),(-.6420,.7540)],.012,3)); lline(rcorner([(.4530,.7480),(.4500,.6080),(.6350,.6080),(.6420,.7480)],.012,3))
def lplate(part,P,ds): add_bm(part,loft([[low(x,z,d) for x,z in q] for q,d in ds],False,True),False,34)
HD=[(-.2380,.7260),(-.3740,.7260),(-.3480,.6960),(-.2380,.6960)]; lplate("Shadow",HD,[(rcorner(HD,.005,3),-.002),(rcorner(HD,.005,3),.0014)]); H2=[(-.2430,.7225),(-.3300,.7225),(-.3110,.7000),(-.2430,.7000)]; lplate("Interior",H2,[(rcorner(H2,.004,3),0),(rcorner(H2,.004,3),.0060),(rcorner(off(H2,.002),.004,3),.0080)])
H3=[(.5930,.7220),(.5320,.7220),(.5280,.6700),(.6020,.6700)]; lplate("Shadow",H3,[(rcorner(H3,.006,3),-.002),(rcorner(H3,.006,3),.0014)]); H4=[(.5880,.7180),(.5370,.7180),(.5370,.6940),(.5960,.6940)]; lplate("Interior",H4,[(rcorner(H4,.004,3),0),(rcorner(H4,.004,3),.0060),(rcorner(off(H4,.002),.004,3),.0080)])
#================================================================ CONSOLE
tag('console')
CW=[(-.62,.122),(-.54,.120),(-.46,.108),(-.38,.101),(-.30,.096),(-.24,.086),(-.21,.0810),(.34,.0800)]; CR=[(-.62,.655),(-.54,.648),(-.50,.632),(-.46,.611),(-.42,.604),(-.38,.597),(-.34,.583),(-.30,.569),(-.26,.558),(-.232,.549),(-.214,.522),(0,.5205),(.34,.5205)]
ZF=[(-.62,.5290),(-.4520,.5310),(-.4500,.5790),(-.42,.5780),(-.34,.5635),(-.26,.5460),(-.2240,.5400),(-.2130,.5200),(0,.5200)]
cw=lambda y:ip(y,CW); cr=lambda y:ip(y,CR); cfz=lambda y:ip(y,ZF)
R=[]
for y in (-.615,-.58,-.54,-.50,-.4525,-.4500,-.42,-.38,-.34,-.30,-.26,-.236,-.2240,-.2130,-.2060):
    w,z,f=cw(y),cr(y),cfz(y); z=max(z,f+.0004); r=[(-w-.010,.240),(-w-.002,z-.050),(-w,z-.006),(-w+.003,z),(-w+.012,z),(-w+.0165,min(z-.003,f+.012)),(-w+.0200,f)]; R.append([(x,y,q) for x,q in r]+[(-x,y,q) for x,q in r[::-1]])
add_bm("Interior",loft(R,False,False,False),False,34)
# cup holder deck with an oval holder on the passenger side
cx0,cx1,cy0,cy1=-.0780,.0200,-.2060,-.0040; ccx,ccy=-.0270,-.1010; cw_=.0400; hl=.0560
oval=lambda k:[(ccx+(cw_+k)*math.cos(a),ccy+(hl if math.sin(a)>=0 else -hl)+(cw_+k)*math.sin(a)) for a in AN]
AN=[2*pi*(i+.5)/32 for i in range(32)]
def box_(p):
    d=np.array(p)-(ccx,ccy); c=[]
    for v,lo,hi in ((0,cx0-ccx,cx1-ccx),(1,cy0-ccy,cy1-ccy)):
        if abs(d[v])>1e-9: c.append((hi if d[v]>0 else lo)/d[v])
    t=min(q for q in c if q>0); return [ccx+d[0]*t,ccy+d[1]*t]
bxr=[box_(p) for p in oval(0)]
for X_ in (cx0,cx1):
    for Y_ in (cy0,cy1): i=min(range(32),key=lambda i:math.hypot(bxr[i][0]-X_,bxr[i][1]-Y_)); bxr[i]=[X_,Y_]
skin("Interior",[[(x,y,.5200) for x,y in bxr],[(x,y,.5200) for x,y in oval(.0010)]],UPV,40,True)
skin("Chrome",[[(x,y,.5200) for x,y in oval(.0036)],[(x,y,.5226) for x,y in oval(.0012)],[(x,y,.5206) for x,y in oval(-.0022)]],UPV,60,True)
skin("Trim",[[(x,y,.5210) for x,y in oval(-.0020)],[(x,y,.4500) for x,y in oval(-.0050)]],lambda c:Vector((ccx-c.x,(ccy+max(-hl,min(hl,c.y-ccy)))-c.y,0)),50,True)
bm=BM(); f=bm.faces.new([bm.verts.new((x,y,.4500)) for x,y in oval(-.0050)]); f.normal_update(); f.normal.z<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Trim",bm,False,40)
for s in (1,-1):   # grippers between the two cups
    add_bm("Interior",loft([[(ccx+s*(cw_-.004-a),ccy+b,z) for a,b in ((0,-.016),(.010,-.006),(.010,.006),(0,.016))] for z in (.4520,.5120)]),False,40)
w=.0810
for s,xa in ((1,cx1),(-1,-cx0)):
    r=[(w+.010,.240),(w+.002,.470),(w,.5145),(w-.003,.5205),(w-.012,.5205),(w-.0165,.5200) if s>0 else (w-.0025,.5202),(xa,.5200)] if s>0 else [(w+.010,.240),(w+.002,.470),(w,.5145),(w-.0015,.5200),(xa,.5200)]
    skin("Interior",[[(s*x,y,z) for x,z in r] for y in (cy0,cy1)],lambda c,s=s:Vector((s*.5,0,1)),34)
# parking brake key in its own pad
up_=lambda x,y,d:(x,y,.5200+d)
Q=rcorner([(.0250,-.1960),(.0650,-.1960),(.0650,-.0100),(.0250,-.0100)],.008,4); plate3("Trim",[(Q,0),(Q,.0012),(rcorner(off([(.0250,-.1960),(.0650,-.1960),(.0650,-.0100),(.0250,-.0100)],.0015),.008,4),.0020)],up_,30,True,False)
add_bm("InteriorTrim",loft([[up_(.0450+a*k,-.1120+b*k,d+max(0,b)*.15*(d>.004)) for a,b in rcorner([(-.0095,-.0130),(.0095,-.0130),(.0095,.0130),(-.0095,.0130)],.003,3)] for k,d in ((1,.0015),(1,.0080),(.90,.0095))]),False,32); quad("Accents",.0415,.0485,-.1130,-.1105,up_,.0112,UPV)
for y in (-.165,-.060): add_bm("Interior",loft([[up_(.0450+a*k,y+b*k,d) for a,b in rcorner([(-.0120,-.0140),(.0120,-.0140),(.0120,.0140),(-.0120,.0140)],.003,3)] for k,d in ((1,.0015),(1,.0036),(.94,.0044))]),False,30); quad("InteriorTrim",.0410,.0490,y-.0010,y+.0010,up_,.0050,UPV)
# gloss plate with a bright frame that runs round it
pz=lambda x,y,d:(x,y,cfz(y)+d)
PL=[(-.0840,-.4460),(.0840,-.4460),(.0745,-.3000),(.0610,-.2300),(-.0610,-.2300),(-.0745,-.3000)]
Yc=(-.42,-.38,-.34,-.30,-.26); p0,p1,p2=[rcorner(off(PL,k),.012,5) for k in (0,.0012,.0032)]
skin("Chrome",[[pz(x,y,0) for x,y in p0],[pz(x,y,.0030) for x,y in p1],[pz(x,y,.0024) for x,y in p2]],UPV,60,True); flatp("Trim",p2,pz,.0024,UPV,Yc)
ST=rcorner([(-.0250,-.4180),(.0250,-.4180),(.0250,-.2460),(-.0250,-.2460)],.009,4); flatp("Interior",ST,pz,.0030,UPV,Yc); skin("InteriorTrim",[[pz(x,y,.0031) for x,y in ST],[pz(x,y,.0036) for x,y in off(ST,.0009)]],UPV,60,True)
un=Vector((0,.18,1)).normalized()
for x,cap in ((.0570,"Accents"),(-.0570,"Interior")):   # start button, round volume dial
    c=Vector(pz(x,-.4000,.0024)); add_bm("Chrome",lathe(tuple(c),tuple(un),[(.0168,-.001),(.0168,.0026),(.0150,.0034)],26,False,False),False,40); add_bm(cap,lathe(tuple(c),tuple(un),[(.0150,.0034),(.0138,.0018),(.0132,.0038),(0,.0044)],26,False,False),False,35)
    if x<0: skin("InteriorTrim",[[tuple(c+un*.0050+Vector((r*math.cos(a),r*math.sin(a),-.18*r*math.sin(a)))) for a in np.linspace(.3,2*pi-.3,14)] for r in (.0082,.0092)],UPV,60)
for y,p in ((-.3560,"InteriorTrim"),(-.3420,"InteriorTrim"),(-.3280,"Accents")): quad(p,-.0030,.0030,y,y+.0060,pz,.0040,UPV)
for x in (.0480,-.0480):
    for y in (-.350,-.318,-.286): add_bm("Interior",loft([[pz(x+a*k,y+b*k,d) for a,b in rcorner([(-.0130,-.0110),(.0130,-.0110),(.0130,.0110),(-.0130,.0110)],.003,3)] for k,d in ((1,.0020),(1,.0040),(.94,.0048))]),False,30); quad("InteriorTrim",x-.0045,x+.0045,y-.0009,y+.0009,pz,.0056,UPV)
# storage tray: rubber mat, sockets in the back wall
TMAT=[(-.0840,-.6000),(.0840,-.6000),(.0800,-.4600),(-.0800,-.4600)]; plate3("Trim",[(rcorner(TMAT,.010,3),.0004),(rcorner(TMAT,.010,3),.0030)],pz,30,True,False)
for k in range(6): quad("Interior",-.066,.066,-.590+.021*k,-.584+.021*k,pz,.0036,UPV)
tag('shifter')   # the small gear switch
def nub(k,h,l,cy): return [(x*k,-.2930+cy+y*l,cfz(-.2930)+h) for x,y in rcorner([(-.0170,-.0130),(.0170,-.0130),(.0170,.0130),(-.0170,.0130)],.005,4)]
add_bm("Trim",loft([nub(.80,.0036,.60,0),nub(.80,.0130,.55,.001),nub(1.0,.0180,.95,.0015),nub(1.0,.0250,1.0,.002),nub(.92,.0282,.88,.0025)]),False,40)
add_bm("Chrome",loft([nub(1.03,.0195,.99,.0015),nub(1.05,.0208,1.03,.0017),nub(1.05,.0222,1.03,.0018),nub(1.03,.0235,1.02,.002)],False,False),False,40)
#---- armrest and rear end of the console
tag('console')
R=[]
for y,z,w in ((.0000,.5850,.0520),(.0020,.5960,.0600),(.0100,.6040,.0650),(.040,.6130,.0660),(.10,.6270,.0665),(.18,.6420,.0660),(.250,.6515,.0645),(.285,.6500,.0620),(.300,.6400,.0590),(.3040,.6240,.0560)):
    b=min(z-.012,.5700+.02*y/.3); R.append([(-w+.003,y,b),(-w,y,z-.020 if z-.020>b else b+.001),(-w+.002,y,z-.011),(-w+.010,y,z-.0035),(-w*.45,y,z),(0,y,z+.0008),(w*.45,y,z),(w-.010,y,z-.0035),(w-.002,y,z-.011),(w,y,z-.020 if z-.020>b else b+.001),(w-.003,y,b)])
add_bm("Seats",loft(R),False,48)
for s in (1,-1): skin("InteriorTrim",[[(s*(.0500+e),y,ip(y,[(.02,.6090),(.04,.6130),(.10,.6270),(.18,.6420),(.25,.6515)])-.0002) for e in (-.0010,.0010)] for y in (.030,.06,.10,.14,.18,.22,.245)],UPV,60)
add_bm("Interior",loft([[(-.0595,y,.4000),(-.0595,y,t),(.0595,y,t),(.0595,y,.4000)] for y,t in ((.0040,.5690),(.10,.5760),(.290,.5880),(.312,.5840))]),False,30)
add_bm("Interior",loft([[(-w-.008,y,.240),(-w,y,z-.008),(-w+.006,y,z),(w-.006,y,z),(w,y,z-.008),(w+.008,y,.240)] for y,w,z in ((-.0040,.0810,.5200),(.0035,.0810,.5200),(.0300,.0810,.4080),(.300,.0800,.3980),(.372,.0800,.3700),(.392,.0820,.3300))],True,True),False,30)
rf=lambda x,z,d:(x,.312+d,z)
def rbx(part,x,z,w,h,l0,l1,r=.003): q=rcorner([(x-w/2,z-h/2),(x+w/2,z-h/2),(x+w/2,z+h/2),(x-w/2,z+h/2)],r,3); add_bm(part,loft([[rf(a,b,l0) for a,b in q],[rf(a,b,l1-.001) for a,b in q],[rf(x+(a-x)*.96,z+(b-z)*.96,l1) for a,b in q]]),False,30)
for x in (-.0285,.0285):
    rbx("Trim",x,.5420,.0520,.0460,-.002,.0050)
    for k in range(5): rbx("InteriorTrim" if k==2 else "Interior",x,.5420+(k-2)*.0085,.0440,.0024,.004,.0085,.0008)
    rbx("InteriorTrim",x,.5420,.0100,.0090,.006,.0115,.002)
rbx("Trim",0,.4720,.1060,.0340,-.002,.0045); rbx("Screens",0,.4720,.0480,.0220,.003,.0052); [rbx("InteriorTrim",x,.4720,.0120,.0170,.003,.0062) for x in (-.040,.040)]; rbx("Ambient",.010,.4720,.0110,.0028,.004,.0057,.0005); rbx("Accents",-.010,.4720,.0110,.0028,.004,.0057,.0005)
for x in (-.020,.020): rbx("InteriorTrim",x,.4300,.0180,.0100,-.002,.0040,.0015); rbx("Shadow",x,.4300,.0120,.0046,.002,.0046,.0008)
#================================================================ DOOR CARDS
tag('card')
MID=[(.690,.350),(.682,.420),(.673,.468),(.728,.505),(.731,.573),(.668,.590),(.655,.602),(.649,.640),(.653,.661),(.728,.671),(.720,.735),(.708,.795),(.700,.808),(.6960,.845),(.6990,.861),(.6900,.873),(.6920,.905),(.7100,.935),(.732,.950)]
FRO=[(.690,.350),(.678,.420),(.669,.468),(.664,.505),(.663,.540),(.672,.582),(.690,.602),(.703,.640),(.706,.661),(.7030,.671),(.6960,.735),(.6900,.795),(.6870,.808),(.6830,.845),(.6840,.861),(.6780,.873),(.6770,.905),(.7020,.935),(.728,.946)]
END=[(.690,.352),(.685,.420),(.6835,.468),(.6840,.505),(.6840,.573),(.6860,.590),(.6880,.602),(.6920,.640),(.6990,.661),(.7000,.671),(.6990,.735),(.6970,.795),(.6960,.808),(.6950,.845),(.6970,.861),(.6900,.873),(.6930,.905),(.7110,.935),(.736,.962)]
PRE=[(a[0]*.45+b[0]*.55,a[1]*.45+b[1]*.55) for a,b in zip(MID,END)]; PRE[6:9]=[(.672,.602),(.668,.640),(.673,.661)]; PRE[9]=(.722,.671)
FR2=[(a[0]*.6+b[0]*.4,a[1]*.6+b[1]*.4) for a,b in zip(FRO,MID)]
sh=lambda P,dx,dz,b=None:[(x+dx,z+dz if (b is None or i>1) else b[i]) for i,(x,z) in enumerate(P)]
DF=[(-.640,FRO),(-.480,FRO),(-.430,FR2),(-.385,MID),(-.070,MID),(.030,PRE),(.120,END),(.215,END)]
DR_=[(.325,sh(END,-.020,.004,(.380,.430))),(.400,sh(FRO,-.004,.004,(.378,.430))),(.462,sh(FR2,-.006,.004,(.378,.430))),(.520,sh(MID,-.006,.004,(.380,.430))),(.810,sh(MID,-.006,.004,(.392,.438))),(.870,sh(PRE,-.012,.004,(.405,.446))),(.925,sh(END,-.012,.004,(.422,.452)))]
def cx_(T,y,z): P=table(y,T); return float(np.interp(z,[p[1] for p in P],[p[0] for p in P]))
def rowpt(T,y,xo):
    P=table(y,T); o=(outx(y,P[-1][1]-.004) or .80); xe=min(P[-1][0],o-.017); P[-1]=(xe,P[-1][1]); return P
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.25))
    for T,Y,dy,dz in ((DF,[-.640,-.56,-.48,-.455,-.430,-.405,-.385,-.33,-.26,-.19,-.13,-.070,-.02,.030,.075,.120,.17,.215],0.,0.),(DR_,[.325,.365,.400,.430,.462,.490,.520,.58,.64,.70,.76,.810,.840,.870,.897,.925],.912,.004)):
        F=T is DF; R=[]; y0,y1=Y[0],Y[-1]
        for y in Y: P=rowpt(T,y,0); R.append([(s*(P[0][0]+.028),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(P[-1][0]+.010),y,P[-1][1]+.0015),(s*(P[-1][0]+.010),y,P[-1][1]-.030)])
        skin("DoorCards",R,INW,34)
        for e in (y0,y1):
            P=rowpt(T,e,0); bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,.90)),bm.verts.new((s*.745,e,.70)),bm.verts.new((s*(P[0][0]+.03),e,P[0][1]))]); f.normal_update(); (f.normal.y*(e-(y0+y1)/2)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
        def on(y,z,d,T=T,s=s): return (s*(cx_(T,y,z)-d),y,z)      # a point on the card, d towards the cabin
        def zl(part,ya,yb,za,zb,w,d,m=10): skin(part,[[on(y,za+(zb-za)*t+q,d) for q in (-w,w)] for t,y in zip(np.linspace(0,1,m),np.linspace(ya,yb,m))],INW,60)
        S=lambda P:[(max(y0+.006,min(y1-.006,y+dy)),z+dz) for y,z in P]
        def sheet(part,P,d,zz):      # flat piece on the card
            Q=[(z,y) for y,z in P]; z=[p[0] for p in Q]
            flat_=sorted({min(z)+1e-5,max(z)-1e-5}|{q for q in list(zz)+z if min(z)+.001<q<max(z)-.001}); R=[]
            for q in flat_:
                x=[a+(c_-a)*(q-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-q)*(e-q)<=0 and abs(b-e)>1e-9]
                if x: R.append([on(y,q,d) for y in np.linspace(min(x),max(x),7)])
            skin(part,R,INW,50)
        def border(part,P,w,d):
            Q=off(P,w); A_=[];B_=[]
            for i in range(len(P)):
                a,b=P[i],P[(i+1)%len(P)]; c,e=Q[i],Q[(i+1)%len(P)]; m=max(1,int(math.hypot(b[0]-a[0],b[1]-a[1])/.045))
                for k in range(m): t=k/m; A_.append(on(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,d)); B_.append(on(c[0]+(e[0]-c[0])*t,c[1]+(e[1]-c[1])*t,d))
            skin(part,[A_,B_],INW,60,True)
        # insert panel with a shadow joint, a stitched seam and the slanting cut
        IN=S(rcorner([(.0950,.8080),(-.2780,.8080),(-.3080,.7830),(-.4120,.7440),(-.3280,.6780),(.0720,.6780)],.010,3)); border("Shadow",IN,.0016,.0012); border("InteriorTrim",off(IN,.0060),.0011,.0011)
        a,b=S([(-.2820,.7980)])[0],S([(-.1580,.6800)])[0]; m=6; skin("Shadow",[[on(a[0]+(b[0]-a[0])*t+q,a[1]+(b[1]-a[1])*t,.0012) for q in (-.0012,.0012)] for t in np.linspace(0,1,m)],INW,60)
        # slim grip rail along the top, light line below it, seam on the shoulder
        ya,yb=(-.270,.095) if F else (.640,1.0); yb=min(yb,y1-.012)
        zl("Shadow",ya,yb,.8850+dz,.8650+dz,.0036,.0012); zl("Chrome",ya,yb,.8904+dz,.8704+dz,.0013,.0024); zl("Ambient",ya,yb,.8590+dz,.8420+dz,.0011,.0016); zl("InteriorTrim",y0+.03,y1-.03,.9140+dz,.9200+dz,.0009,.0012,12)
        # opener in an angular recess
        OP=S([(-.2780,.8880),(-.4960,.8920),(-.4300,.8130),(-.3600,.8280)]); sheet("Shadow",OP,.0012,(.845,.861,.873)); border("InteriorTrim",OP,.0020,.0024)
        R=[]
        for y,h,z in ((-.290,.0040,.8830),(-.300,.0150,.8825),(-.340,.0190,.8800),(-.385,.0170,.8740),(-.405,.0060,.8690)): y+=dy; z+=dz; X=cx_(T,y,z); R.append([(s*(X-h),y,z-.0075),(s*(X-h-.0030),y,z),(s*(X-h),y,z+.0070),(s*(X-h+.0050),y,z+.0060),(s*(X-h+.0050),y,z-.0065)])
        add_bm("Chrome",loft(R),False,45)
        # the angular pull: a solid bar from the shoulder round to the armrest
        O_=[(-.2720,.8200,.004),(-.3140,.8020,.020),(-.4480,.7560,.045),(-.4630,.7400,.052),(-.4600,.7220,.055),(-.3440,.6000,.012)]; I_2=[(-.2960,.7960,.004),(-.3200,.7830,.020),(-.4080,.7510,.045),(-.4200,.7400,.052),(-.4170,.7280,.055),(-.3060,.6350,.012)]
        XF_=[.700,.683,.6640,.6590,.6560,.6500]; R=[]
        for (yo,zo,_),(yi,zi,_2),xf in zip(O_,I_2,XF_):
            xf-=(0 if F else .006); po=(yo+dy,zo+dz); pi_=(yi+dy,zi+dz); xo=max(cx_(T,*po),xf)+.004; xi=max(cx_(T,*pi_),xf)+.004; m_=lambda t:(po[0]+(pi_[0]-po[0])*t,po[1]+(pi_[1]-po[1])*t)
            R.append([(s*xo,*po),(s*(xf+.004),*m_(.02)),(s*xf,*m_(.14)),(s*(xf-.0012),*m_(.5)),(s*xf,*m_(.86)),(s*(xf+.004),*m_(.98)),(s*xi,*pi_)])
        add_bm("DoorCards",loft(R),False,34); skin("InteriorTrim",[[tuple(Vector(r[2]).lerp(Vector(r[4]),t)+Vector((-s*.0012,0,0))) for t in (.06,.10)] for r in R],INW,60)
        # switches on the armrest, map pocket mouth, speaker behind an angular pierced cover
        top=lambda y,t,d:(s*(.657+.040*t-(0 if F else .006)),y,.6625+.0055*t+dz+d)
        for yc,m in ([(-.330,2),(-.285,2),(-.235,1)] if F and s>0 else [(-.300,1)] if F else [(.590,1)]):
            for j in range(m): t0=.12+.42*j; t1=t0+.34; add_bm("InteriorTrim",loft([[top(yc+a,t,0) for a,t in ((-.016,t0),(.016,t0),(.016,t1),(-.016,t1))],[top(yc+a,t,.0062-.0036*(t-t0)/(t1-t0)) for a,t in ((-.014,t0+.03),(.014,t0+.03),(.014,t1-.03),(-.014,t1-.03))]]),False,25)
        SP=S([(-.4900,.5780),(-.6250,.5420),(-.6280,.4160),(-.4560,.4160),(-.4180,.4600)]) if F else [(.4180,.5780),(.3440,.5560),(.3440,.4500),(.4560,.4500),(.4800,.4800)]
        border("Shadow",SP,.0018,.0012); border("InteriorTrim",off(SP,.0070),.0016,.0018); sq=off(SP,.0150); z0_,z1_=min(p[1] for p in sq),max(p[1] for p in sq); k=0
        for z in np.arange(z0_+.004,z1_-.003,.0125):
            x=[a+(c_-a)*(z-b)/(e-b) for (a,b),(c_,e) in zip(sq,sq[1:]+sq[:1]) if (b-z)*(e-z)<=0 and abs(b-e)>1e-9]; k+=1
            if len(x)<2: continue
            for y in np.arange(min(x)+.004+(k%2)*.0068,max(x)-.003,.0136): skin("Shadow",[[on(y-.0030,z,.0012),on(y,z-.0034,.0012)],[on(y,z+.0034,.0012),on(y+.0030,z,.0012)]],INW,60)
        zl("Shadow",-.36+dy,.0+dy if F else .80,.5450+dz,.5450+dz,.0060,.0010); zl("Ambient",-.37+dy,-.02+dy,.5880+dz,.5880+dz,.0010,.0016)
        if F: c=Vector(on(-.580,.9000,0)); n2=Vector((-s,.1,.2)).normalized(); add_bm("InteriorTrim",lathe(tuple(c),tuple(n2),[(.0190,-.010),(.0190,.0030),(.0170,.0044),(.0155,.0030)],20,False,False),False,35); add_bm("Trim",lathe(tuple(c),tuple(n2),[(.0155,.0028),(.0070,.0046),(0,.0050)],20,False,False),False,50)
