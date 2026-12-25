# Elantis N: name -> (part, chart, mask, options). Seams and creases are read off the label pictures (px) and snapped to the measured line.
PXC=dict(over=lambda x,y:(y*.0025,-2.30+x*.0025),front=lambda x,y:(x*.0025,.10+(379-y)*.0025),rear=lambda x,y:(x*.0025,.14+(415-y)*.0025),deck=lambda x,y:(x*.0025,-.15+(459-y)*.0025))
SH="Paint.1485"; TK="Paint.1486"; DF="Paint.1490"; DR="Paint.1487"
SEAM=dict(
 hf=("over",[(62,0),(62,60),(63,150),(67,180),(72,205),(80,238),(88,263),(105,287),(135,322)]),
 hs=("over",[(135,323),(200,319),(283,314),(400,303),(487,297)]),
 hc=("over",[(484,297),(493,283),(502,270),(510,264)]),
 fb=("over",[(214,352),(240,360),(268,371),(300,381)]),
 qb=("over",[(1566,389),(1600,370),(1650,341),(1700,314),(1726,299)]),
 shelf=("rear",[(-3,195),(50,194.7),(100,194),(200,192),(225,189.5),(240,185),(252,178),(262,170),(272,160)]),
 lip=("deck",[(0,268.5),(100,269),(190,268),(225,267),(255,263.5),(280,259),(298,253),(311,248)]))
VIA=dict(hfF=("over","hf"),fbF=("over","fb"),qbR=("over","qb"),lipR=("deck","lip"))
CREASE=dict(over=[
 [(18,88),(60,109),(100,122),(200,152),(300,170),(400,183),(452,191)],
 [(33,262),(88,266),(150,270),(300,273),(500,273),(560,274),(583,273)],
 [(500,361),(545,358),(700,345),(900,330),(1000,323),(1200,308),(1300,301),(1440,291)],
 [(500,361),(600,361),(700,361),(800,360),(900,349),(1000,336),(1100,325),(1250,309),(1340,301)],
 [(800,360),(900,381),(1000,403),(1100,427),(1210,450)],
 [(1210,450),(1100,457),(1000,463),(850,472),(700,482),(655,487),(630,496)],
 [(1407,272),(1533,258),(1700,247),(1783,242)],
 [(1513,235),(1573,234)],
 [(1493,288),(1570,281),(1660,273)],[(1493,288),(1600,287),(1687,287)],
 [(1350,180),(1430,183),(1510,187),(1657,192)],
 [(1623,410),(1700,367),(1783,322)],[(1623,410),(1680,397),(1717,385),(1740,366),(1763,343),(1783,322)],
 [(217,418),(240,390),(267,370),(300,355),(333,348),(366,346),(400,348),(450,364),(490,389),(530,420)],
 [(1377,353),(1430,342),(1463,339),(1510,342),(1560,360),(1600,390),(1625,420),(1638,450),(1646,490)]],
 deck=[[(0,212),(100,210),(180,201),(218,197)],[(218,197),(227,170),(236,145)],[(219,265),(230,205),(241,150)],[(285,257),(297,214)]],
 front=[[(403,190),(410,170),(424,150),(445,139),(470,133),(500,130),(540,129)]],
 rear=[[(0,170.5),(100,170.5),(172,170)],[(143,100),(160,82),(180,62)],
  [(396,267),(350,240),(268,175)],[(396,267),(360,256),(325,242),(300,212),(268,175)]])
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
    s.SM[k]=snap(s,A,jump(s) if k=="lip" else g,6,.004 if k=="lip" else .0004); return s.SM[k]
def jump(s):
    """how sharply the measured surface direction turns at each pixel"""
    if hasattr(s,"JP"): return s.JP
    n=s.N; ok=np.abs(n).sum(2)>0; J=np.zeros(s.L.shape)
    for d in ((2,0),(0,2),(2,2),(2,-2)):
        a=np.stack([shift(n[...,k],*d,0.) for k in range(3)],-1); b=np.stack([shift(n[...,k],-d[0],-d[1],0.) for k in range(3)],-1); g=(np.abs(a).sum(2)>0)&(np.abs(b).sum(2)>0)&(shift(s.L,*d,-1)==shift(s.L,-d[0],-d[1],-1)); J=np.maximum(J,np.where(g,1-(a*b).sum(2),0))
    s.JP=J; return J
