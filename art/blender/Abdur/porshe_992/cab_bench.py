# cab_bench.py (Porshe 992): two small rear seats, hump between them, backrests, side trims, belts, shelf
tag('bench')
CX_=[(.066,.548),(.100,.548),(.136,.500),(.163,.432),(.187,.434),(.267,.421),(.371,.420),(.443,.431),(.467,.428),(.519,.441),(.548,.430),(.571,.448),(.592,.511),(.602,.590)]
CYZ=lambda y:ip(y,[(.520,-.020),(.530,.004),(.560,.024),(.620,.020),(.720,.004),(.920,-.014),(1.02,-.015)])
def wl(x,y,z): return wh_(x,y,z,.515,.480)
for s in (1,-1):
    ys=np.r_[.520,.530,.560,np.linspace(.61,1.02,11)]; skin("Seats",[[(s*wl(x,y,z),y,z+(CYZ(y) if .14<x<.58 else 0)) for x,z in CX_] for y in ys],UPV,50)
    skin("Seats",[[(s*x,y,z) for x in (.066,.163,.300,.450,.571,.602)] for y,z in ((.520,.412),(.516,.380),(.520,.300),(.545,FLZ-.004))],lambda c:Vector((0,-1,0)),40); skin("Seats",[[(s*x,.520,z) for z in (.410,h)] for x,h in ((.066,.548),(.100,.548),(.136,.500),(.163,.412))],lambda c:Vector((0,-1,0)),40); skin("Seats",[[(s*x,.520,z) for z in (.410,h)] for x,h in ((.548,.410),(.571,.448),(.592,.511),(.602,.590))],lambda c:Vector((0,-1,0)),40)
    for x0 in (.187,.443): strips("InteriorTrim",[(s*x0,y,float(np.interp(x0,[p[0] for p in CX_],[p[1] for p in CX_]))+CYZ(y)) for y in np.linspace(.545,.930,12)],(0,0,1),.0012,.0004,.0010)
    for y in (.66,.74,.82,.90): strips("Trim",[(s*x,y,float(np.interp(x,[p[0] for p in CX_],[p[1] for p in CX_]))+CYZ(y)) for x in np.linspace(.200,.430,6)],(0,0,1),.0014,.0003,.0003)
# backrests
BB=[(.400,1.000),(.600,.990),(.650,.982),(.710,.985),(.780,.995),(.850,1.008),(.900,1.020),(.930,1.034),(.948,1.052),(.955,1.075)]; bx_=[(0,.030),(.070,.030),(.084,.024),(.100,.008),(.120,0),(.150,.006),(.250,.010),(.350,.008),(.420,0),(.455,-.012),(.480,-.024),(.500,-.020),(.512,0),(.530,.012),(.602,.030)]
by=lambda x,z:ip(z,BB)+ip(abs(x),bx_)*(1 if z<.93 else max(0,(.955-z)/.025))
X_=[-x for x,_ in bx_[:0:-1]]+[x for x,_ in bx_]; skin("Seats",[[(wl(x,by(x,z),z),by(x,z),z) for x in X_] for z in np.r_[.400,.52,np.linspace(.60,.90,9),.915,.930,.940,.948,.955]],lambda c:Vector((0,-1,.4)),50)
nb=(0,-.98,.18)
for s in (1,-1):
    for x in (.135,.175,.395): strips("InteriorTrim",[(s*x,by(x,z),z) for z in np.linspace(.605,.930,14)],nb,.0012,.0004,.0012)
    for z in (.66,.72,.78,.84,.90): strips("Trim",[(s*x,by(x,z),z) for x in np.linspace(.180,.390,6)],nb,.0014,.0003,.0003)
    rbox((s*.200,.978,.590),(.022,.012,.016),.002,"Trim"); rbox((s*.330,.976,.590),(.026,.014,.018),.003,"Trim"); rbox((s*.330,.9685,.590),(.018,.002,.007),0,"Accents")
