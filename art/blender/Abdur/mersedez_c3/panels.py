# Mersedez C3 (MercC3, W204 shape): every outside panel: name -> (part, chart, mask, options). Labels are "object|material" of the measured scan.
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def inp(U,V,P):
    c=np.zeros(U.shape,bool); n=len(P)
    for i in range(n):
        (x0,y0),(x1,y1)=P[i],P[(i+1)%n]
        if y0!=y1: c^=((V>=min(y0,y1))&(V<max(y0,y1)))&(U<x0+(V-y0)/(y1-y0)*(x1-x0))
    return c
def hand(s): U,V=grid(s); q=s.mask("lajsnaFL|paint","lajsnaRL|paint","door_FL|chrome","door_RL_sedan|chrome")&(V<.27)&(V>.08)&(((U>.05)&(U<.36))|((U>.75)&(U<1.3))); return dil(ero(dil(q,14),10),3)
def hi(s): return grid(s)[1]>.2
def lipline(u): return np.interp(u,[0,.30,.40,.50,.56,.65,.72,.765,.81,.855,.90,1.05],[.2195,.2205,.2240,.2255,.2290,.2320,.2350,.2380,.2425,.2480,.2520,.2600])
def above(s): U,V=grid(s); return V>lipline(U)+.002
def nick(s): U,V=grid(s); return (U>.49)&(U<.575)&(np.abs(V-.339)<.015)
def notch(s): U,V=grid(s); return s.mask("body_sedan|tepih")&(U>.44)&(U<1.06)&(V>.60)&(V<.80)
P0=lambda **k:dict(dict(gap=.0017,line=2500,edge=3,maxt=5200,err=.0015),**k)
_g=dict(line=1500,err=.002,gap=-.012,lift=-.004,flange=0); _t=dict(line=1500,err=.0016,close=2,gap=.0004,flange=.006,minc=60,edge=1)
PANELS=dict(
 hood=("Body","nose",lambda s:s.mask("hood|paint"),P0(flange=.018,sym=True,err=.0016,minh=100)),
 fender=("Body","side",lambda s:s.mask("fender_L|paint"),P0(flange=.016,steep=1.8)),
 doorF=("Body","side",lambda s:s.mask("door_FL|paint","lajsnaFL|paint")|hand(s)&(grid(s)[0]<.42),P0(flange=.022,fill=hand,minh=6000)),
 doorR=("Body","side",lambda s:s.mask("door_RL_sedan|paint","lajsnaRL|paint")|hand(s)&(grid(s)[0]>.45),P0(flange=.022,fill=hand,minh=6000)),
 quarter=("Body","side",lambda s:s.mask("body_sedan|paint"),P0(flange=.011,steep=1.8,open=3,err=.0017,maxt=6500)),
 roof=("Body","top",lambda s:s.mask("roof_sedan|*"),P0(sym=True,err=.0013,fill=lambda s:dil(s.mask("roof_sedan|black"),4))),
 trunk=("Body","trunk",lambda s:s.mask("trunk_sedan|*")&((grid(s)[1]>.0535)|(grid(s)[0]>.47)),P0(sym=True,err=.0015,line=1500,maxt=6000,fill=lambda s:dil(s.mask("trunk_sedan|chrome"),7))),
 bumper_F=("Body","front",lambda s:s.mask("bumper_F_amg|paint")&above(s),P0(sym=True,edge=2,maxt=7000,err=.0015,steep=2.6,minc=600,line=2500,fill=nick,close=4)),
 lip=("Body","front",lambda s:s.mask("bumper_F_amg|paint")&~above(s),P0(sym=True,err=.0013,edge=2,steep=2.4,minc=200,gap=.0004,flange=.010,line=6000)),
 bumper_R=("Body","rear",lambda s:s.mask("bumper_RAMG|paint")|notch(s),P0(sym=True,edge=2,maxt=7000,err=.0018,steep=3.2,minc=600,line=1500,fill=lambda s:dil(notch(s),5))),
 lamp_F=("LampCover","front",lambda s:s.mask("headlightglass_halogen_L|*","headlight_L|*"),dict(gap=.0012,line=2500,err=.0011,maxt=2600,fill=lambda s:dil(s.mask("headlight_L|*"),2)&~s.mask("headlightglass_halogen_L|*"))),
 lamp_R=("TailLens","rear",lambda s:s.mask("taillight_euro_L|*"),dict(gap=.0012,line=2500,err=.0011,maxt=2600,edge=2)),
 windshield=("Glass","top",lambda s:s.mask("windshield|*"),dict(line=1500,sym=True,err=.002,close=6,minh=9000)),
 rearglass=("Glass","top",lambda s:s.mask("rearglass_sedan|*"),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 frameF=("Trim","side",lambda s:s.mask("door_FL|black","lajsnaFL|black")&hi(s),_t),
 frameR=("Trim","side",lambda s:s.mask("door_RL_sedan|black","lajsnaRL|black")&hi(s),_t),
 frameB=("Chrome","side",lambda s:s.mask("body_sedan|chrome")&hi(s),_t),
 glassF=("Glass","side",lambda s:s.mask("doorglass_FL|*"),_g),
 glassR=("Glass","side",lambda s:s.mask("doorglass_RL_sedan|*"),_g),
 strip=("Chrome","trunk",lambda s:s.mask("trunk_sedan|chrome")&(grid(s)[1]<.305),dict(sym=True,err=.0015,minc=60,edge=1,flange=.006,gap=.0004)),
)
_n=dict(lu=20000,lv=2500,thr=.02); _q=dict(lu=300,lv=60,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","doorF","doorR","quarter"],dict(_q,nrm=_n)),
 hood=(["hood"],dict(sym=True,lu=200,lv=200,thr=.004,edge=3,steep=5,nrm=dict(lu=4000,lv=4000,thr=.008))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 trunk=(["trunk"],dict(sym=True,lu=100,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=1500,lv=60,thr=.06))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=150,lv=35,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.05))),
 lip=(["lip"],dict(sym=True,lu=800,lv=30,thr=.006,edge=2,nrm=dict(lu=10000,lv=300,thr=.012))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=150,lv=30,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.04))))
