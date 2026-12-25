# chin.py : cuts the noisy underside off the front bumper at z=ZC and sweeps a clean one back from the cut edge. Runs inside asm.py after band.py
def chin(d,ZC=.2135):
    V=[tuple(map(float,p)) for p in d["v"]]; F=[];M=[];o=0; cut={}; ns=2*d["nsurf"]; seg=[]
    for i,t in enumerate(d["f"]):
        nn=[tuple(map(float,q)) for q in d["n"][o:o+len(t)]]; o+=len(t); P=[(V[j],n) for j,n in zip(t,nn)]; z=[p[0][2] for p in P]
        if min(z)>=ZC: F.append(tuple(t)); M+=nn; continue
        if max(z)<=ZC: continue
        Q=[];C=[]
        for a in range(len(P)):
            (p,n),(q,m)=P[a],P[(a+1)%len(P)]
            if p[2]>=ZC: Q.append((p,n))
            if (p[2]-ZC)*(q[2]-ZC)<0: k=(ZC-p[2])/(q[2]-p[2]); r=tuple(p[c]+(q[c]-p[c])*k for c in range(3)); m_=tuple(n[c]+(m[c]-n[c])*k for c in range(3)); Q.append((r,m_)); C.append((r,m_))
        ids=[]
        for p,n in Q: V.append(p); ids.append(len(V)-1)
        for a in range(1,len(ids)-1): F.append((ids[0],ids[a],ids[a+1])); M+=[Q[0][1],Q[a][1],Q[a+1][1]]
        if i<ns and len(C)==2: seg.append(C)
    pts={}
    for c in seg:
        for p,n in c: 
            if p[0]>=-1e-6: pts[(round(p[0],4),round(p[1],4))]=(p,n)
    S=sorted(pts.values(),key=lambda a:(math.atan2(a[0][0],-a[0][1]-1.2))); K=[]
    for p,n in S:
        if not K or math.dist(p,K[-1][0])>.012: K.append((p,n))
    K[0]=((0.,K[0][0][1],ZC),(0,-1,0)) if K[0][0][0]<.02 else K[0]; A=np.array([p for p,_ in K]); T=np.gradient(A,axis=0); H=np.stack([-T[:,1],T[:,0]],1); H/=np.linalg.norm(H,axis=1)[:,None]
    for _ in range(4): H[1:-1]=.25*H[:-2]+.5*H[1:-1]+.25*H[2:]
    H=np.array([h if h@(np.array([.0,-1.4])-a[:2])>0 or a[0]>.8 and h[0]<0 else -h for h,a in zip(H,A)]); H[0]=(0,1)
    k=np.interp(A[:,0],[0,.45,.60,.72,.80,.86,.88],[1,.95,.75,.55,.42,.22,.18]); rows=[(.0,0.),(.0045,-.0045),(.020,-.0120),(.050,-.0215),(.080,-.0290),(.097,-.0310),(.097,-.0245)]
    G=np.array([[(a[0]+h[0]*r*q,a[1]+h[1]*r*q,ZC+z) for r,z in rows] for a,h,q in zip(A,H,k)]); N=np.zeros_like(G)
    du=np.gradient(G,axis=0); dv=np.gradient(G[:,:6],axis=1); N[:,:6]=np.cross(du[:,:6],dv); N/=np.maximum(np.linalg.norm(N,axis=2),1e-9)[...,None]; sg=np.sign((N[:,0]*np.stack([-H[:,0],-H[:,1],0*k],1)).sum(1).mean()); N*=sg; N[:,6]=(0,0,-1)
    for i,(_,n) in enumerate(K): n=np.array(n); N[i,0]=n/np.linalg.norm(n)
    for s in (1,-1):
        b=len(V); c=len(rows); V+=[(s*p[0],p[1],p[2]) for r in G for p in r]; nn=[(s*p[0],p[1],p[2]) for r in N for p in r]
        for i in range(len(K)-1):
            for j in range(c-1):
                q=[b+i*c+j,b+(i+1)*c+j,b+(i+1)*c+j+1,b+i*c+j+1]
                for t in ((0,1,2),(0,2,3)):
                    f=[q[a] for a in t]; P=[np.array(V[a]) for a in f]; w=np.cross(P[1]-P[0],P[2]-P[0]); want=np.mean([nn[a-b] for a in f],0) if j<5 else np.array([-0.,0,0])+np.array([s*G[i,0,0]-s*G[i,5,0],G[i,0,1]-G[i,5,1],0])*-1
                    if w@want<0: f=f[::-1]
                    F.append(tuple(f)); wl=np.linalg.norm(w)+1e-12; M+=[nn[a-b] for a in f] if j<5 else [tuple((w if w@want>0 else -w)/wl)]*3
    d["v"]=V; d["f"]=F; d["n"]=M; say("chin points",len(K),"end",A[-1].round(3)); d["nsurf"]=0
chin(PD["bumperF"])
