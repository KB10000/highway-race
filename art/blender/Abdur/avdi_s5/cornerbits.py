# cornerbits.py : one even shading per point beside the side intake, and the bumper corner under the tail lamp joint tucked below the dark joint
def weldshade(n,c,R_,dot=.93,r_=.012,nx=.55):
    d=PD[n]; V=np.array(d["v"],float); N=np.array(d["n"],float); I=np.array([j for t in d["f"] for j in t]); P=V[I]; k_=0
    A=V[np.array([t[:3] for t in d["f"]])]; g=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); g/=np.linalg.norm(g,axis=1)[:,None]+1e-12; G_=np.repeat(g,[len(t) for t in d["f"]],0)
    out=N.copy()
    for s in (1,-1):
        D_=np.linalg.norm(P-np.array(c)*[s,1,1],axis=1); ok=(D_<R_+3*r_)&((N*G_).sum(1)>.8)&(N[:,0]*s>nx); near=np.where(ok)[0]; sel=np.where(ok&(D_<R_))[0]
        for i in sel:
            q=near[(N[near]@N[i])>dot]; w=np.exp(-((P[q]-P[i])**2).sum(1)/(r_*r_)); m=(w[:,None]*N[q]).sum(0); m/=np.linalg.norm(m)
            e=min(1,2*(1-D_[i]/R_)); e=e*e*(3-2*e); m=N[i]*(1-e)+m*e; out[i]=m/np.linalg.norm(m); k_+=1
    d["n"]=[tuple(q) for q in out]; say("weldshade",n,k_)
weldshade("bumperF",(.835,-1.990,.464),.055)
def tuck(n,pts,dz):
    V=PD[n]["v"]; c_=0
    for i,p in enumerate(V):
        if any(math.dist((abs(p[0]),p[1],p[2]),q)<.0008 for q in pts): V[i]=(p[0],p[1],p[2]+dz); c_+=1
    say("tuck",n,c_)
# painted panels: jagged shading below the rear side window and in the sweep behind the rear wheel
for n in ("frame","cornR"): weldshade(n,(.70,1.60,.975),.190,.88,.030,.25); weldshade(n,(.66,1.80,.965),.170,.88,.030,.10)
weldshade("bumperR",(.800,2.090,.520),.070,.93,.016)
# scraps of the lid that lie fully under the boot lip and peek over the dark plate in the slit
def lidscraps():
    d=PD["trunk"]; F=[];N=[];ns=0;c_=0
    for k,t in enumerate(d["f"]):
        P=[d["v"][i] for i in t]; o=True
        for x,y,z in P:
            x=abs(x); o=o and x<.57 and z>.98 and float(np.interp(x,[0,.1,.225,.375,.55],[2.2742,2.2734,2.2677,2.2355,2.2031]))+.003<y<float(np.interp(x,[0,.3,.45,.57],[2.318,2.302,2.272,2.232]))
        if o: c_+=1; continue
        F.append(t); N+=list(d["n"][3*k:3*k+3]); ns+=k<2*d["nsurf"]
    d["f"]=F; d["n"]=N; d["nsurf"]=ns//2; m_=0; mv=set()
    for i,(x,y,z) in enumerate(d["v"]):     # ragged points of the lid edge pulled back under the lip, in the plane of the lid
        a=abs(x); y1=float(np.interp(a,[0,.1,.225,.375,.55],[2.2742,2.2734,2.2677,2.2355,2.2031]))+.012
        if a<.57 and z>1.0-(a>.4)*.02 and y1<y<float(np.interp(a,[0,.008,.3,.45,.57],[2.3246,2.318,2.297,2.268,2.226])): d["v"][i]=(x,y1,1.0214 if a<.008 else z+.09*(y-y1)); m_+=1; mv.add(i)
    for k,t in enumerate(d["f"]):     # those points shade like the lid, not like the band below it
        for q,i in enumerate(t):
            if i in mv and d["n"][3*k+q][2]<.8 and sum(d["n"][3*k+j][2]>.8 for j in range(3))>=1: d["n"][3*k+q]=max((d["n"][3*k+j] for j in range(3)),key=lambda n_:n_[2])
    say("lid scraps",c_,"pulled back",m_)
