#================================================================ SPORT SEATS: one-piece back with a built-in head restraint, diamond stitching
tag('seats')
SF_=[(.405,.225),(.50,.262),(.60,.300),(.70,.335),(.80,.366),(.90,.396),(1.00,.428),(1.05,.452),(1.075,.480)]
SB_=[(.405,.385),(.50,.430),(.60,.465),(.70,.495),(.80,.520),(.90,.535),(1.00,.540),(1.05,.530),(1.075,.504)]
HW_=[(.405,.235),(.47,.250),(.60,.258),(.75,.262),(.85,.258),(.95,.246),(1.00,.234),(1.04,.212),(1.06,.180),(1.075,.120)]
BO_=[(.405,.030),(.50,.056),(.62,.064),(.75,.056),(.85,.036),(.95,.016),(1.02,.004),(1.075,0)]
def st_(z):
    y0,yb,h,b=ip(z,SF_),ip(z,SB_),ip(z,HW_),ip(z,BO_); g=.15 if h>.22 else .15*(h/.22)**.9; m=(y0+yb)/2
    q=lambda f:g+(h-g)*f; hd=0; r=.030*hd
    F=[(0,y0),(g*.955,y0-.002+r*.10),(q(.13),y0+.004-b*.12+r*.22),(q(.40),y0-b*.80+r*.40),(q(.66),y0-b+r*.75),(q(.92),y0-b*.55+.010+r*1.5),(h,(y0-b*.55+m)/2+.012+r*.8)]
    return F+[(0,yb),(g*.80,yb),(q(.22),yb-.008-r*.2),(q(.58),yb-.026-r*.3),(q(.90),yb-.052*(1-.4*hd)),(h,(yb-.052+m)/2+.006)]
SKN=[(-1.5,.06),(-1,.12),(-.5,.2),(0,.24),(.5,.2),(1,.12),(1.5,.06)]
def srow(z):
    g=min(.018,(z-.405)*.5,(1.075-z)*.5); T=[(st_(z+g*k),w) for k,w in SKN]; return [(sum(t[i][0]*w for t,w in T),sum(t[i][1]*w for t,w in T)) for i in range(13)]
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
    Z=[.405,.42,.45,.50,.56,.62,.68,.74,.80,.86,.91,.95,.985,1.01,1.03,1.045,1.057,1.067,1.075]; R=[]
    for z in Z: P=srow(z); f,b=P[:7],P[7:]; R.append([(cx-x,y,z) for x,y in f[:0:-1]]+[(cx+x,y,z) for x,y in f]+[(cx+x,y,z) for x,y in b[::-1]]+[(cx-x,y,z) for x,y in b[1:]])
    add_bm("Seats",loft(R),False,78)
    for s in (1,-1):   # piping along the bolsters, seam of the head restraint
        skin("InteriorTrim",[[sface(cx,s*(srow(z)[1][0]+.0035+e),z,.0018) for e in (-.0014,.0014)] for z in (.47,.52,.58,.64,.70,.76,.82,.88,.93,.97,1.0)],FO,60)
    skin("InteriorTrim",[[sface(cx,x,.790+e,.0014) for x in np.linspace(-.146,.146,9)] for e in (-.0011,.0011)],FO,60)
    for x0 in (-.050,.050): skin("InteriorTrim",[[sface(cx,x0+e,z,.0012) for e in (-.0010,.0010)] for z in (.47,.55,.63,.71,.785)],FO,60)
    # small raised blank tag in the head restraint, hard back shell with map net frame
    Rb=[]
    for z in (.47,.51,.56,.62,.68,.74,.80,.84,.88): q=srow(z)[7:11]; Rb.append([(cx+e*x,y+.0035,z) for e,W_ in ((-1,q[:0:-1]),(1,q)) for x,y in W_])
    skin("Trim",Rb,lambda c:Vector((0,1,0)),50)
    byo=lambda x,z:float(np.interp(abs(x),[p[0] for p in srow(z)[7:]],[p[1] for p in srow(z)[7:]]))+.0030
    tube_("Interior",[(cx+x,byo(x,z)+.0045,z) for x,z in ((-.150,.500),(-.155,.60),(-.148,.700),(-.120,.716),(0,.720),(.120,.716),(.148,.700),(.155,.60),(.150,.500))],.0042,6)
    skin("Interior",[[(cx+x,byo(x,z)+.0030,z) for x in np.linspace(-.146,.146,7)] for z in (.500,.57,.64,.712)],lambda c:Vector((0,1,0)),60)
    n0={q:len(m.v) for q,m in ms.items()}
    R=[]
    for q in CU:
        y,h=q[0],q[1:]; k=ip(y,[(-.352,.40),(-.30,.72),(-.22,.92),(-.14,1)]); wx_=lambda x:x if x<.15 else .15+(x-.15)*k; f=[(wx_(x),z) for x,z in zip(XC,h)]; lo=.325 if y>-.335 else .352; b=[(wx_(.2505),lo+.020),(wx_(.236),lo),(.12,lo-.004)]
        R.append([(cx-x,y,z) for x,z in f[:0:-1]]+[(cx+x,y,z) for x,z in f]+[(cx+x,y,z) for x,z in b]+[(cx-x,y,z) for x,z in b[::-1]])
    add_bm("Seats",loft(R),False,56)
    for s in (1,-1): skin("InteriorTrim",[[(cx+s*(.1500+e),y,cz2(.1500,y)+.0010) for e in (-.0014,.0014)] for y in (-.332,-.30,-.255,-.20,-.14,-.08,-.02,.04,.09)],UPV,60)
    skin("InteriorTrim",[[(cx+x,y,cz2(x,y)+.0010) for x in np.linspace(-.146,.146,5)] for y in (-.3015,-.2995)],UPV,60)
    for y0 in (-.12,.0): skin("InteriorTrim",[[(cx+x,y,cz2(x,y)+.0010) for x in np.linspace(-.146,.146,5)] for y in (y0-.001,y0+.001)],UPV,60)
    for q,m in ms.items(): m.v[n0.get(q,0):]=[(p[0],p[1]+.105,p[2]+.035) for p in m.v[n0.get(q,0):]]
    head_(cx,1.086,1.236,.124,.492,.052)
