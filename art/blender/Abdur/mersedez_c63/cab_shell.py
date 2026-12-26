# cab_shell.py (Mersedez C63): floor, toe board, sills, rear sides, shelf, boot lining, pillars and belts, roof lining, visors, mirror
tag('floor')
rbox((0,.185,.2700),(1.278,1.570,.020),0,"Trim")
add_bm("Interior",loft([[(q*.711,-.560,.2700),(q*.711,-.640,.2820),(q*.711,-.722,.3800),(q*.711,-.738,.5800),(q*.711,-.752,.5800),(q*.711,-.737,.3700),(q*.711,-.652,.2620)] for q in (-1,1)]),False,20)
for s in (1,-1):
    add_bm("Interior",loft([[(s*.640,y,.2620),(s*.8110,y,.2620),(s*.8090,y,.3180),(s*.712,y,.3220),(s*.700,y,.3140),(s*.690,y,.2800)] for y in (-.752,.640)]),False,28); rbox((s*.7650,-.050,.3225),(.066,.760,.0040),.0015,"InteriorTrim"); rbox((s*.7650,-.050,.3253),(.012,.170,.0022),0,"Ambient")
    skin("Interior",[[(s*x,y,z) for z in (.2550,.42,.60,.80,.925)] for x,y in ((.712,-.662),(.700,-.682),(.692,-.700),(.692,-.750))],lambda c,s=s:Vector((-s,0,0)),40)
    for y0,y1,x0,x1 in ((-.600,-.190,.150,.630),(.420,.640,.110,.560)):
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=.2805; mx,my=s*(x0+x1)/2,(y0+y1)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
        plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("InteriorTrim",[[(x,y,z+.0126) for x,y in q_(.965,.945)],[(x,y,z+.0126) for x,y in q_(.952,.925)]],UPV,60,True)
rbox((XS,-.390,.2940),(.180,.130,.0040),.0015,"Trim"); [rbox((XS,-.435+k*.0225,.2965),(.150,.0060,.0022),0,"InteriorTrim") for k in range(5)]
# corner between the dash end and the windscreen pillar, ahead of the door
_xo=lambda y:min(.750,(outx(y,.95) or .78)-.024)
for s in (1,-1):
    skin("Interior",[[(s*.650,y,ip(y,[(-.86,.905),(-.765,.940),(-.66,.962)])),(s*.700,y,.956),(s*_xo(y),y,.950)] for y in (-.83,-.79,-.745,-.70,-.660)],lambda c,s=s:Vector((-s*.4,.3,1)),40)
    skin("Interior",[[(s*_xo(y),y,.950),(s*.704,y,ip(y,[(-.82,.952),(-.745,.972),(-.665,1.008)]))] for y in (-.83,-.79,-.745,-.70,-.660)],lambda c,s=s:Vector((-s,.2,-.3)),40)
#---- rear sides, with an armrest, a rib set and a speaker
tag('bench')
XR_=lambda y:ip(y,[(.590,.668),(.640,.640),(.700,.622),(.80,.612),(.95,.598),(1.05,.592),(1.405,.582)])
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.2)); Yr=(.590,.615,.640,.670,.700,.75,.80,.88,.95,1.05,1.15,1.28,1.405); xt=lambda y:min((outx(y,beltz(y)-.012) or .78)-.036,.714 if y>.672 else .684)
    skin("DoorCards",[[(s*(XR_(y)+a),y,z) for a,z in ((.004,.2750),(.002,.42),(0,.56),(0,.700),(.002,.800),(.004,.900),(.014,.940))]+[(s*(XR_(y)*.35+xt(y)*.65),y,beltz(y)-.030),(s*xt(y),y,beltz(y)-.018)] for y in Yr],INW,40)
    skin("DoorCards",[[(s*x,.5935,z) for x in (.7250,.750,.775)] for z in (.330,.60,.93)],lambda c:Vector((0,-1,0)),40)
    f=lambda y,z,d:(s*(XR_(y)-d),y,z); AR_=[[f(y,z,d) for z,d in ((.6050,-.002),(.6150,h*.8),(.6350,h),(.6550,h*.92),(.6620,h*.5),(.6620,-.002))] for y,h in ((.700,.004),(.725,.016),(.80,.020),(.90,.018),(.980,.012),(1.02,.003))]; add_bm("DoorCards",loft(AR_[::s]),False,40)
    skin("InteriorTrim",[[f(y,ip(y,[(.60,.884),(1.40,.872)])+q,.0010) for q in (-.0024,.0024)] for y in Yr[1:-1]],INW,60)
    for k in range(4): add_bm("InteriorTrim",loft([[f(.760+.075*k+.055*t+a,.7000+.1500*t,d+.0010) for a,d in ((-.0050,-.004),(-.0040,.0026),(.0040,.0026),(.0050,-.004))] for t in np.linspace(0,1,5)]),False,34)
