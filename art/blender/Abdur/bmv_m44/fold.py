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
def gaps(tag_,pairs,R=.016):      # width of the shut lines, in mm
    for a,b in pairs:
        w,P,E,_,_=_wd(a); _,Q,F,_,_=_wd(b); S=(Q[F[:,0]],Q[F[:,1]]-Q[F[:,0]]); g=np.array([(_near(P[i],S)[1]*1000,P[i][1],P[i][2]) for i in set(E.reshape(-1).tolist()) if P[i][0]>0]); g=g[g[:,0]<R*1000]
        if len(g): i=g[:,0].argmax(); say("GAP",tag_,a,b,"n",len(g),"10/50/90/max",*[round(float(x),1) for x in (*np.percentile(g[:,0],[10,50,90]),g[i,0])],"at",np.round(g[i,1:],2).tolist())
def even(a,b,GAP=.0036,R=.016,sg=.018,box=None,only=None):      # both edges of a shut line sit the same distance from its smoothed middle
    A=_wd(a); B=_wd(b); new=[]; M=[]
    SG=[(X[1][X[2][:,0]],X[1][X[2][:,1]]-X[1][X[2][:,0]]) for X in (A,B)]; near=[{},{}]
    for s,(X,O) in enumerate(((A,SG[1]),(B,SG[0]))):
        P=X[1]
        for i in set(X[2].reshape(-1).tolist()):
            if box and not box(P[i]*[np.sign(P[i][0]) or 1,1,1]): continue
            q,g=_near(P[i],O)
            if g<R: near[s][i]=(q,g); M.append((P[i]+q)/2)
    M=np.array(M)
    for s,(n,X) in enumerate(((a,A),(b,B))):
        if only and n!=only: continue
        w,P,E,m,nb=X; D_=np.zeros_like(P); ed=set(E.reshape(-1).tolist())
        for i,(q,g) in near[s].items():
            W=np.exp(-((M-P[i])**2).sum(1)/(2*sg*sg)); c=(W[:,None]*M).sum(0)/W.sum(); U=((M-c)*W[:,None]).T@(M-c); ev,vec=np.linalg.eigh(U); t=vec[:,2]
            if ev[2]<12*ev[1]: continue      # a corner, not a line
            pr=c+t*((P[i]-c)@t); d=P[i]-q; d=d-t*(d@t); l=np.linalg.norm(d)
            if l<3e-4: continue
            v=(pr+d/l*(GAP if only else GAP/2))-P[i]; D_[i]=v*min(1,(R-g)/(.3*R)) if np.linalg.norm(v)<.010 else 0
        for i in range(len(P)):
            if i not in ed and i not in m and nb[i]:
                z=[D_[j] for j in nb[i] if j in ed]
                if z: D_[i]=np.mean(z,0)*.4
        new.append((n,w,P,P+D_,m))
    for n,w,P,Q,m in new: _put(n,w,P,Q,m)
_GP=[("hood","fender"),("hood","bumper_F"),("fender","bumper_F"),("fender","doorF"),("doorF","doorR"),("doorR","quarter"),("quarter","bumper_R"),("lidT","quarter"),("lidB","bumper_R")]
gaps("before",_GP)
def finer(n,box,L=.022):      # more points along an edge: long border edges are halved until they are short, with every triangle that uses them
    d=PD[n]; tot=0
    for _ in range(5):
        w,P,E,_,_=_wd(n); S={(min(a,b),max(a,b)) for a,b in E if np.linalg.norm(P[a]-P[b])>L and all(box(P[i]*[np.sign(P[i][0]) or 1,1,1]) for i in (a,b))}
        if not S: break
        v=[tuple(p) for p in d["v"]]; N=[tuple(x) for x in d["n"]]; F=[];M=[]; ns=d["nsurf"]; cnt=[0,0,0]; o=0
        for k,f in enumerate(d["f"]):
            nn=N[o:o+len(f)]; o+=len(f); h=-1
            if len(f)==3: h=next((j for j in range(3) if (min(w[f[j]],w[f[(j+1)%3]]),max(w[f[j]],w[f[(j+1)%3]])) in S),-1)
            t=0 if k<ns else 1 if k<2*ns else 2
            if h<0: F.append(tuple(f)); M+=nn; cnt[t]+=1; continue
            a,b,c=f[h],f[(h+1)%3],f[(h+2)%3]; na,nb_,nc=nn[h],nn[(h+1)%3],nn[(h+2)%3]; i=len(v); v.append(tuple((np.array(v[a])+v[b])/2)); m=np.array(na)+nb_; m=tuple(m/np.linalg.norm(m)); F+=[(a,i,c),(i,b,c)]; M+=[na,m,nc,m,nb_,nc]; cnt[t]+=2; tot+=1
        assert cnt[0]==cnt[1],(n,cnt); d["v"]=v; d["f"]=F; d["n"]=M; d["nsurf"]=cnt[0]
    say("finer",n,tot)
