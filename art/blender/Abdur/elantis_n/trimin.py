# trimin.py (exec'd by asm.py after cabin): the game draws one-sided faces, so every opening needs something behind it.
def _strip(part,R,inward,ang=40):
    """R = rings of points; faces turned towards inward(centre)"""
    bm=BM(); G=[[bm.verts.new(p) for p in r] for r in R]
    for a,b in zip(G,G[1:]):
        for i in range(len(a)-1):
            f=bm.faces.new((a[i],b[i],b[i+1],a[i+1])); f.normal_update(); c=f.calc_center_median()
            if f.normal.dot(inward(c)-c)<0: f.normal_flip()
    add_bm(part,bm,False,ang)
_cab=lambda c:Vector((0,min(max(c.y,-.2),.9),.95))
# backing behind the bumpers
for s in (1,-1):
    _strip("Shadow",[[(s*x,y,.40),(s*x,y,.66),(s*x*.97,y-.09,.79)] for x,y in ((0,2.27),(.25,2.265),(.50,2.245),(.65,2.215),(.75,2.160),(.82,2.030),(.845,1.96))],lambda c:Vector((0,6,.5)))
    _strip("Shadow",[[(s*x,y,.168 if x>.6 else .20),(s*x,y,.543)] for x,y in ((0,-2.02),(.25,-2.015),(.46,-1.99),(.62,-1.985),(.72,-1.955),(.775,-1.915),(.815,-1.885),(.845,-1.835),(.857,-1.775))],lambda c:Vector((0,-6,.4)))
# windscreen pillar, roof edge, rear pillar in one trim
_sg=np.array([p for p in ms["Glass"].v if abs(p[0])>.60 and p[1]<1.08 and p[1]>-.63 and not(p[1]<-.35 and abs(p[0])<.73 and p[2]<1.17 and False)]); _sg=np.abs(_sg*[1,0,0])+_sg*[0,1,1]
_ws=np.abs(np.array(PD["glassW"]["v"])*[1,0,0])[:,0]; _sg=np.array([p for p in _sg if not any(abs(p[0]-q[0])+abs(p[1]-q[1])+abs(p[2]-q[2])<2e-4 for q in np.c_[_ws,np.array(PD["glassW"]["v"])[:,1:]])])
_rv=np.array(PD["roof"]["v"]); _bv=np.array(PD["glassB"]["v"])
def _D(y): q=_sg[np.abs(_sg[:,1]-y)<.07]; return Vector((float(q[q[:,2].argmax()][0]),y,float(q[:,2].max()))) if len(q) else None
def _C(y): q=_rv[np.abs(_rv[:,1]-y)<.06]; i=q[:,0].argmax(); return Vector((float(q[i][0]),y,float(q[i][2])))
def _E(y): q=_bv[np.abs(_bv[:,1]-y)<.06]; i=q[:,0].argmax(); return Vector((float(q[i][0]),y,float(q[i][2])))
_A=[Vector(p) for p in ((.720,-.895,.938),(.712,-.905,.958),(.712,-.86,.987),(.705,-.725,1.068),(.690,-.663,1.107),(.674,-.593,1.150),(.662,-.541,1.179),(.643,-.465,1.220),(.623,-.383,1.261))]
_B=[Vector(p) for p in ((.770,-.642,.890),(.790,-.632,.945),(.784,-.623,.975),(.753,-.599,1.062),(.742,-.527,1.093),(.718,-.445,1.150),(.703,-.379,1.184),(.681,-.273,1.229),(.668,-.199,1.254))]
_pr=list(zip(_A,_B))+[(_C(a),_D(b) or _D(b-.06)) for a,b in ((-.33,-.08),(-.14,.02),(.06,.10),(.25,.20),(.42,.42),(.60,.60),(.78,.78),(.95,.93),(1.03,1.0))]
_pr+=[(_E(1.27),Vector((.668,1.062,1.17))),(_E(1.40),Vector((.700,1.075,1.12))),(_E(1.60),Vector((.728,1.075,1.06))),(_E(1.80),Vector((.742,1.070,1.005)))]
R=[]
for a,b in _pr:
    e=(b-a).normalized(); m=(a+b)/2; t=_cab(m)-m; n=(t-e*t.dot(e)).normalized(); a2=a-e*.006+n*.015; b2=b+e*.006+n*.015; k=len(R)>=9; a2=a2+(Vector((-.012,0,-.011)) if k else Vector()); R.append([a2,(a2+b2)/2+n*.001,b2])
for _ in range(4):   # one even curve where the pillar meets the roof edge
    q=[r[0].copy() for r in R]; m_=[r[1].copy() for r in R]
    for i in range(5,14): R[i][0]=q[i]*.5+(q[i-1]+q[i+1])*.25; R[i][1]=m_[i]*.5+(m_[i-1]+m_[i+1])*.25
