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
                k=min(1,(END-g)/(END-MAX)); u=(q-V[n][i])/g; p_=V[n][i]; gp=GAP+(.0035*min(1,max(0,(.315-p_[2])/.020)) if n in("doorF","doorR","frame") and -.85<p_[1]<.95 else 0)+(.0015 if n in("hood","fender") else 0); dd[i]=u*np.clip((g-gp)*.5*k,-.0008,.0075)
            mv[n]=dd
        for n in names:
            nb=defaultdict(list); [ (nb[a].append(b),nb[b].append(a)) for a,b in E[n] ]
            for i,x in mv[n].items(): V[n][i]=V[n][i]+x
    for n in names:
        for i,(j,_) in FL[n].items(): V[n][i]=V0[n][i]+(V[n][j]-V0[n][j])
        mm=np.linalg.norm(V[n]-V0[n],axis=1); say("  ",n,"moved",int((mm>1e-5).sum()),"max mm",round(mm.max()*1000,1)); PD[n]["v"]=[tuple(p) for p in V[n][KEY[n]]]
    say("seams after",stat())
evenseams([n for n in("hood","fender","doorF","doorR","frame","roof","hatchS","trunk","trunkM","trunkP","bumperF","bumperR") if n in PD],skip=(("doorF","roof"),("doorR","roof")))

def weldto(n,m,R=.010,test=lambda p:True):
    """bring the edge of panel n onto the edge of panel m and drop both folded returns there: one surface with a crease"""
    def edge(d):
        ns=d.get("_ns",2*d["nsurf"]); c=defaultdict(int); k=[tuple(np.round(p,5)) for p in d["v"]]
        for f in d["f"][:ns]:
            for a in range(len(f)): c[frozenset((k[f[a]],k[f[(a+1)%len(f)]]))]+=1
        return [tuple(e) for e,q in c.items() if q==1 and len(e)==2]
    A,B=PD[n],PD[m]; eb=np.array(edge(B)); ea={p for e in edge(A) for p in e}; P,Q=eb[:,0],eb[:,1]; D_=Q-P; mv={}
    for p in ea:
        q=np.array(p); t=np.clip(((q-P)*D_).sum(1)/((D_*D_).sum(1)+1e-12),0,1); c=P+D_*t[:,None]; g=np.linalg.norm(c-q,axis=1); i=g.argmin()
        if g[i]<R and test(c[i]): mv[p]=tuple(c[i])
    A["v"]=[mv.get(tuple(np.round(p,5)),tuple(p)) for p in A["v"]]; on=np.array(list(mv.values()))
    for d in (A,B):
        F=[];N=[];o=0;ns=2*d["nsurf"];cut_=0
        for i,f in enumerate(d["f"]):
            nn=d["n"][o:o+len(f)]; o+=len(f); c=np.mean([d["v"][k] for k in f],0)
            if i>=ns and np.linalg.norm(on-c,axis=1).min()<.014: cut_+=1; continue
            F.append(f); N+=list(nn)
        d["f"]=F; d["n"]=N; say("weld",n,m,"points",len(mv),"returns cut",cut_)
    return on
