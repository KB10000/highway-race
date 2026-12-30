# every outside panel of the 992: name -> (part, chart, mask function, options). Cut lines follow the car's real shut lines.
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def wp(s):
    if not hasattr(s,"W"): U,V=grid(s); q=s.pos(U,V,np.nan_to_num(s.r)); s.W=(q[...,0],q[...,1],q[...,2])
    return s.W
def sh(s): return s.mask("shell","pmisc")
FL=[(0,.555),(.42,.556),(.85,.561),(1.06,.576),(1.18,.583),(1.45,.588)]   # nose/wing seam, front chart
RL=[(0,.79),(1.0,.783),(1.325,.7585),(1.38,.740),(1.45,.715)]           # tail/quarter seam, rear chart
def inF(s): x,y,z=wp(s); u=.9*np.arctan2(x,-(y+1.35)); return (y<-1.36)&(z<cut(u,FL))
def inR(s): x,y,z=wp(s); u=.9*np.arctan2(x,y-1.30); return (y>1.30)&(z<cut(u,RL))
def seamF(s): x,y,z=wp(s); u=.9*np.arctan2(x,-(y+1.35)); return (y<-1.36)&(np.abs(z-cut(u,FL))<.011)&(u>.40)&(u<1.08)
def seamR(s): x,y,z=wp(s); u=.9*np.arctan2(x,y-1.30); return (y>1.30)&(np.abs(z-cut(u,RL))<.011)&(u>1.055)
def fr(s): x,y,z=wp(s); return y<np.where(z<.35,-.68,-.60)
def side(s): return sh(s)&~inF(s)&~inR(s)&(grid(s)[0]>.30)
RAIL=[(-.565,.675),(-.44,.5925),(-.29,.5125),(-.04,.43),(.36,.40),(.71,.4175),(.96,.455),(1.21,.505)]
def daylight(s): U,V=grid(s); return (V>-.60)&(V<1.23)&(U>cut(V,RAIL))&(U<.80)
def pil(s): U,V=grid(s); return daylight(s)&(s.L>=0)&~s.mask("glass","shell","door","roof","handle","black226")
def pm(s): return dil(s.mask("pmisc"),3)
def box(s,a,b,c,d): U,V=grid(s); return (U>=a)&(U<b)&(V>=c)&(V<d)
def scut(s): return s.mask("surr","base*","bmisc","bsmall")
def lowrib(s):
        r=np.where(np.isnan(s.r)|(s.r<.2),0,s.r); m=r.copy()
        for k in (1,2,4,8,12): m=np.max([m]+[shift(m,a,b,0.) for a,b in((0,k),(0,-k))],0)
        return dil((r<m-.0035)&box(s,0,.5,.28,.66),1)