lidscraps()
for _x in (0,.14,.28,.42,.54): weldshade("trunk",(_x,float(np.interp(_x,[0,.1,.225,.375,.55],[2.262,2.262,2.254,2.222,2.190])),1.0225-.115*_x*_x),.105,.86,.022,-2)
weldshade("frame",(.628,1.955,1.026),.100,.84,.028,-2)
weldshade("bumperF",(.450,-2.215,.625),.120,.935,.045,-2)
def archedge(n,yc,small=9e-5):     # keeps the wheel arch edge crisp and free of glints
    d=PD[n]; V=np.array(d["v"],float); F=d["f"]; M=np.array(d["n"],float).reshape(-1,3,3); I=np.array([t[:3] for t in F]); T=V[I]; g=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(g,axis=1); g=g/(a[:,None]+1e-12); a/=2; C=T.mean(1); c_=0; m_=M.mean(1)
    R_=lambda P:np.hypot(P[...,1]-yc,P[...,2]-.352); A_=lambda P:np.arctan2(P[...,2]-.352,P[...,1]-yc)
    for s in (1,-1):
        z=(C[:,0]*s>.84)&(g[:,0]*s>.6)&(R_(C)>.36)&(R_(C)<.45)&(A_(C)>0); th=A_(C); rv=np.stack([0*th,np.cos(th),np.sin(th)],1); nr=(m_*rv).sum(1)
        edge=[]; S={}
        for k in np.where(z)[0]:
            for j in range(3): S.setdefault(tuple(np.round(T[k,j],4)),[]).append(M[k,j])
        for p,q in S.items():
            p=np.array(p); r=np.array([0,math.cos(A_(p)),math.sin(A_(p))]); u=[x@r for x in q]
            if max(u)-min(u)>.22: edge.append((float(A_(p)),float(R_(p))))
        if len(edge)<20: say("archedge none",n,s,len(edge)); continue
        E=np.array(edge); G=np.linspace(E[:,0].min(),E[:,0].max(),60); re=[]
        for t in G:
            w=np.exp(-((E[:,0]-t)/.045)**2); o=np.argsort(E[:,1]); cw=np.cumsum(w[o]); re.append(E[o,1][int(np.searchsorted(cw,cw[-1]/2))])
        re=np.convolve(np.pad(re,2,mode="edge"),[.1,.2,.4,.2,.1],"valid"); big=z&(a>1.2e-4); rad=R_(C); red=np.interp(th,G,re); tab=[]
        for up in (1,0):
            B=np.where(big&((nr>.30)==bool(up))&(abs(rad-red)<.045)&((rad>red)==bool(up)))[0]; q=[]
            for t in G:
                w=np.exp(-((th[B]-t)/.05)**2)*a[B]; v=(m_[B]*w[:,None]).sum(0); q.append(v/(np.linalg.norm(v)+1e-12))
            tab.append(np.array(q))
        for k in np.where(z&(abs(rad-red)<.014))[0]:     # an angle in between the two sides glints: such corners snap to the side their triangle belongs to
            if not G[0]+.03<th[k]<G[-1]-.03: continue
            u,l=[np.array([np.interp(th[k],G,b[:,q]) for q in range(3)]) for b in tab]; nu,nl=u@rv[k],l@rv[k]; x=(M[k]@rv[k]-nl)/(nu-nl+1e-9); side=u if x.mean()>.5 else l
            for j in range(3):
                if .10<x[j]<.86: M[k,j]=side/np.linalg.norm(side); c_+=1
    d["n"]=[tuple(q) for q in M.reshape(-1,3)]; say("archedge",n,c_)
for _t in (60,75,90,105,120): weldshade("fender",(.905,-1.4125+.425*math.cos(math.radians(_t)),.352+.425*math.sin(math.radians(_t))),.085,.95,.022,.3)
archedge("fender",-1.4125)
