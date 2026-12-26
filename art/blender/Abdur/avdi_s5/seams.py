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
                k=min(1,(END-g)/(END-MAX)); u=(q-V[n][i])/g; p_=V[n][i]; gp=GAP+(.0035*min(1,max(0,(.315-p_[2])/.020)) if n in("doorF","doorR","frame") and -.85<p_[1]<.95 else 0); dd[i]=u*np.clip((g-gp)*.5*k,-.0008,.0075)
            mv[n]=dd
        for n in names:
            nb=defaultdict(list); [ (nb[a].append(b),nb[b].append(a)) for a,b in E[n] ]
            for i,x in mv[n].items(): V[n][i]=V[n][i]+x
    for n in names:
        for i,(j,_) in FL[n].items(): V[n][i]=V0[n][i]+(V[n][j]-V0[n][j])
        mm=np.linalg.norm(V[n]-V0[n],axis=1); say("  ",n,"moved",int((mm>1e-5).sum()),"max mm",round(mm.max()*1000,1)); PD[n]["v"]=[tuple(p) for p in V[n][KEY[n]]]
    say("seams after",stat())
evenseams([n for n in("hood","fender","doorF","doorR","frame","roof","hatchS","trunk","trunkP","bumperF","bumperR","cornR") if n in PD],skip=(("frame","cornR"),))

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
if "cornR" in PD: CRN=weldto("cornR","frame",.012,lambda p:p[1]>2.0 and p[2]>.88)

def corner(n,m):
    """the small corner above the lamp: ruled from the frame's own edge points down to the lamp's top edge"""
    from collections import defaultdict as dd
    d=PD[m]; ns=2*d["nsurf"]; c=dd(int); k=[tuple(np.round(p,5)) for p in d["v"]]
    for f in d["f"][:ns]:
        for a in range(len(f)): c[frozenset((k[f[a]],k[f[(a+1)%len(f)]]))]+=1
    E=np.array(sorted({p for e,q in c.items() if q==1 for p in e})); cr=CRN[CRN[:,0]>0]; cr=cr[np.argsort(cr[:,0])]; ln=np.array([cr[i]+(cr[i+1]-cr[i])*q for i in range(len(cr)-1) for q in np.linspace(0,1,12)]+[cr[0]-(cr[1]-cr[0])/np.linalg.norm(cr[1]-cr[0])*q for q in np.linspace(0,.045,16)]); P=[p for p in E if p[0]>.4 and np.linalg.norm(ln-p,axis=1).min()<.009 and p[1]>2.0 and p[2]>.89]
    if "dbgc" in A: print("CR",cr.round(3).tolist(),"\nP",np.array(sorted(P,key=lambda p:p[0])).round(3).tolist(),"\nE",[p.round(3).tolist() for p in E if p[0]>.5 and p[1]>2.0 and p[2]>.86])
    P=np.array(sorted(P,key=lambda p:p[0])); sc=Scan(W,"rear",json.load(open(W+"/labels.json"))); bd=sc.mask(BD); Q=[]
    t_=(P[:,0]-P[0,0])/(P[-1,0]-P[0,0]); xs=205+(291-205)*t_; ys=np.interp(xs,[204,250,275,291],[111.2,111.2,113.4,116.6]); us=[];rs=[]
    for x in np.arange(207,286,3):
        y=np.interp(x,[204,250,275,291],[111.2,111.2,113.4,116.6]); j=459-0; J=[415-int(y)+q for q in range(2,9)]; q=[sc.r[a,int(x)] for a in J if bd[a,int(x)]]
        if q: us.append(x); rs.append(np.median(q))
    co=np.polyfit(us,rs,3); Q=[np.array(sc.pos(x*.0025,.14+(415-y)*.0025,np.polyval(co,x))) for x,y in zip(xs,ys)]
    v=[];nn=[];F=[];M=[]; rows=[]
    for i,(p,q) in enumerate(zip(P,Q)):
        a=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; g=np.cross(q-p,a); g=g if g[1]>0 else -g; g/=np.linalg.norm(g); rows.append([(p,g),(p*.5+q*.5+g*.0006,g),(q,g),(q-g*.010+np.array([0,0,-.001]),np.array([0,0,-1.]))])
    n0=rows[0][0][1]; e=[(p-n0*.012+np.array([.002,0,0]),np.array([-1.,0,0])) for p,_ in rows[0][:3]]
    for sg in (1,-1):
        b=len(v); L=len(rows[0])
        for r_ in rows:
            for p,g in r_: v.append((sg*p[0],p[1],p[2])); nn.append((sg*g[0],g[1],g[2]))
        for i in range(len(rows)-1):
            for j_ in range(L-1):
                q=[b+i*L+j_,b+(i+1)*L+j_,b+(i+1)*L+j_+1,b+i*L+j_+1]; T=[(0,1,2),(0,2,3)]
                for t in T:
                    f=[q[k_] for k_ in t]; w=np.cross(np.array(v[f[1]])-v[f[0]],np.array(v[f[2]])-v[f[0]]); f=f if w@np.array(nn[f[0]])>0 or j_==2 and w[2]<0 else f[::-1]
                    if np.linalg.norm(w)<1e-10: continue
                    F.append(tuple(f)); M+=[nn[k_] for k_ in f] if j_<2 else [(0,0,-1.)]*3
    PD[n]["v"]=v; PD[n]["f"]=F; PD[n]["n"]=M; PD[n]["nsurf"]=len(F)//2; say("corner points",len(P))
corner("cornR","frame")
