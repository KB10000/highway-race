# fold.py (exec'd by asm.py after doorcup.py): lamps sit flush in the paint, wide shut lines close up, bumper top edge follows the measured fold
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
reach("bumper_F",["lamp_F"],.036,.004,1.,lambda p:p[2]>.5)
reach("lamp_F",["hood","fender","bumper_F"],.026)
reach("lamp_I",["lidT","lidB"],.028); reach("lamp_R",["quarter","bumper_R"],.024)
_bx=lambda p:p[1]>-1.25 and p[2]>.80
for _ in range(3): reach("hood",["fender"],.036,.0055,.5,_bx,6); reach("fender",["hood"],.036,.0055,.7,_bx,6)
for _ in range(3): reach("hood",["fender"],.070,.0055,1.,lambda p:-1.25<p[1]<-.80 and p[2]>.80 and p[0]>.70,1)
FOLD=np.array(spl([(0,2.465,.6375),(.10,2.4645,.6375),(.20,2.4585,.6375),(.30,2.452,.6375),(.38,2.444,.6378),(.44,2.4375,.6395),(.47,2.4365,.6435),(.49,2.440,.6505),(.503,2.4415,.657),(.517,2.4355,.673),(.542,2.4175,.711),(.565,2.393,.756),(.579,2.356,.801),(.586,2.332,.825)],180))
for _ in range(4): reach("quarter",["lidT"],.060,.0055,1.,lambda p:p[1]>2.24 and .945<p[2]<1.03 and p[0]<.72)
w,P,E,m,nb=_wd("bumper_R"); Q=P.copy(); _S=(FOLD[:-1],np.diff(FOLD,axis=0)); _k=0
for i in set(E.reshape(-1).tolist()):
    s=np.array([-1. if P[i][0]<0 else 1.,1,1]); p=P[i]*s; q,g=_near(p,_S)
    if p[1]>2.32 and p[2]>.62 and g<.05 and p[2]<.835: Q[i]=(q if p[0]>1e-4 else np.array([0,q[1],q[2]]))*s; _k+=1
say("fold verts",_k); _put("bumper_R",w,P,Q,m)

def _tree(n):
    d=PD[n]; ns=d.get("_ns",2*d["nsurf"]); return BVHTree.FromPolygons([tuple(p) for p in d["v"]],[tuple(f) for f in d["f"][:ns]]),ns
def _nat(n):      # panel normal at a point: weighted from the corners of the nearest face
    d=PD[n]; T_,ns=_tree(n); N=np.array(d["n"],float); o=np.r_[0,np.cumsum([len(f) for f in d["f"]])]; V=np.array(d["v"],float)
    def g(p):
        q=T_.find_nearest(Vector(p)); f=d["f"][q[2]]; w=1/(np.linalg.norm(V[list(f)]-np.array(q[0]),axis=1)+1e-4)**1; m=(N[o[q[2]]:o[q[2]]+len(f)]*w[:,None]).sum(0); return m/np.linalg.norm(m)
    return g
def _drop(n,inside):      # takes away the uneven triangles a patch covers
    d=PD[n]; ns=d.get("_ns",2*d["nsurf"]); V=np.array(d["v"],float); o=0; F=[];N=[]; k=0; kf=0
    for i,f in enumerate(d["f"]):
        nn=d["n"][o:o+len(f)]; o+=len(f)
        if i<ns and all(inside(V[j]*[np.sign(V[j][0]) or 1,1,1]) for j in f): k+=1; continue
        F.append(f); N+=nn; kf+=i<ns
    d["f"]=F; d["n"]=N; d["_ns"]=kf; d["nsurf"]=kf/2 if kf%2 else kf//2; say("patch",n,"took out",k)
PATCH=[]
def _emit(n,G,NN):      # grid of points and normals, both sides of the car
    r,c=G.shape[:2]
    for s in (1,-1):
        v=[];f=[];nv=[]
        for i in range(r-1):
            for j in range(c-1):
                q=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]; P_=[G[a]*[s,1,1] for a in q]; M_=[NN[a]*[s,1,1] for a in q]
                if np.cross(P_[1]-P_[0],P_[2]-P_[0])@sum(M_)<0: P_=P_[::-1]; M_=M_[::-1]
                b=len(v); v+=[tuple(p) for p in P_]; nv+=[tuple(m) for m in M_]; f.append((b,b+1,b+2,b+3))
        PATCH.append((n,v,nv,f))
