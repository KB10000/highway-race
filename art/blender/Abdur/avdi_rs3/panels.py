# Avdi RS3: name -> (part, chart, mask, options). Seams and creases are read off the label pictures (px) and snapped to the measured line.
PXC=dict(over=lambda x,y:(y*.0025,-2.27+x*.0025),front=lambda x,y:(x*.0025,.10+(379-y)*.0025),rear=lambda x,y:(x*.0025,.14+(415-y)*.0025),deck=lambda x,y:(x*.0025,-.15+(459-y)*.0025))
BD="Paint.1017"; HD="Paint.1019"; TK="Paint.1018"; SU="Coloured.0123"; SB="Coloured.0158"; DK="Base.0018"
SHARP=()
SEAM=dict(
 da=("over",[(577.5,280),(565,300),(561,320),(559,350),(561,400),(565,450),(570,500),(574,515)]),
 db=("over",[(1040,162),(1020,240),(1012.5,265),(1001,302.5),(997.5,330),(996,400),(991.5,455),(995,480),(1000,500)]),
 dc=("over",[(1312,180),(1357,242),(1380,270),(1388.5,287.5),(1380,310),(1345,352),(1300,400),(1265,445),(1245,475),(1225,487),(1200,491),(1130,495)]),
 sill=("over",[(574,515),(700,509),(800,506),(1000,500),(1130,496),(1200,491)]),
 rf=("over",[(797,165),(900,151),(1000,144),(1100,141),(1160,140),(1230,142),(1300,146),(1367,150)]),
 fb=("over",[(177,383),(190,391),(205,396),(230,400),(280,401)]),
 qb=("over",[(1535,389),(1600,370),(1660,347),(1687,335),(1691,325),(1687,310)]))
SEAM["qbR"]=("rear",[(310,168),(309.5,188),(310.5,199),(317,205),(330,209.5),(360,218.5),(400,229.5),(430,238),(458,246.5)])
VIA=dict(fbF=("over","fb"))
CREASE=dict(over=[
 [(70,214),(100,226),(145,239),(200,248),(300,256),(400,261),(540,265)],
 [(65,99),(200,106),(300,113),(400,120),(450,125)],
 [(250,317),(400,314.5),(560,312),(800,306),(1000,302),(1160,295.5),(1300,289),(1388,286),(1530,277),(1630,269),(1700,261)],
 [(575,485),(700,478),(850,470),(995,459.5),(1130,448),(1230,439),(1275,434)],
 [(215,480),(220,450),(240,420),(270,390),(310,367.5),(350,359),(390,357.5),(440,364),(490,382.5),(520,405),(540,445),(550,475),(560,483)],
 [(1275,434),(1300,395),(1340,365),(1380,351),(1430,345),(1480,347.5),(1520,357.5),(1560,380),(1590,410),(1600,440),(1607,465)],
 [(1310,175),(1390,185),(1480,202),(1560,220),(1630,225),(1720,227)],
 [(1580,400),(1700,382),(1750,370)]],
 deck=[[(0,281.7),(120,281),(237,275)],[(0,313),(60,313),(114,314)],[(0,375),(100,375),(187,375)]],
 front=[[(247,222),(303,213),(430,207)],[(197,327),(270,347),(303,347),(350,343),(390,310)],[(457,190),(430,243),(420,297),(397,308)]],
 rear=[[(0,244),(200,245),(283,250),(347,257)],[(0,305),(187,306),(203,313),(240,350),(290,353),(313,330)]])
def snap(s,A,g,R,floor,it=60):
    """pull a dense pixel line onto the ridge of map g, then relax it into a fair curve"""
    T=np.gradient(A,axis=0); T/=np.hypot(*T.T)[:,None]+1e-9; N=np.stack([-T[:,1],T[:,0]],1); o=np.arange(-R,R+1)
    G=np.array([[g[int(np.clip(round(a[1]+n[1]*k_),0,g.shape[0]-1)),int(np.clip(round(a[0]+n[0]*k_),0,g.shape[1]-1))] for k_ in o] for a,n in zip(A,N)])*(1-.04*np.abs(o))
    w=np.clip(G,0,None)**3+1e-15; e=(w*o).sum(1)/w.sum(1); st=G.max(1)>floor; e=np.interp(np.arange(len(e)),np.where(st)[0],e[st]) if st.sum()>3 else e*0
    for _ in range(it): e[1:-1]=.25*e[:-2]+.5*e[1:-1]+.25*e[2:]
    return A+N*e[:,None]
