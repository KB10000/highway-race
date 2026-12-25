# band.py (exec'd by asm.py after seams.py): the boot band under the lip becomes one clean even surface; its lower fold is dropped (the ledge covers it)
def smoothband(d,zt,y0,rows=4):
    ns=d["nsurf"]; V=np.array(d["v"],float); sf=sorted({i for f in d["f"][:2*ns] for i in f}); B=[]
    for i in sf:
        x,y,z=V[i]; t=z-zt(abs(x))
        if y>y0(abs(x)) and -.135<t<.004: B.append(i)
    B=np.array(B); sc=Scan(W,"deck",json.load(open(W+"/labels.json"))); mk=ero(sc.mask(TK)&TUP(sc)&~TBAD(sc),2)&(np.arange(len(sc.v))[:,None]<459-280); jj,ii=np.where(mk); p_=np.array(sc.pos(sc.u[ii],sc.v[jj],sc.r[jj,ii])); X=p_[:,0]; T=(p_[:,2]-np.array([zt(x) for x in X]))/.1; Y=p_[:,1]
    ba=lambda x,t:np.stack([x**p*t**q for p in (0,2,4,6) for q in range(rows+1)],-1); w=np.ones(len(X)); A=ba(X/.6,T)
    for _ in range(15): c=np.linalg.lstsq(A*w[:,None],Y*w,rcond=None)[0]; e=Y-A@c; w=1/(1+(e/.0008)**2)
    f=lambda x,z:float((ba(np.array(abs(x)/.6),np.array((z-zt(abs(x)))/.1))@c)); say("band pts",len(B),"scan",len(X),"dev mm med/95/max",np.round(np.percentile(np.abs(e)*1000,[50,95,100]),2)); on=set(B.tolist()); h=1e-3; N={}
    for i in B: x,y,z=V[i]; V[i,1]=f(x,z); n=np.array([-(f(x+h,z)-f(x-h,z))/(2*h),1,-(f(x,z+h)-f(x,z-h))/(2*h)]); N[int(i)]=tuple(n/np.linalg.norm(n))
    F=[];M=[];o=0
    for i,t in enumerate(d["f"]):
        nn=list(d["n"][o:o+len(t)]); o+=len(t); c_=V[list(t)].mean(0)
        if i>=2*ns and c_[1]>2.2 and c_[2]<.905 and abs(c_[0])<.36: continue
        if i<2*ns and sum(k in on for k in t)>=len(t)-1: nn=[N.get(k,q) for k,q in zip(t,nn)]
        F.append(t); M+=nn
    d["v"]=[tuple(p) for p in V]; d["f"]=F; d["n"]=M; return f
_bz=lambda x:float(np.interp(x,[0,.1,.225,.375,.55,.606],[1.0280,1.0270,1.0222,1.0110,.9895,.980]))
BAND=smoothband(dict(PD["trunk"]),_bz,lambda x:float(np.interp(x,[0,.1,.225,.375,.55,.62],[2.300,2.298,2.291,2.268,2.216,2.18])))
from collections import defaultdict as _dd
def edgepts(d):
    ns=2*d["nsurf"]; c=_dd(int); k=[tuple(np.round(p,5)) for p in d["v"]]
    for f in d["f"][:ns]:
        for a in range(len(f)): c[frozenset((k[f[a]],k[f[(a+1)%len(f)]]))]+=1
    return sorted({p for e,q in c.items() if q==1 for p in e})
if "dbgband" in A: print("EDGE",[tuple(round(q,4) for q in p) for p in edgepts(PD["trunk"]) if p[0]>=0 and p[1]>2.17 and p[2]<1.0])
def bandgrid(d,f,NX=26,NZ=9):
    """replace the band by a regular grid that follows the lamp, the shut line and the lip"""
    ns=d["nsurf"]; V=np.array(d["v"],float); half=len(d["f"]); F=[];M=[];o=0; k_=0; keep=0
    y0=lambda x:float(np.interp(x,[0,.1,.225,.375,.55,.62],[2.300,2.298,2.291,2.268,2.216,2.18]))
    for i,t in enumerate(d["f"]):
        nn=list(d["n"][o:o+len(t)]); o+=len(t); c=V[list(t)].mean(0); x=abs(c[0])
        if c[1]>y0(x)-.004 and c[2]<_bz(x)+.001 or (i>=2*ns and c[2]<_bz(x)-.006 and c[1]>2.15): k_+=1; continue
        F.append(t); M+=nn
    zb=lambda x:float(np.interp(x,[0,.10,.20,.28,.305,.3565,.4237,.4909,.5512,.5898],[.8868,.8862,.8841,.8822,.8837,.8901,.8953,.8979,.8996,.9026])); xe=lambda z:float(np.interp(z,[.9026,.9558,.9655,.9798],[.5898,.6006,.6036,.6088])); h=1e-3; v=[tuple(p) for p in V]; G={}
    def add(p,n): v.append(tuple(p)); return len(v)-1,tuple(np.array(n)/np.linalg.norm(n))
    for sg in (1,-1):
        R=[]
        for a in range(NX+1):
            u=(a/NX); C=[]
            for b in range(NZ+1):
                s=b/NZ; x=u*.6
                for _ in range(4): z=zb(x)+(_bz(x)+.0005-zb(x))*s; x=u*xe(z)
                n=np.array([-(f(x+h,z)-f(x-h,z))/(2*h),1,-(f(x,z+h)-f(x,z-h))/(2*h)]); n/=np.linalg.norm(n); y=f(x,z)
                if b==0: q=np.array([x,y,z])-n*.010+np.array([0,0,-.001 if x>.3 else 0]); C.append(add((sg*q[0],q[1],q[2]),(sg*n[0]*.3,n[1]*.3,-1)))
                C.append(add((sg*x,y,z),(sg*n[0],n[1],n[2])))
            R.append(C)
        e=[add(np.array(v[i])-np.array([sg*.003,.012,0]),(sg,0.2,0)) for i,_ in R[-1]]; R.append(e)
        for a in range(NX+1):
            for b in range(NZ+1):
                if b==0 and a<NX and a/NX*.6<.27: continue
                q=[R[a][b],R[a+1][b],R[a+1][b+1],R[a][b+1]]
                if sg>0: q=q[::-1]   # outward = +y
                for t in ((0,1,2),(0,2,3)):
                    T=[q[k] for k in t]; F.append(tuple(k[0] for k in T)); nn=[k[1] for k in T]
                    if a==NX: nn=[(sg*.98,.2,0)]*3
                    M+=nn
    d["v"]=v; d["f"]=F; d["n"]=M; say("band grid: removed",k_,"tris now",len(F)); d["_grid"]=True
bandgrid(PD["trunk"],BAND)
