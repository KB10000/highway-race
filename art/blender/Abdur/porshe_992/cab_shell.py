# cab_shell.py (Porshe 992): floor, toe board, sills, door posts and belts, roof lining, visors, roof console, mirror
tag('floor'); Z0=FLZ
rbox((0,-.080,Z0-.012),(1.320,1.420,.020),0,"Trim")
TOE=[(-.780,Z0-.002),(-.840,.222),(-.900,.285),(-.950,.390),(-.985,.520),(-1.000,.640)]
skin("Interior",[[(x*.489,y,z) for x in (-1,-.6,-.24,.24,.6,1)] for y,z in TOE],BKV,30)
WP=[(.692,-.590),(.676,-.690),(.632,-.752),(.560,-.782),(.489,-.794),(.488,-.860),(.488,-1.004)]
for s in (1,-1):
    skin("Interior",[[(s*x,y,z) for z in (Z0-.01,.36,.52,.66)] for x,y in WP],lambda c,s=s:Vector((-s,.6,0)),50)
    add_bm("Interior",loft([[(s*.655,y,Z0-.010),(s*.788,y,Z0-.010),(s*.788,y,.3180),(s*.772,y,.3400),(s*.690,y,.3440),(s*.676,y,.3380),(s*.668,y,.3180)] for y in (-.600,.440)]),False,28); rbox((s*.7300,-.120,.3435),(.050,.560,.0040),.0012,"InteriorTrim"); rbox((s*.7300,-.120,.3458),(.008,.200,.0020),0,"Ambient")
    for y0,y1,x0,x1 in ((-.772,-.225,.135,.640),):
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=Z0-.0025; mx,my=s*(x0+x1)/2,(y0+y1)/2; q_=lambda a,b:[(mx+(x-mx)*a,my+(y-my)*b) for x,y in Q]
        plate3("Interior",[(Q,0),(Q,.0090),(q_(.985,.975),.0120)],lambda x,y,d:(x,y,z+d),35); skin("InteriorTrim",[[(x,y,z+.0126) for x,y in q_(.965,.955)],[(x,y,z+.0126) for x,y in q_(.952,.938)]],UPV,60,True)
skin("Trim",[[(k*x,y,.552+(-.600-y)*.23) for k in (-1,0,1)] for x,y in ((.689,-.600),(.677,-.690),(.633,-.752),(.561,-.782),(.490,-.800),(.489,-1.004))],DN,40)      # closes the foot room under the dash
rbox((XS,-.480,Z0+.0110),(.180,.130,.0040),.0015,"Trim"); [rbox((XS,-.525+k*.0225,Z0+.0135),(.150,.0060,.0022),0,"InteriorTrim") for k in range(5)]
# corners between the dash ends and the windscreen pillars, ahead of the door
_xo=lambda y:min(.742,(outx(y,.90) or .80)-.030)
for s in (1,-1):
    def _cz(x,y):      # just under the outer skin beside the glass, down to the dash inboard of it
        xg=ip(y,[(-.720,.640),(-.660,.668),(-.610,.673),(-.560,.692),(-.500,.715)]); h=[SKIN.ray_cast(Vector((x+a,y+b,2)),Vector((0,0,-1)))[0] for a in (-.010,0,.010) for b in (-.012,0,.012)]; h=min([q.z for q in h if q and q.z>.80] or [.89])-.013; k=np.clip((x-xg+.030)/.030,0,1); return .862+(max(h,.850)-.862)*k if h>.862 else h
    skin("Trim",[[(s*x,y,_cz(x,y)) for x in (.625,.642,.655,.668,.682,.700,.718,.735)] for y in (-.720,-.690,-.660,-.635,-.610,-.585,-.560,-.530,-.500)],lambda c,s=s:Vector((-s*.6,.5,.6)),60)
    skin("Interior",[[(s*x,-.560,z) for x in (.6635,.700)] for z in (.330,.45,.60,.75,.866)],lambda c:Vector((0,1,0)),40)