DK_=[(0,.302),(.26,.305),(.40,.320),(.475,.330),(.48,.9),(.9,.9)]
def hand(s): return dil(s.mask("handle"),20)
PANELS=dict(
 hood=("Body","over",lambda s:s.mask("hood","badge")&box(s,0,.8,-2.2,-.6),dict(gap=.0017,flange=.018,line=2500,sym=True,edge=3,maxt=5200,err=0.0012,fill=lambda s:dil(s.mask("badge"),5),minh=100)),
 fender=("Body","over",lambda s:(side(s)&fr(s)&(grid(s)[1]<0)|dil(s.mask("lampF"),9)&~s.mask("hood"))&~s.mask("lampF"),dict(gap=.0017,flange=.016,line=2500,edge=3,steep=1.8,err=0.0015,maxt=5200,fill=lambda s:pm(s)|seamF(s)|dil(s.mask("lampF"),7))),
 door=("Body","over",lambda s:s.mask("door")|hand(s),dict(gap=.0017,flange=.022,line=2500,edge=3,err=0.0015,maxt=5200,minh=6000,fill=hand)),
 quarter=("Body","over",lambda s:side(s)&~fr(s),dict(gap=.0017,flange=.012,line=2500,edge=3,maxt=7500,err=0.0015,steep=1.8,fill=lambda s:pm(s)|seamR(s))),
 roof=("Body","top",lambda s:s.mask("roof"),dict(gap=.0017,line=2500,sym=True,edge=3,err=0.0013,maxt=5200)),
 bumper_F=("Body","front",lambda s:sh(s)&inF(s),dict(gap=.0017,line=1800,sym=True,edge=2,maxt=8000,err=0.0015,steep=2.4,minc=200,fill=lambda s:pm(s)|seamF(s),close=1)),
 bumper_R=("Body","rear",lambda s:(sh(s)|s.mask("plate")|s.mask("bmisc","black*")&box(s,0,.34,.60,.725))&(inR(s)|s.mask("plate")|box(s,0,.34,.45,.70)),dict(gap=.0017,line=1500,sym=True,edge=3,maxt=7500,err=0.0016,fill=lambda s:pm(s)|seamR(s)|dil(s.mask("bmisc","black*")&box(s,0,.34,.60,.725),4))),
 deck=("Body","deck",lambda s:s.mask("deck"),dict(gap=.0017,line=1500,sym=True,edge=2,err=0.0012,maxt=4500)),
 wing=("Body","trunk",lambda s:s.mask("wing"),dict(gap=.0005,line=1500,sym=True,edge=2,maxt=4000,err=0.001,flange=.016)),
 lampB=("Taillights","trunk",lambda s:s.mask("lampB"),dict(gap=.0004,line=20000,sym=True,edge=1,err=.0013,flange=.010,minc=80)),
     brake3=("Taillights","trunk",lambda s:s.mask("brake3"),dict(gap=.0004,line=800,sym=True,edge=0,err=.0015,flange=.008,minc=60,close=1)),
 lampR=("TailLens","trunk",lambda s:s.mask("lampR"),dict(gap=.0004,line=4000,edge=1,err=0.0011,flange=.012,minc=80,maxt=2600)),
 lamp_F=("LampCover","over",lambda s:s.mask("lampF"),dict(gap=-.0010,line=2500,err=0.001,edge=1,maxt=2600)),
 marker=("Amber","over",lambda s:s.mask("marker"),dict(line=600,err=.0015,edge=1,minc=40,flange=.004)),
 windshield=("Glass","top",lambda s:s.mask("glass")&(grid(s)[1]<-.1)&(grid(s)[0]<.70)&(grid(s)[0]<np.interp(grid(s)[1],[-.7,-.2],[.70,.60])),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 wborder=("Trim","top",lambda s:(grid(s)[1]<-.1)&(grid(s)[0]<np.interp(grid(s)[1],[-.75,-.2],[.75,.60]))&dil(s.mask("surr")|s.mask("bmisc","bsmall")&(grid(s)[1]>np.interp(grid(s)[0],[0,.3,.6],[-.90,-.86,-.74])),1)&~s.mask("glass","shell","hood","roof"),dict(line=1500,sym=True,err=.002,close=4,gap=.0004,minc=900,minh=1200,flange=.006,fill=lambda s:dil(~s.mask("surr"),2)&~s.mask("glass"))),
 cowl=("Trim","top",lambda s:(grid(s)[1]<-.6)&(s.L>=0)&~s.mask("glass","shell","hood","surr","door","badge")&(grid(s)[1]>-1.15)&(grid(s)[1]<np.interp(grid(s)[0],[0,.3,.6,.75],[-.90,-.86,-.74,-.6])),dict(line=9000,sym=True,err=.0028,close=4,gap=.0004,minc=300,minh=900,flange=.006,fill=lambda s:dil(~s.mask("black829"),2))),
 hatch=("Glass","top",lambda s:s.mask("glass")&(grid(s)[1]>.85)&(grid(s)[0]<.52),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 hborder=("Trim","top",lambda s:s.mask("surr")&(grid(s)[1]>.85)&(grid(s)[0]<.53),dict(line=1500,sym=True,err=.002,close=3,gap=.0004,flange=.006)),
     glass_D=("Glass","over",lambda s:s.mask("glass")&daylight(s)&(grid(s)[1]<.585),dict(line=1500,err=.002,gap=-.0100,lift=-.0035,flange=0)),
 glass_Q=("Glass","over",lambda s:s.mask("glass")&daylight(s)&(grid(s)[1]>.585),dict(line=1500,err=.002,gap=-.0100,lift=-.0035,flange=0)),
 pillar=("Trim","over",pil,dict(line=2000,err=0.0018,flange=.005,close=2,minc=150,minh=700,edge=1,gap=.0004,maxt=3000)),
 skirt=("Trim","over",lambda s:s.mask("black363"),dict(line=2500,err=0.0016,edge=1,flange=.008,maxt=900)),
 scoop=("Trim","over",lambda s:s.mask("black226"),dict(line=800,err=.002,edge=1,flange=.004)),
 frame=("Trim","front",lambda s:s.mask("black2250"),dict(line=1000,sym=True,err=0.0014,edge=1,flange=.012,close=1,minc=200,maxt=1800)),
 drl=("Headlights","front",lambda s:s.mask("drl"),dict(line=2500,err=.0004,edge=0,flange=.006,minc=60,close=1)),
 drlT=("Trim","front",lambda s:s.mask("grille")&box(s,.44,.9,.42,.5),dict(line=800,err=.002,edge=1,flange=.006,minc=60,close=1)),
 lip=("Trim","front",lambda s:(s.mask("black2101")|s.mask("bmisc","grille")&(grid(s)[1]<.206))&(grid(s)[1]<.21),dict(line=9000,sym=True,err=0.0014,edge=1,flange=.014,close=10,minc=200,fill=lambda s:dil(s.mask("bmisc"),2),maxt=2600)),
 diffuser=("Trim","rear",lambda s:s.mask("black2884"),dict(line=1200,sym=True,err=0.0012,edge=1,close=2,maxt=5200,flange=.012)),
 vent_R=("Trim","rear",lambda s:s.mask("black541"),dict(line=1200,err=0.0014,edge=1,close=2,flange=.010,maxt=1800)),
 refl=("Taillights","rear",lambda s:s.mask("reflR"),dict(line=800,err=.0015,edge=1,close=1,flange=.006)),
)
for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
_v=dict(lu=60,lv=300,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","door","quarter"],dict(_v,nrm=dict(lu=2500,lv=20000,thr=.02))),
 pillar=(["pillar"],dict(lu=300,lv=300,thr=.004,edge=2,steep=2,nrm=dict(lu=6000,lv=6000,thr=.02))),
 hood=(["hood"],dict(sym=True,lu=100,lv=500,thr=.003,edge=3,steep=5,nrm=dict(lu=500,lv=20000,thr=.012))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 deck=(["deck"],dict(sym=True,lu=100,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=1500,lv=60,thr=.06))),
 diffuser=(["diffuser"],dict(sym=True,lu=60,lv=20,thr=.004,edge=2,steep=6,nrm=dict(lu=600,lv=60,thr=.05))),
 frame=(["frame"],dict(sym=True,lu=100,lv=20,thr=.004,edge=1,steep=5,nrm=dict(lu=1500,lv=100,thr=.03))),
 vent_R=(["vent_R"],dict(lu=40,lv=30,thr=.004,edge=1,steep=5,nrm=dict(lu=400,lv=300,thr=.03))),
 lip=(["lip"],dict(sym=True,lu=300,lv=20,thr=.005,edge=1,steep=4,nrm=dict(lu=4000,lv=200,thr=.012))),
 skirt=(["skirt"],dict(lu=60,lv=900,thr=.004,edge=1,steep=4,nrm=dict(lu=300,lv=9000,thr=.012))),
 wing=(["wing"],dict(sym=True,lu=150,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=3000,lv=200,thr=.03))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=150,lv=35,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.05))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=150,lv=30,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.04))))
