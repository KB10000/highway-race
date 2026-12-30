# fold.py (exec'd by asm.py): 992 edge clean-up: jagged outline spots evened out, wide shut lines closed
from mathutils.bvhtree import BVHTree
from collections import defaultdict
def _wd(n):
    d=PD[n]; ids={}; v=np.array(d["v"],float); w=np.array([ids.setdefault(tuple(np.round(p,5)),len(ids)) for p in v]); P=np.zeros((len(ids),3)); P[w]=v; ns=d.get("_ns",2*d["nsurf"]); c=defaultdict(int)
    for t in d["f"][:ns]:
        k=[w[i] for i in t]
        for a,b in zip(k,k[1:]+k[:1]):
            if a!=b: c[min(a,b),max(a,b)]+=1
    E=np.array([k for k,x in c.items() if x==1]); ed=set(E.reshape(-1).tolist()); m={}
    for t in d["f"][ns:]:
        T_=[w[i] for i in t]
        for i in T_:
            if i in ed: continue
            for j in T_:
                if j in ed:
                    q=abs(np.linalg.norm(P[i]-P[j])-.012)
                    if i not in m or q<m[i][1]: m[i]=(j,q)
    nb=defaultdict(set)
    for t in d["f"][:ns]:
        k=[w[i] for i in t]
        for a in k: nb[a].update(b for b in k if b!=a)
    return w,P,E,m,nb
def _put(n,w,P0,P,m):
    for i,(j,_) in m.items(): P[i]=P0[i]+(P[j]-P0[j])
    PD[n]["v"]=[tuple(p) for p in P[w]]; mm=np.linalg.norm(P-P0,axis=1); say("fold",n,"moved",int((mm>1e-5).sum()),"max mm",round(mm.max()*1000,1))
def _near(p,S):
    A,D_=S; t=np.clip(((p-A)*D_).sum(1)/((D_*D_).sum(1)+1e-12),0,1); q=A+D_*t[:,None]; g=np.linalg.norm(q-p,axis=1); i=g.argmin(); return q[i],g[i]
def reach(n,targets,END,GAP=.003,share=1.,box=None,sm=2):
    w,P,E,m,nb=_wd(n); S=[]
    for t in targets: _,Q,F,_,_=_wd(t); S.append((Q[F[:,0]],Q[F[:,1]]-Q[F[:,0]]))
    S=(np.concatenate([s[0] for s in S]),np.concatenate([s[1] for s in S])); X=np.zeros_like(P); ch=defaultdict(list)
    for a,b in E: ch[a].append(b);ch[b].append(a)
    for i in ch:
        if box and not box(P[i]*[np.sign(P[i][0]) or 1,1,1]): continue
        q,g=_near(P[i],S)
        if GAP<g<END: X[i]=(q-P[i])/g*(g-GAP)*share*min(1,(END-g)/(.25*END))
    for _ in range(sm): Y=X.copy(); [Y.__setitem__(i,.5*X[i]+.25*sum(X[j] for j in c)) for i,c in ch.items() if len(c)==2]; X=Y
    for i in range(len(P)):      # next row follows a little, so the first triangles do not fold
        if i not in ch and i not in m and nb[i]:
            z=[X[j] for j in nb[i] if j in ch]
            if z: X[i]=np.mean(z,0)*.35
    _put(n,w,P,P+X,m)
def edgesm(n,box,k=30,keep=50.):      # evens out the outline inside box (x mirrored), real corners sharper than keep degrees stay
    w,P,E,m,nb=_wd(n); ch=defaultdict(list)
    for a,b in E: ch[a].append(b); ch[b].append(a)
    mir=lambda p:p*[np.sign(p[0]) or 1,1,1]; T_=_tree(n)[0]; S=[]
    for i,c in ch.items():
        if len(c)!=2 or not box(mir(P[i])): continue
        a,b=P[i]-P[c[0]],P[c[1]]-P[i]; g=np.degrees(np.arccos(np.clip(a@b/(np.linalg.norm(a)*np.linalg.norm(b)+1e-9),-1,1)))
        if g<keep: S.append(i)
    X=P.copy()
    for q in range(k):
        Y=X.copy(); f=.5 if q%2==0 else -.52
        for i in S:
            a,b=ch[i]; la,lb=np.linalg.norm(X[a]-X[i])+1e-6,np.linalg.norm(X[b]-X[i])+1e-6; Y[i]=X[i]+f*((X[a]/la+X[b]/lb)/(1/la+1/lb)-X[i])
        X=Y
    for i in S:
        h=T_.find_nearest(Vector(X[i])); X[i]=np.array(h[0]) if h[0] and h[3]<.004 else X[i]
    _put(n,w,P,X,m)
def _tree(n):
    d=PD[n]; ns=d.get("_ns",2*d["nsurf"]); return BVHTree.FromPolygons([tuple(p) for p in d["v"]],[tuple(f) for f in d["f"][:ns]]),ns
