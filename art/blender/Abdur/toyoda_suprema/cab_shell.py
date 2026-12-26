# cab_shell.py (Suprema): floor, toe board, sills, bulkhead, brace, cargo deck, belts, roof lining, mirror
tag('floor')
rbox((0,.110,.2210),(1.360,1.500,.020),0,"Trim")
add_bm("Trim",loft([[(q*.690,-.560,.2300),(q*.690,-.600,.2400),(q*.690,-.690,.3500),(q*.690,-.700,.5200),(q*.690,-.712,.5200),(q*.690,-.702,.3400),(q*.690,-.612,.2200)] for q in (-1,1)]),False,20)
for s in (1,-1):
    add_bm("Interior",loft([[(s*.665,y,.2150),(s*.835,y,.2250),(s*.832,y,.2640),(s*.712,y,.2670),(s*.700,y,.2600),(s*.690,y,.2320)] for y in (-.430,.800)]),False,28); rbox((s*.770,.180,.2675),(.070,.620,.0040),.0015,"InteriorTrim"); rbox((s*.770,.180,.2705),(.012,.170,.0022),0,"Ambient")
    skin("Interior",[[(s*x,y,z) for z in (.2300,.40,.60,.76)] for x,y in ((.704,-.425),(.694,-.470),(.688,-.560),(.688,-.700))],lambda c,s=s:Vector((-s,0,0)),40)
    x0,x1,ya,yb=.150,.645,-.500,.030; Q=rcorner([(s*x0,ya),(s*x1,ya),(s*x1,yb),(s*x0,yb)],.040,5); z=.2312; mx,my=s*(x0+x1)/2,(ya+yb)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
    plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("Accents",[[(x,y,z+.0126) for x,y in q_(.965,.945)],[(x,y,z+.0126) for x,y in q_(.952,.925)]],UPV,60,True)
rbox((XS,-.270,.2445),(.180,.130,.0040),.0015,"Trim"); [rbox((XS,-.315+k*.0225,.2470),(.150,.0060,.0022),0,"InteriorTrim") for k in range(5)]
#---- wall behind the seats, shelf, strut brace, cargo deck
tag('bench')
rbox((0,.8440,.4430),(1.380,.0180,.424),0,"Trim"); add_bm("Interior",loft([[(-w,y,z),(w,y,z),(w,y,z+.016),(-w,y,z+.016)] for y,z,w in ((.8340,.6560,.700),(.9700,.6560,.700),(.9800,.6560,.545),(1.0300,.6460,.545))]),False,30)
skin("Accents",[[(x,.8500+e,.6728) for x in (-.66,.66)] for e in (-.0012,.0012)],UPV,60)
add_bm("Interior",loft([[(-.545,y,z),(.545,y,z),(.545,y,z+.016),(-.545,y,z+.016)] for y,z in ((1.0300,.5520),(1.6900,.5540))]),False,30); skin("Interior",[[(x,1.0320,z) for x in (-.545,.545)] for z in (.5670,.6560)],BKV,30)
skin("Trim",[[(x*.520,y,.5695+.0025*(y-1.03)) for x in (-1,1)] for y in (1.060,1.640)],UPV,40); [skin("Interior",[[(x*.505,yy+e,.5712+.0025*(yy-1.03)) for x in (-1,1)] for e in (-.004,.004)],UPV,60) for yy in np.linspace(1.10,1.60,11)]
for s in (1,-1):
    skin("Interior",[[(s*.5450,y,.5650),(s*.5450,y,.7300),(s*.5600,y,.7450),(s*(min(outx(y,.77) or .80,.86)-.030),y,.7600),(s*(min(outx(y,.86) or .74,.80)-.028),y,.8600)] for y in (1.030,1.15,1.30,1.45,1.60,1.690)],lambda c,s=s:Vector((-s,0,.6)),40)
    rbox((s*.4850,1.120,.5900),(.030,.050,.012),.003,"Chrome"); rbox((s*.4850,1.570,.5915),(.030,.050,.012),.003,"Chrome")
skin("Interior",[[(x*w,y,z) for x in (-1,-.5,0,.5,1)] for y,z,w in ((1.6900,.5700,.56),(1.7000,.7000,.62),(1.7300,.7600,.66),(1.7600,.7900,.640))],lambda c:Vector((0,-1,.3)),40)
for s in (1,-1): skin("Interior",[[(s*x,y,z) for y in (.835,.93,1.031)] for x,z in ((.700,.656),(.712,.74),(.735,.875))],lambda c,s=s:Vector((-s,0,.2)),40); skin("Interior",[[(s*x,1.031,z) for x in (.545,.715)] for z in (.640,.752)],lambda c:Vector((0,-1,0)),40)
for s in (1,-1): skin("Interior",[[(s*.7350,y,.255+(np.interp(y,[.13,.38,.49,.546,.615,.668,.705,.7051],[.258,.297,.317,.334,.370,.417,.459,.530])-.255)*t) for y in (.13,.25,.38,.49,.546,.615,.668,.705,.725,.800)] for t in (0,.5,1)],lambda c,s=s:Vector((-s,0,0)),40)
tube_("InteriorTrim",[(-.6260,1.0000,.7900),(-.560,.9900,.8000),(.560,.9900,.8000),(.6260,1.0000,.7900)],.0160,14)
for s in (1,-1):
    tube_("InteriorTrim",[(s*.520,.9900,.7950),(s*.060,1.0000,.6800)],.0110,12); rbox((s*.6420,1.0000,.7850),(.030,.080,.070),.006,"Trim"); add_bm("Chrome",lathe((s*.6270,1.0000,.7900),(-s,0,0),[(.0095,-.004),(.0095,.006),(.0070,.008)],6,False,True),False,30)