JOBS=dict(a=["=side","fender","door"],b=["=bumper_F","bumper_F","skirt","scoop","frame","drl","drlT","lip","marker"],c=["=roof","roof","lamp_F","lampR","lampB","brake3","glass_D","glass_Q","pillar","windshield","wborder","cowl","hatch","hborder"],d=["=hood","hood"],e=["=deck","deck","wing"],f=["=bumper_R","bumper_R","diffuser","vent_R","refl"],a2=["quarter"])
CREASE={}
CRKEEP={}
EXTRA={}
def settle(s,X,Y,w=7,lam=4000.):
    """pull a hand-given line onto the measured fold and even it out"""
    N=s.N; ok=np.abs(N).sum(2)>0; a=shift(ok,2,0,False)&shift(ok,-2,0,False)&(shift(s.L,2,0,-1)==shift(s.L,-2,0,-1)); d=np.stack([shift(N[...,k],2,0,0.)-shift(N[...,k],-2,0,0.) for k in range(3)],-1); J=np.where(a,np.linalg.norm(d,axis=2),0)
    i=np.clip(np.round((X-s.u[0])/s.h).astype(int),0,J.shape[1]-1); y=(Y-s.v[0])/s.h; k=np.arange(-w,w+1); q=np.array([[J[int(round(b))+e,c]*(1-.05*abs(e)) for e in k] for b,c in zip(y,i)])**2; g=q.sum(1); e=np.where(g>1e-5,(q*k).sum(1)/np.maximum(g,1e-9),0); W_=(g>1e-5)*1.+1e-3
    n=len(e); D2=np.diff(np.eye(n),2,axis=0); z=np.linalg.solve(np.diag(W_)+lam*D2.T@D2,W_*e); print("settle",len(e),np.round(np.percentile(z,[0,50,100]),1)); return Y+z*s.h
