# seams.py (exec'd by asm.py after lidfix): brings both sides of every body seam to one even gap
from collections import defaultdict
def evenseams(names,skip=(),GAP=.005,MAX=.0150,END=.0175,rounds=6):
    E={};V={};KEY={};FL={}
    for n in names:
        d=PD[n]; v=np.array(d["v"],float); ns=2*d["nsurf"]; key=[tuple(np.round(p,5)) for p in v]; cnt=defaultdict(int); tri=d["f"][:d.get("_ns",ns)]
        ids={}; w=np.array([ids.setdefault(k,len(ids)) for k in key]); P=np.zeros((len(ids),3)); P[w]=v
        for t in tri:
            for i in range(len(t)):
                a,b=w[t[i]],w[t[(i+1)%len(t)]]
                if a!=b: cnt[(min(a,b),max(a,b))]+=1
        e=np.array([k for k,c in cnt.items() if c==1]); E[n]=e; V[n]=P; KEY[n]=w; ed=set(e.reshape(-1).tolist()); m={}
        for t in d["f"][d.get("_ns",ns):]:   # folded edge: its inner row follows the outer row
            T=[w[i] for i in t]
            for i in T:
                if i in ed: continue
                for j in T:
                    if j in ed:
                        q=abs(np.linalg.norm(P[i]-P[j])-.012)
                        if i not in m or q<m[i][1]: m[i]=(j,q)
        FL[n]=m
    V0={n:p.copy() for n,p in V.items()}; skip={frozenset(s) for s in skip}
    def near(p,m):
        A=V[m][E[m][:,0]]; B=V[m][E[m][:,1]]; D=B-A; t=np.clip(((p-A)*D).sum(1)/((D*D).sum(1)+1e-12),0,1); q=A+D*t[:,None]; g=np.linalg.norm(q-p,axis=1); i=g.argmin(); return q[i],g[i]
    def stat():
        s=[]
        for n in names:
            for i in set(E[n].reshape(-1).tolist()):
                g=min((near(V[n][i],m)[1] for m in names if m!=n and frozenset((n,m)) not in skip),default=1)
                if g<MAX: s.append(g*1000)
        return np.round(np.percentile(s,[5,25,50,75,95]),1)
    say("seams before",stat())
    for r in range(rounds):
        mv={}
        for n in names:
            dd={}
            for i in set(E[n].reshape(-1).tolist()):
                q,g=min((near(V[n][i],m) for m in names if m!=n and frozenset((n,m)) not in skip),key=lambda x:x[1])
                if g>=END or g<1e-6: continue
                k=min(1,(END-g)/(END-MAX)); u=(q-V[n][i])/g; p_=V[n][i]; gp=GAP+(.0035*min(1,max(0,(.315-p_[2])/.020)) if n in("sill",) and False and -.85<p_[1]<.95 else 0)+(.0015 if n in("hood","fender") else 0); dd[i]=u*np.clip((g-gp)*.5*k,-.0008,.0075)
            mv[n]=dd
        for n in names:
            nb=defaultdict(list); [ (nb[a].append(b),nb[b].append(a)) for a,b in E[n] ]
            for i,x in mv[n].items(): V[n][i]=V[n][i]+x
    for n in names:
        for i,(j,_) in FL[n].items(): V[n][i]=V0[n][i]+(V[n][j]-V0[n][j])
        mm=np.linalg.norm(V[n]-V0[n],axis=1); say("  ",n,"moved",int((mm>1e-5).sum()),"max mm",round(mm.max()*1000,1)); PD[n]["v"]=[tuple(p) for p in V[n][KEY[n]]]
    say("seams after",stat())
evenseams([n for n in SEAMP if n in PD])
