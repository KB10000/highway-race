# doorcup.py (Mersedez C3): oval hollows behind the four door handles, cut into the measured doors before assembly
from mathutils.bvhtree import BVHTree
from math import pi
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
            if b1[0]>yc_-hl and b0[0]<yc_+hl and b1[1]>zc-RZ-.012 and b0[1]<zc+RZ+.012 and q[:,2].max()<(1.02 if n=='doorR' else .97): C.append(k)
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
    es=set()      # old edges outside the hollow stay as they are, so the pressed line under the handle runs on
    for k in C:
        f=d["f"][k]
        for i0,i1 in ((f[0],f[1]),(f[1],f[2]),(f[2],f[0])):
            a,b=kp(i0),kp(i1)
            if a in pts and b in pts and frozenset((a,b)) not in es and all((lambda q:(abs((q[1]-yc_)/hl)**3.2+abs((q[2]-zm(q[1]))/RZ)**2.4)**(1/2.6)>1.13)(np.array(a)*(1-t)+np.array(b)*t) for t in np.linspace(0,1,9)): es.add(frozenset((a,b)))
    ed+=[tuple(pts[p] for p in e) for e in es]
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
def calm(n,box,rounds=5,rad=.030,keep=0):      # even out the shading inside a box: normals follow their neighbours
    d=PD[n]; ns=2*d["nsurf"]; V=np.array(d["v"],float); N=np.array(d["n"],float); o=0; I=[];P=[]
    for f in d["f"][:ns]:
        for i in f:
            q=np.abs(V[i])*[1,0,0]+V[i]*[0,1,1]
            if all(a-rad<=c<=b+rad for c,(a,b) in zip(q,box)): I.append(o); P.append(q*[np.sign(V[i][0]) or 1,1,1])
            o+=1
    P=np.array(P); I=np.array(I); W=np.exp(-((P[:,None]-P[None])**2).sum(2)/(2*(rad/2.2)**2)); q=np.abs(P)*[1,0,0]+P*[0,1,1]; t=np.ones(len(P))
    for k,(a,b) in enumerate(box): t*=np.clip(np.minimum(q[:,k]-a+rad,b+rad-q[:,k])/rad,0,1)
    for _ in range(rounds): M=(W*np.exp(-np.clip(1-N[I]@N[I].T,0,2)/keep) if keep else W)@N[I]; M/=np.linalg.norm(M,axis=1)[:,None]; m=N[I]*(1-t[:,None])+M*t[:,None]; N[I]=m/np.linalg.norm(m,axis=1)[:,None]
    d["n"]=[tuple(x) for x in N]; say("calmed",n,len(I))
cup("doorF",-.004,.229,.805,.050,DEP=.0200,RZ=.0420,EX=.010); cup("doorR",.893,1.127,.834,.050,DEP=.0200,RZ=.0420,EX=.010)
def drag(n,ys,zs,y0,sl,fz=.015):      # shading near a panel's end taken from a clean section y0, following the crease
    d=PD[n]; ns=2*d["nsurf"]; V=np.array(d["v"],float); N=np.array(d["n"],float); o=0; I=[];P=[];A=[];B=[]
    for f in d["f"][:ns]:
        for i in f:
            q=V[i]
            if abs(q[1]-y0)<.045 and zs[0]-.04<q[2]<zs[1]+.04 and abs(q[0])>.7: A.append(o); B.append(q)
            if ys[0]<=q[1]<=ys[1] and zs[0]<=q[2]<=zs[1] and abs(q[0])>.7: I.append(o); P.append(q)
            o+=1
    P=np.array(P); B=np.array(B); NA=N[A]; z=P[:,2]+sl*(y0-P[:,1]); zb=B[:,2]+sl*(y0-B[:,1])
    W=np.exp(-((z[:,None]-zb[None])**2)/(2*.0035**2)-((B[None,:,1]-y0)**2)/(2*.02**2))*(np.sign(P[:,0])[:,None]==np.sign(B[:,0])[None])*(NA@np.ones(3)*0+1)[None]
    S=np.sign(NA[:,0])*np.sign(B[:,0]); s0=np.sign(N[I][:,0])*np.sign(P[:,0]); W=W*(s0[:,None]==S[None])+1e-30; M=W@NA; M/=np.linalg.norm(M,axis=1)[:,None]
    e=ys[0] if abs(ys[0]-y0)<abs(ys[1]-y0) else ys[1]; t=np.clip(abs(P[:,1]-e)/.012,0,1)*np.clip(np.minimum(P[:,2]-zs[0],zs[1]-P[:,2])/fz,0,1)
    m=N[I]*(1-t[:,None])+M*t[:,None]; N[I]=m/np.linalg.norm(m,axis=1)[:,None]; d["n"]=[tuple(x) for x in N]; say("dragged",n,len(I))
calm("doorR",((.80,.93),(.33,.52),(.60,.86)),7,.026,keep=.012); calm("doorR",((.80,.93),(1.20,1.33),(.80,1.0)),7,.026,keep=.012); calm("quarter",((.80,.93),(1.26,1.42),(.80,1.0)),7,.026,keep=.012)
calm("bumper_R",((.40,.75),(1.95,2.45),(.66,.90)),6,.024,keep=.03)

def evenfoot(n):      # lower edge of the front bumper on one clean line
    X=[0,.25,.36,.455,.557,.65,.75,.83,.869]; Z=[.181,.183,.179,.170,.166,.160,.157,.154,.151]; Y=[-2.266,-2.256,-2.212,-2.165,-2.130,-2.088,-2.024,-1.920,-1.812]
    d=PD[n]; L=np.array(max(d["loops"],key=len),float); I=[i for i,p in enumerate(L) if p[2]<.187 and p[0]>.001 and p[1]>-2.275 and p[0]<.8635]; P=L[I]; T=np.stack([P[:,0],np.interp(P[:,0],X,Y),np.interp(P[:,0],X,Z)],1); D_=T-P; V=np.array(d["v"],float); k=0
    for i,v in enumerate(V):
        if v[2]>.23: continue
        q=np.abs(v)*[1,0,0]+v*[0,1,1]; r=np.linalg.norm(P-q,axis=1); j=int(r.argmin()); w=max(0,1-max(0,r[j]-.004)/.030)
        if w: V[i]+=D_[j]*w; k+=1
    d["v"]=[tuple(p) for p in V]; ll=max(d["loops"],key=len)
    for a,i in enumerate(I): ll[i]=type(ll[i])(T[a]) if isinstance(ll[i],(tuple,list)) else T[a]
    say("bumper foot evened",k)
evenfoot("bumper_F"); calm("bumper_F",((0,.66),(-2.32,-1.95),(.14,.26)),6,.022,keep=.06); calm("bumper_R",((.50,.88),(2.0,2.45),(.50,.68)),6,.022,keep=.06)