#---- shelf
SHELF=[(1.4060,1.0360,.598),(1.50,1.0380,.600),(1.62,1.0380,.600),(1.74,1.0360,.590),(1.83,1.0320,.545),(1.895,1.0240,.440)]
add_bm("Interior",loft([[(-w,y,z-.015),(w,y,z-.015),(w,y,z),(-w,y,z)] for y,z,w in SHELF]),False,30); shz=lambda y:ip(y,[(q[0],q[1]) for q in SHELF])
for s in (1,-1):
    skin("InteriorTrim",[[(s*(ip(y,[(a,w) for a,_,w in SHELF])-.030+e),y,shz(y)+.0008) for e in (-.0010,.0010)] for y in (1.42,1.50,1.62,1.74,1.80)],UPV,60)
    for r0,r1,p in ((.0620,.0590,"InteriorTrim"),(.0590,.0001,"Trim")): skin(p,[[(s*.400+r*math.cos(a),1.580+r*.75*math.sin(a),shz(1.58)+.0022) for a in np.linspace(0,2*pi,25)] for r in (r0,r1)],UPV,60)
    skin("Interior",[[(s*w,y,z),(s*max(w+.004,(outx(y,1.045) or .74)-.030),y,min(z+.012,1.052))] for y,z,w in SHELF[:-1]],UPV,50)
