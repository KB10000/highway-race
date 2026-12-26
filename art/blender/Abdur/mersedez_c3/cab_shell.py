# cab_shell.py (Mersedez C3): floor, toe board, sills, wheel houses, shelf, boot lining, middle pillars and belts, roof lining, visors, mirror
tag('floor'); Z0=FLZ
rbox((0,.165,Z0-.015),(1.290,1.560,.020),0,"Trim")
add_bm("Interior",loft([[(q*.690,-.560,Z0-.012),(q*.690,-.640,Z0),(q*.690,-.722,.3950),(q*.690,-.738,.5700),(q*.690,-.752,.5700),(q*.690,-.737,.3850),(q*.690,-.652,Z0-.022)] for q in (-1,1)]),False,20)
add_bm("Interior",loft([[(x,y,z) for x,z in ((-.150,Z0-.006),(-.120,.3700),(-.080,.4050),(.080,.4050),(.120,.3700),(.150,Z0-.006))] for y in (.440,.660)]),False,40)      # tunnel in the rear foot room
for s in (1,-1):
    for ya,yb in ((-.752,.900),): add_bm("Interior",loft([[(s*.640,y,Z0-.020),(s*.8000,y,Z0-.020),(s*.7980,y,.3250),(s*.722,y,.3290),(s*.704,y,.3200),(s*.692,y,.2900)] for y in (ya,yb)]),False,28); m=(ya+yb)/2+(.06 if ya<0 else -.02); l=(yb-ya)*.68; rbox((s*.7600,m,.3295),(.056,l,.0040),.0015,"InteriorTrim"); rbox((s*.7600,m,.3322),(.010,l*.28,.0022),0,"Ambient")
    skin("Interior",[[(s*x,y,z) for z in (Z0-.02,.42,.60,.80,.880)] for x,y in ((.700,-.660),(.692,-.682),(.686,-.700),(.686,-.750))],lambda c,s=s:Vector((-s,0,0)),40)
    for y0,y1,x0,x1 in ((-.600,-.190,.150,.630),(.440,.625,.160,.630)):
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=Z0-.0045; mx,my=s*(x0+x1)/2,(y0+y1)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
        plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("InteriorTrim",[[(x,y,z+.0126) for x,y in q_(.965,.945)],[(x,y,z+.0126) for x,y in q_(.952,.925)]],UPV,60,True)
rbox((XS,-.390,Z0+.0090),(.180,.130,.0040),.0015,"Trim"); [rbox((XS,-.435+k*.0225,Z0+.0115),(.150,.0060,.0022),0,"InteriorTrim") for k in range(5)]
# corner between the dash end and the windscreen pillar, ahead of the door
def _xo(y,z=.90): return min(.750,(outx(y,z) or .78)-.026)
DZ=lambda y:ip(y,[(p[0],p[1]) for p in prof(.655)[:5]])
for s in (1,-1):
    Yc=(-.80,-.76,-.72,-.68,-.655)
    skin("Interior",[[(s*.655,y,DZ(y)-.004),(s*.690,y,DZ(y)-.006),(s*_xo(y),y,.905),(s*(_xo(y,.95)+.004),y,.955)] for y in Yc],lambda c,s=s:Vector((-s*.4,.3,1)),40)
#---- wheel houses and rear sides behind the doors
tag('bench')
WH=lambda y:.317+math.sqrt(max(.0004,.425**2-(y-1.38)**2))
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.2)); Y=(.930,.960,1.00,1.05,1.11,1.18,1.26,1.34,1.42)
    skin("Interior",[[(s*.596,y,z) for z in (Z0-.02,.45,.60,WH(y) if WH(y)>.62 else .62)]+[(s*.640,y,max(WH(y),.62)+.020),(s*min(.800,(outx(y,max(WH(y),.62)+.02) or .85)-.022),y,max(WH(y),.62)+.022)] for y in Y[1:]],INW,40)
    skin("Interior",[[(s*x,.958,z) for z in (Z0-.02,.45,.64)] for x in (.596,.700,.800)],lambda c:Vector((0,-1,0)),40)
    f_=lambda y,z:s*min(.752,(outx(y,z) or .82)-.030); skin("Interior",[[(f_(y,z),y,z) for z in (.755,.83,.90,.96,1.000,1.030)] for y in (1.383,1.42,1.47,1.53)],INW,40)
