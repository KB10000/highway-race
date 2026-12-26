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
evenseams([n for n in SEAMP if n in PD],skip=(("door","door_L"),("door","door_T"),("door_L","door_T")))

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
weldto("door_L","door",.018); weldto("door_T","door",.018)
def conform(names,tol=.0065):
    """welded edges get each other's points, so no crack can open between two skins"""
    kk=lambda p:tuple(np.round(p,5))
    def bedges(d):
        c=defaultdict(int); k=[kk(p) for p in d["v"]]
        for f in d["f"][:2*d["nsurf"]]:
            for a in range(3): c[frozenset((k[f[a]],k[f[(a+1)%3]]))]+=1
        return {e for e,q in c.items() if q==1 and len(e)==2}
    BE={n:bedges(PD[n]) for n in names}; add=0
    for n in names:
        d=PD[n]; ot=np.array(sorted({p for m in names if m!=n for e in BE[m] for p in e})); own={p for e in BE[n] for p in e}; V=[tuple(p) for p in d["v"]]; K=[kk(p) for p in V]; ns=d["nsurf"]; F=[];N=[];o=0; cnt=[0,0]; ix={}
        def vid(p):
            if p not in ix: ix[p]=len(V); V.append(p)
            return ix[p]
        for i,f in enumerate(d["f"]):
            nn=[np.array(q,float) for q in d["n"][o:o+len(f)]]; o+=len(f); T=[(tuple(f),nn)]
            if i<2*ns:
                for _ in range(3):
                    U=[]
                    for g,m in T:
                        hit=None
                        for a in range(3):
                            i0,i1,i2=g[a],g[(a+1)%3],g[(a+2)%3]
                            if max(i0,i1)>=len(K) or frozenset((K[i0],K[i1])) not in BE[n]: continue
                            p,q=np.array(V[i0]),np.array(V[i1]); e=q-p; L2=e@e
                            if L2<1e-9: continue
                            t=((ot-p)@e)/L2; w=np.linalg.norm(p+e*t[:,None]-ot,axis=1); lim=np.minimum(tol,.35*np.sqrt(L2)*np.minimum(t,1-t)+.0006); j=[z for z in np.argsort(t) if .004<t[z]<.996 and w[z]<lim[z] and tuple(ot[z]) not in (K[i0],K[i1])]
                            if j: hit=(a,j,t); break
                        if hit is None: U.append((g,m)); continue
                        a,j,t=hit; i0,i1,i2=g[a],g[(a+1)%3],g[(a+2)%3]; m0,m1,m2=m[a],m[(a+1)%3],m[(a+2)%3]; I=[i0]+[vid(tuple(ot[z])) for z in j]+[i1]; M=[m0]+[(lambda v:v/np.linalg.norm(v))(m0+(m1-m0)*t[z]) for z in j]+[m1]
                        for z in range(len(I)-1): U.append(((I[z],I[z+1],i2),[M[z],M[z+1],m2]))
                        add+=len(j)
                    if len(U)==len(T): break
                    T=U
                cnt[i>=ns]+=len(T)
            for g,m in T: F.append(g); N+=[tuple(q) for q in m]
        d.update(v=V,f=F,n=N); d["nsurf"]=cnt[0]; assert cnt[0]==cnt[1],(n,cnt)
    global SHP,B2
    B2=[bedges(PD[n]) for n in names]; sh=sum(len(B2[a]&B2[b]) for a in range(len(names)) for b in range(a)); say("conform",names,"points",add,"shared edges",sh)
conform(["door","door_L","door_T"])
SHP=np.array([list(p) for a in range(3) for b in range(a) for e in B2[a]&B2[b] for p in e])
for a,n in enumerate(("door","door_L","door_T")):
    for e in B2[a]:
        if not any(e in B2[b] for b in range(3) if b!=a):
            q=np.array(sorted(e)); c=q.mean(0)
            if c[0]>0 and np.linalg.norm(SHP-c,axis=1).min()<.03: say("loose",n,q.round(4).tolist())