def _sm(A,k):
    for _ in range(k):
        B=np.pad(A,((1,1),(1,1))+((0,0),)*(A.ndim-2),mode="reflect",reflect_type="odd") if A.ndim==2 else np.pad(A,((1,1),(1,1),(0,0)),mode="edge"); A=.5*A+.125*(B[:-2,1:-1]+B[2:,1:-1]+B[1:-1,:-2]+B[1:-1,2:])
    return A
def regrid(n,org,dr,uu,vv,U,W,smooth=6,lift=.0006,rim=.03):      # org + u*uu + v*vv, looked at along dr
    org,dr,uu,vv=(np.array(q,float) for q in (org,dr,uu,vv)); dr/=np.linalg.norm(dr); T_,_=_tree(n); H=np.full((len(W),len(U)),np.nan)
    for i,v in enumerate(W):
        for j,u in enumerate(U):
            h=T_.ray_cast(Vector(org+uu*u+vv*v-dr*.5),Vector(dr),1.)
            if h[0] is not None: H[i,j]=h[3]
    assert np.isfinite(H).all(),(n,int((~np.isfinite(H)).sum()),np.argwhere(~np.isfinite(H))[:4]); H0=H; Hs=_sm(H,smooth); e=np.minimum(np.minimum.outer(np.minimum(W-W[0],W[-1]-W),np.full(len(U),9.)),np.minimum(U-(U[0] if U[0]>1e-6 else -9),U[-1]-U)[None]); t=np.clip(e/rim,0,1); t=t*t*(3-2*t); H=H0*(1-t)+Hs*t
    G=np.array([[org+uu*u+vv*v+dr*(H[i,j]-.5) for j,u in enumerate(U)] for i,v in enumerate(W)]); A=np.gradient(G,axis=1); B=np.gradient(G,axis=0); M=np.cross(A,B); M/=np.linalg.norm(M,axis=2)[...,None]; M*=np.where((M@dr)>0,-1,1)[...,None]; M=_sm(M,3); g=_nat(n)
    for i in range(len(W)):
        for j in range(len(U)):
            if t[i,j]<1: M[i,j]=M[i,j]*t[i,j]+g(G[i,j])*(1-t[i,j])
    M/=np.linalg.norm(M,axis=2)[...,None]
    if U[0]<1e-6 and abs(org[0])<1e-9: M[:,0,0]=0; M/=np.linalg.norm(M,axis=2)[...,None]
    _emit(n,G+M*lift,M); q=.004
    def ins(p):
        d_=p-org; k=np.linalg.solve(np.stack([uu,vv,dr],1),d_); return U[0]-1e-3+(q if U[0]>1e-6 else 0)<k[0]<U[-1]-q and W[0]+q<k[1]<W[-1]-q
    _drop(n,ins); V=np.array(PD[n]["v"],float); s_=np.where(V[:,0]<0,-1.,1.); q=.002      # old corners left under the patch sink a little
    for i,p in enumerate(V):
        if ins(p*[s_[i],1,1]): V[i]=p+dr*[s_[i],1,1]*.003
    PD[n]["v"]=[tuple(p) for p in V]
# plate recess
regrid("lidB",(0,2.3,0),(0,-1,0),(1,0,0),(0,0,1),np.linspace(0,.455,24),np.r_[np.linspace(.664,.700,4)[:-1],np.linspace(.700,.765,11)[:-1],np.linspace(.765,.826,4)])
# rounded top edge of the rear bumper
_T,_=_tree("bumper_R"); X_=np.r_[np.linspace(0,.455,22),.468,.480,.490,.499]; rows=[]
for x in X_:
    yf=np.interp(x,FOLD[:,0],FOLD[:,1]); zf=np.interp(x,FOLD[:,0],FOLD[:,2])-.6375; k=min(1,max(0,(x-.45)/.05)); r=[(x,yf+a*(1-.4*k*(a>0)),b+zf*max(0,min(1,(b-.611)/.021))) for a,b in ((-.016,.6378),(-.007,.6362),(.001,.6320),(.0085,.6255),(.0145,.6185),(.0190,.6110))]
    for z in (.600,.586,.570): h=_T.ray_cast(Vector((x,3,z)),Vector((0,-1,0))); r.append((x,max(h[0].y,r[-1][1]+.0004)+(.0006 if z<.6 else .0004),z))
    rows.append(r)
