# bed.py (exec'd by asm.py after extras.py): no paint may shine through the red lenses. In the game the lens is see-through,
# so wherever body colour lies right behind it, it looked blotchy pink. (1) reflectors: fine lens and red bed that both follow the bumper
# (2) tail lamps: dark bed just behind the lens wherever paint is the next thing behind it.
def _sub(T,n):
    for _ in range(n):
        O=[]
        for a,b,c in T:
            f=lambda p,q:((p[0]+q[0])/2,(p[1]+q[1])/2); ab,bc,ca=f(a,b),f(b,c),f(c,a); O+=[(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)]
        T=O
    return T
def _bed():
    B_=_tree("Body"); d=PD["reflR"]; ns=2*d["nsurf"]; V=[np.array(p) for p in d["v"]]; m=ms["TailLens"]
    T0=[]; K=0
    for k,t in enumerate(d["f"][:ns]):
        P=[(tuple(V[j]),tuple(d["n"][3*k+i])) for i,j in enumerate(t)]; T0.append(tuple((np.array(p),np.array(q)) for p,q in P))
    T1=_sub(T0,2); C={}; 
    def lift(p,q,h):      # stand h clear of the bumper skin, measured along the skin's own direction
        q=q/np.linalg.norm(q); g=B_.ray_cast(Vector(p+q*.02),Vector(-q))
        r=(np.array(g[0])-p)@q if g[0] else -1; return p+q*max(h+r,0.) if g[0] and g[3]<.04 else p
    L=[tuple(lift(p,q,.0022) for p,q in t) for t in T1]; R=[tuple(lift(p,q,.0022)-q/np.linalg.norm(q)*.0009 for p,q in t) for t in T1]
    N=[tuple(q/np.linalg.norm(q) for p,q in t) for t in T1]
    keep=[]; old={tuple(sorted(tuple(np.round(V[j],5)) for j in t)) for t in d["f"][:ns]}
    # old coarse lens surface out, fine one in
    n0=len(m.f); F=[];NN=[];TG=[]; o=0
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f)
        if tuple(sorted(tuple(np.round(np.array(m.v[i]),5)) for i in f)) in old: continue
        F.append(f); NN+=list(nn); TG.append(tg)
    m.f[:]=F; m.n[:]=NN; m.t[:]=TG; say("reflector lens: coarse out",n0-len(F),"of",ns,"fine in",len(L))
    def put(part,S):
        v=[];ix={};f=[];n=[]
        for t,q in zip(S,N):
            i=[]
            for p in t:
                k=tuple(np.round(p,6)); 
                if k not in ix: ix[k]=len(v); v.append(tuple(p))
                i.append(ix[k])
            f.append(tuple(i)); n+=[tuple(x) for x in q]
        ms[part].add(v,n,f,False)
    tag("p_reflR"); put("TailLens",L); put("Accents",R)
    # tail lamps
    for n,tg in (("tailO","p_tailOb"),("tailI","p_tailIb")):
        d=PD[n]; ns=2*d["nsurf"]; S=[]; Q=[]; opaque=[_tree(p) for p in ("Trim","Shadow","Taillights","Amber","Headlights","Accents")]
        T=[tuple((np.array(d["v"][j]),np.array(d["n"][3*k+i])) for i,j in enumerate(t)) for k,t in enumerate(d["f"][:ns])]; T=_sub(T,1)
        for t in T:
            ok=False
            for w in ((1/3,)*3,(.7,.15,.15),(.15,.7,.15),(.15,.15,.7)):
                p=sum(a*q[0] for a,q in zip(w,t)); q=sum(a*q[1] for a,q in zip(w,t)); q=q/np.linalg.norm(q); s=Vector(p+q*.0005)
                g=B_.ray_cast(s,Vector(-q),.05); 
                if g[0] and not any(h[0] and h[3]<g[3] for h in (o_.ray_cast(s,Vector(-q),.05) for o_ in opaque)): ok=True
            if ok: S.append(tuple(p-q/np.linalg.norm(q)*.0007 for p,q in t)); Q.append(tuple(q/np.linalg.norm(q) for p,q in t))
        v=[];f=[];nn=[]
        for t,q in zip(S,Q): k=len(v); v+=[tuple(p) for p in t]; f.append((k,k+1,k+2)); nn+=[tuple(x) for x in q]
        tag(tg); ms["Shadow"].add(v,nn,f,False); say("lamp bed",n,len(S),"of",len(T))
    # the edge of the boot lid around the lamp is painted: seen through the lens at an angle it made pink patches. Dark, like every other shut line
    LT=_tree("TailLens"); td=TAGS.index("d_boot"); near=lambda P:min((LT.find_nearest(Vector(q))[3] or 9) for q in [sum(P)/len(P),(P[0]+P[1])/2,(P[1]+P[2])/2,(P[2]+P[0])/2]+P)
    m=ms["Body"]; tk=TAGS.index("p_trunk"); F=[];NN=[];TG=[];o=0;F2=[];N2=[]
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f); P=[np.array(m.v[i]) for i in f]
        if tg==td and min(abs(p[0]) for p in P)>.2995 and max(abs(p[0]) for p in P)<.33 and .83<P[0][2]<.90: F2.append(tuple(range(len(N2),len(N2)+len(f)))); N2+=list(nn); V2.extend(tuple(q) for q in P); continue     # end of the ledge, under the tip of the lamp
        if tg==tk and max(p[2] for p in P)<.94:
            g=np.cross(P[1]-P[0],P[2]-P[0]); g=g/(np.linalg.norm(g)+1e-15)
            if (g[1]<.35 or g[2]<-.6) and near(P)<.012: F2.append(tuple(range(len(N2),len(N2)+len(f)))); N2+=list(nn); V2.extend(tuple(q) for q in P); continue
        F.append(f); NN+=list(nn); TG.append(tg)
    m.f[:]=F; m.n[:]=NN; m.t[:]=TG; tag("p_trunk"); ms["Trim"].add(V2,N2,F2,False); say("lamp opening edge dark",len(F2))
    tag()
V2=[]
_bed()