def dense(P,st=2.):
    P=np.array(P,float); d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
    # Catmull-Rom through the read points, so the line has no kinks of its own
    Q=np.array(spl([tuple(x) for x in P],max(8,int(d[-1]/st)))); return Q
def topx(s,P): return np.array([[(u-s.u[0])/s.h,(v-s.v[0])/s.h] for u,v in (PXC[s.name](*p) for p in P)])
def seam(s,k):
    if not hasattr(s,"SM"): s.SM={}
    if k in s.SM: return s.SM[k]
    if k in VIA:
        o=Scan(W,VIA[k][0],s.names); A=seam(o,VIA[k][1]); r=np.nan_to_num(inpaint(o.r.copy(),np.isnan(o.r)|(o.L<0),80),nan=0); I=np.clip(np.round(A).astype(int),0,[o.r.shape[1]-1,o.r.shape[0]-1]); Q=np.array([o.pos(o.u[i],o.v[j],r[j,i]) for i,j in I]); U,V=np.meshgrid(s.u,s.v); G=s.pos(U,V,np.nan_to_num(s.r,nan=9)); C=[]
        for q in Q: d=((G-q)**2).sum(-1); j,i=np.unravel_index(int(d.argmin()),d.shape); C.append((i,j,d[j,i]))
        C=np.array([c[:2] for c in C if c[2]<.0009],float); K=[C[0]]
        for c in C[1:]:
            if np.hypot(*(c-K[-1]))<14: K.append(c)
        C=np.array(K)
        for _ in range(12): C[1:-1]=.25*C[:-2]+.5*C[1:-1]+.25*C[2:]
        t0=C[0]-C[min(6,len(C)-1)]; t1=C[-1]-C[-min(7,len(C))]; C=np.vstack([C[0]+t0/max(np.hypot(*t0),1e-6)*8,C,C[-1]+t1/max(np.hypot(*t1),1e-6)*8]); s.SM[k]=C; return C
    ch,P=SEAM[k]; A=dense(topx(s,P)); r=np.nan_to_num(s.r,nan=0); bl=sum(shift(r,a,b,0.) for a in range(-4,5) for b in range(-4,5))/81; g=np.where(s.L>=0,bl-r,0)
    s.SM[k]=snap(s,A,jump(s) if k in SHARP else g,6,.004 if k in SHARP else .0004); return s.SM[k]
def jump(s):
    """how sharply the measured surface direction turns at each pixel"""
    if hasattr(s,"JP"): return s.JP
    n=s.N; ok=np.abs(n).sum(2)>0; J=np.zeros(s.L.shape)
    for d in ((2,0),(0,2),(2,2),(2,-2)):
        a=np.stack([shift(n[...,k],*d,0.) for k in range(3)],-1); b=np.stack([shift(n[...,k],-d[0],-d[1],0.) for k in range(3)],-1); g=(np.abs(a).sum(2)>0)&(np.abs(b).sum(2)>0)&(shift(s.L,*d,-1)==shift(s.L,-d[0],-d[1],-1)); J=np.maximum(J,np.where(g,1-(a*b).sum(2),0))
    s.JP=J; return J
def creases(s):
    if hasattr(s,"CL"): return s.CL
    J_=jump(s)*~dil(HND(s),2) if s.name=="over" else jump(s); s.CL=[snap(s,dense(topx(s,P)),J_,3 if s.name=="deck" else 7,.0015,dict(over=260,deck=900).get(s.name,60)) for P in CREASE.get(s.name,[])]; m=np.zeros(s.L.shape,bool)
    for L in s.CL:
        q=np.round(np.repeat(L,3,0)).astype(int)
        for t in np.linspace(0,1,4): q=np.round(L[:-1]+(L[1:]-L[:-1])*t).astype(int); q=q[(q[:,0]>=0)&(q[:,1]>=0)&(q[:,0]<m.shape[1])&(q[:,1]<m.shape[0])]; m[q[:,1],q[:,0]]=True
    s.CM=m; return s.CL
def inpoly(s,pts):
    U,V=np.meshgrid(np.arange(len(s.u)),np.arange(len(s.v))); P=np.asarray(pts,float); I=np.zeros(U.shape,bool)
    for (x0,y0),(x1,y1) in zip(P,np.roll(P,-1,0)):
        if y0==y1: continue
        c=((y0>V)!=(y1>V)); I^=c&(U<(x1-x0)*(V-y0)/(y1-y0)+x0)
    return I
