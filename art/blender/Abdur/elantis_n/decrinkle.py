# decrinkle.py (exec'd after smoothn): where tiny triangles at the fading end of a crease carry jumbled shading, blend it with the panel around
def decrinkle(names,spots,R=.03):
    from mathutils.kdtree import KDTree
    P=[];N=[];ref=[]; Ar=[]
    for n in names:
        d=PD[n]; o=0; v=np.array(d["v"],float)
        for f in d["f"][:d["nsurf"]]:
            a=np.linalg.norm(np.cross(v[f[1]]-v[f[0]],v[f[2]]-v[f[0]]))/2
            for m,i in enumerate(f): P.append(v[i]); N.append(d["n"][o+m]); Ar.append(a); ref.append((n,o+m))
            o+=len(f)
    P=np.array(P); N=np.array(N,float); Ar=np.array(Ar); kd=KDTree(len(P)); [kd.insert(p,i) for i,p in enumerate(P)]; kd.balance()
    bad=[i for i in range(len(P)) if any(abs(P[i][1]-y)<ry and abs(P[i][2]-z)<.012 for y,z,ry in spots)]
    if not bad: say("decrinkle none"); return
    B=P[bad]; cl=[]
    for p in B:
        for c in cl:
            if np.linalg.norm(c[0]-p)<.05: c[1]+=1; break
        else: cl.append([p,1])
    say("decrinkle",len(bad),[(tuple(np.round(c[0],3).tolist()),c[1]) for c in cl])
    kb=KDTree(len(B)); [kb.insert(p,i) for i,p in enumerate(B)]; kb.balance(); new=N.copy()
    for i in range(len(P)):
        q=kb.find(P[i])[2]
        if q>R*.6: continue
        w0=min(1,(R*.6-q)/(R*.35)); j=np.array([k[1] for k in kd.find_range(P[i],R)]); w=Ar[j]*np.exp(-4*np.sum((P[j]-P[i])**2,1)/R**2); m=(N[j]*w[:,None]).sum(0); m/=np.linalg.norm(m); t=N[i]*(1-w0)+m*w0; new[i]=t/np.linalg.norm(t)
    for k,(n,o) in enumerate(ref): PD[n]["n"][o]=tuple(new[k])
decrinkle([n for n in ("doorF","doorR") if n in PD],[(.655,.862,.03),(.715,.866,.03),(.775,.872,.03),(.845,.880,.04)])
