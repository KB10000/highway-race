# tail lamp light signature: one bright ring just inside the lens edge and a slim centre bar, raised off the dark lens
_d=PD["lamp_R"]; TB=BVHTree.FromPolygons([tuple(p) for p in _d["v"]],_d["f"][:_d["nsurf"]])
def lensy(x,z): h=TB.ray_cast(Vector((x,4,z)),Vector((0,-1,0))); return (h[0],h[1] if h[1].y>0 else -h[1]) if h[0] else (None,None)
A_=np.array(LR_)[:,[0,2]]; s_=np.r_[0,np.cumsum(np.linalg.norm(np.roll(A_,-1,0)-A_,axis=1))]; A_=np.vstack([A_,A_[:1]]); t_=np.linspace(0,s_[-1],120,False); A_=np.stack([np.interp(t_,s_,A_[:,k]) for k in(0,1)],1)
for _ in range(3): A_=(np.roll(A_,1,0)+2*A_+np.roll(A_,-1,0))/4
def inw(A,d):
    T=np.roll(A,-1,0)-np.roll(A,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; O=np.stack([T[:,1],-T[:,0]],1)
    if ((A-A.mean(0))*O).sum()<0: O=-O
    return A-O*d
Iw_=inw(A_,.019)
for _ in range(6): Iw_=(np.roll(Iw_,1,0)+2*Iw_+np.roll(Iw_,-1,0))/4
xt=A_[:,0].min()+.085; keep=Iw_[:,0]>xt; st=[i for i in range(120) if keep[i] and not keep[i-1]][0]; path=[Iw_[(st+k)%120] for k in range(120) if keep[(st+k)%120]][::3]
def bar(path,w,lift):
    P=np.array(path); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; R=[]
    for i,(p,t) in enumerate(zip(P,T)):
        n=np.array([-t[1],t[0]]); ww=w*(.55 if i in(0,len(P)-1) else 1); row=[]
        for k,l in ((-1,-.002),(-.8,lift),(.8,lift),(1,-.002)):
            q=p+n*ww*k; c,m=lensy(*q)
            if c is None: break
            row.append(tuple(c+m*l))
        if len(row)==4: R.append(row)
    return R
R=bar(path,.0062,.0030); say("tail ring",len(path),len(R)); add_bm("Taillights",loft(R),True,40)
xs_=np.linspace(xt+.035,A_[:,0].max()-.085,9); mid=[]
for x in xs_:
    zz=[p[1] for p in Iw_ if abs(p[0]-x)<.012]; mid.append((x,(min(zz)+max(zz))/2))
mid=np.array(mid); mid[:,1]=np.polyval(np.polyfit(mid[:,0],mid[:,1],2),mid[:,0]); R=bar(mid,.0052,.0030); say("tail bar",len(R)); add_bm("Taillights",loft(R),True,40)
_m2=mid.copy(); _m2[:,1]-=.0165; _m2=_m2[2:]; R=bar(_m2,.0040,.0028); say("tail amber",len(R)); add_bm("Amber",loft(R),True,40)
