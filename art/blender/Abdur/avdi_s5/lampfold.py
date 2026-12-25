# lampfold.py (exec'd by asm.py before the panels are added): the fold across the tail lamps, and the lid panel carried up under the lip.
# LD(x,z) = how far the lens is set back (metres, along y). Numbers measured by lampray.py.
_ip=lambda x,X,Y: float(np.interp(x,X,Y))
FT=lambda x: .8505-(abs(x)-.34)*.014                      # top of the fold
ZB=lambda x: _ip(abs(x),[.34,.40,.46,.54,.60,.66,.72],[.822,.803,.795,.782,.782,.780,.777])
def LD(x,z):
    x=abs(x); t=FT(x)
    if z>=t: return 0.
    b=t-.0075; m=b-.0125; zb=ZB(x); e=_ip(x,[.34,.40,.45],[-.0100,-.0070,0.])
    a=_ip(x,[.30,.34,.60,.66],[-.0140,-.0145,-.0145,-.0125])
    if z>b: d=a*.80*(t-z)/(t-b)
    elif z>m: d=a*(.80+.20*(b-z)/(b-m))
    else: d=a+(e-a)*min(1,(m-z)/max(m-zb,1e-3))
    k=(.690+(.847-z)*.9-x)/.014                            # slanted outer end
    return d*max(0.,min(1.,k))
def _split(V,F,N,fn,exact=False):                                     # cut triangles along fn(p)=0
    V=list(V); cut={}; oF=[]; oN=[]; own=[]
    for k,(t,n) in enumerate(zip(F,N)):
        g=[fn(V[i]) for i in t]; assert all(map(math.isfinite,g)),('cut line has no value',[V[i] for i in t]); g=[0. if abs(q)<2e-4 else q for q in g]
        if not(min(g)<0<max(g)): oF.append(tuple(t)); oN.append(list(n)); own.append(k); continue
        A_=[];B_=[]
        for i in range(3):
            j=(i+1)%3
            if g[i]>=0: A_.append((t[i],n[i]))
            if g[i]<=0: B_.append((t[i],n[i]))
            if g[i]*g[j]<0:
                q=(min(t[i],t[j]),max(t[i],t[j])); s=g[i]/(g[i]-g[j])
                if exact and q not in cut:      # curved cut line: find the real crossing on the edge
                    pa,pb=np.array(V[t[i]]),np.array(V[t[j]]); lo,hi=0.,1.
                    for _ in range(18):
                        s=(lo+hi)/2
                        if fn(pa+(pb-pa)*s)*g[i]>0: lo=s
                        else: hi=s
                if exact and q in cut: pa,pb=np.array(V[t[i]]),np.array(V[t[j]]); s=float(np.linalg.norm(np.array(V[cut[q]])-pa)/max(np.linalg.norm(pb-pa),1e-9))
                if q not in cut: cut[q]=len(V); V.append(tuple(np.array(V[t[i]])*(1-s)+np.array(V[t[j]])*s))
                m=np.array(n[i])*(1-s)+np.array(n[j])*s; c=(cut[q],tuple(m/np.linalg.norm(m))); A_.append(c); B_.append(c)
        for P in (A_,B_):
            for i in range(1,len(P)-1): oF.append((P[0][0],P[i][0],P[i+1][0])); oN.append([P[0][1],P[i][1],P[i+1][1]]); own.append(k)
    return V,oF,oN,own
