# cab_shell.py (BMV M44): floor, toe board, sills, wheel houses, shelf, boot lining, middle pillars and belts, roof lining, visors, mirror
tag('floor'); Z0=FLZ
rbox((0,-.090,Z0-.015),(1.290,1.500,.020),0,"Trim")
add_bm("Interior",loft([[(q*.640,-.800,Z0-.012),(q*.640,-.880,Z0),(q*.640,-.972,.3800),(q*.640,-.994,.5000),(q*.640,-1.030,.6100),(q*.640,-1.036,.6100),(q*.640,-.999,.5000),(q*.640,-.978,.3750),(q*.640,-.886,Z0-.012)] for q in (-1,1)]),False,20)
add_bm("Interior",loft([[(x,y,z) for x,z in ((-.140,Z0-.006),(-.110,.3600),(-.078,.3980),(.078,.3980),(.110,.3600),(.140,Z0-.006))] for y in (.436,.610)]),False,40)      # tunnel in the rear foot room
for s in (1,-1):
    for ya,yb in ((-.800,.640),): add_bm("Interior",loft([[(s*.640,y,Z0-.020),(s*.8000,y,Z0-.020),(s*.7980,y,.3250),(s*.722,y,.3290),(s*.704,y,.3200),(s*.692,y,.2900)] for y in (ya,yb)]),False,28); m=-.10; l=.90; rbox((s*.7600,m,.3295),(.056,l,.0040),.0015,"InteriorTrim"); rbox((s*.7600,m,.3322),(.010,l*.28,.0022),0,"Ambient")
    skin("Interior",[[(s*x,y,z) for z in (Z0-.02,.42,.52,.57,.600)] for x,y in ((.712,-.640),(.700,-.700),(.682,-.850),(.645,-.940),(.638,-.968))],lambda c,s=s:Vector((-s,0,0)),40)
    for y0,y1,x0,x1 in ((-.780,-.190,.185,.630),(.360,.580,.165,.630)):
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=Z0-.0045; mx,my=s*(x0+x1)/2,(y0+y1)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
        plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("InteriorTrim",[[(x,y,z+.0126) for x,y in q_(.965,.945)],[(x,y,z+.0126) for x,y in q_(.952,.925)]],UPV,60,True)
rbox((XS,-.480,Z0+.0090),(.180,.130,.0040),.0015,"Trim"); [rbox((XS,-.525+k*.0225,Z0+.0115),(.150,.0060,.0022),0,"InteriorTrim") for k in range(5)]
# corner between the dash end and the windscreen pillar, ahead of the door
def _xo(y,z=.90): return min(.760,(outx(y,z) or .80)-.030)
for s in (1,-1):
    skin("Interior",[[(s*.7268,y,min(.925+.030*t,wz_(.727,y,2))),(s*.745,y,min(.930+.030*t,wz_(.745,y,2))),(s*_xo(y,.95),y,min(.938+.022*t,wz_(_xo(y,.95),y,2)))] for y,t in ((-.850,0),(-.790,.45),(-.700,1),(-.640,1.1))],UPV,50)
    skin("Interior",[[(s*(x if z<.585 or x>.72 else .7268),-.640,z) for x in (.700,.7268,.733)] for z in (.330,.45,.580,.594,.75,.90,.925)],lambda c:Vector((0,1,0)),40)
#---- rear sides behind the doors
tag('bench')
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,-.3,.2)); f_=lambda y,z:s*min(.752,(outx(y,z) or .82)-.032)
    skin("Interior",[[(s*.7010,y,z) for z in (Z0-.02,.40,.46)] for y in (.600,.80,.975)],INW,40)
    skin("Interior",[[(f_(y,z),y,z) for z in (lambda a:[a+(1.004-a)*t for t in (0,.3,.6,.85,1)])(max(.640,.350+math.sqrt(max(0,.432**2-(y-1.428)**2))))] for y in (1.092,1.140,1.200,1.260,1.330,1.400)],INW,40)
