# Avdi S5: name -> (part, chart, mask, options). Seams and creases are read off the label pictures (px) and snapped to the measured line.
PXC=dict(over=lambda x,y:(y*.0025,-2.30+x*.0025),front=lambda x,y:(x*.0025,.10+(379-y)*.0025),rear=lambda x,y:(x*.0025,.14+(415-y)*.0025),deck=lambda x,y:(x*.0025,-.15+(459-y)*.0025))
BD="paint14.0200"; HD="paint14.0202"; TK="paint14.0201"; DF="paint14.0206"; DR="paint14.0204"; RF="paint14.0214"; SU="Dashsc.0382"; BR="Dashsc.0399"
SHARP=("shelf",)
SEAM=dict(
 fb=("over",[(177,363),(167,377),(161,388),(162,392.5),(168,395),(200,400),(233,404.5)]),
 sl=("over",[(508,507),(550,507.5),(599,506.5)]),
 qb=("over",[(1756,312),(1763,328),(1769,343),(1768,352),(1760,357.5),(1720,367),(1683,376),(1640,386),(1603,394.5)]),
 shelf=("rear",[(212,79),(235,86),(255,94),(275,104),(296,115)]))
VIA=dict(fbF=("over","fb"),qbR=("over","qb"),shelfO=("rear","shelf"))
CREASE=dict(over=[
 [(30,97),(100,110),(200,122),(300,127),(400,133),(490,139)],
 [(40,210),(100,223.3),(150,234),(200,243.3),(250,249.3),(300,254),(350,258.7),(400,263),(450,267.3),(500,271),(598,276)],
 [(593,313.5),(693,312),(793,310.7),(893,309),(993,306.7),(1027,306),(1150,302.7),(1283,298),(1417,293.3),(1500,289.3),(1600,284),(1732,280.5)],
 [(640,245),(693,224),(760,205),(843,183),(927,169),(1000,164.5),(1100,163),(1193,163.5),(1283,165.5),(1383,176.5),(1450,183),(1550,196.7),(1650,211.7),(1717,217),(1800,219)],
 [(600,458),(750,446),(913,435.7),(1007,430.7),(1150,421),(1300,414)],
 [(627,470),(800,457),(1010,445),(1193,437),(1233,438),(1280,445)],
 [(530,495),(600,491.7),(800,484),(1010,476),(1150,469),(1277,460)],
 [(182,527),(184,467),(200,410),(233,377),(283,353),(333,347),(383,348),(433,360),(473,383),(507,423),(523,457),(529,500),(529,537)],
 [(1313,527),(1313,473),(1317,430),(1337,397),(1377,368),(1433,348),(1493,343),(1550,352),(1600,373),(1633,403),(1653,440),(1661,480),(1660,507)]],
 deck=[[(0,271.5),(90,271.5),(150,270),(243,268)],[(0,279),(90,279),(150,278),(238,276)],[(0,379),(100,379),(165,378)]],
 front=[[(175,191.5),(233,188),(300,183),(360,177)],[(157,301),(170,273),(187,243),(207,232),(250,223),(300,215),(347,213)],
  [(187,252),(233,243),(300,231),(320,231),(333,243),(343,273),(353,300),(357,327)],[(347,327),(390,323)],[(440,160),(405,203),(388,250),(382,300),(378,340)]],
 rear=[[(0,232),(150,234),(227,236),(253,228),(277,213)],[(0,276.7),(173,278.5)],[(240,267),(283,260),(333,263),(373,287)],[(250,268),(317,280),(373,287)],[(267,338),(360,353)],[(440,195),(395,243),(373,290),(363,327),(359,370)]])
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
    J_=jump(s)*~dil(HND(s)|VENT(s),2) if s.name=="over" else jump(s); s.CL=[snap(s,dense(topx(s,P)),J_,3 if s.name=="deck" else 7,.0015,dict(over=260,deck=900).get(s.name,60)) for P in CREASE.get(s.name,[])]; m=np.zeros(s.L.shape,bool)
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
HND=lambda s:pbox(s,905,304,1012,347)|pbox(s,1275,293,1382,336)
VENT=lambda s:inpoly(s,opx(s,(585,315.5),(655,313.5),(664,320),(655,326),(585,327)))
MSH=lambda s:inpoly(s,opx(s,(607,275.5),(700,275.5),(700,312),(594,312)))
TBAD=lambda s:dil(s.mask("paint14.0207"),2)|pbox(s,-5,284,42,315)
RAIL=[(560,273.5),(613,273.5),(700,274.5),(800,273.5),(900,272),(1000,270),(1040,267.5),(1395,252),(1400,247)]
def reg(name):
    """region masks; a chart pixel is (u index, v index); in the over chart u runs down the flank and v runs to the tail"""
    def f(s):
        if not hasattr(s,"RG"): s.RG={}
        if name in s.RG: return s.RG[name]
        if name=="fender": B=seam(s,"fb"); S=seam(s,"sl"); P=np.vstack([B[::-1]*1.,opx(s,(215,322),(215,290),(607,290),(607,400)),[(S[-1][0],S[-1][1]+6)],S[::-1],opx(s,(500,507),(380,440))])
        if name=="bF": B=seam(s,"fb"); P=np.vstack([opx(s,(215,322)),B,opx(s,(300,420),(300,567),(-5,567),(-5,180),(60,180))])
        if name=="rb": S=seam(s,"qb"); P=np.vstack([S,opx(s,(1560,470),(1560,567),(1899,567),(1899,205),(1812,205)),seam(s,"shelfO"),opx(s,(1732,280.5))])
        if name=="fbF": S=seam(s,"fbF"); P=np.vstack([S if S[0][1]>S[-1][1] else S[::-1],opx(s,(470,215),(470,379),(-9,379),(-9,130),(150,130),(399,115))])
        if name=="rbR": S=seam(s,"qbR"); S=S if S[0][0]<S[-1][0] else S[::-1]; P=np.vstack([S,opx(s,(450,270),(450,415),(-9,415),(-9,60),(250,60)),seam(s,"shelf")[::1],opx(s,(292,118),(289,150))])
        if name=="shU": S=seam(s,"shelf"); P=np.vstack([opx(s,(205,60),(205,80)),S,opx(s,(296,60))])
        if name=="shL": S=seam(s,"shelf"); P=np.vstack([S,opx(s,(296,116),(289.5,117.5),(180,117.5),(200,79))])
        if name=="belt": P=opx(s,*[(x,y) for x,y in RAIL],(1400,290),(560,290))
        if name=="wsc": P=opx(s,(480,-5),(482,60),(486,100),(498,160),(508,200),(525,228),(560,256),(594,268),(640,246),(845,166),(905,152),(890,60),(884,-5))
        if name=="bpl": P=opx(s,(1040,268),(1040,257),(1072,175),(1072,150),(560,150),(560,290),(1040,290))
        s.RG[name]=inpoly(s,P); return s.RG[name]
    return f