for n in ("tailO","tailI","tailOb","tailIb"):
    d=PD[n]; V=[tuple(p) for p in d["v"]]; F=[tuple(t) for t in d["f"]]; N=[[tuple(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; ns=2*d["nsurf"]; srf=[k<ns for k in range(len(F))]
    L=[lambda p:p[2]-FT(p[0]),lambda p:p[2]-FT(p[0])+.0075,lambda p:p[2]-FT(p[0])+.020]
    if "O" in n: L+=[lambda p:.690+(.847-p[2])*.9-abs(p[0]),lambda p:.676+(.847-p[2])*.9-abs(p[0])]
    if n[-1]!="b": L+=[lambda p,x_=x_:abs(p[0])-x_ for x_ in ((.40,.45,.50,.55) if 'I' in n else (.60,.64,.68))]+[lambda p:p[2]-.5*(ZB(p[0])+FT(p[0])-.020)]
    for f in L: V,F,N,own=_split(V,F,N,f); srf=[srf[k] for k in own]
    nN=[]; h=2e-4
    for t,nn,s_ in zip(F,N,srf):
        c=np.mean([V[i] for i in t],0)
        for i,m in zip(t,nn):
            if not s_ or abs(m[1])<.2: nN.append(m); continue
            p=np.array(V[i]); q=p+(c-p)/max(np.linalg.norm(c-p),1e-6)*.0005
            for o_ in (0.,.0075,.020):      # read the slope on the triangle's own side of each fold line
                l_=FT(p[0])-o_; sd=1 if c[2]>FT(c[0])-o_ else -1
                if (q[2]-l_)*sd<.0004: q[2]=l_+sd*.0004
            gx=(LD(q[0]+h,q[2])-LD(q[0]-h,q[2]))/(2*h); gz=(LD(q[0],q[2]+h)-LD(q[0],q[2]-h))/(2*h)
            w=np.array([-(-m[0]/m[1]+gx),1.,-(-m[2]/m[1]+gz)])*(1 if m[1]>0 else -1); nN.append(tuple(w/np.linalg.norm(w)))
    if n[-1]!="b":                                        # calm the shine inside each facet of the lens
        nN=np.array(nN); P_=np.array([V[i] for t in F for i in t]); zn=[]
        for t,s_ in zip(F,srf):
            c=np.mean([V[i] for i in t],0); q=FT(c[0]); u=.690+(.847-c[2])*.9-abs(c[0]); g=0 if c[2]>q or u<0 else 1 if c[2]>q-.0075 else 2 if c[2]>q-.020 else 3
            zn+=[(g+(4 if g and u<.014 else 0)+(10 if c[0]>0 else 20)) if s_ else -1]*3
        zn=np.array(zn); ou=nN.copy()
        for g in set(zn.tolist())-{-1}:
            I=np.where(zn==g)[0]; G=np.exp(-((P_[I][:,None]-P_[I][None])**2).sum(2)/(2*.032**2)); m=G@nN[I]; ou[I]=m/np.linalg.norm(m,axis=1)[:,None]
        nN=[tuple(q) for q in ou]
    V=[(p[0],p[1]+LD(p[0],p[2])-(.0012 if n[-1]=="b" and p[2]<FT(p[0])+.002 else 0),p[2]) for p in V]
    o=sorted(range(len(F)),key=lambda k:not srf[k]); d["v"]=V; d["f"]=[F[k] for k in o]; d["n"]=[nN[3*k+i] for k in o for i in range(3)]; d["nsurf"]=(sum(srf)+1)//2; say("lampfold",n,len(F),"surface",sum(srf))
# lid panel: its top edge ends out of sight under the lip, one calm line
d=PD["trunkP"]; V=[]
for p in d["v"]:
    x=abs(p[0]); u=0.
    if x<.322 and p[2]>.8325: u=_ip(x,[.287,.300,.316],[.023,.024,.016])
    V.append((p[0],p[1]-.26*u,p[2]+u))
d["v"]=V
PD["tailIb"]["v"]=[(math.copysign(max(abs(p[0]),.336),p[0]),p[1],p[2]) for p in PD["tailIb"]["v"]]     # backing ends behind the tip of the lens
PD["tailOb"]["v"]=[(p[0],p[1]-.018*max(0.,min(1.,(.608-abs(p[0]))/.022)),p[2]) for p in PD["tailOb"]["v"]]   # and dives away in the gap between the lamps
