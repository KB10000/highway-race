# doorcup.py : the three door skins become one panel, then the cup behind the handle is scooped out (runs in asm.py after mirrorn)
from mathutils.bvhtree import BVHTree; pi=math.pi
def merge_(a,names):
    parts=[[[],[]] for _ in range(3)]; V=[]; SRC=[]; L=[]; LN=[]
    for n in names:
        d=PD[n]; b=len(V); V+=[tuple(p) for p in d["v"]]; SRC+=[names.index(n)]*len(d["v"]); ns=d["nsurf"]; o=0
        for k,f in enumerate(d["f"]): t=0 if k<ns else 1 if k<2*ns else 2; parts[t][0].append(tuple(i+b for i in f)); parts[t][1].extend(d["n"][o:o+len(f)]); o+=len(f)
        L+=list(d["loops"]); LN+=list(d["ln"])
    assert len(parts[0][0])==len(parts[1][0]); q=dict(PD[a]); q.update(v=V,f=sum((p[0] for p in parts),[]),n=sum((p[1] for p in parts),[]),nsurf=len(parts[0][0]),loops=L,ln=LN,src=SRC)
    for n in names: PD.pop(n)
    PD[a]=q
def fillholes(n,DROP=False):
    from mathutils.geometry import tessellate_polygon
    d=PD[n]; ns=d["nsurf"]; V=[tuple(p) for p in d["v"]]; K=[tuple(np.round(p,5)) for p in V]; rep={}; E={}
    for i,k in enumerate(K): rep.setdefault(k,i)
    for f in d["f"][:ns]:
        for a in range(3): e=(K[f[a]],K[f[(a+1)%3]]); E[e]=E.get(e,0)+1
    nx={}
    for a,b in E:
        if (b,a) not in E and a!=b: nx.setdefault(b,[]).append(a)      # walk against the skin: the hole side
    L=[]
    while any(nx.values()):
        s=next(k for k,v in nx.items() if v); c=[s]; p=nx[s].pop()
        while p!=s and nx.get(p): 
            if p in c: L.append(c[c.index(p):]); c=c[:c.index(p)]
            c.append(p); p=nx[p].pop()
        if p==s: L.append(c)
    L=[np.array(l) for l in L if len(l)>2]; per=[np.linalg.norm(l-np.roll(l,1,0),axis=1).sum() for l in L]; big=int(np.argmax(per)); F=[];N=[];say("door outlines",[(round(float(p),3),l.min(0).round(2).tolist(),l.max(0).round(2).tolist()) for p,l in zip(per,L)])
    for i,l in enumerate(L):
        if per[i]>1.2: continue
        w=np.cross(l,np.roll(l,-1,0)).sum(0); 
        if np.linalg.norm(w)<1e-9: continue
        w/=np.linalg.norm(w); u=np.cross(w,[0,1,0]); u/=np.linalg.norm(u); q=np.cross(w,u)
        for t in tessellate_polygon([[Vector((p@u,p@q,0)) for p in l]]):
            a,b,c=(l[j] for j in t); z=np.cross(b-a,c-a); ar=np.linalg.norm(z)
            if ar<1e-9: continue
            if z@w<0: t=t[::-1]; z=-z
            F.append(tuple(rep[tuple(np.round(l[j],5))] for j in t)); N+=[tuple(z/ar)]*3
    if DROP:      # folded returns along the seams that are now closed go
        big_=L[big]; seg=lambda a,b:[a+(b-a)*t for t in np.linspace(0,1,max(2,int(np.linalg.norm(b-a)/.003)))]; OUT=np.array(sum((seg(a,b) for a,b in zip(big_,np.roll(big_,-1,0))),[])); INN=[]
        for l in d["loops"]:
            for q in sum((seg(a,b) for a,b in zip(np.array(l,float),np.roll(np.array(l,float),-1,0))),[]):
                if np.linalg.norm(OUT-q,axis=1).min()>.004: INN.append(q)
        globals()["DOUT"]=OUT; INN=np.array(INN); VV=np.abs(np.array(V))*[1,0,0]+np.array(V)*[0,1,1]; ff=[];nn_=[];o=sum(len(f) for f in d["f"][:2*ns]); cc=0
        for f in d["f"][2*ns:]:
            c=VV[list(f)].mean(0)
            if (len(INN) and np.linalg.norm(INN-c,axis=1).min()<np.linalg.norm(OUT-c,axis=1).min()) or np.linalg.norm(OUT-c,axis=1).min()>.030 or (.13<c[1]<.36 and .37<c[2]<.46): cc+=1
            else: ff.append(f); nn_+=list(d["n"][o:o+len(f)])
            o+=len(f)
        d["n"]=list(d["n"][:sum(len(f) for f in d["f"][:2*ns])])+nn_; d["f"]=d["f"][:2*ns]+ff; say("folds dropped",cc)
    b=len(V); U=sorted({i for f in F for i in f}); mp={i:b+j for j,i in enumerate(U)}; V+=[(-V[i][0],V[i][1],V[i][2]) for i in U]; d["src"]=(d["src"]+[d["src"][i] for i in U]) if "src" in d and len(d["src"])==b else d.get("src",[]); o=sum(len(f) for f in d["f"][:ns]); o2=sum(len(f) for f in d["f"][:2*ns])
    F1=[(mp[f[0]],mp[f[2]],mp[f[1]]) for f in F]; N1=[(-N[3*j][0],N[3*j][1],N[3*j][2]) for j in range(len(F)) for _ in range(3)]
    d.update(v=V,f=d["f"][:ns]+F+d["f"][ns:2*ns]+F1+d["f"][2*ns:],n=list(d["n"][:o])+N+list(d["n"][o:o2])+N1+list(d["n"][o2:]),nsurf=ns+len(F)); say("holes filled",n,len(F))