def G1(s): return grid(s)[1]
def G0(s): return grid(s)[0]
def opx(s,*P): return topx(s,P)
def pbox(s,x0,y0,x1,y1): return inpoly(s,opx(s,(x0,y0),(x1,y0),(x1,y1),(x0,y1)))

HND=lambda s:pbox(s,885,304,992,331)|pbox(s,1252,292,1358,320)
RAILT=None
def poly_(s,*A): return inpoly(s,np.vstack(A))
def reg(name):
    """regions of the one painted shell (over chart: x to the tail, y down the flank)"""
    def f(s):
        if not hasattr(s,"RG"): s.RG={}
        if name in s.RG: return s.RG[name]
        q=lambda *P:opx(s,*P); S=lambda k:seam(s,k)
        if name=="fender": P=np.vstack([S("fb"),q((330,470),(480,470),(533,520),(536,512.5),(575,512.5)),S("da")[::-1],q((590,268),(560,266),(500,290),(470,303),(300,309),(230,318),(170,330),(150,380))])
        if name=="doorF": P=np.vstack([S("da"),S("sill")[:np.argmin(np.hypot(*(S("sill")-S("db")[-1]).T))],S("db")[::-1],q((900,158),(700,190),(600,262))])
        if name=="doorR": P=np.vstack([S("db"),S("sill")[np.argmin(np.hypot(*(S("sill")-S("db")[-1]).T)):np.argmin(np.hypot(*(S("sill")-S("dc")[-1]).T))],S("dc")[::-1],q((1290,170),(1200,163))])
        if name=="bF": P=np.vstack([S("fb"),q((290,430),(290,567),(-5,567),(-5,200),(60,200),(100,380))])
        if name=="rb": P=np.vstack([S("qb"),q((1720,300),(1745,262),(1899,205),(1899,567),(1560,567),(1520,470))])
        if name=="roof": P=np.vstack([S("rf"),q((1385,120),(1400,-5),(760,-5),(775,100))])
        if name=="fbF": A=S("fbF"); A=A if A[0][1]>A[-1][1] else A[::-1]; P=np.vstack([A if A[0][0]<A[-1][0] else A[::-1],q((470,215),(470,379),(-9,379),(-9,130),(150,130),(330,200))])
        if name=="rbR": A=S("qbR"); A=A if A[0][0]<A[-1][0] else A[::-1]; P=np.vstack([A,q((475,250),(475,415),(-9,415),(-9,150),(215,150),(310,170))])
        s.RG[name]=inpoly(s,P); return s.RG[name]
    return f
def G1(s): return grid(s)[1]
GL=("Window.1191","Window.1192","Window.1198"); GT=("Coloured.0140","Coloured.0150","Coloured.0143")
def DLO(s):
    if not hasattr(s,"DL"): g=s.mask(*GL); s.DLg=g; s.DL=clean(g|(~s.mask(BD,HD,TK)&pbox(s,575,150,1475,290)&inpoly(s,opx(s,(572,284),(700,190),(780,168),(900,155),(1200,152),(1330,165),(1475,215),(1485,250),(1000,275))))&~s.mask(SU),7,400,9000)
    return s.DL
