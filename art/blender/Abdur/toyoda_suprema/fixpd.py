# fixpd.py (asm.py): repairs on the fitted panels before the shading is faired
for n,d in PD.items():     # a corner without a usable direction takes that of its face
    V=np.array(d["v"],float); N=d["n"]; o=0; c_=0
    for t in d["f"]:
        for m in range(len(t)):
            q=np.array(N[o+m],float)
            if not np.isfinite(q).all() or np.linalg.norm(q)<.5:
                w=np.cross(V[t[1]]-V[t[0]],V[t[2]]-V[t[0]]); w=w/(np.linalg.norm(w)+1e-15); N[o+m]=tuple(w) if np.linalg.norm(w)>.5 else (0.,0.,1.); c_+=1
        o+=len(t)
    if c_: say("repaired directions",n,c_)
def prune(n,k):     # drop loose scraps of a panel
    d=PD[n]; ns=d["nsurf"]; o=0; F,N,c,q=[],[],0,0
    for i,f in enumerate(d["f"]):
        m=np.mean([d["v"][j] for j in f],0); m[0]=abs(m[0])
        if k(m): q+=1
        else: F.append(f); N.extend(d["n"][o:o+len(f)]); c+=i<ns
        o+=len(f)
    j=[i for i,l in enumerate(d["loops"]) if not k(np.abs(np.mean(np.array(l),0)*[1,0,0])+np.mean(np.array(l),0)*[0,1,1])]; d.update(f=F,n=N,nsurf=c,loops=[d["loops"][i] for i in j],ln=[d["ln"][i] for i in j]); say("prune",n,q)
prune("fender",lambda m:m[2]<.20 and m[1]<-1.6)
prune("glass_D",lambda m:m[0]<.63 and m[1]<.0 and m[2]>1.0)
for _n in ("door","door_L","door_T"): prune(_n,lambda m:m[1]>1.2)
