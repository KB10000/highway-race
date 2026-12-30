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
def jump(s):
    """how sharply the measured surface direction turns at each pixel"""
    if hasattr(s,"JP"): return s.JP
    n=s.N; ok=np.abs(n).sum(2)>0; J=np.zeros(s.L.shape)
    for d in ((2,0),(0,2),(2,2),(2,-2)):
        a=np.stack([shift(n[...,k],*d,0.) for k in range(3)],-1); b=np.stack([shift(n[...,k],-d[0],-d[1],0.) for k in range(3)],-1); g=(np.abs(a).sum(2)>0)&(np.abs(b).sum(2)>0)&(shift(s.L,*d,-1)==shift(s.L,-d[0],-d[1],-1)); J=np.maximum(J,np.where(g,1-(a*b).sum(2),0))
    s.JP=J; return J
