# cabin.py : S5 Sportback cabin, own parts placed from measured slices (crays.py). Driver sits on +x, nose is -y.
exec(open(D+"/cabkit.py").read())
# RS3: the same cabin, made KX narrower. While it is built the skin is widened by the same amount, so every fit against the body stays true.
RSKX=.962; _SK0=SKIN; SKIN=BVHTree.FromPolygons([Vector((v[0]/RSKX,v[1],v[2])) for v in V_],F_); _n0={k:len(m.v) for k,m in ms.items()}
XS=.364
def beltz(y): return float(np.interp(y,[-.70,-.60,-.45,-.30,-.10,.05,.20,.45,.60,.80,.95,1.10],[.892,.899,.910,.920,.933,.942,.950,.962,.968,.975,.980,.985]))-.002
def inner(y,z=None):
    y=min(max(y,-.66),1.05); return (outx(y,beltz(y)-.05 if z is None else z) or .80)
UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1))
#================================================================ STEERING WHEEL: flat bottom, thumb grips, round pad, twin lower spokes
tag('wheel')
C=Vector((XS,-.358,.860)); N_=Vector((0,1,.50)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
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
    add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,n in ((a_,-.022),(b_,-.022),(b_,-.0060),(b_-.0022,-.0035),(a_+.0022,-.0035),(a_,-.0060))] for y,a_,b_ in ((-.040,.0330,.0520),(-.070,.0320,.0500),(-.100,.0270,.0500),(-.1140,.0010,.0540),(-.1300,.0010,.0620),(-.1420,.0010,.0720))]),False,35)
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
SF_=[(.385,.128),(.45,.152),(.52,.183),(.60,.219),(.68,.258),(.76,.296),(.84,.330),(.90,.350),(.96,.362),(1.00,.363),(1.04,.354),(1.08,.350),(1.12,.352),(1.165,.358),(1.192,.374),(1.206,.396)]
SB_=[(.385,.262),(.45,.290),(.50,.310),(.60,.350),(.70,.391),(.80,.440),(.86,.464),(.92,.480),(1.00,.484),(1.05,.474),(1.10,.462),(1.165,.446),(1.192,.434),(1.206,.420)]
HW_=[(.385,.232),(.45,.246),(.55,.254),(.70,.260),(.80,.265),(.88,.269),(.935,.268),(.965,.258),(.995,.238),(1.03,.196),(1.065,.150),(1.10,.136),(1.14,.122),(1.175,.108),(1.195,.092),(1.206,.060)]
BO_=[(.385,.030),(.47,.052),(.56,.064),(.70,.066),(.80,.056),(.88,.036),(.94,.018),(1.00,.006),(1.08,.002),(1.206,0)]
def st_(z):
    y0,yb,h,b=ip(z,SF_),ip(z,SB_),ip(z,HW_),ip(z,BO_); g=.15 if h>.22 else .15*(h/.22)**.9; m=(y0+yb)/2
    q=lambda f:g+(h-g)*f; hd=max(0,min(1,(z-.93)/.08)); r=.030*hd
    F=[(0,y0),(g*.955,y0-.002+r*.10),(q(.13),y0+.004-b*.12+r*.22),(q(.40),y0-b*.80+r*.40),(q(.66),y0-b+r*.75),(q(.92),y0-b*.55+.010+r*1.5),(h,(y0-b*.55+m)/2+.012+r*.8)]
    return F+[(0,yb),(g*.80,yb),(q(.22),yb-.008-r*.2),(q(.58),yb-.026-r*.3),(q(.90),yb-.052*(1-.4*hd)),(h,(yb-.052+m)/2+.006)]
SKN=[(-1.5,.06),(-1,.12),(-.5,.2),(0,.24),(.5,.2),(1,.12),(1.5,.06)]
def srow(z):
    g=min(.018,(z-.385)*.5,(1.206-z)*.5); T=[(st_(z+g*k),w) for k,w in SKN]; return [(sum(t[i][0]*w for t,w in T),sum(t[i][1]*w for t,w in T)) for i in range(13)]