#---- shelf
_gv=np.array(PD["rearglass"]["v"],float); _ye=lambda x:float(np.max(_gv[np.abs(np.abs(_gv[:,0])-min(abs(x),.62))<.035][:,1]))-.010
shz=lambda x,y:min(float(np.interp(y,[1.396,1.445,1.715,1.800,1.854],[1.0665,1.0750,1.0650,1.0510,1.0380])),under_(RGT,x,min(y,1.90),9,.030))
_sw=lambda y:min(.720,(outx(y,1.030) or .78)-.040,(outx(y,1.090) or .74)-.040); R=[]
for y in (1.396,1.420,1.47,1.53,1.60,1.67,1.74,1.80,1.835,1.854): w=min(_sw(y),float(np.interp(y,[1.396,1.60,1.75,1.80,1.854],[.72,.66,.60,.56,.54]))); R.append([(x*w,y,shz(x*w,y)) for x in (-1,-.86,-.70,-.45,-.2,0,.2,.45,.70,.86,1)])
R.append([(x,y+.002,z-.018) for x,y,z in R[-1]]); skin("Interior",R,UPV,50)
for s in (1,-1):
    for x0,x1 in ((.430,.434),): skin("InteriorTrim",[[(s*x,y,shz(x,y)+.0010) for x in (x0,x1)] for y in np.linspace(1.45,1.82,9)],UPV,60)
    for r0,r1,p in ((.0560,.0530,"InteriorTrim"),(.0530,.0001,"Trim")): skin(p,[[(s*.545+r*math.cos(a),1.530+r*.75*math.sin(a),shz(.545,1.530+r*.75*math.sin(a))+.0024) for a in np.linspace(0,2*pi,25)] for r in (r0,r1)],UPV,60)
#---- boot lining
tag('hatchin')
BF=[(1.4200,.500),(1.840,.500),(1.862,.610),(2.170,.590),(2.235,.560)]
add_bm("Interior",loft([[(-w,y,.3950),(w,y,.3950),(w,y,.4100),(-w,y,.4100)] for y,w in BF]),False,30); skin("Trim",[[(x*(w-.030),y,.4112) for x in (-1,1)] for y,w in BF],UPV,40); [skin("Interior",[[(x*.450,yy+e,.4122) for x in (-1,1)] for e in (-.004,.004)],UPV,60) for yy in np.linspace(1.50,2.20,9)]
for s in (1,-1):
    rbox((s*.4500,1.560,.4190),(.030,.050,.012),.003,"Chrome"); rbox((s*.4500,2.120,.4190),(.030,.050,.012),.003,"Chrome")
    INW=lambda c,s=s:Vector((-s,0,.1)); ZT_=lambda y:ip(y,[(1.42,1.020),(1.80,1.010),(1.862,.960),(2.10,.860),(2.235,.700)]); XB=lambda y,z:min(ip(y,[(1.42,.510),(1.840,.510),(1.862,.620),(2.12,.595),(2.235,.560)])+(.0 if z<.72 else .030),(outx(y,z) or .82)-.045); skin("Interior",[[(s*XB(y,z),y,z) for z in [.405+(ZT_(y)-.405)*t for t in (0,.2,.4,.6,.8,1)]] for y in (1.42,1.60,1.840,1.862,1.94,2.02,2.10,2.17,2.235)],INW,44)
skin("Interior",[[(x*w,y,z) for x in (-1,-.5,0,.5,1)] for y,z,w in ((2.2300,.4050,.555),(2.2350,.5400,.560),(2.2400,.6300,.560))],lambda c:Vector((0,-1,.3)),40); rbox((0,2.2400,.6360),(.700,.034,.012),.003,"InteriorTrim"); skin("Trim",[[(x*.560,1.4220,z) for x in (-1,1)] for z in (.405,1.026)],lambda c:Vector((0,1,0)),40)
#---- pillars between the doors, belts
tag('pillar'); PYB=.396
for s in (1,-1):
    XP=lambda z:min(ip(z,[(.30,.726),(.465,.726),(.60,.722),(.80,.704),(.93,.712),(1.00,.698),(1.06,.678),(1.15,.634),(1.25,.584),(1.30,.545)]),(outx(PYB,z) or .85)-.050)
    HW=lambda z:ip(z,[(.30,.074),(.90,.070),(1.0,.052),(1.31,.046)]); add_bm("Interior",loft([[(s*(XP(z)+.022),PYB-HW(z)-.004,z),(s*(XP(z)+.004),PYB-HW(z),z),(s*XP(z),PYB-HW(z)+.008,z),(s*XP(z),PYB+HW(z)-.008,z),(s*(XP(z)+.004),PYB+HW(z),z),(s*(XP(z)+(.022 if z>.95 else max(.022,(outx(PYB+HW(z),z) or .85)-.040-XP(z)))),PYB+HW(z)+.006,z)] for z in (.3310,.45,.60,.75,.90,.95,1.00,1.06,1.12,1.18,1.25,1.30)]),False,40)
    BL=[(XP(z)-.004,PYB,z) for z in (.380,.50,.65,.80,.92,.97,1.03,1.08,1.120)]
    add_bm("Trim",loft([[(s*x,y-.022,z),(s*x,y+.022,z),(s*(x-.0017),y+.022,z),(s*(x-.0017),y-.022,z)] for x,y,z in BL]),False,30)
    x=XP(1.125); rbox((s*(x-.0060),PYB,1.1250),(.012,.050,.060),.004,"Trim"); rbox((s*(x-.0150),PYB,1.1240),(.008,.052,.010),.002,"InteriorTrim"); x=XP(.78); rbox((s*(x-.0080),PYB,.7800),(.0050,.056,.026),.002,"InteriorTrim"); rbox((s*(XP(.36)-.008),PYB,.3650),(.018,.054,.044),.004,"Trim")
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
_rgl=np.array(max(PD["rearglass"]["loops"],key=len),float); _rgl[:,0]=np.abs(_rgl[:,0]); _farg=lambda c:c[1]<1.26 or np.linalg.norm(_rgl-c,axis=1).min()>.034
lining("roof",_farg,.0200); lining("quarter",lambda c:_farg(c) and (c[2]>1.000 and c[1]<1.78 and c[1]>-.26))
def ringin(P,part="Interior",dz0=-.0045,dz1=-.0420):      # wall round the glass roof
    P=np.array(P,float); skin(part,[[(p[0]*k,cyr+(p[1]-cyr)*k,p[2]+d) for p in P] for k,d in ((1.034,dz0+.0005),(1.012,dz0-.001),(.985,dz0-.0005),(.970,-.020),(.970,dz1),(1.030,dz1-.0015),(1.050,dz1+.012))],lambda c:Vector((-c.x,cyr-c.y,-.02)) if False else Vector((-c.x*2.2,cyr-c.y,-.05)),40,True)