#---- shelf
_gv=np.array(PD["rearglass"]["v"],float); _ye=lambda x:float(np.max(_gv[np.abs(np.abs(_gv[:,0])-min(abs(x),.62))<.035][:,1]))-.010
SHELF=[(1.4080,.655),(1.50,.650),(1.62,.625),(1.74,.585),(1.83,.545),(1.885,.470)]; SHELF=[(y,min(1.0480,under_(RGT,0,y,1.2,.016)),w) for y,w in SHELF]; shz=lambda y:ip(y,[(q[0],q[1]) for q in SHELF])
R=[]
for x in (-.645,-.60,-.54,-.46,-.36,-.24,-.12,0,.12,.24,.36,.46,.54,.60,.645):
    ye=_ye(x); r=[(x,1.4080+(ye-1.4080)*t,min(1.0480,under_(RGT,x,1.4080+(ye-1.4080)*t,1.2,.012))) for t in (0,.25,.5,.75,.92,1)]; R.append([(x,1.4080,r[0][2]-.02)]+r+[(x,ye+.002,max(r[-1][2],under_(RGT,x,ye-.002,1.2,.0035)))])
skin("Interior",R,UPV,50)
for s in (1,-1):
    skin("InteriorTrim",[[(s*(ip(y,[(a,w) for a,_,w in SHELF])-.030+e),y,shz(y)+.0008) for e in (-.0010,.0010)] for y in (1.43,1.50,1.62,1.74,1.82)],UPV,60)
    for r0,r1,p in ((.0620,.0590,"InteriorTrim"),(.0590,.0001,"Trim")): skin(p,[[(s*.400+r*math.cos(a),1.580+r*.75*math.sin(a),shz(1.58)+.0022) for a in np.linspace(0,2*pi,25)] for r in (r0,r1)],UPV,60)
    skin("Interior",[[(s*w,y,z),(s*max(w+.004,(outx(y,1.030) or .74)-.030),y,z+.006)] for y,z,w in SHELF[:-1]],UPV,50)
#---- boot lining
tag('hatchin')
BF=[(1.4200,.520),(1.780,.520),(1.800,.610),(2.180,.600),(2.270,.560)]
add_bm("Interior",loft([[(-w,y,.3950),(w,y,.3950),(w,y,.4100),(-w,y,.4100)] for y,w in BF]),False,30); skin("Trim",[[(x*(w-.030),y,.4112) for x in (-1,1)] for y,w in BF],UPV,40); [skin("Interior",[[(x*.450,yy+e,.4122) for x in (-1,1)] for e in (-.004,.004)],UPV,60) for yy in np.linspace(1.50,2.20,9)]
for s in (1,-1):
    rbox((s*.4500,1.560,.4190),(.030,.050,.012),.003,"Chrome"); rbox((s*.4500,2.120,.4190),(.030,.050,.012),.003,"Chrome")
    INW=lambda c,s=s:Vector((-s,0,.1)); ZT_=lambda y:ip(y,[(1.42,1.030),(1.79,1.030),(1.812,.950),(2.15,.820),(2.275,.660)]); XB=lambda y,z:min(ip(y,[(1.42,.530),(1.780,.530),(1.812,.625),(2.12,.605),(2.275,.545)])+(.0 if z<.72 else .030),(outx(y,z) or .82)-.045); skin("Interior",[[(s*XB(y,z),y,z) for z in [.405+(ZT_(y)-.405)*t for t in (0,.2,.4,.6,.8,1)]] for y in (1.42,1.60,1.780,1.812,1.92,2.02,2.12,2.20,2.275)],INW,44)
skin("Interior",[[(x*w,y,z) for x in (-1,-.5,0,.5,1)] for y,z,w in ((2.2700,.4050,.540),(2.2800,.5400,.545),(2.2850,.6300,.545))],lambda c:Vector((0,-1,.3)),40); rbox((0,2.2800,.6360),(.700,.034,.012),.003,"InteriorTrim"); skin("Trim",[[(x*.560,1.4240,z) for x in (-1,1)] for z in (.405,1.026)],lambda c:Vector((0,1,0)),40)
#---- pillars between the doors, belts
tag('pillar')
for s in (1,-1):
    XP=lambda z:min(ip(z,[(.30,.722),(.60,.716),(.93,.716),(.97,.712),(1.06,.676),(1.15,.636),(1.25,.590),(1.31,.560)]),(outx(.395,z) or .85)-.052)
    HW=lambda z:ip(z,[(.30,.046),(.90,.043),(1.0,.036),(1.31,.034)]); add_bm("Interior",loft([[(s*(XP(z)+.022),.394-HW(z)-.006,z),(s*(XP(z)+.004),.394-HW(z),z),(s*XP(z),.394-HW(z)+.008,z),(s*XP(z),.394+HW(z)-.008,z),(s*(XP(z)+.004),.394+HW(z),z),(s*(XP(z)+.022),.394+HW(z)+.006,z)] for z in (.3310,.45,.60,.75,.90,.95,1.00,1.06,1.12,1.18,1.25,1.31)]),False,40)
    BL=[(XP(z)-.004,.394,z) for z in (.380,.50,.65,.80,.92,.97,1.03,1.08,1.120)]
    add_bm("Trim",loft([[(s*x,y-.022,z),(s*x,y+.022,z),(s*(x-.0017),y+.022,z),(s*(x-.0017),y-.022,z)] for x,y,z in BL]),False,30)
    x=XP(1.125); rbox((s*(x-.0060),.394,1.1250),(.012,.050,.060),.004,"Trim"); rbox((s*(x-.0150),.394,1.1240),(.008,.052,.010),.002,"InteriorTrim"); x=XP(.78); rbox((s*(x-.0080),.394,.7800),(.0050,.056,.026),.002,"InteriorTrim"); rbox((s*(XP(.36)-.008),.394,.3650),(.018,.054,.044),.004,"Trim")