for _ in range(2): even("hood","fender",box=lambda p:p[1]<-.80)
even("fender","doorF"); even("doorF","doorR"); even("doorR","quarter")
corner("hood",[((.785,-.856,.921),(.7795,-.856,.9215)),((.781,-.837,.930),(.7737,-.837,.931)),((.776,-.820,.939),(.7685,-.820,.940)),((.755,-.762,.960),(.7402,-.7270,.9768)),((.736,-.762,.964),(.7240,-.7385,.9757)),((.715,-.760,.969),(.7090,-.7490,.9750)),((.693,-.763,.973),(.6940,-.7595,.9745))])
corner("fender",[((.782,-1.814,.770),(.7685,-1.814,.7755)),((.781,-1.841,.762),(.7628,-1.843,.7665)),((.781,-1.864,.754),(.7560,-1.8815,.7540))])
def seam(a,b,out,box,GAP=.0038,R=.016,sg=.024):      # one smooth line between two panels; each edge goes to its own side of it, also where they had crossed
    X=[_wd(a),_wd(b)]; SG=[(x[1][x[2][:,0]],x[1][x[2][:,1]]-x[1][x[2][:,0]]) for x in X]; M=[]; near=[[],[]]; NV=[]
    for n,x in zip((a,b),X):
        q=np.zeros_like(x[1]); d=PD[n]; o=0; N=np.array(d["n"],float)
        for f in d["f"][:2*d["nsurf"]]:
            for i in f: q[x[0][i]]+=N[o]; o+=1
        NV.append(q/(np.linalg.norm(q,axis=1)[:,None]+1e-12))
    for s_ in (0,1):
        P=X[s_][1]
        for i in set(X[s_][2].reshape(-1).tolist()):
            if box(P[i]*[np.sign(P[i][0]) or 1,1,1]):
                q,g=_near(P[i],SG[1-s_])
                if g<R: near[s_].append(i); M.append((P[i]+q)/2)
    M=np.array(M)
    for s_,n in enumerate((a,b)):
        w,P,E,m,nb=X[s_]; D_=np.zeros_like(P); ed=set(E.reshape(-1).tolist())
        for i in near[s_]:
            W=np.exp(-((M-P[i])**2).sum(1)/(2*sg*sg)); c=(W[:,None]*M).sum(0)/W.sum(); t=np.linalg.eigh(((M-c)*W[:,None]).T@(M-c))[1][:,2]; u=np.cross(t,NV[s_][i]); u/=np.linalg.norm(u); o_=np.array(out)*[np.sign(P[i][0]) or 1,1,1]
            if u@o_<0: u=-u
            v=c+t*((P[i]-c)@t)+u*(GAP/2 if s_ else -GAP/2)-P[i]; y=P[i][1]; k=np.clip(min(y-LO,HI-y)/.03,0,1); D_[i]=v*k if np.linalg.norm(v)<.012 else 0
        for i in range(len(P)):
            if i not in ed and i not in m and nb[i]:
                z=[D_[j] for j in nb[i] if j in ed]
                if z: D_[i]=np.mean(z,0)*.4
        _put(n,w,P,P+D_,m)