#---- door posts, belts
tag('pillar'); PYB=.612
for s in (1,-1):
    XP=lambda z:min(ip(z,[(.33,.700),(.60,.694),(.88,.688),(.95,.668),(1.00,.650),(1.10,.592),(1.17,.552),(1.22,.520)]),(outx(PYB,z) or .85)-.046)
    HW=lambda z:ip(z,[(.33,.040),(.90,.040),(1.0,.036),(1.22,.036)]); add_bm("Interior",loft([[(s*(XP(z)+.026),PYB-HW(z)-.004,z),(s*(XP(z)+.004),PYB-HW(z),z),(s*XP(z),PYB-HW(z)+.008,z),(s*XP(z),PYB+HW(z)-.008,z),(s*(XP(z)+.004),PYB+HW(z),z),(s*(XP(z)+.026),PYB+HW(z)+.006,z)] for z in (.330,.45,.60,.75,.88,.95,1.00,1.05,1.10,1.17,1.21)]),False,40)
    BL=[(XP(z)-.004,PYB,z) for z in (.380,.50,.65,.80,.90,.96,1.00,1.050)]; add_bm("Trim",loft([[(s*x,y-.022,z),(s*x,y+.022,z),(s*(x-.0017),y+.022,z),(s*(x-.0017),y-.022,z)] for x,y,z in BL]),False,30)
    x=XP(1.055); rbox((s*(x-.0060),PYB,1.0550),(.012,.050,.060),.004,"Trim"); rbox((s*(x-.0150),PYB,1.0540),(.008,.052,.010),.002,"InteriorTrim"); x=XP(.72); rbox((s*(x-.0080),PYB,.7200),(.0050,.056,.026),.002,"InteriorTrim")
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
lining("roof",lambda c:True,.0220); lining("quarter",lambda c:c[2]>.93 and c[1]<1.74 or (c[1]<-.2 or .5<c[1]<.76) and c[2]>.80); lining("hborder",lambda c:True,.0045,"Trim"); lining("wborder",lambda c:c[2]>.88,.0045,"Trim"); lining("pillar",lambda c:c[2]>.86); lining("fender",lambda c:c[2]>.90 and c[1]>-.75)
def edging(n,keep):      # inner seal from the black glass border to the lining beside it: no light between the two
    d=PD[n]; v=np.array(d["v"],float); nn=np.array(d["n"],float); A={}; o=0
    for t in d["f"][:2*d["nsurf"]]:
        for i in t: A[i]=A.get(i,np.zeros(3))+nn[o]; o+=1
    ks=[i for i in A]; T_=np.array([v[i] for i in ks]); L=np.array(max(d["loops"],key=len),float); C=np.array((0,L[:,1].mean())); a2=np.sum(L[:,0]*np.roll(L[:,1],-1)-np.roll(L[:,0],-1)*L[:,1]); run=[]; m=len(L)
    for i in range(m):
        t=L[(i+1)%m]-L[i-1]; w=np.array((t[1],-t[0]))*np.sign(a2); p=L[i]; q=int(np.argmin(((T_*[1,1,1]-p)**2).sum(1))); N=A[ks[q]]/np.linalg.norm(A[ks[q]]); u=np.cross(t,N); u/=np.linalg.norm(u)+1e-9; u=u if u[:2]@w>0 else -u
        run.append((p[0]>.02 and w@(p[:2]-C)>0 and keep(p),[p-u*.008-N*.0052,p-N*.0060,p+u*.007-N*.0130,p+u*.016-N*.0190]))
    k0=next((i for i in range(m) if not run[i][0]),0); run=run[k0:]+run[:k0]; seg=[]
    for ok,r in run+[(False,None)]:
        if ok: seg.append(r); continue
        if len(seg)>1:
            for s in (1,-1): skin("Trim",[[(s*q[0],q[1],q[2]) for q in r] for r in seg],lambda c:Vector((0,.2,.9))-c,60)
        seg=[]
edging("wborder",lambda p:p[2]>.885); edging("hborder",lambda p:True)
def undr(x,y): h=SKIN.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6); return h[0].z if h[0] else 1.25
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y): h=_l2.ray_cast(Vector((x,y,1.10)),Vector((0,0,1)),.3)[0]; return h.z if h else undr(x,y)-.0155
def rplate(part,Q,d0,d1,k=.94,ang=35,zf=lz): cx_a=np.mean([q[0] for q in Q]); c_y=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,zf(x,y)-d0) for x,y in Q],[(x,y,zf(x,y)-d1+.003) for x,y in Q],[(cx_a+(x-cx_a)*k,c_y+(y-c_y)*k,zf(x,y)-d1) for x,y in Q]]),False,ang)
YO=-.165; _a,_b=lz(0,YO+.02),lz(0,YO+.19); lc=lambda x,y:_a+(_b-_a)*(y-YO-.02)/.17-.003; W_=lambda P:[(x,y+YO) for x,y in P]
rplate("Interior",rcorner(W_([(-.078,.008),(.078,.008),(.104,.190),(-.104,.190)]),.022,4),-.003,.024,zf=lc)
for s in (1,-1): rplate("InteriorTrim",rcorner(W_([(s*.024,.035),(s*.062,.035),(s*.068,.080),(s*.024,.080)]),.008,3),.023,.0262,.96,zf=lc); rplate("InteriorTrim",rcorner(W_([(s*.026,.096),(s*.064,.096),(s*.066,.114),(s*.026,.114)]),.004,2),.023,.0275,.92,zf=lc)
rplate("Accents",rcorner(W_([(-.012,.140),(.012,.140),(.012,.156),(-.012,.156)]),.003,2),.023,.0272,.92,zf=lc)
for s in (1,-1):
    Q=rcorner(W_([(s*.132,.012),(s*.455,.045),(s*.450,.170),(s*.132,.172)]),.018,4); PV=[(x,y,lz(x,y)) for x,y in Q]; M_=np.c_[[p[0] for p in PV],[p[1] for p in PV],np.ones(len(PV))]; cf_=np.linalg.lstsq(M_,np.array([p[2] for p in PV]),rcond=None)[0]; sh0=max(cf_@m-p[2] for m,p in zip(M_,PV)); vz=lambda x,y:float(cf_@np.array([x,y,1]))-sh0; ym=YO+.100
    add_bm("Interior",loft([[(x,y,vz(x,y)-.003) for x,y in Q],[(x,y,vz(x,y)-.014) for x,y in Q],[(s*.293+(x-s*.293)*.985,ym+(y-ym)*.95,vz(x,y)-.0165) for x,y in Q]]),False,35); Q=rcorner(W_([(s*.225,.060),(s*.365,.069),(s*.365,.135),(s*.225,.130)]),.006,3); add_bm("InteriorTrim",loft([[(x,y,vz(x,y)-.0162) for x,y in Q],[(x,y,vz(x,y)-.0180) for x,y in Q]]),False,30)
