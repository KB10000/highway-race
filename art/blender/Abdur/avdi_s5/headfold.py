# headfold.py (exec'd by asm.py after lampfold.py, uses its _split): the headlamp lens as three smooth facets with clean folds:
# front, side, and a top one that rolls away under the bonnet. Facets are own polynomial fits to measured points (cache/headfit2.py -> headfit.npz).
_H=dict(np.load(D+"/headfit.npz"))
def _cub(u,v): return np.array([1,u,v,u*u,u*v,v*v,u**3,u*u*v,u*v*v,v**3])
def _on(f,y0,far):      # where a facet is met, looking back from the front one; smooth and in front of it where that facet does not cut the lens
    e=f(y0)
    if e>=0: return y0-e
    a,b=y0,y0
    while f(b)<0 and b<y0+far: a=b; b+=.004
    if f(b)<0: return b
    for _ in range(26):
        c=(a+b)/2
        if f(c)<0: a=c
        else: b=c
    return (a+b)/2
def _hf(x,z): return float(_cub((x-.66)/.1,(z-.67)/.05)@_H["front"])
def _ht(x,z): return -9. if z<.63 else _on(lambda y:float(_cub((x-.66)/.1,(y+1.95)/.1)@_H["top"])-z,_hf(x,z),.10)
def _hs(x,z): return -9. if x<.785 else _on(lambda y:(lambda u,v:float(np.array([1,u,v,u*v,v*v,u*u])@_H["side"]))((y+1.80)/.05,(z-.67)/.05)-x,_hf(x,z),.10)
_HF=(_hf,_ht,_hs)
def headY(x,z): return max(g(abs(x),z) for g in _HF)      # y of the lens
def _hk(x,z): return int(np.argmax([g(abs(x),z) for g in _HF]))
def headF(x):      # height of the top fold
    a,b=.63,.77
    for _ in range(30):
        c=(a+b)/2
        if _ht(x,c)>_hf(x,c): b=c
        else: a=c
    return (a+b)/2
def lens_rim(d):      # outline of a sheet as segments
    from collections import Counter
    S=d["f"][:2*d["nsurf"]]; R=lambda p:tuple(round(float(c),6) for c in p); E=Counter(frozenset((R(d["v"][a]),R(d["v"][b]))) for t in S for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0]))); L=[[np.array(p) for p in e] for e,k in E.items() if k==1 and len(e)==2]
    return np.array([e[0] for e in L]),np.array([e[1] for e in L])
def _near(A,B,q): u=np.clip(((q-A)*(B-A)).sum(1)/np.maximum(((B-A)**2).sum(1),1e-12),0,1)[:,None]; return float(np.linalg.norm(A+(B-A)*u-q,axis=1).min())
def headfold():
    rA,rB=lens_rim(PD["lampF"]); k_=(np.abs(rA[:,0])>.805)&(np.abs(rB[:,0])>.805)&(np.abs(rA[:,2]-rB[:,2])>np.abs(rA[:,0]-rB[:,0])*1.2); rA,rB=rA[k_],rB[k_]; hold=lambda p:(lambda e:e*e*(3-2*e))(min(1.,_near(rA,rB,np.array(p))/.010))      # along the wing the edge of the lens stays where it was
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    b0=PD["lampF"]; b0=BVHTree.FromPolygons([Vector(p) for p in b0["v"]],b0["f"][:2*b0["nsurf"]])      # the lens as it was, to move the backing by the same amount
    for n in ("lampF","lampFb"):
        d=PD[n]; V=[tuple(map(float,p)) for p in d["v"]]; F=[tuple(t) for t in d["f"]]; N=[[tuple(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; ns=2*d["nsurf"]; srf=[k<ns for k in range(len(F))]; n0=len(F)
        from mathutils.kdtree import KDTree
        old=sorted({i for t in F[:ns] for i in t}); kd=KDTree(len(old)); [kd.insert(V[i],j) for j,i in enumerate(old)]; kd.balance()
        off=[]
        for i in old: p=V[i]; off.append(p[1])
        set_=float(np.median([V[i][1]-headY(V[i][0],V[i][2]) for i in old if _hk(V[i][0],V[i][2])==0]))      # how far this sheet sits behind the lens
        cl=lambda q:max(-9.,min(9.,q))
        L=[lambda p:cl(_hf(abs(p[0]),p[2])-_ht(abs(p[0]),p[2])),lambda p:cl(_hf(abs(p[0]),p[2])-_hs(abs(p[0]),p[2])),lambda p:cl(_ht(abs(p[0]),p[2])-_hs(abs(p[0]),p[2]))]
        L=[lambda p,x_=x_:abs(p[0])-x_ for x_ in (.50,.545,.59,.635,.68,.725,.765)]+[lambda p,z_=z_:p[2]-z_ for z_ in (.655,.70)]*(n=='lampF')+L
        for q_,f in enumerate(L): V,F,N,own=_split(V,F,N,f,q_>=len(L)-3); srf=[srf[k] for k in own]
        S_=sorted({i for t,s in zip(F,srf) if s for i in t}); dl={}
        for i in S_:
            x,y,z=V[i]; h_=b0.ray_cast(Vector((x,-4,z)),Vector((0,1,0))); dl[i]=headY(x,z)+set_-y if n=='lampF' else (headY(x,z)-h_[0].y if h_[0] else None)
            if dl[i] is not None and abs(x)>.79: dl[i]*=hold((x,h_[0].y if h_[0] else y,z))
        dl={i:q for i,q in dl.items() if q is not None}; S_=sorted(dl)
        kd=KDTree(len(S_)); [kd.insert(V[i],i) for i in S_]; kd.balance()
        for i in range(len(V)):
            if i not in dl: dl[i]=dl[kd.find(V[i])[1]]
        W_=[(x,y+dl[i],z) for i,(x,y,z) in enumerate(V)]; nN=[]; h=5e-4
        for t,nn,s_ in zip(F,N,srf):
            if not s_: nN+=nn; continue
            c=np.mean([W_[i] for i in t],0); g=_HF[_hk(c[0],c[2])]; sg=1 if c[0]>0 else -1
            for i in t:
                x,z=abs(W_[i][0]),W_[i][2]; w=np.array([(g(x+h,z)-g(x-h,z))/(2*h)*sg,-1.,(g(x,z+h)-g(x,z-h))/(2*h)]); q=w/np.linalg.norm(w); nN.append(tuple(q))
        o=sorted(range(len(F)),key=lambda k:not srf[k]); d["v"]=W_; d["f"]=[F[k] for k in o]; d["n"]=[nN[3*k+i] for k in o for i in range(3)]; d["nsurf"]=(sum(srf)+1)//2
        say("headfold",n,n0,"->",len(F),"sits mm",round(set_*1000,1),"moved mm",round(min(dl.values())*1000,1),round(max(dl.values())*1000,1))
headfold()
# the dark backing stays wider than the lens on purpose: trimmed to the outline one looks through the lens edge into the empty nose