def dloT(s): return DLO(s)&~ero(s.mask(*GL),4)
def side(n): return lambda s:s.mask(BD)&reg(n)(s)&~DLO(s)&((grid(s)[0]>.59)|(n=='fender'))
def rest(s): return s.mask(BD)&~reg("fender")(s)&~side("doorF")(s)&~side("doorR")(s)&~reg("bF")(s)&~reg("rb")(s)&~reg("roof")(s)&(G1(s)>-1.0)&(G1(s)<2.18)&~DLO(s)
TUP=lambda s:inpoly(s,opx(s,(-9,311.5),(60,311.5),(100,311.8),(118,312.5),(150,309),(260,296),(260,240),(-9,240)))
TLO=lambda s:inpoly(s,opx(s,(-9,319.5),(60,319.5),(100,319.5),(122,320),(170,328),(260,329),(260,420),(-9,420)))
SPOI=lambda s:G1(s)>-.15+(459-263)*.0025
P0=dict(maxt=700,err=.003,line=1500,gap=.0005,flange=.004,minc=200,minh=600)
PANELS=dict(
 hood=("Body","over",lambda s:s.mask(HD),P_(gap=.0014,sym=True,maxt=3000,err=.0022,minh=3000,edge=2)),
 fender=("Body","over",side("fender"),P_(gap=.0006,maxt=1700,err=.0022,minh=3000)),
 doorF=("Body","over",lambda s:side("doorF")(s)|HND(s)&reg("doorF")(s),P_(gap=.0006,fill=HND,maxt=1700,err=.0022,minh=9000)),
 doorR=("Body","over",lambda s:side("doorR")(s)|HND(s)&reg("doorR")(s),P_(gap=.0006,fill=HND,maxt=1700,err=.0022,minh=9000)),
 frame=("Body","over",rest,P_(gap=.0006,maxt=3400,err=.0022,minh=3000,minc=2500)),
 roof=("Roof","over",lambda s:s.mask(BD)&reg("roof")(s),P_(sym=True,maxt=900,err=.0028,minh=9000)),
 trunk=("Body","deck",lambda s:s.mask(TK)&SPOI(s),P_(gap=.0004,sym=True,minh=600,maxt=1200,err=.0022,line=1200,minc=3000)),
 trunkM=("Body","deck",lambda s:(s.mask(TK)|pbox(s,-9,286,60,309))&~SPOI(s)&TUP(s),P_(gap=.0004,fill=lambda s:pbox(s,-9,286,60,309),sym=True,minh=600,maxt=1300,err=.0022,line=1200,minc=2000)),
 trunkP=("Body","deck",lambda s:(s.mask(TK)|s.mask("ManufacturerPlate.1016")|pbox(s,-9,317,63,372)|pbox(s,132,346,192,366))&~SPOI(s)&TLO(s),P_(gap=.0004,fill=lambda s:pbox(s,-9,319,63,372)|pbox(s,132,346,192,366),sym=True,minh=600,maxt=1300,err=.0022,line=1200,minc=2000)),
 bumperF=("Body","front",lambda s:s.mask(BD)&reg("fbF")(s)&~pbox(s,-9,333,196,379),P_(gap=.0002,sym=True,maxt=2200,err=.0022,line=1200,minh=600,minc=300)),
 bumperR=("Body","rear",lambda s:s.mask(BD)&reg("rbR")(s),P_(gap=.0002,sym=True,maxt=2600,err=.0022,line=1200,minh=600,minc=1500)),
 lampF=("LampCover","front",lambda s:s.mask("Window.1179"),P_(maxt=420,err=.0026,line=1200,gap=-.0004,edge=1)),
 lampFb=("Shadow","front",lambda s:dil(s.mask("Window.1179"),4),P_(fill=lambda s:dil(s.mask("Window.1179"),7),maxt=160,err=.003,line=1200,gap=0,edge=1,flange=0,lift=-.012)),
 tailO=("TailLens","rear",lambda s:s.mask("Window.1181"),P_(maxt=420,err=.0016,line=40,gap=.0006,edge=1,minh=3000)),
 tailI=("TailLens","rear",lambda s:s.mask("Window.1183"),P_(maxt=320,err=.0016,line=40,gap=.0006,edge=1,minh=3000)),
 tailOb=("Shadow","rear",lambda s:dil(s.mask("Window.1181"),5),P_(fill=lambda s:dil(s.mask("Window.1181"),7),maxt=120,err=.003,line=60,gap=0,edge=1,flange=0,lift=-.012)),
 tailIb=("Shadow","rear",lambda s:dil(s.mask("Window.1183"),8),P_(fill=lambda s:dil(s.mask("Window.1183"),10),maxt=120,err=.003,line=60,gap=0,edge=1,flange=0,lift=-.012)),
 glassW=("Glass","over",lambda s:s.mask("Window.1185")|pbox(s,515,-5,757,57),P_(fill=lambda s:pbox(s,680,-5,757,60),lift=-.0022,sym=True,maxt=420,err=.003,line=1500,gap=0,flange=0,minh=9000)),
 glassB=("Glass","over",lambda s:s.mask("Window.1186"),P_(lift=-.0022,sym=True,maxt=520,err=.0015,line=1500,gap=0,flange=0,minh=3000)),
 glassF=("Glass","over",lambda s:s.mask("Window.1191"),P_(lift=-.0022,maxt=460,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 glassR=("Glass","over",lambda s:s.mask("Window.1192"),P_(lift=-.0022,maxt=420,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 glassQ=("Glass","over",lambda s:s.mask("Window.1198"),P_(lift=-.0022,maxt=200,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 surW=("Trim","over",lambda s:inpoly(s,opx(s,(452,-5),(455,60),(462,140),(480,210),(540,264),(600,240),(790,172),(815,160),(803,90),(792,-5)))&~s.mask(BD,HD)&~ero(PANELS["glassW"][2](s),2),P_(fill=lambda s:~s.mask(SU),sym=True,maxt=1300,err=.003,line=1500,gap=.0004,flange=0,minc=300,lift=0)),
 surB=("Trim","over",lambda s:(dil(s.mask(SB),2)|s.mask("Window.1186"))&~s.mask(BD,TK)&~ero(s.mask("Window.1186"),2),P_(fill=lambda s:~s.mask(SB),sym=True,maxt=900,err=.003,line=1500,gap=.0004,flange=0,minc=300,lift=0)),
 dloF=("Trim","over",lambda s:dloT(s)&reg("doorF")(s),P_(fill=lambda s:~s.mask(*GL,*GT),lift=0,**P0)),
 dloR=("Trim","over",lambda s:dloT(s)&reg("doorR")(s),P_(fill=lambda s:~s.mask(*GL,*GT),lift=0,**P0)),
 dloQ=("Trim","over",lambda s:dloT(s)&~reg("doorR")(s)&(G1(s)>.9),P_(fill=lambda s:~s.mask(*GL,*GT),lift=0,**P0)),
 maskF=("Trim","front",lambda s:s.mask("Coloured.0115")&~pbox(s,-9,322.6,205,379),P_(gap=.0004,sym=True,maxt=1500,err=.0020,line=1200,minh=600,minc=600)),
 bandR=("Trim","rear",lambda s:s.mask("GrilleNoAlpha1.0351"),P_(gap=.0004,sym=True,maxt=300,err=.0020,line=1200,minh=600,minc=600)),
 bezR=("Trim","rear",lambda s:s.mask("Coloured.0121"),P_(gap=.0003,sym=False,maxt=500,err=.0022,line=1200,minh=600,minc=150)),
 pockR=("GrilleMesh","rear",lambda s:s.mask("GrilleNoAlpha1.0353","GrilleNoAlpha6.0419")|s.mask("Coloured.0181"),P_(gap=-.0034,maxt=200,err=.0022,line=1200,minh=600,minc=600)),
 reflR=("Taillights","rear",lambda s:s.mask("Window.1187"),P_(gap=.0004,maxt=120,err=.0016,line=1200,minh=600,minc=200)),
 diffR=("Trim","rear",lambda s:s.mask("Coloured.0116"),P_(gap=.0004,sym=True,maxt=1500,err=.0024,line=1200,minh=300,minc=600)),
)
FIELDS=dict(side=(["fender","doorF","doorR","frame"],dict(lu=20,lv=60,thr=.004,edge=4,steep=5,q=2,nrm=dict(lu=40,lv=150,thr=.006))),
 hood=(["hood"],dict(sym=True,lu=30,lv=60,thr=.004,edge=4,steep=4,q=2,nrm=dict(lu=80,lv=400,thr=.02))),
 roof=(["surW","glassW","roof"],dict(sym=True,lu=80,lv=80,thr=.006,edge=4,steep=4,q=4,nrm=dict(lu=600,lv=600,thr=.03))),
 back=(["surB","glassB"],dict(sym=True,lu=200,lv=200,thr=.01,edge=4,steep=4,q=4,nrm=dict(lu=1000,lv=1000,thr=.05))),
 win=(["dloF","dloR","dloQ","glassF","glassR","glassQ"],dict(lu=120,lv=300,thr=.008,edge=4,steep=5,q=2,nrm=dict(lu=600,lv=1500,thr=.05))),
 lampF=(["lampF","lampFb"],dict(lu=60,lv=60,thr=.006,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 tailO=(["tailO","tailOb"],dict(lu=15,lv=30,thr=.01,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.05))),
 tailI=(["tailI","tailIb"],dict(lu=15,lv=30,thr=.01,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.05))),
 trunk=(["trunk"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 trunkM=(["trunkM"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 trunkP=(["trunkP"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 bumperF=(["bumperF"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 maskF=(["maskF"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 bandR=(["bandR"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 bezR=(["bezR"],dict(sym=False,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 pockR=(["pockR"],dict(sym=False,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 reflR=(["reflR"],dict(sym=False,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 diffR=(["diffR"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 bumperR=(["bumperR"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))))
JOBS=dict(A=["side"],B=["hood"],C=["roof"],D=["trunk","trunkM","trunkP"],E=["bumperF"],F=["bumperR"],G=["lampF","tailO","tailI","back"],H=["win"],I=["maskF"],K=["bandR","bezR","pockR","reflR"],L=["diffR"])