rbox((0,1.0000,.6790),(.150,.040,.014),.004,"Trim")
#---- belts
tag('pillar'); OFFC=Vector((0,-.0130,0))
for s in (1,-1):
    X=lambda z,k:(min(outx(.800+k,z) or .80,.80)-.030); zz=(.270,.45,.62,.78,.88,.98,1.06,1.120); xx=[min(X(z,0),X(z,.05),.704 if z<.8 else 9) for z in zz]
    add_bm("Interior",loft([[(s*x,.7720,z),(s*(x-.006),.7800,z),(s*(x-.006),.8480,z),(s*x,.8560,z),(s*(x+.018),.8560,z),(s*(x+.018),.7720,z)] for x,z in zip(xx,zz)]),False,40)
    bx=lambda z:float(np.interp(z,zz,xx))-.0105; add_bm("Accents",loft([[(s*bx(z),.7900,z),(s*bx(z),.8360,z),(s*(bx(z)-.0018),.8360,z),(s*(bx(z)-.0018),.7900,z)] for z in (.320,.45,.62,.78,.88,.98,1.050)]),False,30)
    rbox((s*(bx(1.055)-.004),.8130,1.0550),(.012,.066,.040),.004,"Trim"); rbox((s*(bx(1.055)-.012),.8130,1.0560),(.008,.056,.010),.002,"InteriorTrim"); rbox((s*(bx(.70)-.006),.8130,.7000),(.0050,.058,.026),.002,"InteriorTrim"); rbox((s*(bx(.30)),.8130,.2980),(.018,.056,.044),.004,"Trim")
OFFC=Vector((0,0,0))
#---- lining: inner copies of the skins round the glass
tag('roofin'); GLT=BVHTree.FromPolygons([Vector(p) for p in ms["Glass"].v],ms["Glass"].f)
def lining(n,keep,off_=.0145,part="Interior"):
    d=PD[n]; v=np.array(d["v"],float); nn=np.array(d["n"],float); o=0; acc=np.zeros_like(v); ns=d["nsurf"]
    kk=[tuple(np.round(p,4)) for p in v]; A={}
    for t in d["f"][:2*ns]:
        for i in t: A[kk[i]]=A.get(kk[i],np.zeros(3))+nn[o]; o+=1
    surf=[t for t in d["f"][:2*ns] if keep(np.abs(v[list(t)].mean(0))*[1,0,0]+v[list(t)].mean(0)*[0,1,1])]; us_=sorted({i for t in surf for i in t}); m={i:k for k,i in enumerate(us_)}; N={i:A[kk[i]]/(np.linalg.norm(A[kk[i]])+1e-9) for i in us_}; P={}
    for i in us_:
        q=v[i]-N[i]*off_; h=SKIN.ray_cast(Vector(v[i]-N[i]*.002),Vector(-N[i]),off_+.004); P[i]=q if h[0] is None else np.array(h[0])-N[i]*.004
    ms[part].add([tuple(P[i]) for i in us_],[tuple(-N[i]) for t in surf for i in t[::-1]],[tuple(m[i] for i in t[::-1]) for t in surf],False); say("lining",n,len(surf))
lining("roof",lambda c:True); lining("ditch",lambda c:True); lining("quarter",lambda c:c[2]>.80 and .86<c[1]<1.72 or c[2]>1.0 and c[1]<1.72); lining("pillar",lambda c:c[2]>.862,.0125,"Trim"); lining("wborder",lambda c:c[1]>-.46,.0090,"Trim"); tag("hatchin"); lining("hborder",lambda c:c[1]<1.72,.0090,"Trim"); tag("roofin")
def undr(x,y): h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else 1.2
lz=lambda x,y:undr(x,y)-.0155
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_a=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_a+(x-cx_a)*k,cy_+(y-cy_)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
_a,_b=lz(0,.02),lz(0,.21); lc=lambda x,y:_a+(_b-_a)*(y-.02)/.19-.004
rplate("Interior",rcorner([(-.085,.015),(.085,.015),(.095,.200),(-.095,.200)],.020,4),-.002,.020,zf=lc)
for s in (1,-1): rplate("InteriorTrim",rcorner([(s*.024,.035),(s*.068,.035),(s*.070,.085),(s*.024,.085)],.008,3),.019,.0222,.96,zf=lc); rplate("InteriorTrim",rcorner([(s*.026,.100),(s*.062,.100),(s*.062,.118),(s*.026,.118)],.004,2),.019,.0235,.92,zf=lc)
rplate("Accents",rcorner([(-.012,.140),(.012,.140),(.012,.156),(-.012,.156)],.003,2),.019,.0232,.92,zf=lc)
for s in (1,-1):      # sun visors
    Q=rcorner([(s*.120,.012),(s*.450,.040),(s*.450,.170),(s*.120,.160)],.016,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.285+(x-s*.285)*.985,.095+(y-.095)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35); Q=rcorner([(s*.215,.055),(s*.345,.064),(s*.345,.130),(s*.215,.125)],.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
tag('mirrorin'); MCc=Vector((0,-.1500,1.0750)); Q=rcorner([(-.108,-.026),(.108,-.026),(.117,.026),(-.117,.026)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
gzz=lambda y:undr(0,y); tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.036,.022))),(0,-.190,gzz(-.190)-.020)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0050),(1,.0050),(.86,d),(-.86,d))] for y,w,d in ((-.235,.030,.018),(-.195,.046,.024),(-.140,.054,.026),(-.095,.056,.022))]),False,35)