def sface(cx,dx,z,l=0.): P=srow(z)[:7]; y=float(np.interp(abs(dx),[p[0] for p in P],[p[1] for p in P])); return (cx+dx,y-l*.92,z+l*.38)
FO=lambda c:Vector((0,-1,.35))
CU=[(-.352,.420,.420,.418,.420,.428,.430,.405),(-.342,.452,.451,.448,.452,.462,.463,.430),(-.328,.472,.470,.466,.472,.484,.486,.450),(-.300,.481,.479,.475,.486,.502,.505,.466),(-.255,.482,.480,.476,.492,.510,.513,.474),(-.20,.473,.471,.466,.484,.503,.506,.470),(-.14,.456,.454,.449,.468,.488,.492,.458),(-.08,.434,.432,.427,.447,.468,.472,.440),(-.02,.410,.408,.403,.423,.446,.450,.420),(.04,.386,.384,.379,.398,.420,.424,.396),(.10,.362,.360,.355,.368,.386,.390,.366),(.150,.345,.343,.340,.346,.356,.360,.345)]
XC=(0,.150,.164,.180,.203,.236,.2510)
def cz2(x,y): return float(np.interp(abs(x),XC,[float(np.interp(y,[q[0] for q in CU],[q[k+1] for q in CU])) for k in range(7)]))
def shrink(P,d):
    c=np.mean(P,0); return [tuple(c+(np.array(p)-c)*(1-d/max(.02,np.linalg.norm(np.array(p)-c)))) for p in P]
def honey(put,out,lim,v0,v1,a=.0250,w=.0009,cx=0.):
    """hexagon cells of side a; every edge once, cut at the border"""
    h=a*math.sqrt(3); E=set()
    for i in range(-9,10):
        for j in range(-2,40):
            x0=1.5*a*i; v=v0+h*(j+(i%2)*.5); H=[(round(x0+a*math.cos(pi/3*k),5),round(v+a*math.sin(pi/3*k),5)) for k in range(6)]
            for k in range(3): E.add((H[k],H[k+1]))
            for k in range(3,6): E.add((H[(k+1)%6],H[k]))
    done=set()
    for p,q in E:
        k=(round(p[0]+q[0],3),round(p[1]+q[1],3))
        if k in done: continue
        done.add(k); p,q=np.array(p),np.array(q); T=[t for t in np.linspace(0,1,9) if abs((p+(q-p)*t)[0])<=lim and v0<=(p+(q-p)*t)[1]<=v1]
        if len(T)<3: continue
        a_,b_=p+(q-p)*T[0],p+(q-p)*T[-1]; e=(b_-a_)/np.linalg.norm(b_-a_); n=np.array((-e[1],e[0]))*w
        skin("InteriorTrim",[[put(*(cx+c[0] if m==0 else c[1] for m in (0,1))) for c in (g-n,g+n)] for g in (a_,b_)],out,60)