_fb=lambda p:-1.90<p[1]<-.72 and p[2]>.74 and p[0]>.55
finer("hood",lambda p:_fb(p) and p[0]>.735); finer("fender",_fb); LO,HI=-1.885,-.735
for _ in range(3): seam("hood","fender",(.8,0,-.6),lambda p:LO<p[1]<HI and p[2]>.74 and p[0]>.735)
gaps("after",_GP)
calm("hood",((.60,.84),(-1.9,-.78),(.80,1.0)),4,.024,keep=.25); calm("fender",((.62,.86),(-1.9,-.78),(.80,1.0)),4,.024,keep=.12)
def along(n,xr,yr,zr,nz=(.35,.70),sl=.045,sc=.0032):      # shading runs evenly along a rounded edge: averaged along it, kept sharp across it
    d=PD[n]; ns=d["nsurf"]*2; V=np.array(d["v"],float); N=np.array(d["n"],float); I=[]; o=0; P=[]
    for f in d["f"][:ns]:
        for i in f:
            q=V[i]*[1,1,1]; 
            if xr[0]<=abs(q[0])<=xr[1] and yr[0]<=q[1]<=yr[1] and zr[0]<=q[2]<=zr[1]: I.append(o); P.append(q)
            o+=1
    P=np.array(P); I=np.array(I); s=np.where(P[:,0]<0,-1,1); X=abs(P[:,0]); M=N[I]*np.stack([s,s*0+1,s*0+1],1); k=(M[:,2]>nz[0])&(M[:,2]<nz[1]); assert k.sum()>12,(n,int(k.sum()))
    cy=np.polyfit(X[k],P[k,1],4); cz=np.polyfit(X[k],P[k,2],4); u=P[:,1]-np.polyval(cy,X); w=P[:,2]-np.polyval(cz,X); R=np.zeros_like(M)
    for a in range(0,len(P),400):
        b=slice(a,a+400); W=np.exp(-((u[b,None]-u)**2+(w[b,None]-w)**2)/(2*sc*sc)-(X[b,None]-X)**2/(2*sl*sl)); R[b]=W@M
    R/=np.linalg.norm(R,axis=1)[:,None]; t=np.clip(np.minimum(P[:,2]-zr[0],P[:,1]-yr[0])/.012,0,1)*np.clip((xr[1]-X)/.03,0,1); R=M*(1-t[:,None])+R*t[:,None]; R/=np.linalg.norm(R,axis=1)[:,None]; N[I]=R*np.stack([s,s*0+1,s*0+1],1); d["n"]=[tuple(x) for x in N]; say("along",n,len(I),"ridge",int(k.sum()))
along("lidT",(0,.60),(2.27,2.45),(.985,1.075))
calm("quarter",((.45,.78),(.45,1.45),(1.20,1.46)),6,.045,keep=.10)
along("lidT",(0,.62),(2.25,2.45),(.975,1.075),nz=(.35,.75),sl=.07,sc=.0085)
def streak(n,box,a,b,sl=.055,sc=.010,rounds=2,edge=.025):      # evens the shading along the direction a->b (right side, mirrored left), keeps it across
    d=PD[n]; ns=d["nsurf"]*2; V=np.array(d["v"],float); N=np.array(d["n"],float); I=[];P=[];o=0
    for f in d["f"][:ns]:
        for i in f:
            q=np.abs(V[i])*[1,0,0]+V[i]*[0,1,1]
            if all(l<=c<=h for c,(l,h) in zip(q,box)): I.append(o); P.append(V[i])
            o+=1
    P=np.array(P); I=np.array(I); s=np.where(P[:,0]<0,-1.,1.); f3=np.stack([s,s*0+1,s*0+1],1); Q=P*f3; M=N[I]*f3; t=np.array(b,float)-a; t/=np.linalg.norm(t); L=Q@t; C=Q-L[:,None]*t; w=np.ones(len(Q))
    for k,(l,h) in enumerate(box): w*=np.clip(np.minimum(Q[:,k]-l,h-Q[:,k])/edge,0,1)
    for _ in range(rounds):
        R=np.zeros_like(M)
        for j in range(0,len(Q),400): b_=slice(j,j+400); W=np.exp(-(L[b_,None]-L)**2/(2*sl*sl)-((C[b_,None]-C)**2).sum(2)/(2*sc*sc)); R[b_]=W@M
        R/=np.linalg.norm(R,axis=1)[:,None]; M=M*(1-w[:,None])+R*w[:,None]; M/=np.linalg.norm(M,axis=1)[:,None]
    N[I]=M*f3; d["n"]=[tuple(x) for x in N]; say("streak",n,len(I))
