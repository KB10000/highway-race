# Mersedez C63 (MercK63Coupe): every outside panel: name -> (part, chart, mask, options). Cut lines follow the shut lines of the real car.
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def inp(U,V,P):
    c=np.zeros(U.shape,bool); n=len(P)
    for i in range(n):
        (x0,y0),(x1,y1)=P[i],P[(i+1)%n]
        if y0!=y1: c^=((V>=min(y0,y1))&(V<max(y0,y1)))&(U<x0+(V-y0)/(y1-y0)*(x1-x0))
    return c
def sd(s): x,y,z=wp(s); return y,.7*np.arctan2(z-.7,x-.2)        # place on the side chart
def tr(s): x,y,z=wp(s); return x,.6*np.arctan2(z-.6,y-1.75)        # place on the boot chart
def near(U,V,P,w):      # closer than w to an open line
    d=np.full(U.shape,9.)
    for (a,b),(c,e) in zip(P[:-1],P[1:]):
        l=(c-a)**2+(e-b)**2; t=np.clip(((U-a)*(c-a)+(V-b)*(e-b))/l,0,1); d=np.minimum(d,np.hypot(U-a-t*(c-a),V-b-t*(e-b)))
    return d<w
LID=[(.540,.922),(.565,.919),(.590,.898),(.606,.875),(.620,.850),(.629,.825),(.6365,.79),(.639,.7625),(.641,.70),(.640,.625),(.637,.55),(.631,.4875),(.615,.40),(.5875,.30),(.55,.225),(.515,.169),(.481,.125),(.45,.107),(.425,.0995),(.3625,.0955),(.25,.095),(-.01,.095)]
LIDP=LID+[(-.01,1.2),(.540,1.2)]
QB=[(1.30,-.060),(1.50,-.046),(1.61,-.031),(1.70,-.018),(1.78,-.004),(1.84,.010),(1.88,.022),(1.93,.052),(1.975,.112),(2.0,.16)]
FB=[(-1.84,-.012),(-1.8075,-.0225),(-1.665,-.0675),(-1.60,-.088)]
SL=[(.50,-.264),(.57,-.262),(.70,-.251),(.90,-.233),(1.07,-.217)]     # sill cover | quarter
def lid(s): return inp(*tr(s),LIDP)
def nlid(s,w=.010): return near(*tr(s),LID,w)
def qb(s): u,v=sd(s); return v-cut(u,QB)
def bumR(s): x,y,z=wp(s); u,v=sd(s); return s.mask("shell")&~lid(s)&(y>1.42)&(((x<.78)&(z<.80))|((x>=.70)&(qb(s)<0)))
def quarter(s): x,y,z=wp(s); u,v=grid(s); return s.mask("shell")&~lid(s)&(x>.45)&~((u>1.42)&(qb(s)<0))&~((u<1.42)&(v<cut(u,SL)))&~((u<.50)&(v<.05))
def sill(s): u,v=grid(s); return s.mask("shell")&(u<1.42)&(v<np.where(u<.50,-.2,cut(u,SL)))
def fender(s): u,v=grid(s); return s.mask("front")&(((u>-1.8075)&(u<-1.42)&(v>cut(u,FB)))|(u>=-1.42))
def bumF(s): u,v=sd(s); x,y,z=wp(s); return s.mask("front")&~((u>-1.8075)&(v>cut(u,FB))&(x>.55))&(y<-1.42)
def nQB(s,w=.010): return near(*sd(s),QB[1:-1],w)&(wp(s)[0]>.6)
def nFB(s,w=.010): return near(*sd(s),FB[1:-1],w)
def hand(s): return dil(s.mask("handle","handle2"),5)
HX=[(.3935,.2925),(.638,.2925),(.660,.306),(.6575,.330),(.6430,.3580),(.630,.3780),(.606,.3885),(.420,.3885),(.4000,.3780),(.3925,.355)]
def hx(s,w=0):
    U,V=grid(s); m=inp(U,V,HX); return m|near(U,V,HX+HX[:1],w) if w else m