#---- lining: inner copies of the skins round the glass
tag('roofin')
def lining(n,keep,off_=.0145,part="Interior"):
    d=PD[n]; v=np.array(d["v"],float); nn=np.array(d["n"],float); o=0; ns=d["nsurf"]; kk=[tuple(np.round(p,4)) for p in v]; A={}
    for t in d["f"][:2*ns]:
        for i in t: A[kk[i]]=A.get(kk[i],np.zeros(3))+nn[o]; o+=1
    surf=[t for t in d["f"][:2*ns] if keep(np.abs(v[list(t)].mean(0))*[1,0,0]+v[list(t)].mean(0)*[0,1,1])]; us_=sorted({i for t in surf for i in t}); m={i:k for k,i in enumerate(us_)}; P={}
    for i in us_:
        N=A[kk[i]]/(np.linalg.norm(A[kk[i]])+1e-9); q=v[i]-N*off_; h=SKIN.ray_cast(Vector(v[i]-N*.002),Vector(-N),off_+.004); P[i]=q if h[0] is None else np.array(h[0])-N*.004; A[kk[i]]=N
    ms[part].add([tuple(P[i]) for i in us_],[tuple(-A[kk[i]]) for t in surf for i in t[::-1]],[tuple(m[i] for i in t[::-1]) for t in surf],False); say("lining",n,len(surf))
lining("roof",lambda c:True); lining("quarter",lambda c:(c[2]>.985 and c[1]<1.74 and c[1]>-.80) or (c[2]>.900 and -.86<c[1]<-.35))
tag("p_frameF"); lining("frameF",lambda c:c[2]>.930,.0100,"Trim"); tag("p_frameR"); lining("frameR",lambda c:c[2]>.985,.0100,"Trim"); tag("roofin")
def undr(x,y): h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else 1.3
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y): h=_l2.ray_cast(Vector((x,y,1.27)),Vector((0,0,1)),.3)[0]; return h.z if h else undr(x,y)-.0155
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_a=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_a+(x-cx_a)*k,cy_+(y-cy_)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
YO=-.075; _a,_b=lz(0,YO+.01),lz(0,YO+.19); lc=lambda x,y:_a+(_b-_a)*(y-YO-.01)/.18-.004; W_=lambda P:[(x,y+YO) for x,y in P]
rplate("Interior",rcorner(W_([(-.085,.008),(.085,.008),(.095,.200),(-.095,.200)]),.020,4),-.002,.020,zf=lc)
for s in (1,-1): rplate("InteriorTrim",rcorner(W_([(s*.024,.035),(s*.068,.035),(s*.070,.085),(s*.024,.085)]),.008,3),.019,.0222,.96,zf=lc); rplate("InteriorTrim",rcorner(W_([(s*.026,.100),(s*.062,.100),(s*.062,.118),(s*.026,.118)]),.004,2),.019,.0235,.92,zf=lc)
rplate("Accents",rcorner(W_([(-.012,.140),(.012,.140),(.012,.156),(-.012,.156)]),.003,2),.019,.0232,.92,zf=lc)
for s in (1,-1):
    Q=rcorner(W_([(s*.125,.010),(s*.470,.036),(s*.470,.170),(s*.125,.160)]),.016,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0; ym=YO+.095
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.297+(x-s*.297)*.985,ym+(y-ym)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35); Q=rcorner(W_([(s*.225,.055),(s*.365,.064),(s*.365,.130),(s*.225,.125)]),.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
for s,g_ in ((1,.70),(-1,.08),(-1,.70)):      # grab handles over the doors
    P=[]
    for t in np.linspace(0,1,11): y=g_+.19*t; q=min(1,6*t,6*(1-t)); x=.500; P.append((s*x,y,lz(x,y)-.004-.030*math.sin(q*pi/2)))
    tube_("Interior",P,[.0110 if i in(0,10) else .0082 for i in range(11)],8)
tag('mirrorin'); MCc=Vector((0,-.2900,1.2120)); Q=rcorner([(-.108,-.026),(.108,-.026),(.117,.026),(-.117,.026)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
gzz=lambda y:undr(0,y); tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.030,.018))),(0,-.325,gzz(-.325)-.020)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0050),(1,.0050),(.86,d),(-.86,d))] for y,w,d in ((-.365,.030,.018),(-.325,.046,.024),(-.275,.054,.026),(-.225,.056,.022))]),False,35)