CORN=lambda p:p[1]<-1.85 and p[2]>.50 and .34<p[0]<.52
for _ in range(3): reach("hood",["fender","bumper_F"],.030,.0050,.7,CORN); reach("fender",["hood","bumper_F"],.030,.0050,.7,CORN); reach("bumper_F",["hood","fender"],.030,.0050,.6,CORN)
def lift_(n,f):      # moves outline points: f(mirrored point) -> new point or None
    w,P,E,m,nb=_wd(n); X=P.copy(); k=0
    for i in set(E.reshape(-1).tolist()):
        s_=np.array([-1. if P[i][0]<0 else 1.,1,1]); q=f(P[i]*s_)
        if q is not None: X[i]=np.array(q)*s_; k+=1
    say("lift",n,k); _put(n,w,P,X,m)
def _ic(p):      # lower inner corner of the side intake: one round curve
    if .372<p[0]<.47 and .23<p[2]<.268 and p[1]<-1.95: return (p[0],p[1],float(np.interp(p[0],(.372,.389,.405,.42,.44,.47),(.274,.262,.2545,.2510,.2498,.2495))))
lift_("bumper_F",_ic)
edgesm("bumper_F",lambda p:.36<p[0]<.50 and .22<p[2]<.44 and p[1]<-1.9,40,75.)
edgesm("windshield",lambda p:p[1]<-.55,60); edgesm("cowl",lambda p:p[1]<-.55,60)
# front bonnet corner: the wing's thin beak between bonnet and bumper drawn back to one clean tip, bonnet corner filled out to an even gap
def _pt(M): return lambda p: next((b for a,b in M if np.linalg.norm(p-np.array(a))<.0025),None)
lift_("fender",_pt([((.3413,-2.1127,.5662),(.3790,-2.1030,.5628)),((.3517,-2.1116,.5652),(.3795,-2.1045,.5624)),((.3637,-2.1056,.5655),(.3792,-2.1010,.5636)),((.3654,-2.1150,.5620),(.3805,-2.1080,.5615))]))
lift_("hood",_pt([((.3523,-2.1063,.5630),(.3523,-2.1115,.5603)),((.3731,-2.0957,.5636),(.3725,-2.1045,.5615))]))
_ry,_rx,_rz=np.array([(1.80,.873,.3885),(1.8485,.8535,.3905),(1.868,.845,.3906),(1.9403,.8098,.395),(2.0116,.7695,.3994),(2.0758,.7212,.4027),(2.1273,.66,.4059)]).T
def _vt(p):      # upper edge of the rear side vent: one calm line just under the reflector
    if p[2]>.3835 and not(p[1]>2.08 and p[2]<.3985): return (float(np.interp(p[1],_ry,_rx))-.0065,p[1],float(np.interp(p[1],_ry,_rz))+.0015)
lift_("vent_R",_vt)
# foot of the windscreen pillar: one even joint between pillar, wing and door
_FT=lambda p:-.67<p[1]<-.455 and .855<p[2]<.925 and p[0]>.66
for _ in range(2): reach("quarter",["door","fender"],.030,.0042,.85,_FT)
reach("fender",["quarter","door"],.022,.0042,.6,_FT)
edgesm("wborder",lambda p:p[0]<.24 and p[1]>-.40,40,65.)
def calm(n,box,k=10,ang=40.):      # evens out the inside of a panel (its outline stays) and shades it again
    w,P,E,m,nb=_wd(n); P0=P.copy(); ed_=set(E.reshape(-1).tolist()); mir=lambda p:p*[np.sign(p[0]) or 1,1,1]
    I=[i for i in nb if i not in ed_ and len(nb[i])>2 and box(mir(P[i]))]
    for q in range(k):
        f=.5 if q%2==0 else -.52; X=P.copy()
        for i in I: X[i]=P[i]+f*(P[list(nb[i])].mean(0)-P[i])
        P=X
    _put(n,w,P0,P,m); d=PD[n]; v=np.array(d["v"],float); ns=d.get("_ns",2*d["nsurf"]); FN=[]; at=defaultdict(list)
    for t in d["f"][:ns]: q=np.cross(v[t[1]]-v[t[0]],v[t[2]]-v[t[0]]); FN.append(q); [at[w[i]].append(q) for i in t]
    N=list(d["n"]); c=np.cos(np.radians(ang)); o=0
    for t,q in zip(d["f"][:ns],FN):
        lq=np.linalg.norm(q)+1e-15
        for j,i in enumerate(t):
            if box(mir(v[i])):
                a=np.sum([r for r in at[w[i]] if r@q>c*lq*(np.linalg.norm(r)+1e-15)],0); l=np.linalg.norm(a)
                if l>1e-14: a=a/l; N[o+j]=tuple(a if a@np.array(N[o+j])>0 or True else a)
        o+=len(t)
    d["n"]=N
calm("lampR",lambda p:p[0]>.60,16,85.)