_sl=max(PD["sunroof"]["loops"],key=len); cyr=float(np.mean([p[1] for p in _sl])); _sl=np.array(_sl,float)
if abs(_sl[:,0].min())<.02: _h=_sl[_sl[:,0]>.002]; _h=_h[np.argsort(np.arctan2(_h[:,1]-cyr,_h[:,0]))]; _sl=np.concatenate([_h,_h[::-1]*[-1,1,1]])
ringin(resample(_sl,60)); tag("roofin")
def undr(x,y): h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else 1.3
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y): h=_l2.ray_cast(Vector((x,y,1.27)),Vector((0,0,1)),.3)[0]; return h.z if h else undr(x,y)-.0155
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_a=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_a+(x-cx_a)*k,cy_+(y-cy_)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
YO=-.150; _a,_b=lz(0,YO+.01),lz(0,YO+.19); lc=lambda x,y:_a+(_b-_a)*(y-YO-.01)/.18-.004; W_=lambda P:[(x,y+YO) for x,y in P]
rplate("Interior",rcorner(W_([(-.085,.008),(.085,.008),(.095,.200),(-.095,.200)]),.020,4),-.002,.020,zf=lc)
for s in (1,-1): rplate("InteriorTrim",rcorner(W_([(s*.024,.035),(s*.068,.035),(s*.070,.085),(s*.024,.085)]),.008,3),.019,.0222,.96,zf=lc); rplate("InteriorTrim",rcorner(W_([(s*.026,.100),(s*.062,.100),(s*.062,.118),(s*.026,.118)]),.004,2),.019,.0235,.92,zf=lc)
rplate("Accents",rcorner(W_([(-.012,.140),(.012,.140),(.012,.156),(-.012,.156)]),.003,2),.019,.0232,.92,zf=lc)
for s in (1,-1):
    Q=rcorner(W_([(s*.125,.010),(s*.470,.036),(s*.470,.170),(s*.125,.160)]),.016,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0; ym=YO+.095
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.297+(x-s*.297)*.985,ym+(y-ym)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35); Q=rcorner(W_([(s*.225,.055),(s*.365,.064),(s*.365,.130),(s*.225,.125)]),.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
for s,g_ in ((1,.66),(-1,.02),(-1,.66)):      # grab handles over the doors
    P=[]
    for t in np.linspace(0,1,11): y=g_+.19*t; q=min(1,6*t,6*(1-t)); x=.500; P.append((s*x,y,lz(x,y)-.004-.030*math.sin(q*pi/2)))
    tube_("Interior",P,[.0110 if i in(0,10) else .0082 for i in range(11)],8)
tag('mirrorin'); MCc=Vector((0,-.2560,1.2140)); Q=rcorner([(-.108,-.026),(.108,-.026),(.117,.026),(-.117,.026)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
gzz=lambda y:undr(0,y); tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.030,.018))),(0,-.330,gzz(-.330)-.022)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0050),(1,.0050),(.86,d),(-.86,d))] for y,w,d in ((-.390,.030,.018),(-.350,.046,.024),(-.310,.054,.026),(-.280,.056,.022))]),False,35)