#---- boot lining
tag('hatchin')
BF=[(1.4150,.500),(1.500,.500),(1.860,.500),(1.900,.560),(2.180,.560),(2.270,.520)]
add_bm("Interior",loft([[(-w,y,.4000),(w,y,.4000),(w,y,.4150),(-w,y,.4150)] for y,w in BF]),False,30); skin("Trim",[[(x*(w-.030),y,.4162) for x in (-1,1)] for y,w in BF],UPV,40); [skin("Interior",[[(x*.450,yy+e,.4172) for x in (-1,1)] for e in (-.004,.004)],UPV,60) for yy in np.linspace(1.50,2.20,9)]
for s in (1,-1): rbox((s*.4500,1.560,.4240),(.030,.050,.012),.003,"Chrome"); rbox((s*.4500,2.120,.4240),(.030,.050,.012),.003,"Chrome")
skin("Interior",[[(x*w,y,z) for x in (-1,-.5,0,.5,1)] for y,z,w in ((2.2700,.4100,.520),(2.2850,.5500,.530),(2.3000,.6750,.540))],lambda c:Vector((0,-1,.3)),40); rbox((0,2.2850,.6840),(.700,.040,.012),.003,"InteriorTrim"); skin("Trim",[[(x*.500,1.4180,z) for x in (-1,1)] for z in (.415,1.020)],lambda c:Vector((0,1,0)),40)
#---- pillars behind the doors, belts
tag('pillar')
for s in (1,-1):
    zz=(.3240,.50,.70,.86,.960); add_bm("Interior",loft([[(s*x,y0,z),(s*(x-.006),y0+.008,z),(s*(x-.006),.6560,z),(s*x,.6640,z),(s*(x+.030),.6640,z),(s*(x+.030),y0,z)] for x,z,y0 in ((.700,.300,.590),(.695,.50,.590),(.692,.70,.590),(.692,.86,.590),(.694,.960,.588))]),False,40)
    PB=[(.7060,.6050,.955),(.7060,.6030,1.010),(.6860,.6010,1.060),(.6440,.6030,1.150),(.6000,.6080,1.225),(.5740,.6110,1.258)]
    PB=[(min(x,(outx(y,z) or .8)-.034),y,z) for x,y,z in PB]; add_bm("Interior",loft([[(s*(x+.010),y-.036,z),(s*x,y-.026,z),(s*x,y+.026,z),(s*(x+.010),y+.036,z)] for x,y,z in PB]),False,40)
    bx=lambda z:ip(z,[(.30,.6900),(.70,.6815),(.955,.6815)]+[(q[2],q[0]-.0040) for q in PB[1:]]); BL=[(bx(z),y,z) for z,y in ((.360,.620),(.60,.620),(.80,.620),(.955,.615),(1.010,.605),(1.060,.602),(1.100,.602))]
    add_bm("Trim",loft([[(s*(x-.0045),y-.022,z),(s*(x-.0045),y+.022,z),(s*(x-.0062),y+.022,z),(s*(x-.0062),y-.022,z)] for x,y,z in BL]),False,30)
    rbox((s*(bx(1.105)-.0060),.6020,1.1050),(.012,.050,.060),.004,"Trim"); rbox((s*(bx(1.105)-.0150),.6020,1.1040),(.008,.052,.010),.002,"InteriorTrim"); rbox((s*(bx(.76)-.0080),.6200,.7600),(.0050,.056,.026),.002,"InteriorTrim"); rbox((s*.6860,.6200,.3450),(.018,.054,.044),.004,"Trim")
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
lining("roof",lambda c:True); lining("quarter",lambda c:c[2]>1.0 and c[1]<1.72); lining("surr",lambda c:True,.0120); lining("frame",lambda c:c[2]>1.02 and not (c[1]<-.41 and c[2]<1.09),.0110)
def undr(x,y): h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else 1.3
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y): h=_l2.ray_cast(Vector((x,y,1.255)),Vector((0,0,1)),.3)[0]; return h.z if h else undr(x,y)-.0155
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_a=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_a+(x-cx_a)*k,cy_+(y-cy_)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
YO=-.170; _a,_b=lz(0,YO+.01),lz(0,YO+.19); lc=lambda x,y:_a+(_b-_a)*(y-YO-.01)/.18-.004; W_=lambda P:[(x,y+YO) for x,y in P]
rplate("Interior",rcorner(W_([(-.085,.008),(.085,.008),(.095,.200),(-.095,.200)]),.020,4),-.002,.020,zf=lc)
for s in (1,-1): rplate("InteriorTrim",rcorner(W_([(s*.024,.035),(s*.068,.035),(s*.070,.085),(s*.024,.085)]),.008,3),.019,.0222,.96,zf=lc); rplate("InteriorTrim",rcorner(W_([(s*.026,.100),(s*.062,.100),(s*.062,.118),(s*.026,.118)]),.004,2),.019,.0235,.92,zf=lc)
rplate("Accents",rcorner(W_([(-.012,.140),(.012,.140),(.012,.156),(-.012,.156)]),.003,2),.019,.0232,.92,zf=lc)
for s in (1,-1):
    Q=rcorner(W_([(s*.125,.010),(s*.470,.036),(s*.470,.170),(s*.125,.160)]),.016,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0; ym=YO+.095
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.297+(x-s*.297)*.985,ym+(y-ym)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35); Q=rcorner(W_([(s*.225,.055),(s*.365,.064),(s*.365,.130),(s*.225,.125)]),.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
for s in (1,-1):      # grab handles over the doors
    P=[]
    for t in np.linspace(0,1,11): y=.06+.19*t; q=min(1,6*t,6*(1-t)); x=.500; P.append((s*x,y,lz(x,y)-.004-.030*math.sin(q*pi/2)))
    tube_("Interior",P,[.0110 if i in(0,10) else .0082 for i in range(11)],8)
tag('mirrorin'); MCc=Vector((0,-.3300,1.2050)); Q=rcorner([(-.108,-.026),(.108,-.026),(.117,.026),(-.117,.026)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
gzz=lambda y:undr(0,y); tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.030,.018))),(0,-.365,gzz(-.365)-.020)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0050),(1,.0050),(.86,d),(-.86,d))] for y,w,d in ((-.405,.030,.018),(-.365,.046,.024),(-.315,.054,.026),(-.265,.056,.022))]),False,35)