def sportseat(cx):
    Z=[.385,.40,.43,.47,.51,.56,.62,.68,.74,.80,.84,.88,.91,.935,.96,.985,1.01,1.04,1.07,1.10,1.13,1.155,1.175,1.190,1.200,1.206]; R=[]
    for z in Z: P=srow(z); f,b=P[:7],P[7:]; R.append([(cx-x,y,z) for x,y in f[:0:-1]]+[(cx+x,y,z) for x,y in f]+[(cx+x,y,z) for x,y in b[::-1]]+[(cx-x,y,z) for x,y in b[1:]])
    add_bm("Seats",loft(R),False,78)
    for s in (1,-1):   # piping along the bolsters, seam of the head restraint
        skin("InteriorTrim",[[sface(cx,s*(srow(z)[1][0]+.0035+e),z,.0018) for e in (-.0014,.0014)] for z in (.47,.52,.58,.64,.70,.76,.82,.88,.915,.94,.965)],FO,60)
    skin("InteriorTrim",[[sface(cx,x,.972+e,.0018) for x in np.linspace(-.118,.118,9)] for e in (-.0011,.0011)],FO,60)
    # honeycomb: fine stitched cells inside the centre insert
    honey(lambda x,z:sface(cx,x,z,.0012),FO,.126,.50,.915); honey(lambda x,y:(cx+x,y,cz2(x,y)+.0010),UPV,.126,-.292,.04)
    # head restraint pad and the angular openings beside it
    for s in (1,-1):
        SL_=[(.0960,1.0000),(.1000,.9560),(.1950,.9200),(.2030,.9330),(.1180,1.0020)]
        for part,k,l in (("InteriorTrim",0,.0016),("Shadow",.0040,.0030)):
            Q=[(s*x,z) for x,z in shrink(SL_,k)]; zs=sorted({round(q[1],4) for q in Q}); R=[]
            for z in [zs[0]+1e-4]+[z for z in zs[1:-1]]+[zs[-1]-1e-4]:
                X=[a+(c_-a)*(z-b)/(e-b) for (a,b),(c_,e) in zip(Q,Q[1:]+Q[:1]) if (b-z)*(e-z)<=0 and abs(b-e)>1e-9]; R.append([sface(cx,x,z,l) for x in np.linspace(min(X),max(X),4)])
            skin(part,R,FO,60)
            Rb=[[(q[0],float(np.interp(abs(q[0]-cx),[p[0] for p in srow(z)[7:]],[p[1] for p in srow(z)[7:]]))+l,z) for q in r] for r,z in zip(R,[r[0][2] for r in R])]; skin(part,Rb,lambda c:Vector((0,1,0)),60)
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
    honey(lambda x,z:rface(x,z,.0012),FO,.106,.54,.925,cx=s*.331); honey(lambda x,y:(x,y,rcz(x,y)+.0010),UPV,.136,.63,.95,cx=s*.345)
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
SHELF=[(1.3190,1.0400,.592),(1.360,1.0480,.590),(1.50,1.0440,.572),(1.60,1.0360,.550),(1.70,1.0180,.520),(1.762,1.0040,.480)]
add_bm("Interior",loft([[(-w,y,z-.015),(w,y,z-.015),(w,y,z),(-w,y,z)] for y,z,w in SHELF]),False,30)
def shz(y): return ip(y,[(q[0],q[1]) for q in SHELF])
for s in (1,-1): skin("InteriorTrim",[[(s*(ip(y,[(a,w) for a,_,w in SHELF])-.030+e),y,shz(y)+.0008) for e in (-.0010,.0010)] for y in (1.33,1.36,1.50,1.60,1.70,1.745)],UPV,60)
rbox((0,1.690,shz(1.690)+.0060),(.140,.030,.012),.003,"Trim")
rbox((0,.02,.235),(1.319,1.99,.020),0,"Trim")
for s in (1,-1): add_bm("Interior",loft([[(s*.660,y,.216),(s*.836,y,.226),(s*.832,y,.318),(s*.708,y,.322),(s*.694,y,.314),(s*.684,y,.250)] for y in (-.735,.930)]),False,28); add_bm("Interior",loft([[(s*.660,y,.216),(s*.770,y,.222),(s*.768,y,.318),(s*.708,y,.322),(s*.694,y,.314),(s*.684,y,.250)] for y in (-.930,-.735)]),False,28)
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
yfr=lambda x:ip(abs(x),[(0,-.361),(.17,-.357),(.26,-.351),(.35,-.342),(.42,-.329),(.50,-.309),(.55,-.298)]); ysf=lambda x:ip(abs(x),[(0,-.086),(.30,-.076),(.45,-.059),(.55,-.044)])-.002
YR=[-.088,-.02,.08,.18,.28,.40,.52,.60,.676,.75,.82,.90,.98,1.06,1.13,1.19]; WR_=lambda y:ip(y,[(.69,.536),(.95,.543),(1.15,.549),(1.25,.546),(1.2502,.503),(1.31,.493),(1.40,.478)])
skin("Interior",[[(x*WR_(y),y,min(lzz(x*WR_(y),y),lzz(x*WR_(y),max(y,.71)))) for x in XX] for y in YR],DN,50)
skin("Interior",[[(lambda X,Y:(X,Y,lzz(X,Y)))(x*ip(t,[(0,.545),(1,.532)]),yfr(x*.545)+(ysf(x*.532)-yfr(x*.545))*t) for x in XX] for t in (0,.2,.45,.7,1)],DN,50)
_gl=np.array(max(PD["glassB"]["loops"],key=len),float)
# upright lip round the opening of the glass panel
# (closed lining: this car has no glass roof); its rear end turns up to the edge of the rear window
_yg=lambda x:(lambda q:min(q) if q else 1.235)([a[1]+(b[1]-a[1])*(abs(x)-a[0])/(b[0]-a[0]) for a,b in zip(_gl,np.roll(_gl,-1,0)) if (a[0]-abs(x))*(b[0]-abs(x))<=0 and a[0]!=b[0]])
skin("Interior",[[(x*.549,1.19,lzz(x*.549,1.19)),(x*.546,_yg(x*.546*RSKX)-.016,(undr(x*.546,_yg(x*.546*RSKX)-.016) or 1.28)-.0280),(x*.546,_yg(x*.546*RSKX)+.032,(undr(x*.546,_yg(x*.546*RSKX)+.032) or 1.27)-.0215)] for x in XX],DN,50)
#---- one trim for windscreen pillar, roof edge and rear pillar
_A=[Vector(p) for p in ((.690,-.850,.960),(.676,-.750,1.004),(.659,-.625,1.072),(.644,-.562,1.105),(.631,-.499,1.139),(.618,-.437,1.172),(.604,-.373,1.204),(.590,-.310,1.235),(.562,-.250,1.267),(.545,-.150,1.300),(.534,-.045,1.330),(.541,.08,1.343),(.534,.23,1.355),(.530,.457,1.358),(.530,.62,1.354),(.538,.75,1.341),(.543,.95,1.318),(.549,1.15,1.287),(.546,1.275,1.261),(.512,1.41,1.243),(.486,1.516,1.207),(.491,1.636,1.169),(.494,1.755,1.129),(.490,1.87,1.090))]
_B=[Vector(p) for p in ((.752,-.665,.932),(.749,-.605,.980),(.729,-.569,1.030),(.716,-.509,1.063),(.703,-.451,1.094),(.691,-.392,1.124),(.678,-.334,1.155),(.665,-.275,1.182),(.653,-.213,1.206),(.642,-.151,1.227),(.630,-.06,1.250),(.6185,.10,1.272),(.6145,.24,1.282),(.614,.46,1.281),(.6155,.62,1.274),(.618,.75,1.261),(.624,.93,1.238),(.643,1.10,1.196),(.652,1.25,1.165),(.655,1.36,1.134),(.667,1.435,1.097),(.690,1.50,1.050),(.676,1.68,1.026),(.640,1.84,1.006))]
# rear pillar of this car: from the edge of the rear glass down to the side skin
def gedge(y): q=[abs(a[0]+(b[0]-a[0])*(y-a[1])/(b[1]-a[1])) for a,b in zip(_gl,np.roll(_gl,-1,0)) if (a[1]-y)*(b[1]-y)<=0 and a[1]!=b[1]]; return max(q)/RSKX
_k=[(a,b) for a,b in zip(_A,_B) if a.y<1.12]; _A=[a for a,b in _k]; _B=[b for a,b in _k]
for y in (1.19,1.25,1.33,1.42,1.51,1.60,1.69,1.76):
    yy=min(max(y,1.235),1.770); xa=gedge(yy)-.004 if y>1.2 else .549; za=(undr(xa,y) or 1.2)-.016; zb_=max(ip(y,[(1.19,1.165),(1.33,1.095),(1.42,1.050),(1.51,1.034),(1.76,1.000)]),1.0); zb_=min(zb_,za-.012); _A.append(Vector((xa,y,za))); _B.append(Vector((min((outx(y,zb_) or .74)-.022,.735),y,zb_)))