DOUT=np.array(sum(([a+(b-a)*t for t in np.linspace(0,1,8)] for a,b in zip(np.array(max(PD["door"]["loops"],key=len),float),np.roll(np.array(max(PD["door"]["loops"],key=len),float),-1,0))),[]))
CUPS={}
def cup(n,y0,y1,zc,sl,DEP=.0160,RZ=.0400,EX=.016):
    from mathutils.geometry import delaunay_2d_cdt
    d=PD[n]; ns=d["nsurf"]; V=np.array(d["v"],float); yc_,hl=(y0+y1)/2,(y1-y0)/2+EX; zm=lambda y:zc+.002+((y-y0)/(y1-y0)-.5)*sl*.35
    def dep(y,z):      # flat-bottomed oval, deepest under the middle, soft rim
        a=(y-yc_)/hl; b=(z-zm(y))/RZ; r=(abs(a)**3.2+abs(b)**2.4)**(1/2.6); t=min(1.,(1-r)/.66); return DEP*t*t*t*(t*(6*t-15)+10) if r<1 else 0.
    o=0; keep=[];kn=[]; cut=[]; lay={0:0}
    O=np.r_[0,np.cumsum([len(f) for f in d["f"]])]
    for s,rng in ((1,range(ns)),(-1,range(ns,2*ns))):
        C=[]
        for k in rng:
            q=V[list(d["f"][k])]; b0,b1=q[:,1:].min(0),q[:,1:].max(0)
            if b1[0]>yc_-hl and b0[0]<yc_+hl and b1[1]>zc-RZ-.012 and b0[1]<zc+RZ+.012 and q[:,2].max()<.97: C.append(k)
        cut.append(C)
    C=cut[0]; cs=set(C); cnt={}
    kp=lambda i:tuple(np.round(V[i],5))
    for k in C:
        f=d["f"][k]
        for a,b in ((f[0],f[1]),(f[1],f[2]),(f[2],f[0])): e=(kp(a),kp(b)); cnt[frozenset(e)]=cnt.get(frozenset(e),[])+[e]
    be=[v[0] for v in cnt.values() if len(v)==1]; pts={}
    if "src" in d:
        own={}; [own.setdefault(kp(i),set()).add(d["src"][i]) for k in C for i in d["f"][k]]; E3=[(np.array(e[0]),np.array(e[1]),own[e[0]]&own[e[1]]) for e in be]
        def onother(p,o):
            for a,b,w in E3:
                if w&o: continue
                t=np.clip(((p-a)@(b-a))/max((b-a)@(b-a),1e-12),0,1)
                if np.linalg.norm(a+(b-a)*t-p)<.0042: return True
            return False
        n0=len(be); be=[e for e in be if not(all(onother(np.array(e[0])*(1-t)+np.array(e[1])*t,own[e[0]]&own[e[1]]) for t in (.05,.5,.95)))]; say("seam edges opened",n0-len(be))
    for e in be:
        for p in e: pts.setdefault(p,len(pts))
    inner={kp(i) for k in C for i in d["f"][k]}-set(pts); 
    for p in inner: 
        if dep(p[1],p[2])==0: pts.setdefault(p,len(pts))
    old=BVHTree.FromPolygons([Vector(p) for p in V],[tuple(d["f"][k]) for k in C]); nb=len(pts); X=list(pts)
    CUPS[n]=old; hit=lambda y,z:next((h for q in (0,.0012,-.0012,.0026,-.0026,.0042,-.0042) for h in [old.ray_cast(Vector((2,y,z+q)),Vector((-1,0,0)))[0]] if h),None)
    t=np.linspace(0,2*pi,40001); c_,s_=np.cos(t),np.sin(t); E_=np.stack([np.sign(c_)*np.abs(c_)**(2/3.2),np.sign(s_)*np.abs(s_)**(2/2.4)],1); a_=np.r_[0,np.cumsum(np.hypot(*(np.diff(E_,axis=0)*[hl,RZ]).T))]; q_=np.linspace(0,a_[-1],4401)[:-1]; _ev=np.stack([np.interp(q_,a_,E_[:,k]) for k in (0,1)],1)     # evenly spaced points on the oval
    for r in (1.10,1.0,.96,.92,.88,.835,.78,.71,.62,.50,.30):      # rings of the oval
        m=88 if r>.7 else 44 if r>.4 else 22
        for i in range(m):
            L=_ev[int(i*(4400//m))]; y=yc_+hl*r*L[0]; z=zm(y)+RZ*r*L[1]; h=hit(y,z)
            if h: X.append((h.x-dep(y,z),y,z))
    P2=[Vector((p[1],p[2])) for p in X]; ed=[(pts[a],pts[b]) for a,b in be]
    ov,oe,of,iv,ie,if_=delaunay_2d_cdt(P2,ed,[],0,1e-7); hv=[X[iv[i][0]] if iv[i] else None for i in range(len(ov))]
    T=[]
    for f in of:
        if any(hv[i] is None for i in f): continue
        c=np.mean([[ov[i].x,ov[i].y] for i in f],0); a=np.array([hv[i] for i in f]); 
        if hit(float(c[0]),float(c[1])) is None: continue
        nrm=np.cross(a[1]-a[0],a[2]-a[0]); ar=np.linalg.norm(nrm)
        if ar<1e-9: continue
        T.append(tuple(f) if nrm[0]>0 else tuple(f[::-1]))
    H=np.array([h if h is not None else (0,0,0) for h in hv],float); nn=np.zeros_like(H)
    for f in T: a=np.cross(H[f[1]]-H[f[0]],H[f[2]]-H[f[0]]); [nn.__setitem__(i,nn[i]+a) for i in f]
    on={}
    for k in C:
        for m,i in enumerate(d["f"][k]): on.setdefault(kp(i),np.array(d["n"][O[k]+m],float))
    for i,h in enumerate(hv):
        if h is None: continue
        q=on.get(tuple(np.round(h,5))); nn[i]=q if q is not None else nn[i]/(np.linalg.norm(nn[i])+1e-12)
        if q is None:      # shading of the old skin, tipped by the slope of the cup
            j=old.find_nearest(Vector((h[0]+dep(h[1],h[2]),h[1],h[2])))[2]; k=C[j]; g=V[list(d['f'][k])]; pp=np.array([h[0]+dep(h[1],h[2]),h[1],h[2]]); A3=np.stack([g[1]-g[0],g[2]-g[0]],1); uv=np.clip(np.linalg.lstsq(A3,pp-g[0],rcond=None)[0],0,1); a=np.array(d['n'][O[k]],float)*(1-uv.sum())+np.array(d['n'][O[k]+1],float)*uv[0]+np.array(d['n'][O[k]+2],float)*uv[1]; a/=a[0]; e=.0015
            nn[i]=a+np.array([0,(dep(h[1]+e,h[2])-dep(h[1]-e,h[2]))/(2*e),(dep(h[1],h[2]+e)-dep(h[1],h[2]-e))/(2*e)]); nn[i]/=np.linalg.norm(nn[i])
    v=[tuple(p) for p in d["v"]]; b=len(v); v+=[tuple(h) for h in H]+[(-h[0],h[1],h[2]) for h in H]; L_=len(H)
    F0,N0,F1,N1,F2,N2=[],[],[],[],[],[]
    for k,f in enumerate(d["f"]):
        t=0 if k<ns else 1 if k<2*ns else 2
        if t<2 and k in set(cut[t]) if t<2 else False: continue
        (F0,F1,F2)[t].append(f); (N0,N1,N2)[t].extend(d["n"][O[k]:O[k+1]])
    for f in T: F0.append(tuple(b+i for i in f)); N0+=[tuple(nn[i]) for i in f]; g=(f[0],f[2],f[1]); F1.append(tuple(b+L_+i for i in g)); N1+=[(-nn[i][0],nn[i][1],nn[i][2]) for i in g]
    assert len(F0)==len(F1),(n,len(F0),len(F1))
    d["v"]=v; d["f"]=F0+F1+F2; d["n"]=N0+N1+N2; d["nsurf"]=len(F0); say("cup",n,"old tris",len(C),"new",len(T))
cup("door",.292,.513,.868,.012,DEP=.0200,RZ=.0440,EX=.014)
def calm(n,box,rounds=5,rad=.030):      # even out the shading inside a box: normals follow their neighbours
    d=PD[n]; ns=2*d["nsurf"]; V=np.array(d["v"],float); N=np.array(d["n"],float); o=0; I=[];P=[]
    for f in d["f"][:ns]:
        for i in f:
            q=np.abs(V[i])*[1,0,0]+V[i]*[0,1,1]
            if all(a-rad<=c<=b+rad for c,(a,b) in zip(q,box)): I.append(o); P.append(q*[np.sign(V[i][0]) or 1,1,1])
            o+=1
    P=np.array(P); I=np.array(I); W=np.exp(-((P[:,None]-P[None])**2).sum(2)/(2*(rad/2.2)**2)); q=np.abs(P)*[1,0,0]+P*[0,1,1]; t=np.ones(len(P))
    for k,(a,b) in enumerate(box): t*=np.clip(np.minimum(q[:,k]-a+rad,b+rad-q[:,k])/rad,0,1)
    for _ in range(rounds): M=W@N[I]; M/=np.linalg.norm(M,axis=1)[:,None]; m=N[I]*(1-t[:,None])+M*t[:,None]; N[I]=m/np.linalg.norm(m,axis=1)[:,None]
    d["n"]=[tuple(x) for x in N]; say("calmed",n,len(I))