for s in (1,-1): sportseat(s*XS)
n9={q:len(m.v) for q,m in ms.items()}
for s in (1,-1):
    cx=s*XS
    for q in (-.175,.175): rbox((cx+q,-.070,.2700),(.036,.480,.024),.004,"InteriorTrim"); rbox((cx+q,-.070,.2900),(.022,.430,.020),0,"Trim"); [rbox((cx+q,y,.2620),(.050,.034,.012),.003,"Trim") for y in (-.300,.160)]
    add_bm("Trim",loft([[(cx+x,y,z) for x,z in ((-.196,.302),(.196,.302),(.204,.3185),(-.204,.3185))] for y in (-.300,.170)]),False,30)
    add_bm("Trim",loft([[(s*(XS+.2515),y,z0),(s*(XS+.2640),y,z0+.004),(s*(XS+.2670),y,(z0+z1)/2),(s*(XS+.2620),y,z1-.004),(s*(XS+.2515),y,z1)] for y,z0,z1 in ((-.150,.342,.395),(-.125,.322,.425),(-.04,.318,.428),(.08,.322,.412),(.150,.340,.392))]),False,38)
    rbox((s*(XS+.2715),-.060,.392),(.009,.085,.014),.003,"InteriorTrim",32,-.10); rbox((s*(XS+.2715),.040,.395),(.009,.018,.046),.003,"InteriorTrim",32,-.25); button("InteriorTrim",(s*(XS+.2660),-.105,.358),(s,0,0),.0140,.0070,14)
    xb_=s*(XS-.262); add_bm("Trim",loft([[(xb_+a,y,z) for a,y in ((-.005,yy-.012),(.005,yy-.012),(.005,yy+.012),(-.005,yy+.012))] for z,yy in ((.330,.110),(.420,.100),(.440,.098))]),False,30); rbox((xb_,.0965,.4600),(.017,.034,.042),.003,"Trim"); rbox((xb_,.0965,.4817),(.012,.024,.0030),0,"Accents")

for q,m in ms.items():      # rails, side plates and buckles go with the cushion; seats themselves stay
    L=getattr(m,"_seat",set()); m.v[n9.get(q,0):]=[p if i in L else (p[0],p[1]+.105,p[2]+.018) for i,p in enumerate(m.v[n9.get(q,0):])]
