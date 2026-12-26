# tidy.py (exec'd by asm.py): small spots seen only in extreme close-up (2026-12-25).
def fold(n,c,R_):     # little shelf faces take the shading of the sheet beside them
    d=PD[n]; V=np.array(d["v"],float); N=[np.array(q,float) for q in d["n"]]; o=0; good=[];bad=[]
    for t in d["f"]:
        P=V[list(t)]; m=P.mean(0); g=np.cross(P[1]-P[0],P[2]-P[0]); g=g/(np.linalg.norm(g)+1e-15)
        if np.linalg.norm(m*[np.sign(m[0]),1,1]-np.array(c))<R_+.02:
            for k,j in enumerate(t): (bad if abs(g[2])>.55 else good).append((o+k,V[j])) if abs(g[2])>.55 or g[0]*m[0]>0 else None
        o+=len(t)
    G=np.array([p for _,p in good]); GN=np.array([N[i] for i,_ in good]); k=0
    for i,p in bad:
        if np.linalg.norm(p*[np.sign(p[0]),1,1]-np.array(c))>R_: continue
        w=np.exp(-((G-p)**2).sum(1)/.010**2); m=(w[:,None]*GN).sum(0); l=np.linalg.norm(m)
        if l>1e-6: N[i]=m/l; k+=1
    d["n"]=[tuple(q) for q in N]; say("fold shaded",n,k)
def loners():     # one corner of a triangle shaded in another direction than all its neighbours at the same point: takes theirs
    for n in PD:
        d=PD[n]
        if d.get("part")!="Body": continue
        N=[np.array(q,float) for q in d["n"]]; at={}; G=[]; o=0; k=0; W=[]
        for t in d["f"]:
            P=[np.array(d["v"][j]) for j in t]; g=np.cross(P[1]-P[0],P[2]-P[0]); g=g/(np.linalg.norm(g)+1e-15)
            for j,p in zip(t,P): at.setdefault(tuple(np.round(p,4)),[]).append(o); G.append(g); o+=1
        for p,I in at.items():
            for i in I:
                if N[i]@G[i]>.88: continue
                J=[j for j in I if j!=i and G[j]@G[i]>.80]
                if len(J)<2: continue
                m=sum(N[j] for j in J); l=np.linalg.norm(m)/len(J)
                if l<.985: continue
                m=m/np.linalg.norm(m)
                if m@N[i]<.90 and m@G[i]>N[i]@G[i]+.12: W.append((i,m)); k+=1
        for i,m in W: N[i]=m
        if k: d["n"]=[tuple(q) for q in N]; say("lone corners",n,k,[tuple(round(float(c),3) for c in d["v"][[j for t in d["f"] for j in t][i]]) for i,_ in W[:6]])
def tidy_panels():     # before the panels are added
    # 1 headlamp: a corner of the black backing stood through the glass, a nub under the top line
    d=PD["lampF"]; C=BVHTree.FromPolygons([Vector(p) for p in d["v"]],d["f"][:2*d["nsurf"]]); b=PD["lampFb"]; V=[np.array(p,float) for p in b["v"]]; k=0
    for i,p in enumerate(V):
        if .660<abs(p[0])<.715 and p[2]>.735: V[i]=p+np.array([0,.007,-.0045]); k+=1
    b["v"]=[tuple(p) for p in V]; say("lamp backing corner in",k)
    # 2 tail lamp tip: the paint under it reaches the edge of the lens
    d=PD["tailI"]; E={}
    for t in d["f"][:2*d["nsurf"]]:
        for a,c in zip(t,t[1:]+t[:1]): q=frozenset((tuple(np.round(d["v"][a],5)),tuple(np.round(d["v"][c],5)))); E[q]=E.get(q,0)+1
    S=np.array([[(abs(p[0]),p[2]) for p in tuple(q)] for q,c in E.items() if c==1 and len(q)==2]); cen=np.array([.42,.845]); n=PD["trunkP"]; ns=2*n["nsurf"]; cnt={}; key=lambda p:tuple(np.round(p,5))
    for t in n["f"][:ns]:
        for a,c in zip(t,t[1:]+t[:1]): q=frozenset((key(n["v"][a]),key(n["v"][c]))); cnt[q]=cnt.get(q,0)+1
    edge={p for q,c in cnt.items() if c==1 for p in q}; k=0; far=0; top={i for t in n["f"][:ns] for i in t}; W=list(n["v"])
    for i,p in enumerate(W):
        if i not in top or key(p) not in edge or not(.33<abs(p[0])<.42 and .785<p[2]<.84): continue
        q=np.array([abs(p[0]),p[2]]); a,b_=S[:,0],S[:,1]; u=b_-a; t=np.clip(((q-a)*u).sum(1)/((u*u).sum(1)+1e-12),0,1); c=a+u*t[:,None]; g=np.linalg.norm(c-q,axis=1); j=g.argmin()
        if g[j]>.006 or (q-c[j])@(cen-c[j])>0: continue
        z=c[j]+(cen-c[j])/np.linalg.norm(cen-c[j])*.0008; W[i]=(math.copysign(z[0],p[0]),p[1],z[1]); k+=1; far=max(far,g[j])
    n["v"]=W; say("paint to the lamp tip",k,"max mm %.1f"%(far*1000))
    # 3 front end of the sill: the painted lower edge runs level into the wheel arch, it hung down in a flap
    n=PD["frame"]; key=lambda p:tuple(np.round(p,5)); W=[np.array(p,float) for p in n["v"]]; k=0; far=0; low={}
    for p in W:
        if abs(p[0])>.80 and -1.04<p[1]<-.86 and p[2]<.24: j=int((p[1]+1.04)/.012); low[j]=min(low.get(j,9),p[2])
    J=sorted(low); ylow=lambda y:float(np.interp((y+1.04)/.012-.5,J,[low[j] for j in J])); z1=ylow(-.866)
    for i,p in enumerate(W):
        if abs(p[0])>.80 and -1.04<p[1]<-.866 and p[2]<.236:
            zr=float(np.interp(p[1],[-1.02,-.866],[.1735,z1])); b_=ylow(p[1]); w=min(1,max(0,(.236-p[2])/(.236-b_))); z=p[2]+(zr-b_)*w
            if z<zr+.0045: z=zr
            q=z-p[2]
            if abs(q)>1e-5: W[i]=p+np.array([math.copysign(q*.38,p[0]),0,q]); k+=1; far=max(far,abs(q))
    n["v"]=[tuple(p) for p in W]; say("sill end level",k,"max mm %.1f"%(far*1000))
    # 4 bumper: the shading runs smoothly over two tiny folds beside the fog lamp
    weldshade("bumperF",(.815,-1.967,.507),.060,.55,.018,.2)
    n=PD["bumperF"]; q=[i for i,p in enumerate(n["v"]) if abs(abs(p[0])-.8203)<.0004 and abs(p[1]+1.9646)<.0004 and abs(p[2]-.5075)<.0004]; k=0; W=list(n["v"])
    for i,p in enumerate(W):
        if q and abs(abs(p[0])-.8173)<.0004 and abs(p[1]+1.9695)<.0004 and abs(p[2]-.5075)<.0004: t=min(q,key=lambda j:abs(W[j][0]-p[0])); W[i]=W[t]; k+=1
    n["v"]=W; say("bumper fold closed",k)
    fold("bumperF",(.815,-1.967,.507),.055); weldshade("bumperF",(.858,-1.890,.236),.075,.88,.016,.4)
    # 5 middle of the chin: one even shade
    n=PD["bumperF"]; I=[j for t in n["f"] for j in t]; N=list(n["n"]); k=0
    for i,j in enumerate(I):
        p=n["v"][j]
        if abs(p[0])<.002 and abs(p[1]+2.2859)<.002 and abs(p[2]-.2135)<.002 and N[i][1]<-.95: N[i]=(0,-.44,-.898); k+=1
    n["n"]=N; loners(); say("chin corner",k)
    for x_ in (0,.05): weldshade("bumperF",(x_,-2.287,.216),.075,.80,.020,-2)