GL=("1.0256","1.0262","12Mtl.0364")
def DLO(s):
    """everything between the painted window opening and the glass"""
    if not hasattr(s,"DL"): g=s.mask(*GL); m=clean(g|(s.mask(SU,BR)&(G1(s)>-.80)&(G1(s)<1.58))|MSH0(s),7,400,9000); s.DLg=g; s.DL=m
    return s.DL
MSH0=lambda s:inpoly(s,opx(s,(607,274),(690,274.5),(690,255),(665,255)))
BELT=lambda s:inpoly(s,opx(s,(604,276),(700,277),(800,276),(900,274.5),(1000,272),(1041,270),(1396,254),(1385,240.5),(1300,244.3),(1100,254.5),(1000,259.3),(850,263),(690,264.5),(683,263),(669,263)))
NOT=lambda s:pbox(s,526,313,597,325.5)
TKF=lambda s:(s.mask(TK,"paint14.0207")|(TBAD(s)&~s.mask(BD)))&~s.mask("glassRed7.0027")
TUP=lambda s:inpoly(s,opx(s,(-9,316.6),(60,316.6),(117,316.2),(135,314.6),(260,302),(260,160),(-9,160)))
TLO=lambda s:inpoly(s,opx(s,(-9,321.6),(60,321.6),(117,321.6),(135,322),(260,330),(260,400),(-9,400)))
RCO=lambda s:inpoly(s,opx(s,(196,124),(239,125),(258,161),(243,161),(231,145),(196,144)))&~s.mask(TK,BD,"glassRed7.0027")
RCI=lambda s:inpoly(s,opx(s,(104,129),(203,129),(203,144),(120,144)))&~s.mask(TK,BD,"glassRed7.0025")
RFL=lambda s:dil(s.mask("glassRed6.0023"),5)&~ero(s.mask(BD),4)&(G1(s)>.412)
TLOm=lambda s:inpoly(s,opx(s,(204,112),(250,112),(275,114.3),(288,116.8),(290.8,119.5),(289.8,140),(288,151),(285,161.5),(240,161.3),(187.4,160.3),(194,146),(198.5,136),(201,124)))
TLIm=lambda s:inpoly(s,opx(s,(100,124.5),(106,119),(125,115.3),(160,113.2),(202.5,112),(199.5,124),(197,136),(192.5,146),(186,160),(170,157.5),(150,153.4),(125,146.8),(115,140),(106,131)))
def opn(m,k): return m&dil(ero(m,k),k+1)
PIL=lambda s:s.mask(SU)&inpoly(s,opx(s,(1052,180),(1086,180),(1068,255),(1018,255)))
def dloT(s): return DLO(s)&~ero(s.mask(*GL),4)&~BELT(s)
P0=dict(maxt=700,err=.003,line=1500,gap=.0005,flange=.004,minc=200,minh=600)
PANELS=dict(
 hood=("Body","over",lambda s:s.mask(HD),P_(gap=.0014,sym=True,maxt=3000,err=.0022,minh=3000,edge=2)),
 fender=("Body","over",lambda s:(s.mask(BD)&reg("fender")(s))|(NOT(s)&~s.mask(HD,DF)),P_(fill=NOT,gap=.0006,maxt=1700,err=.0022,minh=3000)),
 doorF=("Body","over",lambda s:s.mask(DF)|MSH(s)&~s.mask(HD,SU)|(VENT(s)&(G1(s)>-.82)),P_(gap=.0006,fill=lambda s:HND(s)|MSH(s)|VENT(s),maxt=1700,err=.0022,minh=9000)),
 doorR=("Body","over",lambda s:s.mask(DR),P_(gap=.0006,fill=HND,maxt=1700,err=.0022,minh=9000)),
 frame=("Body","over",lambda s:s.mask(BD)&~reg("fender")(s)&~reg("bF")(s)&~reg("rb")(s)&(G1(s)>-1.05)&(G1(s)<2.25),P_(gap=.0006,maxt=3400,err=.0022,minh=3000,minc=6000)),
 roof=("Roof","over",lambda s:s.mask(RF),P_(sym=True,maxt=700,err=.0028,minh=9000)),
 hatchS=("Body","over",lambda s:s.mask(TK)&(G1(s)<1.55),P_(sym=True,maxt=300,err=.0022,minh=3000,gap=.0004)),
 trunk=("Body","deck",lambda s:TKF(s)&TUP(s),P_(gap=.0004,fill=TBAD,sym=True,minh=600,maxt=1900,err=.0022,line=1200,minc=3000)),
 trunkP=("Body","deck",lambda s:TKF(s)&TLO(s),P_(gap=.0004,fill=TBAD,sym=True,minh=600,maxt=1200,err=.0022,line=1200,minc=3000)),
 bumperF=("Body","front",lambda s:s.mask(BD)&reg("fbF")(s),P_(gap=.0002,sym=True,maxt=2200,err=.0022,line=1200,minh=600,minc=300)),
 bumperR=("Body","rear",lambda s:(s.mask(BD)&reg("rbR")(s)&~reg("shU")(s)&~reg("shL")(s)&~inpoly(s,opx(s,(240,346),(285,367.5),(300,385),(240,385))))|RFL(s),P_(fill=RFL,gap=.0002,sym=True,maxt=2600,err=.0022,line=1200,minh=600,minc=3000)),
 cornR=("Body","rear",lambda s:s.mask(BD)&reg("shL")(s),P_(gap=.0004,maxt=300,err=.0022,line=1200,minh=600,minc=200)),
 lampF=("LampCover","front",lambda s:s.mask("1.0248"),P_(maxt=420,err=.0026,line=1200,gap=-.0004,edge=1)),
 tailO=("TailLens","rear",TLOm,P_(fill=lambda s:TLOm(s)&(RCO(s)|~s.mask("glassRed7.0025")),maxt=420,err=.0016,line=40,gap=.0006,edge=1,minh=3000)),
 tailI=("TailLens","rear",TLIm,P_(fill=lambda s:TLIm(s)&(RCI(s)|~s.mask("glassRed7.0027")),maxt=320,err=.0016,line=40,gap=.0006,edge=1,minh=3000)),
 tailOb=("Shadow","rear",lambda s:dil(TLOm(s),5),P_(fill=lambda s:dil(TLOm(s),7),maxt=120,err=.003,line=60,gap=0,edge=1,flange=0,lift=-.009)),
 tailIb=("Shadow","rear",lambda s:dil(TLIm(s),5),P_(fill=lambda s:dil(TLIm(s),7),maxt=120,err=.003,line=60,gap=0,edge=1,flange=0,lift=-.017)),
 lampFb=("Shadow","front",lambda s:dil(s.mask("1.0248"),4),P_(fill=lambda s:dil(s.mask("1.0248"),7),maxt=160,err=.003,line=1200,gap=0,edge=1,flange=0,lift=-.012)),
 glassW=("Glass","over",lambda s:s.mask("1.0251"),P_(lift=-.0022,sym=True,maxt=420,err=.003,line=1500,gap=0,flange=0,minh=9000)),
 glassS=("Glass","over",lambda s:s.mask("1.0249"),P_(sym=True,maxt=420,err=.003,line=1500,gap=.0004,flange=0,minh=9000)),
 glassB=("Glass","over",lambda s:s.mask("1.0253"),P_(lift=-.0022,sym=True,maxt=520,err=.0015,line=1500,gap=0,flange=0,minh=3000)),
 glassF=("Glass","over",lambda s:s.mask("1.0256"),P_(lift=-.0022,maxt=460,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 glassR=("Glass","over",lambda s:s.mask("1.0262"),P_(lift=-.0022,maxt=420,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 glassQ=("Glass","over",lambda s:s.mask("12Mtl.0364"),P_(lift=-.0022,maxt=200,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 surW=("Trim","over",lambda s:(s.mask("Dashsc.0380")|(reg("wsc")(s)&~s.mask(BD,HD,"1.0251",SU,DF,"1.0249")))&~ero(s.mask("1.0251"),2),P_(fill=lambda s:~s.mask("Dashsc.0380"),sym=True,maxt=1300,err=.003,line=1500,gap=.0004,flange=0,minc=300,lift=0)),
 surB=("Trim","over",lambda s:(dil(s.mask("Dashsc.0389"),2)|(pbox(s,1425,-9,1502,166)&~s.mask(RF)))&~s.mask(BD,TK)&~ero(s.mask("1.0253"),2),P_(fill=lambda s:~s.mask("Dashsc.0389"),sym=True,maxt=900,err=.003,line=1500,gap=.0004,flange=0,minc=300,lift=0)),
 dloT=("Trim","over",dloT,P_(fill=lambda s:~s.mask(*GL)&~PIL(s),lift=0,**P0)),
 reflR=("TailLens","rear",lambda s:s.mask("glassRed6.0023"),P_(fill=lambda s:dil(s.mask("glassRed6.0023"),6),maxt=90,err=.002,line=25,gap=0,edge=0,minc=60,minh=600,lift=.0026,flange=.005)),
)
FIELDS=dict(side=(["fender","doorF","doorR","frame"],dict(lu=20,lv=60,thr=.004,edge=4,steep=5,q=2,nrm=dict(lu=40,lv=150,thr=.006))),
 cornR=(["cornR"],dict(lu=30,lv=30,thr=.004,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 hood=(["hood"],dict(sym=True,lu=30,lv=60,thr=.004,edge=4,steep=4,q=2,nrm=dict(lu=80,lv=400,thr=.02))),
 roof=(["surW","glassW","glassS","roof","hatchS"],dict(sym=True,lu=80,lv=80,thr=.006,edge=4,steep=4,q=4,nrm=dict(lu=600,lv=600,thr=.03))),
 back=(["surB","glassB"],dict(sym=True,lu=200,lv=200,thr=.01,edge=4,steep=4,q=4,nrm=dict(lu=1000,lv=1000,thr=.05))),
 win=(["dloT","glassF","glassR","glassQ"],dict(lu=120,lv=300,thr=.008,edge=4,steep=5,q=2,nrm=dict(lu=600,lv=1500,thr=.05))),
 lampF=(["lampF","lampFb"],dict(lu=60,lv=60,thr=.006,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 tailO=(["tailO","tailOb"],dict(lu=15,lv=30,thr=.01,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.05))),
 tailI=(["tailI","tailIb"],dict(lu=15,lv=30,thr=.01,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.05))),
 trunkP=(["trunkP"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 trunk=(["trunk"],dict(rows=(277.5,320),sym=True,lu=300,lv=40,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 bumperF=(["bumperF"],dict(sym=True,lu=30,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 bumperR=(["bumperR","reflR"],dict(sym=True,lu=150,lv=60,thr=.009,edge=3,steep=6,q=2,nrm=dict(lu=1500,lv=600,thr=.05))))
JOBS=dict(A=["side"],B=["hood"],C=["roof"],D=["trunk","trunkP","cornR"],E=["bumperF"],F=["bumperR","reflR"],G=["lampF","tailO","tailI","back"],H=["win"])
