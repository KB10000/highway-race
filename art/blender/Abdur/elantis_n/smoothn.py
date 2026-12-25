# smoothn: fair the shading directions of the painted panels. Runs inside asm.py on PD before the panels are added.
# Nodes = (vertex, side of crease). Each node gets a local least-squares fit over nodes reached through triangles, so real creases stay sharp.
def smoothn(names,R=.085,SPLIT=3.,JOIN=.007,rounds=3,TH=3.2):
    from mathutils.kdtree import KDTree
    P=[];N=[];adj=[];ref=[];t0=time.time(); cs=math.cos(math.radians(SPLIT))
    for n in names:
        d=PD[n]; ns=d["nsurf"]; at={}; o=0
        for k,f in enumerate(d["f"][:ns]):
            ids=[]
            for m,i in enumerate(f):
                nn=np.array(d["n"][o+m],float); g=next((q for q in at.setdefault(i,[]) if N[q][0]@nn/np.linalg.norm(N[q][0])>cs),None)
                if g is None: g=len(P); at[i].append(g); P.append(d["v"][i]); N.append([nn.copy()]); adj.append(set())
                else: N[g][0]+=nn
                ref.append((n,o+m,g)); ids.append(g)
            for a in ids: adj[a].update(ids)
            o+=len(f)
    P=np.array(P,float); M=np.array([q[0]/np.linalg.norm(q[0]) for q in N]); own=[None]*len(P)
    kd=KDTree(len(P)); [kd.insert(p,i) for i,p in enumerate(P)]; kd.balance(); pan={g:n for n,_,g in ref}; cj=math.cos(math.radians(6))
    for i in range(len(P)):
        for _,j,_ in kd.find_range(P[i],JOIN):
            if pan[j]!=pan[i] and M[i]@M[j]>cj: adj[i].add(j); adj[j].add(i)
    nb=[]
    for i in range(len(P)):
        seen={i}; st=[i]
        while st:
            a=st.pop()
            for b in adj[a]:
                if b not in seen and np.dot(P[b]-P[i],P[b]-P[i])<R*R: seen.add(b); st.append(b)
        nb.append(np.array(sorted(seen)))
    M0=M.copy()
    for _ in range(rounds):
        Q=M.copy()
        for i,j in enumerate(nb):
            X=P[j]; Y=M[j]
            if P[i][0]<R: k=X[:,0]>1e-6; X=np.r_[X,X[k]*[-1,1,1]]; Y=np.r_[Y,Y[k]*[-1,1,1]]
            z=M[i]; an=np.degrees(np.arccos(np.clip(Y@z,-1,1))); keep=an<2.2*TH; X=X[keep]-P[i]; Y=Y[keep]; an=an[keep]
            if len(X)<5: continue
            u=np.cross(z,[0,0,1.]); u=u if np.linalg.norm(u)>.2 else np.cross(z,[0,1.,0]); u/=np.linalg.norm(u); v=np.cross(z,u); a=X@u/R; b=X@v/R; w=np.exp(-3*(a*a+b*b)-(an/TH)**2); B=np.stack([np.ones_like(a),a,b]+([a*a,a*b,b*b] if False else []),1)
            A=B*w[:,None]; reg=np.diag([1e-6,.02,.02,.10,.10,.10][:B.shape[1]])*w.sum()*.2; c=np.linalg.solve(A.T@B+reg,A.T@Y)[0]; Q[i]=c/np.linalg.norm(c)
        Q[P[:,0]<1e-5,0]=0; M=Q/np.linalg.norm(Q,axis=1)[:,None]
    for n,o,g in ref: PD[n]["n"][o]=tuple(M[g])
    a=np.degrees(np.arccos(np.clip((M*M0).sum(1),-1,1))); say(f"smoothn nodes={len(P)} moved median={np.median(a):.2f} p95={np.percentile(a,95):.1f} max={a.max():.1f} deg {time.time()-t0:.0f}s")