def tidy_seam():       # after bed.py: one painted sliver inside the seam between boot lid and corner
    m=ms["Body"]; tk=TAGS.index("p_trunk"); F=[];NN=[];TG=[];o=0; V2=[];F2=[];N2=[]
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f); P=np.array([m.v[i] for i in f])
        if tg==tk and .580<np.abs(P[:,0]).min() and np.abs(P[:,0]).max()<.615 and P[:,1].min()>2.17 and .90<P[:,2].min():
            g=np.cross(P[1]-P[0],P[2]-P[0]); g/=np.linalg.norm(g)+1e-15
            if abs(g[0])>.6 and g[1]<.15: b=len(V2); V2+=[tuple(p) for p in P]; F2.append(tuple(range(b,b+len(f)))); N2+=list(nn); continue
        F.append(f); NN+=list(nn); TG.append(tg)
    m.f[:]=F; m.n[:]=NN; m.t[:]=TG; tag("p_trunk"); ms["Trim"].add(V2,N2,F2,False); tag(); say("seam slivers dark",len(F2))
def seam_back():      # dark strip behind the seam between rear wing and bumper: one looked through it to the far side of the car
    P=[]
    for s in (1,-1):
        R=[]
        for y in np.linspace(1.752,2.075,14):
            z=float(np.interp(y,[1.742,1.79,1.85,1.95,2.05,2.08],[.574,.5775,.586,.601,.6175,.6235])); x=outx(y,z-.03)
            if x: R.append([(s*(x-.0385),y,z-.021),(s*(x-.0385),y,z+.021)])
        P.append(len(R)); strip_("Trim",R,60,(0,y*0+1.9,z))
    say("seam back",P)
    m=ms["Body"]; F=[];NN=[];TG=[];o=0; V2=[];F2=[];N2=[]      # the ledge of the bumper inside this seam is dark too, in low sun it shone as a line
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f); Q=np.array([m.v[i] for i in f])
        if TAGS[tg]=="p_bumperR" and np.abs(Q[:,0]).min()>.60 and Q[:,1].min()>1.70 and Q[:,1].max()<2.16 and .555<Q[:,2].min() and Q[:,2].max()<.70:
            g=np.cross(Q[1]-Q[0],Q[2]-Q[0]); g/=np.linalg.norm(g)+1e-15
            if g[2]>.45: b=len(V2); V2+=[tuple(p) for p in Q]; F2.append(tuple(range(b,b+len(f)))); N2+=list(nn); continue
        F.append(f); NN+=list(nn); TG.append(tg)
    m.f[:]=F; m.n[:]=NN; m.t[:]=TG; ms["Trim"].add(V2,N2,F2,False); say("seam ledge dark",len(F2))
def keep_size():      # the game sets the ride height from the size of Body: the sill end was its lowest point. Same size as before, hidden inside the black blade
    m=ms["Body"]; z=min(m.v[i][2] for f in m.f for i in f); z0=z-.0147990; tag("p_frame"); say("body bottom",round(z,5),"kept at",round(z0,5))
    for s in (1,-1): P=[(s*.8350,-.972,z0),(s*.8370,-.970,z0+.002),(s*.8350,-.968,z0+.002)]; m.add(P,[(0,0,-1)]*3,[(0,1,2)],False)
    tag()