say("rear pillar",[tuple(np.round(a,3))+tuple(np.round(b,3)) for a,b in zip(_A[-8:],_B[-8:])])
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
for r in RT:      # RS3: everything stays under its own skin and glass
    for p in r:
        h=SKIN.ray_cast(Vector((p.x,p.y,p.z-.12)),Vector((0,0,1)),.4)
        if h[0] and p.z>h[0].z-.0150: p.z=h[0].z-.0150
_li=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
for s in (1,-1):
    INC=lambda c:_cab(c)-c; skin("Interior",[[(s*p.x,p.y,p.z) for p in r] for r in RT],INC,55)
    # joint to the lining (closed upwards), rear quarter pillar, sail panel, side walls
    skin("Interior",[[(s*r[0].x,r[0].y,r[0].z),(s*(r[0].x-.001),r[0].y,max(r[0].z+.0015,min(r[0].z+.05,(undr(r[0].x-.004,r[0].y) or r[0].z+(.0075 if r[0].y<-.60 else .02))-.0105-.012*ip(r[0].y,[(1.05,0),(1.16,1)]))))] for r in RT],lambda c:Vector((-s,0,0)),55)
    skin("Interior",[[(s*(x0-.012),y0,z),(s*(x0-.017),(y0+y1)/2,z),(s*(x1-.012),y1,z)] for z,x0,y0,x1,y1 in ((1.205,.640,1.028,.642,1.140),(1.156,.663,1.052,.661,1.137),(1.109,.687,1.076,.683,1.158),(1.060,.708,1.096,.704,1.182),(1.016,.722,1.110,.716,1.200))],lambda c:Vector((-s,0,0)),50)
    skin("Interior",[[(s*x,(-.929 if y<-.9 and z<.33 else y),z) for z in (.3215,.55,.80,.948 if y>-.75 else .940 if y>-.85 else .845)] for x,y in ((.712,-.6435),(.705,-.672),(.703,-.72),(.7035,-.80),(.7035,-.975))],lambda c:Vector((-s,0,0)),40)
    skin("Interior",[[(s*.7035,y,min(.946,z1+.002)),(s*(x1),y,z1)] for y,x1,z1 in ((-.835,.715,.930),(-.76,.735,.942),(-.66,.750,.941),(-.6425,.752,.939))],UPV,40)
    xr=.688; skin("Interior",[[(s*x,(min(y,.932+(y-.93)*.05) if z<.33 else y),z) for z in (.3215,.60,1.000)] for x,y in ((.738,.9270),(xr+.004,.9285),(xr-.006,.950),(.655,.990),(.576,1.004),(.576,1.330))],lambda c:Vector((-s,-.6,0)),40)
    skin("Interior",[[(s*a,y,1.000),(s*b,y2,1.004)] for a,y,b,y2 in ((.735,.9270,.738,.9270),(.690,.9290,.734,.932),(.680,.950,.722,.960),(.655,.988,.722,1.01),(.576,1.004,.720,1.05),(.576,1.330,.716,1.12))],UPV,40)
    skin("Interior",[[(s*.574,y,z0),(s*b,y2,z2)] for y,z0,b,y2,z2 in ((1.30,1.0010,.717,1.10,1.005),(1.325,1.041,.713,1.22,1.018),(1.40,1.0495,.700,1.32,1.024),(1.50,1.0455,.680,1.46,1.026),(1.60,1.0375,.655,1.58,1.012),(1.70,1.0195,.600,1.68,.998))],UPV,50)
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

for k_,m_ in ms.items():
    m_.v[_n0.get(k_,0):]=[(p[0]*RSKX,p[1],p[2]) for p in m_.v[_n0.get(k_,0):]]
SKIN=_SK0
exec(open(D+"/cabrs3.py").read())