for s,g_ in ((1,.36),(-1,.02),(-1,.36)):      # grab handles over the doors
    P=[]
    for t in np.linspace(0,1,11): y=g_+.17*t; q=min(1,6*t,6*(1-t)); x=.470; P.append((s*x,y,lz(x,y)-.004-.028*math.sin(q*pi/2)))
    tube_("Interior",P,[.0105 if i in(0,10) else .0080 for i in range(11)],8)
tag('mirrorin'); MCc=Vector((0,-.2550,1.1250)); Q=rcorner([(-.092,-.026),(.092,-.026),(.104,.026),(-.104,.026)],.016,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
def gzz(y): h=WST.ray_cast(Vector((0,y,1.0)),Vector((0,0,1)))[0] or SKIN.ray_cast(Vector((0,y,1.0)),Vector((0,0,1)))[0]; return h.z if h else 1.19
tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.034,.020))),(0,-.310,gzz(-.310)-.022)],.0080,8)
add_bm("Trim",loft([[(x*w,y,gzz(y)-q) for x,q in ((-1,.0050),(1,.0050),(.86,d),(-.86,d))] for y,w,d in ((-.370,.030,.018),(-.330,.044,.024),(-.290,.050,.026),(-.262,.052,.022))]),False,35)
#---- lining under the rear edge of the roof, seen from the back seats
_rz=lambda x,y:min([q for q in (outz(x+a,y+b) for a in (-.01,0,.01) for b in (-.012,0,.012)) if q] or [1.2])-.0085
tag("roofin"); skin("Trim",[[(x,y,_rz(abs(x)+.0005,y)) for x in np.linspace(-.47,.47,15)] for y in (.815,.845,.875,.900)],DN,60); tag()
#---- smooth cover round the foot of the mirror, over the black field of the windscreen
tag("mirrorin"); _wm=lambda y:float(np.interp(y,(-.372,-.360,-.330,-.235,-.196),(.118,.134,.143,.158,.192))); _cz2=lambda x,y,d:(outz(x+.0004,y) or 1.2)-.0150-d; _ys=(-.372,-.366,-.355,-.330,-.300,-.270,-.240,-.218,-.196); _us=np.r_[-1,-.965,np.linspace(-.88,.88,9),.965,1]
skin("Trim",[[(u*_wm(y),y,_cz2(u*_wm(y),y,0 if abs(u)==1 or y==_ys[0] else .0055)) for u in _us] for y in _ys],DN,35)
skin("Trim",[[(u*_wm(y),y,_cz2(u*_wm(y),y,-.0100)) for u in _us] for y in _ys],UPV,35)      # its upper side, seen through the windscreen
for s in (1,-1): skin("Trim",[[(s*_wm(y),y,_cz2(s*_wm(y),y,d)) for y in _ys] for d in (0,-.010)],lambda c,s=s:Vector((s,-.2,0)),40)
skin("Trim",[[(u*_wm(_ys[0]),_ys[0],_cz2(u*_wm(_ys[0]),_ys[0],d)) for u in _us] for d in (0,-.010)],lambda c:Vector((0,-1,0)),40); tag()
#---- dark wall under the wing's inner edge beside bonnet and cowl: without it one looks through the far corner from outside and from the seat
tag("d_cowlside"); _fe=np.array([(.6700,-1.0100,.8690),(.6762,-.9557,.8716),(.6896,-.8733,.8741),(.6996,-.7981,.8764),(.7054,-.7272,.8781),(.7155,-.7036,.8788),(.7309,-.6660,.8769),(.7325,-.6285,.8772),(.7240,-.6024,.8837)])
_q=[(x+(.0004 if y<-.69 else -.0040),y,z-(.0009 if y<-.69 else .0040),.110 if y<-.69 else .035) for x,y,z in _fe]
for s in (1,-1): skin("Trim",[[(s*(x+a*.006),y,z-h*a) for x,y,z,h in _q] for a in (0,.45,1)],lambda c,s=s:Vector((-s,0,.15)),40)
tag()