def even(L,lam=2500.):      # one smooth line through one or more traced chains; small kinks (dents of the reference) are ignored
    X=np.arange(int(np.ceil(L[:,0].min())),int(L[:,0].max())+1); o=np.argsort(L[:,0],kind="stable"); y=np.interp(X,L[o,0],L[o,1]); n=len(X); D2=np.diff(np.eye(n),2,axis=0); w=np.ones(n); A=lam*D2.T@D2
    for _ in range(12): q=np.linalg.solve(np.diag(w)+A,w*y); w=1/np.maximum(np.abs(y-q),.12)*.12
    return np.stack([X.astype(float),q],1)
def creases(s):
    if hasattr(s,"CL"): return s.CL
    s.CM=np.zeros(s.L.shape,bool); s.CL=[]; f=W+"/cr_"+s.name+".npz"; K=CRKEEP.get(s.name,{})
    if K:
        z=np.load(f)
        for k,lim in K.items():
            ks=k if type(k) is tuple else (k,); L=np.concatenate([z[f"c{q}"] for q in ks])
            if lim: u=s.u[0]+L[:,0]*s.h; L=L[(u>=lim[0]-.02)&(u<=lim[1])]
            pass
            if s.name in ("rear","trunk") and np.ptp(L[:,0])>3*np.ptp(L[:,1]): L=even(L)
            s.CL.append(L)
    for P in EXTRA.get(s.name,[]):
        n=int((P[-1][0]-P[0][0])/s.h); X=np.linspace(P[0][0],P[-1][0],n); Y=np.array(spl([(np.interp(x,*zip(*P)),) for x in np.linspace(P[0][0],P[-1][0],max(9,len(P)))],n))[:,0]; Y=settle(s,X,Y,6); s.CL.append(np.stack([(X-s.u[0])/s.h,(Y-s.v[0])/s.h],1))
    for L in s.CL:
        for t in np.linspace(0,1,4): q=np.round(L[:-1]+(L[1:]-L[:-1])*t).astype(int); s.CM[np.clip(q[:,1],0,s.L.shape[0]-1),np.clip(q[:,0],0,s.L.shape[1]-1)]=True
    return s.CL
RIDGE=()