G=np.array(rows).transpose(1,0,2)
for j,w_ in ((-1,1.),(-2,.85),(-3,.45)):      # the end of the strip runs out onto the measured surface
    for i in range(len(G)):
        h=_T.find_nearest(Vector(G[i,j])); G[i,j]=(1-w_)*G[i,j]+w_*(np.array(h[0])+np.array(h[1])*(.0003 if h[1].y+h[1].z>0 else -.0003))
G[:,1:-1,1:]=.25*G[:,:-2,1:]+.5*G[:,1:-1,1:]+.25*G[:,2:,1:]; A=np.gradient(G,axis=1); B=np.gradient(G,axis=0); M=np.cross(A,B); M/=np.linalg.norm(M,axis=2)[...,None]; M*=np.where(M[...,1:2]*.7+M[...,2:]<0,-1,1); g=_nat("bumper_R")
for j in range(len(X_)): M[-1,j]=g(G[-1,j]); M[-2,j]=.5*M[-2,j]+.5*g(G[-2,j])
for i in range(len(G)): M[i,-1]=g(G[i,-1]); M[i,-2]=.4*M[i,-2]+.6*g(G[i,-2]); M[i,-3]=.75*M[i,-3]+.25*g(G[i,-3])
M=_sm(M,1); M[:,0,0]=0; M/=np.linalg.norm(M,axis=2)[...,None]; _emit("bumper_R",G,M)
_dV=lambda p:p[0]<.476 and p[1]>2.36 and p[2]>.576
_d=PD["bumper_R"]; _drop("bumper_R",_dV)
# whatever still sticks up through the patch goes down behind it
_V=np.array(_d["v"],float)
for i,p in enumerate(_V):
    if abs(p[0])<.476 and p[1]>2.36 and p[2]>.598: _V[i]=[p[0],min(p[1],2.45)-.012,.596]
for i,p in enumerate(_V):
    if .476<=abs(p[0])<.488 and p[1]>2.40 and .60<p[2]<.6480: _V[i]=[p[0],p[1]-.0035,p[2]-.0035]
_su={i for f in _d["f"][:2*_d["nsurf"]] for i in f}
for i,p in enumerate(_V):
    if i not in _su and .455<abs(p[0])<.52 and p[1]>2.40 and p[2]>.62: _V[i]=[p[0],p[1]-.012,p[2]-.010]
_d["v"]=[tuple(p) for p in _V]

calm("bumper_F",((.66,.90),(-2.16,-1.84),(.53,.66)),9,.036,keep=.5); calm("bumper_F",((.30,.84),(-2.40,-1.95),(.17,.27)),8,.034,keep=.5)
calm("hood",((.66,.84),(-1.25,-.78),(.84,1.0)),6,.030,keep=.25)
# where boot lid, wing and both parts of the tail lamp meet: four corners round one point
def corner(n,L):
    w,P,E,m,nb=_wd(n); X=np.zeros_like(P); ed=set(E.reshape(-1).tolist()); ch=set()
    for a,b in L:
        for s in (1,-1):
            q=np.array(a)*[s,1,1]; i=min(ed,key=lambda i:np.linalg.norm(P[i]-q)); g=np.linalg.norm(P[i]-q); assert g<.004,(n,a,g)
            X[i]=np.array(b)*[s,1,1]-P[i]; ch.add(i)
    for i in range(len(P)):
        if i not in ed and i not in m and nb[i]:
            z=[X[j] for j in nb[i] if j in ch]
            if z: X[i]=np.mean(z,0)*.35
    _put(n,w,P,P+X,m)
corner("lidT",[((.5796,2.3113,.9241),(.5790,2.3115,.9268)),((.5998,2.3022,.9367),(.5990,2.3010,.9285))])
corner("quarter",[((.6122,2.2974,.9495),(.6055,2.2975,.9285)),((.6065,2.2973,.9696),(.6110,2.2945,.9696)),((.6139,2.2926,.9850),(.6150,2.2920,.9850)),((.6430,2.2765,.9433),(.6430,2.2715,.9322)),((.6701,2.2563,.9404),(.6701,2.2500,.9348))])
corner("lamp_I",[((.5983,2.3056,.9258),(.5988,2.3045,.9238))])
corner("lamp_R",[((.6071,2.3088,.9216),(.6048,2.3025,.9238)),((.6227,2.2973,.9299),(.6227,2.2890,.9270)),((.6382,2.2863,.9354),(.6382,2.2775,.9290)),((.6727,2.2610,.9381),(.6727,2.2510,.9318))])