# side trims from the door post to the shelf
SX_=lambda y:ip(y,[(.560,.694),(.600,.672),(.660,.634),(.720,.614),(.900,.604),(1.060,.600)])
_gq=np.array(max(PD["glass_Q"]["loops"],key=len),float); _gq=_gq[_gq[:,0]>0] if (_gq[:,0]>0).any() else _gq*[-1,1,1]
def gx_(y,z): return (outx(y,z) or .70)
for s in (1,-1):
    IN=lambda c,s=s:Vector((-s,0,.25)); R=[]
    for y in (.575,.60,.63,.66,.70,.76,.84,.92,1.00,1.06):
        x=SX_(y); bz=ip(y,[(.575,.905),(.70,.915),(.90,.925),(1.06,.935)]); xo=gx_(y,bz+.014)-.030; r=[(x,FLZ),(x,.42),(x,.585),(x+.002,.70),(x+.004,.80),(x+.004,bz-.045),(x+.012,bz-.018),((x+xo)/2,bz-.004),(xo,bz)]; R.append([(s*min(wl(a,y,z),(outx(y,z) or .85)-.030),y,z) for a,z in r])
    skin("Interior",R,IN,46); strips("InteriorTrim",[R[i][5] for i in range(1,len(R))],(-s,0,.2),.0014,.0006,.0014)
    rbox((s*(SX_(.80)-.004),.800,.700),(.010,.200,.030),.004,"Trim"); [rbox((s*(SX_(.80)-.0095),.800,.692+.008*k),(.003,.180,.0030),.0006,"InteriorTrim") for k in range(3)]
# shelf behind the backrests
R=[]
def _sw(y,z=.985): return (outx(y,z) or .72)-.032
for y,z in ((1.050,.9540),(1.075,.9550),(1.15,.9560),(1.25,.9580),(1.35,.9600),(1.45,.9600),(1.53,.9550)): w=_sw(y); R.append([(x*w,y,z+.020*max(0,(abs(x)-.80)/.20)**2) for x in (-1,-.94,-.86,-.70,-.45,-.2,0,.2,.45,.70,.86,.94,1)])
skin("Interior",R,UPV,50)
R=[[(x,y,.9560+d) for x,y in Q_] for Q_,d in ((rcorner([(-.090,1.13),(.090,1.13),(.090,1.24),(-.090,1.24)],.012,4),0),(rcorner([(-.087,1.133),(.087,1.133),(.087,1.237),(-.087,1.237)],.012,4),.0045))]; add_bm("Trim",loft(R),False,34); [rbox((0,1.145+.016*k,.9610),(.150,.0050,.0024),.0006,"Interior") for k in range(6)]
for s in (1,-1): add_bm("InteriorTrim",loft([[(s*.400+r*math.cos(a),1.230+r*.72*math.sin(a),.9580+h) for a in np.linspace(0,2*pi,30,False)] for r,h in ((.072,-.001),(.072,.0024),(.069,.0034),(.067,.0034))],False,False),False,40); add_bm("Trim",loft([[(s*.400+r*math.cos(a),1.230+r*.72*math.sin(a),.9580+h) for a in np.linspace(0,2*pi,30,False)] for r,h in ((.067,.0030),(.040,.0050),(.004,.0056))],False,True),False,50)
def yend(x): h=RGT.ray_cast(Vector((x,1.53,.9)),Vector((0,0,1)))[0]; h=h or SKIN.ray_cast(Vector((x,1.53,.9)),Vector((0,0,1)))[0]; return (h.z if h else 1.02)-.020
skin("Trim",[[(x,1.528,z) for z in (.950,yend(x))] for x in np.linspace(-.520,.520,13)],lambda c:Vector((0,-1,0)),40)
#---- behind the shelf: dark ledge up to the rear window's lower edge and a wall below it, else one looks down through the window and out by the bumper
tag('bench'); _xe=(-.500,-.42,-.30,-.15,0,.15,.30,.42,.500)
skin("Trim",[[(x,y,z-.030*(abs(x)/.6)**2) for x in _xe] for y,z in ((1.527,.962),(1.560,.970),(1.600,.974),(1.650,.970))],UPV,60)
_ww=lambda z:min(.74,min([q for q in (outx(1.534+a,z+b) for a in (-.02,0,.02) for b in (0,.015)) if q] or [.60])-.022)
skin("Trim",[[(k*_ww(z),1.534,z) for k in (-1,-.6,-.2,.2,.6,1)] for z in (.560,.700,.800,.860,.905,.945)],lambda c:Vector((0,-1,0)),60)
tag()
