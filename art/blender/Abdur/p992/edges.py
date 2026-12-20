# the folded return edge of every body panel is dark, so each shut line reads as one clean even line
EDGES=[]
def addpanel(n,d,m):
    ns=2*d["nsurf"]; dark=n in("hood","fender","door","handle","quarter","roof","bumper_F","bumper_R","deck","deck2")
    b=len(m.v)
    if not dark:
        m.v+=d["v"]; m.n+=d["n"]; m.f+=[tuple(i+b for i in t) for t in d["f"]]; return
    v=np.array(d["v"]); fold=None
    if 0:
        L=[]
        for q in ("door_L","door_T"):
            for A in pickle.load(open(f"{W}/cache/{q}.pkl","rb"))["loops"]:
                B=np.roll(A,-1,0); L.append(np.vstack([A+(B-A)*t for t in(0,.25,.5,.75)]))
        fold=np.vstack(L); SL=np.vstack([x for q in("sill","fender","quarter") for x in pickle.load(open(f"{W}/cache/{q}.pkl","rb"))["loops"]])
    o=0; parts={0:([],[]),1:([],[])}
    for i,t in enumerate(d["f"]):
        nn=d["n"][o:o+len(t)]; o+=len(t); k=int(i>=ns)
        if k and fold is not None:
            c=v[list(t)].mean(0)*(1 if v[t[0]][0]>0 else np.array([-1,1,1]))
            if np.linalg.norm(fold-c,axis=1).min()<.036 and np.linalg.norm(SL-v[list(t)][:,:]*(1 if v[t[0]][0]>0 else np.array([-1,1,1]))[None] if 0 else SL-c,axis=1).min()>.016: k=0
        parts[k][0].append(t); parts[k][1].extend(nn)
    for k,M_ in ((0,m),(1,ms["Trim"])):
        F,N=parts[k]; u=sorted({i for t in F for i in t}); mp={i:j for j,i in enumerate(u)}; b=len(M_.v)
        M_.v+=[d["v"][i] for i in u]; M_.n+=N; M_.f+=[tuple(mp[i]+b for i in t) for t in F]