def creases(s):
    if hasattr(s,"CL"): return s.CL
    J_=jump(s)*~dil(HND(s),2) if s.name=="over" else jump(s); s.CL=[snap(s,dense(topx(s,P)),J_,7,.0015,260 if s.name=="over" else 60) for P in CREASE.get(s.name,[])]; m=np.zeros(s.L.shape,bool)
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
def X_(s,u): return (u-s.u[0])/s.h
def Y_(s,v): return (v-s.v[0])/s.h
def opx(s,*P): return topx(s,P)
def reg(name):
    """region masks; a chart pixel is (u index, v index); in the over chart u runs down the flank and v runs to the tail"""
    def f(s):
        if not hasattr(s,"RG"): s.RG={}
        if name in s.RG: return s.RG[name]
        if name=="hood": A=seam(s,"hf"); B=seam(s,"hs"); C=seam(s,"hc"); P=np.vstack([[(-9,A[0][1])],A,B[1:-1],C,opx(s,(520,240),(520,0)),[(-9,9999)]])
        if name=="fender": B=seam(s,"hs"); C=seam(s,"hc"); D_=seam(s,"fb"); P=np.vstack([D_[::-1]*1.,opx(s,(150,330)),B,C[:1],opx(s,(487,298),(545,293.5),(600,291),(600,420),(570,520),(570,560),(500,560),(380,470))])
        if name=="rb": S=seam(s,"qb"); P=np.vstack([S,opx(s,(1760,280),(1950,250),(1950,567),(1566,567))])
        if name=="tl": S=seam(s,"lip"); P=np.vstack([[(-9,S[0][1])],S,[(S[-1][0]+20,S[-1][1]+4),(S[-1][0]+20,999),(-9,999)]])
        if name=="nose": S=seam(s,"hfF"); P=np.vstack([[(-9,S[0][1])],S,[(S[-1][0]+30,S[-1][1]-3),(S[-1][0]+30,170),(-9,170)]])
        if name=="fbF": S=seam(s,"fbF"); P=np.vstack([S,opx(s,(560,200),(560,379),(300,379),(300,170),(370,140))])
        if name=="rbR": S=seam(s,"qbR"); P=np.vstack([S[::-1],opx(s,(560,240),(560,415),(-9,415),(-9,140),(296,140))])
        if name=="shU": S=seam(s,"shelf"); P=np.vstack([[(-9,S[0][1])],S,[(S[-1][0]+4,999),(-9,999)]])
        if name=="frit": P=opx(s,(466,-5),(469,30),(476,75),(488,120),(505,170),(530,222),(566,268),(600,300),(1900,300),(1900,-5))
        if name=="dF": P=opx(s,(1040,150),(1036,172),(1022,215),(1008,262),(1006,300),(560,300),(560,150))
        if name=="cowl": P=opx(s,(420,-5),(420,200),(490,300),(566,268),(530,222),(505,170),(488,120),(476,75),(469,30),(466,-5))
        if name=="tlR": S=seam(s,"lipR"); P=np.vstack([[(-9,S[0][1])],S,[(S[-1][0]+30,S[-1][1]-3),(S[-1][0]+30,999),(-9,999)]])
        s.RG[name]=inpoly(s,P); return s.RG[name]
    return f
def pbox(s,x0,y0,x1,y1): return inpoly(s,opx(s,(x0,y0),(x1,y0),(x1,y1),(x0,y1)))
HND=lambda s:pbox(s,866,288,1000,333)|pbox(s,1290,262,1412,306)
def MSH(s):
    """door skin hidden from above by the mirror: below a straight line between the door's top edge on both sides of it"""
    m=s.mask(DF); r0,r1=[int(round((-2.30+x*.0025-s.v[0])/s.h)) for x in (590,730)]; t=lambda r:np.median([np.where(m[k])[0].min() for k in range(r-3,r+4)]); a,b=t(r0),t(r1); o=np.zeros(m.shape,bool)
    for r in range(r0,r1): c=int(round(a+(b-a)*(r-r0)/(r1-r0))); o[r,c:c+int(.10/s.h)]=True
    return o&~s.mask(DR,SH)
