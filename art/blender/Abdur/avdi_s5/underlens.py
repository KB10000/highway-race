# underlens.py (exec'd by asm.py after bed.py): paint that lies under the red lenses becomes dark.
# 1 the painted sheets are split exactly along the lens outline (seen from behind), the inside goes to Trim. 2 painted edges seen only through a lens go dark too
def _underlens():
    from mathutils.geometry import delaunay_2d_cdt
    OL=[]
    for n in ("tailI","tailO"):
        d=PD[n]; E={}
        for t in d["f"][:d["nsurf"]]:
            for a,b in zip(t,t[1:]+t[:1]):
                k=frozenset((tuple(np.round(d["v"][a],5)),tuple(np.round(d["v"][b],5)))); E[k]=E.get(k,0)+1
        OL.append([tuple(k) for k,c in E.items() if c==1 and len(k)==2])
    SG=[]
    for L in OL:
        sg=np.array([[(abs(p[0]),p[2]) for p in s] for s in L]); SG.append(sg)
    def inside(q,sg):
        a,b=sg[:,0],sg[:,1]; w=(a[:,1]>q[1])!=(b[:,1]>q[1]); 
        if not w.any(): return False
        a,b=a[w],b[w]; return int((a[:,0]+(q[1]-a[:,1])/(b[:,1]-a[:,1])*(b[:,0]-a[:,0])>q[0]).sum())%2==1
    # lens height over the sheet: only paint that really is behind the lens counts
    LT=_tree("TailLens"); m=ms["Body"]; ok={TAGS.index(t) for t in("p_trunk","p_trunkP","d_boot") if t in TAGS}
    F=[];N=[];TG=[];o=0; V=list(m.v); D=[]; cut=0
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f)
        P0=[m.v[i] for i in f]
        if tg not in ok or max(p[1] for p in P0)<2.15 or min(p[2] for p in P0)>.93 or max(p[2] for p in P0)<.74 or max(abs(p[0]) for p in P0)<.28 or (min(p[0] for p in P0)<-1e-4 and max(p[0] for p in P0)>1e-4): F.append(f); N+=list(nn); TG.append(tg); continue
        for k in range(1,len(f)-1):
            idx=(f[0],f[k],f[k+1]); P=np.array([m.v[i] for i in idx]); Q=np.array([nn[0],nn[k],nn[k+1]]); s=-1 if P[:,0].sum()<0 else 1
            q=np.stack([P[:,0]*s,P[:,2]],1); ar=np.linalg.norm(np.cross(P[1]-P[0],P[2]-P[0]))/2; a2=((q[1]-q[0])[0]*(q[2]-q[0])[1]-(q[1]-q[0])[1]*(q[2]-q[0])[0])/2
            sg=SG[0]; lo,hi=q.min(0),q.max(0); w=(sg.max(1)>=lo).all(1)&(sg.min(1)<=hi).all(1); near=sg[w]
            if abs(a2)<.2*ar or (len(near)==0 and not inside(q.mean(0),sg)): F.append(idx); N+=[tuple(x) for x in Q]; TG.append(tg); continue
            pts=[Vector(x) for x in q]; ed=[(0,1),(1,2),(2,0)]
            for a,b in near: j=len(pts); pts+=[Vector(a),Vector(b)]; ed.append((j,j+1))
            vv,_,ff,*_r=delaunay_2d_cdt(pts,ed,[],0,1e-6)
            M=np.linalg.inv(np.array([[*q[0],1],[*q[1],1],[*q[2],1]]).T); bary=[M@np.array([v[0],v[1],1]) for v in vv]; new={}
            for t in ff:
                c=sum(bary[i] for i in t)/len(t)
                if c.min()<-1e-6: continue
                a3=np.linalg.norm(np.cross(np.array((*vv[t[1]],0))-np.array((*vv[t[0]],0)),np.array((*vv[t[2]],0))-np.array((*vv[t[0]],0))))/2
                if a3<1e-9: continue
                t=t if a2>0 else t[::-1]; W_=[np.clip(bary[i],0,1) for i in t]; W_=[x/x.sum() for x in W_]; pp=[tuple(x@P) for x in W_]; nq=[(lambda y:tuple(y/np.linalg.norm(y)))(x@Q) for x in W_]
                C=np.mean(pp,0); g=LT.ray_cast(Vector(C)+Vector((0,.0002,0)),Vector((0,1,0)),.08)
                if inside((abs(C[0]),C[2]),sg) and g[0]: D.append((pp,nq,tg)); cut+=1
                else:
                    b=len(V); V+=pp; F.append((b,b+1,b+2)); N+=nq; TG.append(tg)
    m.v[:]=V; m.f[:]=F; m.n[:]=N; m.t[:]=TG
    say("under the lens: dark pieces",cut,"%.0f mm2"%sum(np.linalg.norm(np.cross(np.array(p[1])-p[0],np.array(p[2])-p[0]))*5e5 for p,_,_ in D))
    # 2 look at the lamp from many sides
    VV=[];FF=[];S=[]
    for k,M_ in ms.items():
        if k=="Glass" or not M_.f: continue
        b=len(VV); VV+=[Vector(v) for v in M_.v]; FF+=[[i+b for i in f] for f in M_.f]; S+=[(k,i) for i in range(len(M_.f))]
    for p,_,_ in D: b=len(VV); VV+=[Vector(q) for q in p]; FF.append([b,b+1,b+2]); S.append(("Trim",-1))
    B=BVHTree.FromPolygons(VV,FF); thru={};direct={}
    for ax in np.radians(range(-60,71,10)):
        for el in np.radians([-15,0,12,25,40,60]):
            d=Vector((np.sin(ax)*np.cos(el),np.cos(ax)*np.cos(el),np.sin(el))); u=d.cross(Vector((0,0,1))).normalized(); w=u.cross(d)
            for a in np.arange(-.32,.32,.006):
                for b in np.arange(-.12,.12,.006):
                    q=Vector((.55,2.2,.83))+d*1.5+u*a+w*b; l=0
                    for _ in range(6):
                        h=B.ray_cast(q,-d)
                        if h[0] is None: break
                        n=S[h[2]]
                        if n[0]=="TailLens": l=1; q=h[0]-d*.00005; continue
                        if n[0]=="Body": X=thru if l else direct; X[n[1]]=X.get(n[1],0)+1
                        break
    key=lambda f:tuple(np.round(np.abs(np.mean([m.v[i] for i in f],0)),3)); dark={key(m.f[i]) for i,c in thru.items() if c>=2 and c>3*direct.get(i,0)}
    F=[];N=[];TG=[];o=0;c_=0
    for f,tg in zip(m.f,m.t):
        nn=m.n[o:o+len(f)]; o+=len(f)
        if key(f) in dark and np.mean([m.v[i][1] for i in f])>1.98 and min(m.v[i][2] for i in f)>.74 and max(m.v[i][2] for i in f)<.94:
            c_+=1; P=[tuple(m.v[i]) for i in f]
            for k in range(1,len(f)-1): D.append(((P[0],P[k],P[k+1]),(nn[0],nn[k],nn[k+1]),tg))
        else: F.append(f); N+=list(nn); TG.append(tg)
    m.f[:]=F; m.n[:]=N; m.t[:]=TG; say("edges seen through the lens dark",c_)
    for tg in sorted({x[2] for x in D}):
        tag(TAGS[tg]); v=[];n=[];f=[]
        for p,q,t in D:
            if t==tg: b=len(v); v+=[tuple(x) for x in p]; n+=[tuple(x) for x in q]; f.append((b,b+1,b+2))
        ms["Trim"].add(v,n,f,False)
    # 3 where an angled look through the lens would still reach paint: dark bed right behind the lens, never over the lights
    VV=[];FF=[];S=[]
    for k,M_ in ms.items():
        if k in("Glass","TailLens") or not M_.f: continue
        b=len(VV); VV+=[Vector(v) for v in M_.v]; FF+=[[i+b for i in f] for f in M_.f]; S+=[k]*len(M_.f)
    B=BVHTree.FromPolygons(VV,FF); LI=("Taillights","Amber","Headlights","Accents"); DR=[Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e))) for a in np.radians(range(-60,71,13)) for e in np.radians([-15,0,15,35,60])]
    for n,tg in (("tailO","p_tailOb"),("tailI","p_tailIb")):
        d=PD[n]; ns=2*d["nsurf"]; T=_sub([tuple((np.array(d["v"][j]),np.array(d["n"][3*k+i])) for i,j in enumerate(t)) for k,t in enumerate(d["f"][:ns])],1); v=[];f=[];nn=[]; Q_=[(t,0) for t in T]
        while Q_:
            t,lv=Q_.pop(); c=sum(q[0] for q in t)/3; q=sum(q[1] for q in t); q=q/np.linalg.norm(q); s0=Vector(c-q*.0003); hit=0; lits=0
            for w in ((1/3,)*3,(.8,.1,.1),(.1,.8,.1),(.1,.1,.8),(.98,.01,.01),(.01,.98,.01),(.01,.01,.98),(.5,.5,0),(0,.5,.5),(.5,0,.5)):
                h=B.ray_cast(Vector(sum(a*x[0] for a,x in zip(w,t))-q*.0003),Vector(-q),.06); lits+=h[0] is not None and S[h[2]] in LI
            if lits==10 or (lits and lv>1): continue
            for u in DR:
                if u.dot(Vector(q))<.35: continue
                h=B.ray_cast(s0,-u,.12)
                if h[0] is not None and S[h[2]]=="Body": hit=1
                if lv and h[0] is not None and S[h[2]] in LI and u.dot(Vector(q))>.55: hit=0; break      # small pieces beside a light stay clear of it from the side as well
            if hit and lits: Q_+=[(x,lv+1) for x in _sub([t],1)]; continue
            if hit: b=len(v); v+=[tuple(p-x/np.linalg.norm(x)*.0007) for p,x in t]; nn+=[tuple(x/np.linalg.norm(x)) for p,x in t]; f.append((b,b+1,b+2))
        tag(tg); ms["Shadow"].add(v,nn,f,False); say("lens bed for angled looks",n,len(f),"of",len(T))
    tag()
_underlens()
