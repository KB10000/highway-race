# shoulder.py : finer rows and even shading in the strip under the shoulder crease (doors, quarter). Runs inside asm.py after band.py/chin.py
def shoulder(names,D0=66,L=.026,rounds=2):
    sc=Scan(W,"over",json.load(open(W+"/labels.json"))); z=np.load(W+"/field_side.npz"); F=z["F"].astype(float); F2=z["F2"].astype(float); h=sc.h; nv,nu=F.shape
    C=np.array([(593,313.5),(693,312),(793,310.7),(893,309),(993,306.7),(1027,306),(1150,302.7),(1283,298),(1417,293.3),(1500,289.3),(1600,284),(1732,280.5)],float); creases(sc)
    CC=[np.array(c,float)[:,[1,0]] for c in sc.CL]; CC=[c[np.argsort(c[:,0])] for c in CC if np.ptp(c[:,0])>600]
    C=min(CC,key=lambda c:abs(np.interp(1000,c[:,0],c[:,1])-306.5)+abs(np.interp(1600,c[:,0],c[:,1])-284)); C=C[np.argsort(C[:,0])]; cu=np.interp(np.arange(nv),C[:,0],C[:,1]); p0,p1=int(C[0,0]),int(C[-1,0]); say("crease px",p0,p1)
    dd=np.arange(0,D0+8); PX=np.arange(p0,p1+1); G=np.full((len(PX),len(dd)),np.nan)   # radius in crease coordinates
    for a,p in enumerate(PX):
        c=cu[p]+1.6+dd; i=np.floor(c).astype(int); f=c-i; ok=i+1<nu; G[a,ok]=F2[p,i[ok]]*(1-f[ok])+F2[p,np.minimum(i+1,nu-1)[ok]]*f[ok]
    m=np.isfinite(G); base=np.nanmean(G,1,keepdims=True); k=np.exp(-.5*(np.arange(-45,46)/18)**2); S=np.zeros_like(G)   # local linear smoothing along the crease keeps the slope
    t=np.arange(-45,46)
    for a in range(len(PX)):
        j=np.arange(max(0,a-45),min(len(PX),a+46)); q=j-a; w=k[q+45][:,None]*m[j]; g=np.nan_to_num(G[j]); s0=w.sum(0)+1e-9; s1=(w*q[:,None]).sum(0); s2=(w*q[:,None]**2).sum(0); y0=(w*g).sum(0); y1=(w*g*q[:,None]).sum(0); den=s0*s2-s1*s1+1e-9; S[a]=(y0*s2-y1*s1)/den
    kd=np.exp(-.5*(np.arange(-9,10)/3.2)**2); kd/=kd.sum(); Pd=np.pad(S,((0,0),(9,9)),mode="reflect",reflect_type="odd"); S=np.stack([np.convolve(r,kd,"valid") for r in Pd])
    U=(cu[PX][:,None]+1.6+dd)*h+sc.u[0]; Vv=np.repeat((PX*h+sc.v[0])[:,None],len(dd),1); X=sc.pos(U,Vv,S); T1=np.gradient(X,axis=0); T2=np.gradient(X,axis=1); N=np.cross(T1,T2); N/=np.linalg.norm(N,axis=2)[...,None]; N*=np.sign(N[...,0].mean())
    uu=np.arange(nu)*h+sc.u[0]
    def inv(p):
        o,d=sc.fn(_a(uu),_a(np.full(nu,p[1]))); o=np.broadcast_to(o,(nu,3)); w=np.array([abs(p[0]),p[1],p[2]])-o; t=np.maximum((w*d).sum(1),0); e=np.linalg.norm(w-d*t[:,None],axis=1); i=int(e.argmin()); 
        if 0<i<nu-1: a,b,c=e[i-1],e[i+1],e[i]; 
        s_=0. if i in(0,nu-1) else (a-b)/(a+b+1e-12)*.5 if c<min(a,b) else 0.
        return i+s_,(p[1]-sc.v[0])/h,t[i]
    for n in names:
        d=PD[n]; V=[tuple(map(float,p)) for p in d["v"]]; ns=d["nsurf"]; T=[];o=0
        for f in d["f"]: T.append((tuple(f),[tuple(map(float,q)) for q in d["n"][o:o+len(f)]])); o+=len(f)
        B=[T[:ns],T[ns:2*ns],T[2*ns:]]; co={}
        def loc(i):
            if i not in co: u,v,r=inv(V[i]); co[i]=(u-np.interp(v,np.arange(nv),cu)-1.6,v,u)
            return co[i]
        for _ in range(rounds):
            mid={}
            def md(i,j):
                a,b=V[i],V[j]
                if math.dist(a,b)<L: return None
                di,dj=loc(i),loc(j)
                if not(-4<di[0]<D0 and -4<dj[0]<D0 and p0-3<di[1]<p1+3 and p0-3<dj[1]<p1+3): return None
                if abs(di[0]-dj[0])<(8 if min(di[0],dj[0])<34 else 15): return None
                key=frozenset((tuple(round(q,5) for q in a),tuple(round(q,5) for q in b)))
                if key not in mid: mid[key]=len(V); V.append(tuple((p+q)/2 for p,q in zip(a,b)))
                return mid[key]
            for bi,bl in enumerate(B):
                out=[]
                for f,nn in bl:
                    e=[md(f[a],f[(a+1)%3]) for a in range(3)]; mn=[tuple((p+q)/2 for p,q in zip(nn[a],nn[(a+1)%3])) for a in range(3)]; c=[a for a in range(3) if e[a] is not None]
                    if not c: out.append((f,nn)); continue
                    if len(c)==3: out+=[((f[0],e[0],e[2]),[nn[0],mn[0],mn[2]]),((e[0],f[1],e[1]),[mn[0],nn[1],mn[1]]),((e[2],e[1],f[2]),[mn[2],mn[1],nn[2]]),((e[0],e[1],e[2]),[mn[0],mn[1],mn[2]])]; continue
                    if len(c)==1: a=c[0]; b,g=(a+1)%3,(a+2)%3; out+=[((f[a],e[a],f[g]),[nn[a],mn[a],nn[g]]),((e[a],f[b],f[g]),[mn[a],nn[b],nn[g]])]; continue
                    a=next(a for a in range(3) if a in c and (a+1)%3 in c); b,g=(a+1)%3,(a+2)%3   # edges a-b and b-g are split
                    out+=[((e[a],f[b],e[b]),[mn[a],nn[b],mn[b]]),((f[a],e[a],e[b]),[nn[a],mn[a],mn[b]]),((f[a],e[b],f[g]),[nn[a],mn[b],nn[g]])]
                B[bi]=out
        cnt=0; M=[]; Fo=[]; dev=[]
        for bi,bl in enumerate(B):
            for f,nn in bl:
                if bi<2:
                    c=[loc(i) for i in f]; mid_=sum(q[0] for q in c)/3; vm=sum(q[1] for q in c)/3
                    if -1.5<mid_<D0 and p0<vm<p1:
                        q=[]
                        for i,w,g in zip(f,c,nn):
                            a=min(max(w[1]-p0,0),len(PX)-1.001); b=min(max(w[0],0),D0); ai,bi_=int(a),int(b); fa,fb=a-ai,b-bi_; s=(N[ai,bi_]*(1-fa)+N[ai+1,bi_]*fa)*(1-fb)+(N[ai,bi_+1]*(1-fa)+N[ai+1,bi_+1]*fa)*fb
                            s=s/np.linalg.norm(s)*[1 if V[i][0]>=0 else -1,1,1]; k=min(1,max(0,(D0-b)/22)); k=k*k*(3-2*k)*min(1,max(0,min(w[1]-p0,p1-w[1])/20+.0)); g=np.array(g); dev.append(math.degrees(math.acos(min(1,max(-1,s@g/np.linalg.norm(g)))))); s=s*k+g*(1-k); q.append(tuple(s/np.linalg.norm(s)))
                        nn=q; cnt+=1
                Fo.append(f); M+=nn
        d["v"]=V; d["f"]=Fo; d["n"]=M; d["nsurf"]=len(B[0]); say("shoulder",n,"tris",len(T),"->",len(Fo),"shaded",cnt,"turn deg med/95",np.percentile(dev or [0],(50,95)).round(1))
shoulder(("doorF","doorR","frame"))