for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
JOBS=dict(a=["=side","fender","doorF","doorR"],b=["=bumper_F","bumper_F","=lip","lip"],c=["=roof","roof","lamp_F","lamp_R","glassF","glassR","frameF","frameR","frameB"],d=["=hood","hood"],e=["=trunk","trunk","windshield","rearglass"],f=["=bumper_R","bumper_R"],a2=["quarter"])
CREASE={}
# pressed lines found by trace.py that belong to the paint: chart -> {chain: (u from, u to)}; EXTRA = lines too close to an edge to be traced
CRKEEP=dict(side={3:None,5:(-1,1.335),18:None,17:(1.36,2.14)},nose={8:None,9:None},trunk={3:(.47,2),5:None,14:(0,.62)},
 rear={0:None,3:None,1:None,5:None,6:None,7:None,9:None,(11,13):None,18:None,20:None,15:None,8:(0,.44)},front={0:None,3:None,6:None,12:None,21:None})
EXTRA=dict(front=[[(.46,.507),(.5,.510),(.6,.519),(.7,.533),(.765,.542),(.85,.558),(.93,.576),(.96,.587)]],side=[[(-1.0,-.482),(-.5,-.480),(0,-.478),(.3,-.478),(.6,-.480),(.9,-.483),(1.04,-.472)],[(-.77,-.352),(-.5,-.350),(0,-.333),(.3,-.323),(.6,-.315),(.9,-.305),(.95,-.304)],[(-.77,-.342),(-.5,-.340),(0,-.322),(.3,-.313),(.6,-.305),(.9,-.295),(.95,-.294)],[(1.365,.159),(1.5,.167),(1.6,.177),(1.7,.180),(1.8,.187),(1.9,.195),(2.0,.205)]])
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
            if s.name=='rear' and np.ptp(L[:,1])<60: L=L[~((L[:,0]>12)&(L[:,0]<196)&(L[:,1]>76)&(L[:,1]<139))]
            if s.name in ("rear","trunk") and np.ptp(L[:,0])>3*np.ptp(L[:,1]): L=even(L)
            s.CL.append(L)
    if s.name=='trunk': r_=np.load(W+'/cr_recess.npz'); s.CL+=[r_[k] for k in ('c0','c1','c2','c3','c4')]
    for P in EXTRA.get(s.name,[]):
        n=int((P[-1][0]-P[0][0])/s.h); X=np.linspace(P[0][0],P[-1][0],n); Y=np.array(spl([(np.interp(x,*zip(*P)),) for x in np.linspace(P[0][0],P[-1][0],max(9,len(P)))],n))[:,0]; Y=settle(s,X,Y,2); s.CL.append(np.stack([(X-s.u[0])/s.h,(Y-s.v[0])/s.h],1))
    for L in s.CL:
        for t in np.linspace(0,1,4): q=np.round(L[:-1]+(L[1:]-L[:-1])*t).astype(int); s.CM[np.clip(q[:,1],0,s.L.shape[0]-1),np.clip(q[:,0],0,s.L.shape[1]-1)]=True
    return s.CL
RIDGE=()
