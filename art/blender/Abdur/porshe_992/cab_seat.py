# cab_seat.py (Porshe 992): bucket-shaped sports seat with one-piece headrest and level pleats, drawn from measured stations
tag('seats')
# z: centre y, insert edge x, bolster crest x,y, outer x,y, back y
BK=[(.330,.285,.120,.190,.225,.222,.275,.385),(.400,.292,.125,.198,.212,.236,.262,.398),(.460,.314,.128,.200,.212,.245,.270,.418),(.540,.352,.130,.202,.250,.246,.307,.446),(.620,.393,.130,.205,.311,.237,.362,.486),(.700,.426,.132,.205,.378,.222,.424,.514),(.780,.447,.132,.200,.420,.214,.460,.540),(.840,.466,.128,.186,.446,.200,.474,.555),(.880,.472,.112,.156,.462,.170,.488,.561),(.920,.472,.098,.119,.478,.131,.505,.565),(.980,.480,.080,.093,.488,.108,.514,.567),(1.040,.491,.070,.082,.496,.093,.520,.575),(1.090,.503,.058,.070,.507,.080,.527,.562),(1.115,.512,.046,.056,.515,.064,.530,.550),(1.126,.524,.030,.038,.525,.043,.532,.541)]
PLT=[.455+.050*k for k in range(7)]      # seams between the level pleats
Zs=np.unique(np.round(np.r_[np.linspace(.330,1.090,39),1.103,1.115,1.122,1.126,[p+e for p in PLT for e in (-.009,-.003,.003,.009)]],4)); Zs=Zs[np.r_[True,np.diff(Zs)>.0024]]
_b=np.array([[float(np.interp(z,[q[0] for q in BK],[q[k] for q in BK])) for k in range(8)] for z in np.linspace(.330,1.126,160)])
for _ in range(14): t_=_b.copy(); t_[1:-1]=.25*_b[:-2]+.5*_b[1:-1]+.25*_b[2:]; _b=t_
def brow(z):
    _,yc,xi,xc,yo,xo,ye,yb=[float(np.interp(z,_b[:,0],_b[:,k])) for k in range(8)]
    p=0
    if PLT[0]-.02<z<PLT[-1]+.02: d=min(abs(z-q) for q in PLT); p=.0075*(1-min(1,d/.022))**2-.0045*min(1,d/.022)     # hollow at the seam, full between
    g=.0035 if z<.90 else 0
    return [(0,yc+p),(xi*.5,yc+p*.97),(xi*.86,yc+p*.75),(xi*.97,yc+g),(xi*1.05,yc-(yc-yo)*.12-.002),((xi+xc)/2+.004,yc-(yc-yo)*.70-.004),(xc,yo),((xc+xo)/2+.004,yo+(ye-yo)*.30),(xo,ye),(xo-.003,(ye+yb)/2+.006),(xo-.022,yb-.016),(xi*.8,yb-.003),(0,yb)]
S_=np.array([brow(z) for z in Zs])
# cushion: y: centre z, at .13, at .165, bolster .188, crest .206, outer x
CUZ=[(-.212,.352,.352,.354,.352,.346,.200),(-.206,.384,.384,.386,.384,.378,.212),(-.190,.402,.402,.407,.410,.408,.222),(-.150,.400,.401,.412,.430,.436,.230),(-.100,.385,.387,.405,.440,.450,.233),(-.040,.363,.366,.390,.433,.445,.235),(.020,.340,.344,.372,.418,.429,.236),(.080,.316,.321,.350,.390,.396,.234),(.140,.291,.297,.322,.348,.350,.228),(.200,.268,.272,.290,.305,.306,.216),(.262,.258,.260,.268,.274,.272,.200)]
YP=[-.120+.046*k for k in range(6)]
def cz(y,k): return float(np.interp(y,[c[0] for c in CUZ],[c[k] for c in CUZ]))
Yc=np.unique(np.round(np.r_[-.212,-.209,-.206,-.198,np.linspace(-.190,.262,19),[p+e for p in YP for e in (-.009,-.003,.003,.009)]],4)); Yc=Yc[np.r_[True,np.diff(Yc)>.0024]]
def cp(y):
    if YP[0]-.02<y<YP[-1]+.02: d=min(abs(y-q) for q in YP); return -.0090*(1-min(1,d/.020))**2+.0045*min(1,d/.020)
    return 0