PLT=lambda s:pbox(s,24,210,80,220.4)
FUEL=lambda s:False
BADGE=lambda s:pbox(s,-5,138,46,176)
TBAD=lambda s:pbox(s,-5,62,32,102)|pbox(s,-5,138,110,151)|pbox(s,-5,50,100,64)
def DLO(s):
    """everything between the painted window opening and the glass: one black surround tucked under both"""
    if not hasattr(s,"DL"): g=s.mask("Window.1649","Window.1651"); m=clean(g|s.mask("Coloured.0062","Coloured.0070")|(s.mask("Coloured.0056")&(G0(s)<.735)&~pbox(s,560,268,692,330)),7,400,9000)&~pbox(s,0,297,1900,560); s.DL=dil(m,3)&~ero(g,3)
    return s.DL
PANELS=dict(
 hood=("Body","over",lambda s:s.mask(SH)&reg("hood")(s),P_(gap=.0006,sym=True,maxt=2600,err=.0022,minh=60,edge=2)),
 fender=("Body","over",lambda s:s.mask(SH)&reg("fender")(s),P_(gap=.0006,maxt=1700,err=.0022,minh=3000)),
 doorF=("Body","over",lambda s:s.mask(DF)|MSH(s),P_(gap=.0006,fill=lambda s:HND(s)|MSH(s),maxt=1700,err=.0022,minh=9000)),
 doorR=("Body","over",lambda s:s.mask(DR),P_(gap=.0006,fill=HND,maxt=1700,err=.0022,minh=9000)),
 frame=("Body","over",lambda s:s.mask(SH)&~reg("hood")(s)&~reg("fender")(s)&~reg("rb")(s)&(G1(s)>-1.3)&(G1(s)<2.04),P_(gap=.0006,maxt=3400,err=.0022,minh=3000,minc=6000)),
 roof=("Roof","over",lambda s:s.mask("Paint.1504"),P_(sym=True,maxt=700,err=.0028,minh=9000)),
 trunk=("Body","deck",lambda s:s.mask(TK)&reg("tl")(s),P_(gap=-.0010,sym=True,minh=9000,maxt=1300,err=.0022,minc=3000)),
 nose=("Body","front",lambda s:s.mask(SH,"Coloured.0067","Paint.1523")&reg("nose")(s),P_(gap=.0001,fill=BADGE,sym=True,maxt=900,err=.0022,line=1200,minh=3000)),
 bumperF=("Body","front",lambda s:s.mask(SH)&reg("fbF")(s),P_(gap=.0002,maxt=1200,err=.0022,line=1200,minh=600)),
 bumperR=("Body","rear",lambda s:(s.mask(SH)|PLT(s))&reg("rbR")(s)&~reg("shU")(s),P_(fill=lambda s:PLT(s),gap=.0002,sym=True,maxt=2600,err=.0022,line=1200,minh=600,minc=3000)),
 trunkP=("Body","rear",lambda s:(s.mask(TK,"Coloured.0068","Paint.1524","Badge*")|TBAD(s))&~reg("tlR")(s),P_(gap=.0009,fill=TBAD,sym=True,maxt=1600,err=.0022,line=1200,minh=3000,minc=600)),
 lipF=("Body","front",lambda s:s.mask("Paint.1491")&~pbox(s,330.4,0,400,400),P_(sym=True,maxt=700,err=.0022,line=1200,minh=600)),
 lampF=("LampCover","front",lambda s:s.mask("Window.1636"),P_(maxt=420,err=.0026,line=1200,gap=-.0004,edge=1)),
 glassW=("Glass","over",lambda s:s.mask("Window.1639"),P_(sym=True,maxt=420,err=.003,line=1500,gap=0,flange=0,minh=3000)),
 glassB=("Glass","over",lambda s:s.mask("Window.1638"),P_(sym=True,maxt=520,err=.0015,line=1500,gap=0,flange=0,minh=3000)),
 glassF=("Glass","over",lambda s:s.mask("Window.1649"),P_(maxt=460,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 glassR=("Glass","over",lambda s:s.mask("Window.1651"),P_(maxt=420,err=.0012,line=1500,gap=0,flange=0,minh=3000)),
 cornR=("Body","rear",lambda s:s.mask(SH)&reg("rbR")(s)&reg("shU")(s)&(G0(s)>.36),P_(gap=.0004,maxt=300,err=.0022,line=1200,minh=600,minc=300)),
 surr=("Trim","over",lambda s:dil(s.mask("Coloured.0059","Base.0036")&reg("frit")(s),2)&reg("frit")(s)&~ero(s.mask("Window.1639","Window.1638"),2),P_(fill=lambda s:~s.mask("Coloured.0059"),sym=True,maxt=1300,err=.003,line=1500,gap=-.0025,flange=0,minc=300,lift=-.0012)),
 dloF=("Trim","over",lambda s:DLO(s)&reg("dF")(s)&~inpoly(s,opx(s,(540,150),(683,150),(683,262),(669,335),(540,335))),P_(fill=lambda s:~s.mask("Coloured.0056","Coloured.0062","Window.1649"),maxt=700,err=.003,line=1500,gap=.001,flange=.004,minc=200,minh=3000,lift=-.0015)),
 dloR=("Trim","over",lambda s:DLO(s)&~reg("dF")(s),P_(fill=lambda s:~s.mask("Coloured.0056","Coloured.0062","Window.1651","Coloured.0070"),maxt=700,err=.003,line=1500,gap=.001,flange=.004,minc=200,minh=3000,lift=-.0015)),
 cowl=("Trim","over",lambda s:dil(reg("cowl")(s)&~s.mask(SH),14)&~ero(reg("frit")(s),12)&~ero(s.mask(SH),3)&(G1(s)<-.88),P_(fill=lambda s:~s.mask("Coloured.0059"),sym=True,maxt=200,err=.006,line=1500,gap=0,flange=0,minh=3000,lift=-.004)),
)
_n=dict(lu=30,lv=30,thr=.05)
FIELDS=dict(side=(["fender","doorF","doorR","frame"],dict(lu=20,lv=60,thr=.004,edge=4,steep=5,q=2,nrm=dict(lu=40,lv=150,thr=.006))),
 cornR=(["cornR"],dict(lu=30,lv=30,thr=.004,edge=2,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 hood=(["hood"],dict(sym=True,lu=30,lv=60,thr=.004,edge=4,steep=4,q=2,nrm=dict(lu=80,lv=400,thr=.02))),
 roof=(["roof"],dict(sym=True,lu=600,lv=600,thr=.01,edge=3,steep=4,q=4,nrm=dict(lu=4000,lv=4000,thr=.05))),
 trunk=(["trunk"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=5,q=2,nrm=dict(lu=400,lv=200,thr=.02))),
 nose=(["nose"],dict(sym=True,lu=60,lv=10,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=600,lv=60,thr=.02))),
 bumperF=(["bumperF"],dict(lu=30,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=200,lv=200,thr=.02))),
 bumperR=(["bumperR"],dict(sym=True,lu=60,lv=30,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=400,lv=200,thr=.03))),
 trunkP=(["trunkP"],dict(sym=True,lu=100,lv=20,thr=.004,edge=3,steep=6,q=2,nrm=dict(lu=900,lv=120,thr=.03))),
 lipF=(["lipF"],dict(sym=True,lu=30,lv=10,thr=.004,edge=1,steep=6,q=2,nrm=dict(lu=200,lv=60,thr=.03))))
JOBS=dict(B=["hood"],B2=["nose"],C=["roof","trunk"],C2=["trunkP"],D=["bumperF","lipF"],D2=["bumperR","cornR"],E=["lampF","glassW","glassB"],F=["glassF","glassR"],G=["dloF","dloR"],H=["surr"],I=["cowl"],P=["fender","doorF"],Q=["doorR"],R=["frame"])
