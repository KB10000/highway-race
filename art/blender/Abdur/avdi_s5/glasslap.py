# glasslap.py (exec'd by asm.py before the panels are added): the windscreen carries on a little under its black surround, so there is no open step around it
def glasslap(d,w=.0080,dz=.0012,skip=lambda p:False):
    V=[tuple(p) for p in d["v"]]; ns=2*d["nsurf"]; F=d["f"][:ns]; key={}; K=[key.setdefault(tuple(np.round(p,5)),i) for i,p in enumerate(V)]
    nv={}; [nv.setdefault(K[i],[]).append(d["n"][3*k+j]) for k,t in enumerate(F) for j,i in enumerate(t)]
    E={}
    for t in F:
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): E[(K[a],K[b])]=1
    B={a:b for a,b in E if (b,a) not in E}; nx={}; pv={b:a for a,b in B.items()}
    for a,b in B.items():
        p=np.array(V[a]); n=np.mean(nv[a],0); n/=np.linalg.norm(n); q=[]
        for c,e in ((pv[a],a),(a,b)):
            u=np.array(V[e])-np.array(V[c]); u/=np.linalg.norm(u)+1e-12; o=np.cross(u,n); q.append(o/np.linalg.norm(o))
        o=q[0]+q[1]; o/=np.linalg.norm(o); o/=max(.6,o@q[0]); o=o*(0. if skip(p) else 1.); nx[a]=len(V); V.append(tuple(p+o*w-n*dz)); nv[a]=n
    f=[];nn=[]
    for a,b in B.items():
        for t,m in (((b,a,nx[a]),(b,a,a)),((b,nx[a],nx[b]),(b,a,b))):
            P=[np.array(V[i]) for i in t]
            if np.linalg.norm(np.cross(P[1]-P[0],P[2]-P[0]))>1e-9: f.append(t); nn+=[tuple(nv[i]) for i in m]
    d["v"]=V; d["f"]=list(d["f"])+f; d["n"]=list(map(tuple,d["n"]))+nn; say("glasslap",len(B),"edge points",len(f),"faces")
glasslap(PD["glassW"])
glasslap(PD["glassS"],.0020,.0010,lambda p:p[1]>.60)
