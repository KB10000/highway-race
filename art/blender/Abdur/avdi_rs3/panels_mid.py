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
    J_=jump(s)*~dil(HND(s),2) if s.name=="over" else jump(s); s.CL=[snap(s,dense(topx(s,P)),J_,3 if s.name=="deck" else 7,.0015,dict(over=260,deck=900).get(s.name,60)) for P in CREASE.get(s.name,[])]; m=np.zeros(s.L.shape,bool)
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