def seat_(cx):
    R=[]
    for z,r in zip(Zs,S_): R.append([(cx+x,y,z) for x,y in r[:-1]]+[(cx-x,y,z) for x,y in r[:0:-1]])
    add_bm("Seats",loft(R),False,88); R=[]
    for y in Yc:
        zc,zi,ze,zb,zo,w=[cz(y,k) for k in range(1,7)]; p=cp(y); lo=min(.300,zc-.045)
        h=[(0,zc+p),(.065,zc+p),(.112,zi+p*.75),(.127,zi-.003),(.137,zi+.002),(.165,ze),(.188,zb),(.206,zo+.001),(w-.008,zo-.006),(w,zo-.024),(w-.002,(zo+lo)/2-.01),(w-.018,lo)]; R.append([(cx+x,y,z) for x,z in h]+[(cx-x,y,z) for x,z in h[:0:-1]])
    add_bm("Seats",loft(R),False,60)
    sk=lambda x,z,k=1: float(np.interp(abs(x),[np.interp(z,Zs,S_[:,j,0]) for j in range(9)],[np.interp(z,Zs,S_[:,j,1]) for j in range(9)]))
    nb=(0,-.94,.34); nc=(0,.25,.97)
    for s in (1,-1):      # piping round the insert and along the bolsters
        zz=np.linspace(.420,.770,15); xi=lambda z:float(np.interp(z,Zs,S_[:,3,0]))+.002
        strips("InteriorTrim",[(cx+s*xi(z),sk(xi(z),z),z) for z in zz],nb,.0013,.0004,.0012); strips("InteriorTrim",[(cx+s*.1290,y,cz(y,2)-.001) for y in np.linspace(-.185,.16,14)],nc,.0013,.0004,.0012)
        strips("InteriorTrim",[(cx+s*x,sk(x,z),z) for x,z in ((.124,.782),(.108,.800),(.080,.812),(.040,.817),(0,.818))],nb,.0013,.0006,.0012)
        strips("Trim",[(cx+s*x,sk(x,z),z) for x,z in ((.110,.880),(.128,.858),(.160,.838),(.196,.812))],nb,.0020,.0004,.0004)
        rbox((cx+s*.150,.020,FLZ+.0100),(.034,.470,.020),.004,"Trim"); rbox((cx+s*.150,.020,FLZ+.0220),(.016,.440,.006),.001,"InteriorTrim")
    add_bm("Trim",loft([[(cx+x,y,z) for x,z in ((-w,z0),(w,z0),(w,z1),(-w,z1))] for y,w,z0,z1 in ((-.190,.190,.270,.330),(-.120,.215,.240,.330),(.120,.218,.228,.285),(.255,.196,.228,.250))]),False,30)
    so=1 if cx>0 else -1; x=cx+so*.2250
    rbox((x+so*.0060,-.020,.3150),(.020,.170,.040),.004,"Interior"); rbox((x+so*.0175,-.050,.3200),(.006,.062,.012),.002,"InteriorTrim"); rbox((x+so*.0175,.020,.3220),(.006,.012,.024),.002,"InteriorTrim")
    pw=lambda z,o:float(np.interp(z,Zs,S_[:,-1,1]))+o
    add_bm("Interior",loft([[(cx+q*w,pw(z,-.012),z) for q in (-1,1)]+[(cx+q*w*.94,pw(z,d),z) for q in (1,-1)] for z,w,d in ((.360,.150,.002),(.400,.172,.007),(.700,.168,.008),(.810,.140,.006),(.850,.100,.001))]),False,35)      # shell on the back
    b=-so; rbox((cx+b*.2420,.205,.3550),(.012,.034,.120),.003,"Trim",30,-.25); rbox((cx+b*.2420,.190,.4150),(.018,.026,.030),.003,"Trim",30,-.25); rbox((cx+b*.2420,.186,.4320),(.012,.018,.005),.001,"Accents",30,-.25)      # belt lock
for s in (1,-1): seat_(s*XS)
