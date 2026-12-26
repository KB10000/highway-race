# seamback.py : dark ribbon 9 mm behind every shut line (only where another panel lies on the other side), so no daylight shows through
_nr=0; DP=.0172
for n in [k for k in PD if k not in("lampFb","tailOb","tailIb","doorR","dloR","trunk","trunkM","trunkP","tailI","lampF","tailO","reflR") and not k.startswith("glass")]:
    d=PD[n]; tag("p_frame" if n in("doorF","dloF") else "p_"+n); WD=.031 if n=="pockR" else .022 if n in("surW","surB","dloF","dloR","dloQ","bandR","bezR","pockR","trunkP") else .0130
    for l,ln in zip(d["loops"],d["ln"]):
        P=np.array(l,float); N=np.array(ln,float); N/=np.linalg.norm(N,axis=1)[:,None]+1e-12; m=len(P)
        q=np.roll(P,-1,0); keep=np.linalg.norm(q-P,axis=1)>1e-6; T=(q-np.roll(P,1,0)); T/=np.linalg.norm(T,axis=1)[:,None]+1e-12; O=np.cross(T,N); O/=np.linalg.norm(O,axis=1)[:,None]+1e-12
        # which side is outside: the panel itself lies on the other one
        V=np.array(d["v"]); s=0
        for i in range(0,m,max(1,m//24)): a=np.linalg.norm(V-(P[i]+O[i]*.012),axis=1).min(); b=np.linalg.norm(V-(P[i]-O[i]*.012),axis=1).min(); s+=np.sign(a-b)
        O=O*(1 if s>=0 else -1); ok=[]
        for p,o,nn in zip(P,O,N):
            lf=.055 if n=="pockR" else .02; ok.append(any(SKIN.ray_cast(Vector(p+o*w_+nn*lf),Vector(-nn),lf+.016)[0] is not None for w_ in (.0065,.012,WD-.002)))
        ok=np.array(ok); v=[];f=[];nv=[]
        for i in range(m):
            j=(i+1)%m
            if not(ok[i] and ok[j]) or (P[i][0]<1e-5 and P[j][0]<1e-5): continue
            r=[P[i]+O[i]*WD-N[i]*DP,P[j]+O[j]*WD-N[j]*DP,P[j]-O[j]*.0045-N[j]*DP,P[i]-O[i]*.0045-N[i]*DP]
            for q_,k_ in zip(range(4),(i,j,j,i)):
                h=SKIN.ray_cast(Vector(r[q_]+N[k_]*(DP+.004)),Vector(-N[k_]),.05)
                if h[0] is not None and h[3]>DP+.0015: r[q_]=np.array(h[0])-N[k_]*.0045     # something lies further back here: go behind it
                r[q_][0]=max(r[q_][0],0)
            w=np.cross(r[1]-r[0],r[2]-r[0]); r=r if w@N[i]>0 else r[::-1]; b=len(v); v+=[tuple(x) for x in r]; f.append((b,b+1,b+2,b+3)); nv+=[tuple(N[i])]*4
        if f: ms["Shadow"].add(v,nv,f,True); _nr+=len(f)
tag(); say("seam backing",_nr)