P0=lambda **k:dict(dict(gap=.0017,line=2500,edge=3,maxt=5200,err=.0015),**k)
PANELS=dict(
 hood=("Body","over",lambda s:s.mask("hood"),P0(flange=.018,sym=True,err=.0016,minh=100)),
 fender=("Body","side",fender,P0(flange=.016,steep=1.8,fill=nFB)),
 door=("Body","side",lambda s:s.mask("door","handle","handle2")&(grid(s)[1]<.42),P0(flange=.022,fill=hand,minh=6000)),
 quarter=("Body","side",quarter,P0(flange=.011,steep=1.8,open=3,err=.0017,fill=lambda s:nlid(s)|nQB(s))),
 sill=("Body","side",sill,P0(edge=2,minc=200,steep=2.5)),
 roof=("Body","top",lambda s:s.mask("roof"),P0(sym=True,err=.0013)),
 trunk=("Body","trunk",lambda s:(s.mask("shell","badge","blk","vent","star")&lid(s)&(grid(s)[1]>.05))|((grid(s)[0]**2+(grid(s)[1]-.213)**2)<.066**2),P0(sym=True,err=.0015,line=1500,maxt=6000,fill=lambda s:nlid(s)|((grid(s)[0]**2+(grid(s)[1]-.213)**2)<.066**2))),
 bumper_F=("Body","front",bumF,P0(sym=True,edge=2,maxt=7000,err=.0015,steep=3.2,minc=600,line=1500,fill=nFB)),
 bumper_R=("Body","rear",bumR,P0(sym=True,edge=2,maxt=7000,err=.0018,steep=3.2,minc=600,line=1500,fill=lambda s:nQB(s)|nlid(s))),
 lamp_F=("LampCover","front",lambda s:s.mask("lensF"),dict(gap=-.0032,line=2500,err=.0011,maxt=2600)),
 lamp_R=("TailLens","rear",lambda s:s.mask("lensR")&~lid(s),dict(gap=.0012,line=2500,err=.0011,maxt=2600,edge=2)),
 lamp_T=("TailLens","rear",lambda s:s.mask("lensR")&lid(s),dict(gap=.0012,line=2500,err=.0011,maxt=2000,edge=2)),
 windshield=("Glass","top",lambda s:s.mask("glassW"),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 hatch=("Glass","top",lambda s:s.mask("glassB"),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 surr=("Trim","top",lambda s:s.mask("surr")&(grid(s)[1]>-.83),dict(line=1500,sym=True,err=.0016,close=2,gap=.0004,flange=.006,minc=60,edge=1)),
 frame=("Trim","side",lambda s:s.mask("frame"),dict(line=1500,err=.0016,close=2,gap=.0004,flange=.006,minc=60,edge=1)),
 dframe=("Trim","side",lambda s:s.mask("dframe"),dict(line=1500,err=.0016,close=2,gap=.0004,flange=.006,minc=60,edge=1)),
 glass_D=("Glass","side",lambda s:s.mask("glass"),dict(line=1500,err=.002,gap=-.012,lift=-.004,flange=0)),
 glass_Q=("Glass","side",lambda s:s.mask("glassQ"),dict(line=1500,err=.002,gap=-.012,lift=-.004,flange=0)),
 diffuser=("Trim","re0",lambda s:(s.mask("diff")|dil(hx(s,.004),2))&~hx(s),dict(line=400,sym=True,err=.0015,edge=1,maxt=5000,close=2,minc=300,flange=.012,fill=lambda s:hx(s,.026))),
 awing=("Trim","fr0",lambda s:s.mask("intake"),dict(line=400,sym=True,err=.0016,edge=1,maxt=6000,close=1,minc=200,flange=.010)),
)
_n=dict(lu=60000,lv=7000,thr=.035); _q=dict(lu=300,lv=60,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","sill","quarter"],dict(_q,nrm=_n)),door=(["door"],dict(_q,edge=2,nrm=_n)),
 hood=(["hood"],dict(sym=True,lu=200,lv=200,thr=.004,edge=3,steep=4,nrm=dict(lu=4000,lv=4000,thr=.008))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 trunk=(["trunk"],dict(sym=True,lu=300,lv=40,thr=.003,edge=2,steep=4,nrm=dict(lu=3000,lv=40,thr=.004))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=100,lv=35,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.012))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=100,lv=40,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.010))),
 diffuser=(["diffuser"],dict(sym=True,lu=30,lv=12,thr=.006,edge=1,steep=9,nrm=dict(lu=1200,lv=300,thr=.014))),
 awing=(["awing"],dict(sym=True,lu=20,lv=10,thr=.006,edge=1,steep=9,nrm=dict(lu=600,lv=200,thr=.014))))
