# smoothn: fair the shading directions of the painted panels. Runs inside asm.py on PD before the panels are added.
# Nodes = (vertex, side of crease). Each node gets a local least-squares fit over nodes reached through triangles, so real creases stay sharp.
def smoothn(names,R=.085,SPLIT=3.,JOIN=.007,rounds=3,TH=3.2,SOFT=()):
    # SOFT: boxes (x0,x1,y0,y1,z0,z1,split,th,r) where a rounded flank is no crease
    sf=lambda p,n:next((b for b in SOFT if (len(b)<10 or b[9]==n) and b[0]<=abs(p[0])<=b[1] and b[2]<=p[1]<=b[3] and b[4]<=p[2]<=b[5]),None)
    from mathutils.kdtree import KDTree
    P=[];N=[];adj=[];ref=[];t0=time.time(); cs=math.cos(math.radians(SPLIT))
    for n in names:
        d=PD[n]; ns=d["nsurf"]; at={}; o=0
        for k,f in enumerate(d["f"][:ns]):
            ids=[]
            for m,i in enumerate(f):
                b_=sf(d['v'][i],n); cl=math.cos(math.radians(b_[6])) if b_ else cs
                nn=np.array(d["n"][o+m],float); g=next((q for q in at.setdefault(i,[]) if N[q][0]@nn/np.linalg.norm(N[q][0])>cl),None)
                if g is None: g=len(P); at[i].append(g); P.append(d["v"][i]); N.append([nn.copy()]); adj.append(set())
                else: N[g][0]+=nn
                ref.append((n,o+m,g)); ids.append(g)
            for a in ids: adj[a].update(ids)
            o+=len(f)
    P=np.array(P,float); M=np.array([q[0]/np.linalg.norm(q[0]) for q in N]); own=[None]*len(P)
    kd=KDTree(len(P)); [kd.insert(p,i) for i,p in enumerate(P)]; kd.balance(); pan={g:n for n,_,g in ref}; cj=math.cos(math.radians(6))
    SB=[sf(p,pan[i]) for i,p in enumerate(P)]
    for i in range(len(P)):
        for _,j,_ in kd.find_range(P[i],JOIN):
            if pan[j]!=pan[i] and M[i]@M[j]>(cj if not SB[i] else .82): adj[i].add(j); adj[j].add(i)
    nb=[]
    for i in range(len(P)):
        seen={i}; st=[i]; R2=(SB[i][8] if SB[i] else R)**2
        while st:
            a=st.pop()
            for b in adj[a]:
                if b not in seen and np.dot(P[b]-P[i],P[b]-P[i])<R2: seen.add(b); st.append(b)
        nb.append(np.array(sorted(seen)))
    M0=M.copy()
    for _ in range(rounds):
        Q=M.copy()
        for i,j in enumerate(nb):
            X=P[j]; Y=M[j]; th=SB[i][7] if SB[i] else TH; r_=SB[i][8] if SB[i] else R
            if P[i][0]<R: k=X[:,0]>1e-6; X=np.r_[X,X[k]*[-1,1,1]]; Y=np.r_[Y,Y[k]*[-1,1,1]]
            z=M[i]; an=np.degrees(np.arccos(np.clip(Y@z,-1,1))); keep=an<2.2*th; X=X[keep]-P[i]; Y=Y[keep]; an=an[keep]
            if len(X)<5: continue
            u=np.cross(z,[0,0,1.]); u=u if np.linalg.norm(u)>.2 else np.cross(z,[0,1.,0]); u/=np.linalg.norm(u); v=np.cross(z,u); a=X@u/r_; b=X@v/r_; w=np.exp(-3*(a*a+b*b)-(an/th)**2); B=np.stack([np.ones_like(a),a,b]+([a*a,a*b,b*b] if False else []),1)
            A=B*w[:,None]; reg=np.diag([1e-6,.02,.02,.10,.10,.10][:B.shape[1]])*w.sum()*.2; c=np.linalg.solve(A.T@B+reg,A.T@Y)[0]; Q[i]=c/np.linalg.norm(c)
        Q[P[:,0]<1e-5,0]=0; M=Q/np.linalg.norm(Q,axis=1)[:,None]
    for n,o,g in ref: PD[n]["n"][o]=tuple(M[g])
    a=np.degrees(np.arccos(np.clip((M*M0).sum(1),-1,1))); say(f"smoothn nodes={len(P)} moved median={np.median(a):.2f} p95={np.percentile(a,95):.1f} max={a.max():.1f} deg {time.time()-t0:.0f}s")