streak("hood",((.40,.86),(-1.95,-.74),(.72,1.02)),(.70,-.95,.93),(.60,-1.75,.83))
streak("fender",((.60,.90),(-1.80,-.80),(.70,1.02)),(.80,-.95,.90),(.76,-1.70,.80))
def unfold(n,lim=.45,rounds=25):      # paint triangles that turn against their own shading are pulled flat again
    w,P,E,m,nb=_wd(n); P0=P.copy(); d=PD[n]; ns=2*d["nsurf"]; N=np.array(d["n"],float); ed=set(E.reshape(-1).tolist()); T=[];M=[];o=0
    for f in d["f"][:ns]:
        T.append([w[i] for i in f]); M.append(N[o:o+3].mean(0)); o+=len(f)
    T=np.array(T); M=np.array(M); M/=np.linalg.norm(M,axis=1)[:,None]+1e-12
    def bad():
        g=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); a=np.linalg.norm(g,axis=1); return np.where((a>4e-7)&((g*M).sum(1)<lim*a))[0]
    b=bad(); at=[tuple(np.round(P[T[k]].mean(0),2).tolist()) for k in b if P[T[k]].mean(0)[0]>0][:8]; n0=len(b)
    for _ in range(rounds):
        if not len(b): break
        for i in {int(i) for k in b for i in T[k]}-ed: P[i]=P[i]*.4+.6*np.mean([P[j] for j in nb[i]],0)
        b=bad()
    if n0: say("UNFOLD",n,n0,"->",len(b),at); _put(n,w,P0,P,m)
corner("bumper_F",[((.500,-2.090,.703),(.5000,-2.0895,.7090)),((.514,-2.080,.701),(.5140,-2.0830,.7078)),((.536,-2.074,.698),(.5480,-2.0670,.7068))])
for _n in ("hood","fender","doorF","doorR","quarter","roof","lidT","lidB","bumper_F","skirt"): unfold(_n)
exec(open(D+"/zz_dump.py").read()) if os.path.exists(D+"/zz_dump.py") else 0
calm("bumper_F",((.30,.60),(-2.30,-2.05),(.15,.30)),8,.040,keep=.4)
calm("doorR",((.80,.95),(.33,.50),(.33,.50)),8,.032,keep=.03); calm("doorF",((.80,.95),(.20,.34),(.33,.50)),8,.032,keep=.03); calm("doorR",((.80,.95),(.33,.50),(.60,.92)),6,.03,keep=.03)
for _ in range(2): even("hood","bumper_F",GAP=.0042,R=.014,box=lambda p:p[0]<.50)
exec(open(D+"/zz_dump.py").read()) if os.path.exists(D+"/zz_dump.py") else 0
gaps("end",_GP)
drag("doorR",(.30,.66),(.33,.91),.70,.046,.03)      # both body creases run on to the front edge of the rear door

def meet(n,lamp,box,GAP=.003,far=.03):      # paint edge along a lamp: every edge point in the box ends an even small gap from the lamp's own edge
    w,P,E,m,nb=_wd(n); _,Q,F,_,_=_wd(lamp); S=(Q[F[:,0]],Q[F[:,1]]-Q[F[:,0]]); X=np.zeros_like(P); ch=set(); L=[]
    for i in {int(i) for i in E.reshape(-1)}:
        s=np.array([np.sign(P[i][0]) or 1,1,1]); p=P[i]*s
        if all(l<=c<=h for c,(l,h) in zip(p,box)):
            q,g=_near(P[i],S)
            if g<far: up=np.array(UPL[n])*s; X[i]=q+up*GAP-P[i]; ch.add(i); L.append(round(g*1000,1))
    for i in range(len(P)):
        if i not in ch and i not in m and nb[i]:
            z=[X[j] for j in nb[i] if j in ch]
            if z: X[i]=np.mean(z,0)*.35
    _put(n,w,P,P+X,m); say("meet",n,lamp,"gaps were",L)
UPL=dict(bumper_F=(-.25,-.55,.80),fender=(.45,.10,.89),lidT=(0,-.1,.995),quarter=(.12,0,.99))
meet("bumper_F","lamp_F",((.508,.520),(-2.10,-2.075),(.700,.712)))      # the point on the lamp side of the thin tip
corner("fender",[((.7590,-1.8715,.7547),(.7655,-1.8722,.7540))])
meet("lidT","lamp_I",((.470,.605),(2.29,2.36),(.890,.935)),GAP=.0022)
meet("quarter","lamp_R",((.600,.700),(2.22,2.31),(.922,.9405)),GAP=.0022)
