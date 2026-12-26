# mirrorn.py (asm.py, after seams): the right half gets exactly the shading of the left half (smoothn only works on the left)
nm=0; miss=0
for n in PD:
    d=PD[n]; ns=d["nsurf"]; F=d["f"]
    if d["part"]!="Body" or len(F)<2*ns: continue
    O=np.r_[0,np.cumsum([len(f) for f in F])]; V=d["v"]; N=d["n"]; K=lambda i,s: (round(s*V[i][0],4)+0.,round(V[i][1],4),round(V[i][2],4))
    L={}
    for k in range(ns): L.setdefault(frozenset(K(i,1) for i in F[k]),k)
    for k in range(ns,2*ns):
        j=L.get(frozenset(K(i,-1) for i in F[k]))
        if j is None: miss+=1; continue
        q={K(i,1):N[O[j]+m] for m,i in enumerate(F[j])}
        for m,i in enumerate(F[k]): a=q[K(i,-1)]; N[O[k]+m]=(-a[0],a[1],a[2]); nm+=1
say("mirrorn corners",nm,"faces without partner",miss)