say("trim rings",[tuple(round(q,3) for q in r[0])+tuple(round(q,3) for q in r[2]) for r in R])
for s in (1,-1): _strip("Interior",[[(s*p.x,p.y,p.z) for p in r] for r in R],_cab,50)
# upright edge that joins this trim to the roof lining
_li=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f); _sk=[]
for r in [[p[0].lerp(q[0],t)] for p,q in zip(R[7:18],R[8:19]) for t in (0,.34,.67)]:
    a=r[0]; h=next((q for q in (_li.ray_cast(Vector((a.x-e,a.y,a.z+.003)),Vector((0,0,1)))[0] for e in (.002,.006,.010,.016,.024)) if q and q.z<a.z+.06),None); _sk.append([a.copy(),Vector((a.x-.0005,a.y,(h.z+.0035) if h else a.z+.004))])
say("skirt",[(round(p[0].y,2),round(p[1].z-p[0].z,3)) for p in _sk])
for s in (1,-1): _strip("Interior",[[(s*p.x,p.y,p.z) for p in r] for r in _sk],lambda c:Vector((0,c.y,c.z)),50)
# rear header above the bench
_hh=lambda x,y:min(rf(x+q,min(y,1.24)) for q in (-.05,0,.05))-.021-(max(0,y-1.24)*.35)
_l2=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def _he(y):   # where the header meets the pillar trim
    for x in np.arange(.40,.64,.004):
        z=_hh(x,y); h=_l2.ray_cast(Vector((x-.03,y,z)),Vector((1,0,0)),.034)
        if h[0]: return h[0].x+.0006
    return .535
_hy=[.975,1.01,1.05,1.085,1.12,1.15,1.18,1.21,1.24,1.262,1.285]; _hx=[_he(y) for y in _hy]; say("header",[round(q,3) for q in _hx])
_strip("Interior",[[(e*t,y,_hh(e*t,y)) for t in (-1,-.94,-.82,-.62,-.36,0,.36,.62,.82,.94,1)] for y,e in zip(_hy,_hx)],lambda c:Vector((0,1.1,.6)))
# footwell sides: door card front edge round to the end of the dash
for s in (1,-1):
    xc=inner(-.655)-.036; _strip("Interior",[[(s*x,y,z) for z in (.3235,.55,.80,.955 if -.85<y<-.69 else .895)] for x,y in ((xc-.010,-.648),(xc-.020,-.672),(.722,-.700),(.7135,-.760),(.7135,-.880),(.7135,-.978))],lambda c:Vector((0,c.y,c.z)),40)
    for yy_ in (np.linspace(-.622,.205,9),np.linspace(.325,.880,6)): _strip("Interior",[[(s*(outx(y,beltz(y)-.010)-.0045),y,beltz(y)-.024),(s*(outx(y,beltz(y)-.010)-.0045),y,beltz(y)-.0105)] for y in yy_],lambda c:Vector((0,c.y,c.z)),40)
# behind the centre pillar and from the rear door card to the bench
for s in (1,-1):
    _strip("Interior",[[(s*(inner(y)-.027),y,z) for z in (.31,.55,.80,.94)] for y in (.212,.264,.318)],lambda c:Vector((0,c.y,c.z)),40)
    xr=inner(.88)-.036; _strip("Interior",[[(s*x,y,z) for z in (.3235,.60,1.0)] for x,y in ((xr,.876),(xr-.012,.905),(.672,.972),(.577,.978),(.577,1.30))],lambda c:Vector((0,.6,c.z)),40)
    _strip("Interior",[[(s*xi,y,1.0),(s*(inner(y)-.044),y,1.003)] for xi,y in ((xr-.002,.874),(.720,.932),(.577,.980),(.577,1.062))],lambda c:Vector((0,c.y,3)),40)
    _strip("Interior",[[(s*a,y,z),(s*b,y2,z2)] for (a,y,z),(b,y2,z2) in (((.577,1.062,1.0),(.727,1.062,1.003)),((.575,1.18,1.004),(.700,1.18,1.030)),((.575,1.31,1.013),(.672,1.30,1.053)),((.56,1.50,1.019),(.612,1.50,1.093)),((.520,1.74,1.015),(.538,1.74,1.141)))],_cab,40)
# behind the slit between the light bar and the boot face
_ry=lambda x,z:next((q for q in (rear_y(x,z+e) for e in (0,-.004,-.008,-.014,-.02)) if q and q>2.1),2.262)
_strip("Shadow",[[(x,_ry(x,.835)-.018,.815),(x,_ry(x,.845)-.034,.848),(x,_ry(x,.845)-.052,.884)] for x in np.linspace(-.43,.43,13)],lambda c:Vector((0,6,.85)))
# belt gap at the foot of the centre pillar
for s in (1,-1): _strip("Interior",[[(s*(outx(y,beltz(y)-.010)-l),y,beltz(y)+dz) for l,dz in ((.013,-.070),(.013,-.0085))] for y in (.200,.24,.285,.332)],lambda c:Vector((0,c.y,c.z)),40)