for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
JOBS=dict(a=["=side","fender","sill","quarter"],b=["=bumper_F","bumper_F"],c=["=door","door","=roof","roof"],d=["=hood","hood"],e=["=trunk","trunk","windshield","hatch","surr"],f=["=bumper_R","bumper_R"],g=["lamp_F","lamp_R","lamp_T","glass_D","glass_Q","frame","dframe"],h=["=diffuser","diffuser","=awing","awing"])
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
def jump(s):
    """how sharply the measured surface direction turns at each pixel"""
    if hasattr(s,"JP"): return s.JP
    n=s.N; ok=np.abs(n).sum(2)>0; J=np.zeros(s.L.shape)
    for d in ((2,0),(0,2),(2,2),(2,-2)):
        a=np.stack([shift(n[...,k],*d,0.) for k in range(3)],-1); b=np.stack([shift(n[...,k],-d[0],-d[1],0.) for k in range(3)],-1); g=(np.abs(a).sum(2)>0)&(np.abs(b).sum(2)>0)&(shift(s.L,*d,-1)==shift(s.L,-d[0],-d[1],-1)); J=np.maximum(J,np.where(g,1-(a*b).sum(2),0))
    s.JP=J; return J
CREASE=dict(
 side=[[(-1.075,.049),(-1.04,.055),(-1.01,.057),(-.95,.057),(-.88,.057)],[(-1.075,.036),(-1.04,.022),(-1.01,-.004),(-.985,-.022)],[(-1.070,.022),(-1.04,.002),(-1.01,-.023),(-.98,-.041),(-.95,-.048),(-.90,-.048),(-.82,-.048)]],
 trunk=[[(0,.360),(.05,.360),(.10,.362),(.15,.363),(.20,.365),(.25,.368),(.30,.373),(.35,.376),(.40,.383),(.45,.391),(.50,.411),(.55,.426),(.60,.445)]],
 rear=[[(0,.608),(.05,.608),(.10,.608),(.15,.608),(.20,.608),(.25,.608),(.30,.606),(.35,.6055)],[(0,.665),(.10,.665),(.20,.663),(.30,.662),(.35,.660),(.40,.658),(.45,.655),(.50,.652),(.55,.648),(.60,.643),(.65,.633),(.70,.615)]])
def creases(s):
    if hasattr(s,"CL"): return s.CL
    s.CM=np.zeros(s.L.shape,bool); s.CL=[]; J_=jump(s) if s.name in CREASE else None
    for P in CREASE.get(s.name,[]):
        A=np.array([(u,v) for u,v in P]); X=np.linspace(A[0,0],A[-1,0],int((A[-1,0]-A[0,0])/s.h/1.5)); L=snap(s,np.stack([(X-s.u[0])/s.h,(np.interp(X,A[:,0],A[:,1])-s.v[0])/s.h],1),J_,3,.004 if s.name=='side' else .02,60); s.CL.append(L)
        for t in np.linspace(0,1,4): q=np.round(L[:-1]+(L[1:]-L[:-1])*t).astype(int); s.CM[np.clip(q[:,1],0,s.L.shape[0]-1),np.clip(q[:,0],0,s.L.shape[1]-1)]=True
    return s.CL
RIDGE=("fender","trunk","bumper_R")
