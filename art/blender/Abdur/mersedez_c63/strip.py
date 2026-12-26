# strip.py (asm.py, after mirrorn): even shine on the slim window trims, and along the edges pressed into the rear bumper
from mathutils.kdtree import KDTree
def _corners(d):
    V=np.array(d["v"],float); N=np.array(d["n"],float); F=d["f"]; O=np.r_[0,np.cumsum([len(f) for f in F])]; return V,N,F,O
for n in ("frame","dframe","surr"):
    d=PD[n]; V,N,F,O=_corners(d); ns=2*d["nsurf"]; C=[];G=[]
    for f in F[:ns]:
        p=V[list(f)]; g=np.cross(p[1]-p[0],p[2]-p[0]); k=max(1,int(np.linalg.norm(p-np.roll(p,1,0),axis=1).max()/.012))
        B=[(i/k,j/k) for i in range(k+1) for j in range(k+1-i)]
        for a,b in B: C.append(p[0]+(p[1]-p[0])*a+(p[2]-p[0])*b); G.append(g/len(B))
    C=np.array(C); G=np.array(G); T=KDTree(len(C)); [T.insert(c,i) for i,c in enumerate(C)]; T.balance(); M={}
    for k in range(ns):
        for m,i in enumerate(F[k]):
            q=tuple(np.round(V[i],4))
            if q not in M: r=T.find_range(V[i],.060); w=np.array([math.exp(-(e/.026)**2) for _,_,e in r]); s=(G[[j for _,j,_ in r]]*w[:,None]).sum(0); M[q]=s/(np.linalg.norm(s)+1e-12)
            if M[q]@N[O[k]+m]>.5: N[O[k]+m]=M[q]
    d["n"]=[tuple(v) for v in N]
def along(n,lines,u_,v_,v0,v1,um,su=.055,sv=.0035):
    d=PD[n]; V,N,F,O=_corners(d); ns=2*d["nsurf"]; X=[];I=[]; sg=[]
    for k in range(ns):
        p=V[list(F[k])]; c=p.mean(0); u=u_(np.abs(c[0]),c[1],c[2]); v=v_(c)
        if u>um or not v0<v<v1: continue
        z=int(v>np.interp(u,*zip(*lines[-1])))
        a=np.linalg.norm(np.cross(p[1]-p[0],p[2]-p[0]))
        for m,i in enumerate(F[k]): q=V[i]; uu=u_(q[0],q[1],q[2]); X.append((uu,v_(q)-np.interp(abs(uu),*zip(*lines[-1])),z,a)); I.append(O[k]+m)
    X=np.array(X); A=N[I].copy(); out=np.zeros_like(A); say("along",n,len(I))
    for s in range(0,len(I),400):
        q=X[s:s+400]; w=np.exp(-((q[:,None,0]-X[None,:,0])/su)**2-((q[:,None,1]-X[None,:,1])/sv)**2)*(q[:,None,2]==X[None,:,2])*X[None,:,3]; out[s:s+400]=w@A
    out/=np.linalg.norm(out,axis=1)[:,None]; t=np.clip((um-np.abs(X[:,0]))/.14,0,1)*np.clip((V[[i for k in range(ns) for i in F[k]]][[j for j in I],2]-v0)/.012,0,1) if n=='bumper_R' else 1.; t=(t*t*(3-2*t))[:,None]; m=out*t+A*(1-t); N[I]=m/np.linalg.norm(m,axis=1)[:,None]; d["n"]=[tuple(v) for v in N]
def level(n,line,u_,um,tol=.011):      # the pressed edge itself runs in one even curve
    d=PD[n]; V,N,F,O=_corners(d); ns=2*d["nsurf"]; at={}
    for k in range(ns):
        for m,i in enumerate(F[k]):
            q=V[i]; uu=abs(u_(*q))
            if uu<um and abs(q[2]-np.interp(uu,*zip(*line)))<tol: at.setdefault(tuple(np.round(q,5)),[]).append(N[O[k]+m])
    E=[k for k,a in at.items() if np.min(np.array(a)@np.array(a).T)<.94]; 
    if len(E)<12: say("level",n,"few",len(E)); return
    E=np.array(E); u=np.abs(E[:,0]); fz,fy=np.polyfit(u,E[:,2],5),np.polyfit(u,E[:,1],6); dz=np.polyval(fz,u)-E[:,2]; dy=np.polyval(fy,u)-E[:,1]; say("level",n,len(E),"z max",round(float(np.abs(dz).max())*1000,1),"y max",round(float(np.abs(dy).max())*1000,1)); mv={tuple(np.round(e,5)):(a,b) for e,a,b in zip(E,dy,dz) if abs(a)<.004 and abs(b)<.004}
    for i,p in enumerate(V):
        r=mv.get(tuple(np.round(p,5)))
        if r: p[1]+=r[0]; p[2]+=r[1]
    d["v"]=[tuple(p) for p in V]
level("bumper_R",CREASE["rear"][1],lambda x,y,z:.9*math.atan2(x,y-1.45),.60)
along("bumper_R",CREASE["rear"],lambda x,y,z:.9*math.atan2(x,y-1.45),lambda c:c[2],.560,.695,.66)
d=PD["trunk"]; V,N,F,O=_corners(d); c_=0      # stray shine on one small spot at the boot lid's edge
for k in range(2*d["nsurf"]):
    for m,i in enumerate(F[k]):
        q=V[i]
        if abs(abs(q[0])-.231)<.03 and abs(q[1]-2.317)<.02 and q[2]>.99 and .5<N[O[k]+m][2]<.90: v=np.array([math.copysign(.12,q[0]),.33,.936]); N[O[k]+m]=v/np.linalg.norm(v); c_+=1
d["n"]=[tuple(v) for v in N]; say("glint",c_)
