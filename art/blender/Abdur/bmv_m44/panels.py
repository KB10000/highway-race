# BMV M44 Gran (G26 shape): every outside panel: name -> (part, chart, mask, options). Labels = aliases of names.txt
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def inp(U,V,P):
    c=np.zeros(U.shape,bool); n=len(P)
    for i in range(n):
        (x0,y0),(x1,y1)=P[i],P[(i+1)%n]
        if y0!=y1: c^=((V>=min(y0,y1))&(V<max(y0,y1)))&(U<x0+(V-y0)/(y1-y0)*(x1-x0))
    return c
P0=lambda **k:dict(dict(gap=.0017,line=2500,edge=3,maxt=5200,err=.0015),**k)
_g=dict(line=1500,err=.002,gap=-.012,lift=-.004,flange=0); _t=dict(line=1500,err=.0016,close=2,gap=.0004,flange=.006,minc=60,edge=1)
def hand(s): return dil(s.mask("hF","hR"),24)
def tagbox(s): U,V=grid(s); return (U>.36)&(U<.575)&(V>.295)&(V<.350)
PANELS=dict(
 hood=("Body","nose",lambda s:s.mask("hood"),P0(flange=.018,sym=True,err=.0016,minh=100)),
 fender=("Body","side",lambda s:s.mask("fender"),P0(flange=.016,steep=1.8)),
 doorF=("Body","side",lambda s:s.mask("doorF")|hand(s)&(grid(s)[0]<.4),P0(flange=.022,fill=hand,minh=6000)),
 doorR=("Body","side",lambda s:s.mask("doorR")|hand(s)&(grid(s)[0]>.5),P0(flange=.022,fill=hand,minh=6000)),
 quarter=("Body","side",lambda s:s.mask("shell"),P0(flange=.011,steep=1.8,open=3,err=.0017,maxt=7000)),
 skirt=("Body","side",lambda s:s.mask("skirt"),P0(flange=.008,steep=2.4,err=.0014,minc=600)),
 roof=("Body","top",lambda s:s.mask("roof","rail")|((grid(s)[0]<.08)&(grid(s)[1]>1.0)&(grid(s)[1]<1.36)&~s.mask("gB")),P0(sym=True,err=.0013,fill=lambda s:(grid(s)[0]<.075)&(grid(s)[1]>1.03)&(grid(s)[1]<1.33))),
 lidT=("Body","trunk",lambda s:s.mask("lidT","lip")|tagbox(s),P0(sym=True,err=.0013,line=1500,maxt=3500,minh=300,fill=lambda s:tagbox(s)|dil(s.mask("lip"),2))),
 lidB=("Body","trunk",lambda s:s.mask("lidB"),P0(sym=True,err=.0014,line=1500,maxt=4500,steep=2.6)),
 bumper_F=("Body","front",lambda s:s.mask("bumpF")&~((grid(s)[1]>np.interp(grid(s)[0],[0,.29,.40],[.2175,.2175,.2285]))&(grid(s)[1]<.29)&(grid(s)[0]<.40)),P0(sym=True,edge=2,maxt=8000,err=.0015,steep=2.6,minc=600,line=1800,close=1)),
 bumper_R=("Body","rear",lambda s:s.mask("bumpR"),P0(sym=True,edge=2,maxt=7000,err=.0017,steep=3.,minc=600,line=1500)),
 lamp_F=("LampCover","front",lambda s:s.mask("lampF"),dict(gap=.0012,line=2500,err=.0011,maxt=2600)),
 lamp_R=("TailLens","rear",lambda s:s.mask("lampR"),dict(gap=.0012,line=2500,err=.0011,maxt=2600,edge=2)),
 lamp_I=("TailLens","rear",lambda s:s.mask("lampI"),dict(gap=.0012,line=2500,err=.0011,maxt=1600,edge=2,minc=150)),
 windshield=("Glass","top",lambda s:s.mask("wind"),dict(line=1500,sym=True,err=.002,close=6,minh=9000)),
 sunroof=("Glass","top",lambda s:s.mask("sun"),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 rearglass=("Glass","top",lambda s:s.mask("gB"),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 qtrim=("Trim","side",lambda s:s.mask("qtrim","pilR"),_t),
 beltF=("Trim","side",lambda s:s.mask("beltF"),_t),
 beltR=("Trim","side",lambda s:s.mask("beltR"),_t),
 sail=("Trim","side",lambda s:s.mask("sail"),_t),
 diff=("Trim","rear",lambda s:s.mask("diff"),dict(gap=.0008,line=400,err=.0010,maxt=5200,edge=1,steep=9,flange=.012,minc=200,sym=True)),
 airR=("Trim","rear",lambda s:s.mask("airR"),dict(gap=.0008,line=600,err=.0012,maxt=2600,edge=1,steep=9,flange=.012,minc=300)),
 sill1=("Trim","side",lambda s:s.mask("sill1","sill2"),dict(_t,steep=3)),
 glassF=("Glass","side",lambda s:s.mask("gF"),_g),
 glassR=("Glass","side",lambda s:s.mask("gR"),_g),
 glassQ=("Glass","side",lambda s:s.mask("gQ"),_g),
)
_n=dict(lu=20000,lv=2500,thr=.02); _q=dict(lu=300,lv=60,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","doorF","doorR","quarter"],dict(_q,nrm=_n)),
 skirt=(["skirt"],dict(lu=600,lv=20,thr=.004,edge=2,steep=5,nrm=dict(lu=6000,lv=60,thr=.05))),
 hood=(["hood"],dict(sym=True,lu=200,lv=200,thr=.004,edge=3,steep=5,nrm=dict(lu=4000,lv=4000,thr=.008))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 lidT=(["lidT"],dict(sym=True,lu=100,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=1500,lv=60,thr=.06))),
 lidB=(["lidB"],dict(sym=True,lu=100,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=1500,lv=60,thr=.06))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=150,lv=35,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.05))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=150,lv=30,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.04))))
for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
JOBS=dict(a=["=side","fender","doorF","doorR"],b=["=bumper_F","bumper_F","sill1","skirt"],c=["=roof","roof","lamp_F","lamp_R","lamp_I","glassF","glassR","glassQ","qtrim","beltF","beltR","sail"],d=["=hood","hood"],e=["=lidT","=lidB","lidT","lidB","windshield","sunroof","rearglass"],f=["=bumper_R","bumper_R","diff","airR"],a2=["quarter"])
CREASE={}
CRKEEP=dict(side={2:None,3:None},nose={4:None,9:None},trunk={2:None,3:None},rear={0:None,1:None,4:None,5:(0,.5),7:None},front={0:None,1:(.39,1.02),2:None,4:None,6:None,7:None,20:None})
EXTRA=dict(side=[[(-1.71,.054),(-1.45,.103),(-1.234,.135),(-1.0,.149),(-.80,.155),(-.42,.160)],[(.80,.212),(1.29,.228),(1.75,.241),(1.90,.241)],[(-.664,-.326),(-.148,-.299),(.313,-.277),(.938,-.253)]])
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
