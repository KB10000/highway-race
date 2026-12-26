# fix2.py (asm.py, end of fixpd): round 4 repairs, all written as functions of position so skin, folded edge and outline move together
pi=math.pi
from mathutils.bvhtree import BVHTree
for n in PD:
    q_=int(np.sum(~np.isfinite(np.array(PD[n]["v"],float)).all(1))); u_={i for f in PD[n]["f"] for i in f}; say("nan points",n,q_,"used",sum(1 for i in u_ if not np.isfinite(PD[n]["v"][i]).all())) if q_ else None
def movep(n,fn):
    d=PD[n]; d["v"]=[fn(p) for p in d["v"]]; d["loops"]=[[fn(p) for p in l] for l in d["loops"]]
_sm=lambda t:(lambda q:q*q*(3-2*q))(max(0.,min(1.,t)))
_it=lambda x,a,b:float(np.interp(x,a,b))
def bedge(n,x,lo,hi,top=False):    # height of the outline of panel n at x, inside lo..hi
    q=[a[2]+(b[2]-a[2])*(x-a[0])/(b[0]-a[0]) for l in PD[n]["loops"] for a,b in zip(np.abs(np.array(l,float)),np.roll(np.abs(np.array(l,float)),-1,0)) if (a[0]-x)*(b[0]-x)<=0 and abs(a[0]-b[0])>1e-7]
    q=[z for z in q if lo<z<hi]; return (max(q) if top else min(q)) if q else None
# chin: one calm lower edge from the lip to the wheel instead of the scanned wave
_cx=[.476,.498,.581,.622,.631,.668,.677,.695,.727,.752,.776,.810,.838,.869]; _cz=[.1568,.1563,.1590,.1603,.1605,.1610,.1612,.1617,.1567,.1516,.1476,.1458,.1440,.1441]; _cy=[-2.097,-2.087,-2.058,-2.040,-2.041,-2.057,-2.058,-2.052,-2.027,-1.996,-1.957,-1.893,-1.827,-1.733]
_tx=[.476,.53,.581,.64,.70,.752,.810,.869]; _ty=[-2.097,-2.079,-2.062,-2.044,-2.021,-1.988,-1.893,-1.733]
def _chin(p):
    x=abs(p[0]); 
    if x<.477 or x>.869 or p[2]>.232 or p[1]>-1.70: return tuple(p)
    zb=_it(x,_cx,_cz); zt=.1566-.0121*_sm((x-.56)/.27); w=1-_sm((p[2]-zb)/.060); w*=_sm((.869-x)/.02)
    return (p[0],p[1]+(_it(x,_tx,_ty)-_it(x,_cx,_cy))*w,p[2]+(zt-zb)*w)
movep("bumperF",_chin)
# diffuser: the crumpled ridges go (rear.py builds clean fins), the skin runs straight across
_dz=[.230,.245,.260,.280,.300,.320,.335,.345]; _d0=[2.125,2.1455,2.167,2.192,2.2155,2.2425,2.2675,2.2665]; _d1=[2.116,2.135,2.156,2.182,2.206,2.232,2.256,2.254]
def _dif(p):
    x=abs(p[0]); z=p[2]
    if not(.216<x<.372) or z>.350: return tuple(p)
    if p[1]<_it(z,_dz,_d0)-.030: return tuple(p)      # folded edge row
    y=_it(z,_dz,_d0)+(_it(z,_dz,_d1)-_it(z,_dz,_d0))*(x-.22)/.14; w=min(_sm((x-.216)/.010),_sm((.372-x)/.010)); return (p[0],p[1]+(y-p[1])*w,z)
movep("diffR",_dif)
# band between the rear corners: both long edges follow the paint and the reflector at 2 mm
_B0=[l for l in PD["bandR"]["loops"]]; _xs=np.linspace(.002,.584,60); _lo=[];_hi=[];_LO=[];_HI=[]
for x in _xs:
    a=bedge("bandR",x,.44,.49); b=bedge("bandR",x,.50,.54,True); l=bedge("bumperR",x,.43,.47,True); h=bedge("bumperR",x,.52,.56); r=bedge("reflR",x,.51,.545)
    h=min([q for q in (h,r) if q] or [.5265]); a=a or .4600; b=b or .5200; l=l or a-.002; _lo.append(a);_hi.append(b);_LO.append(l+.0005);_HI.append(h-.0020)
_HI=[_HI[max(i-1,0)]*.25+_HI[i]*.5+_HI[min(i+1,59)]*.25 for i in range(60)]
say("band gaps mm",[(round(x,2),round(1000*(a-l),1),round(1000*(h-b),1)) for x,a,l,b,h in list(zip(_xs,_lo,_LO,_hi,_HI))[::8]])
def _band(p):
    x=abs(p[0]); a,b,A_,B_=(_it(x,_xs,q) for q in (_lo,_hi,_LO,_HI)); t=(p[2]-a)/(b-a); return (p[0],p[1],p[2]+(A_-a)*(1-t)+(B_-b)*t) if -.4<t<1.4 else tuple(p)
movep("bandR",_band)
# fairing inside a box: the outline stays, inner points are drawn to the middle of their neighbours; shading is taken from the new shape
def orient_(n):     # two neighbours must run along their common edge in opposite directions; where not, the smaller one is turned
    d=PD[n]; M=len(d["f"]) if len(d["f"])<2*d["nsurf"] else 2*d["nsurf"]; V=np.array(d["v"],float); K=[tuple(np.round(p,5)) for p in d["v"]]; ar=lambda f:np.linalg.norm(np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]])); t_=0
    for _ in range(3):
        at={}
        for k,f in enumerate(d["f"][:M]):
            for a,b in ((f[0],f[1]),(f[1],f[2]),(f[2],f[0])):
                if K[a]!=K[b]: at.setdefault((K[a],K[b]),set()).add(k)
        vote={}
        for (a,b),s in at.items():
            r=len(at.get((b,a),()))
            for k in s: q=vote.setdefault(k,[0,0]); q[0]+=len(s)-1; q[1]+=r
        T=[k for k,(same,opp) in vote.items() if same>=2 and opp==0]
        if not T: break
        O=np.r_[0,np.cumsum([len(f) for f in d["f"]])]; F=list(d["f"]); N=list(d["n"])
        for k in T: f=F[k]; F[k]=(f[0],f[2],f[1]); N[O[k]+1],N[O[k]+2]=N[O[k]+2],N[O[k]+1]; t_+=1
        d["f"]=F; d["n"]=N
    say("orient",n,t_) if t_ else None
for n in PD: orient_(n)
def relax(n,box,it=25,split=40.,free=()):
    d=PD[n]; ns=2*d["nsurf"] if len(d["f"])>=2*d["nsurf"] else d["nsurf"]; key=[tuple(np.round(p,5)) for p in d["v"]]; ids={}; w=np.array([ids.setdefault(k,len(ids)) for k in key]); P=np.zeros((len(ids),3)); P[w]=np.array(d["v"],float); P0=P.copy()
    from collections import defaultdict
    nb=defaultdict(set); c=defaultdict(int)
    for f in d["f"][:ns]:
        for a,b in zip(f,tuple(f[1:])+(f[0],)): a,b=w[a],w[b]; nb[a].add(b); nb[b].add(a); c[frozenset((a,b))]+=1
    ed={i for e,k in c.items() if k==1 for i in e}
    def W_(p):
        x,y,z=abs(p[0]),p[1],p[2]; g=min(x-box[0],box[1]-x,y-box[2],box[3]-y,z-box[4],box[5]-z); return _sm(g/.018) if g>0 else 0
    F=[(i,W_(P[i])) for i in range(len(P)) if i in nb and i not in ed and W_(P[i])>0]
    for r in range(it):
        for k in (.60,-.22):
            Q=P.copy()
            for i,q in F: Q[i]=P[i]+(P[list(nb[i])].mean(0)-P[i])*k*q
            P=Q
    if F: d["v"]=[tuple(P[j]) for j in w]
    # shading from the shape
    fa=[];at=defaultdict(list)
    for k,f in enumerate(d["f"][:ns]):
        a=np.cross(P[w[f[1]]]-P[w[f[0]]],P[w[f[2]]]-P[w[f[0]]]); fa.append(a); [at[w[i]].append(k) for i in f]
    o=0; cs=math.cos(math.radians(split)); m=0; fl=0
    for k,f in enumerate(d["f"][:ns]):
        for j,i in enumerate(f):
            q=W_(P0[w[i]])
            if q>0:
                u=fa[k]/(np.linalg.norm(fa[k])+1e-15); s=sum((fa[t] for t in at[w[i]] if fa[t]@u>cs*np.linalg.norm(fa[t])),np.zeros(3)); L_=np.linalg.norm(s)
                if L_>1e-12: v=np.array(d["n"][o+j],float)*(1-q)+s/L_*q; d["n"][o+j]=tuple(v/np.linalg.norm(v)); m+=1
        o+=len(f)
    say("relax",n,"points",len(F),"moved max mm",round(1000*float(np.nanmax(np.linalg.norm(P-P0,axis=1))),1),"shading",m)
relax("bumperF",(.545,.80,-2.20,-1.85,.10,.222),30,75.)
relax("bumperR",(.44,.84,1.95,2.30,.535,.660),16,75.)
relax("bumperR",(.58,.82,1.80,2.25,.235,.360),24,75.)
relax("diffR",(.17,.40,2.0,2.4,.20,.352),4,30.)
relax("frame",(.78,.93,-.75,.85,.12,.262),6,75.)
def blurn(n,box,R,cs=.55):     # one calm shine over a noisy strip: every corner takes the mean direction of the skin round it
    d=PD[n]; M=2*d["nsurf"]; V=np.array(d["v"],float); F=np.array(d["f"][:M]); a=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); l=np.linalg.norm(a,axis=1); u=a/(l[:,None]+1e-15); c=V[F].mean(1); m=0
    N=np.array(d["n"][:3*M],float).reshape(-1,3,3)
    for k in range(M):
        for j in range(3):
            p=V[F[k,j]]; x=abs(p[0]); g=min(x-box[0],box[1]-x,p[1]-box[2],box[3]-p[1],p[2]-box[4],box[5]-p[2])
            if g<=0: continue
            q=_sm(g/.02); w=np.exp(-((c-p)**2).sum(1)/(R*R/3))*l*((u@N[k,j])>cs); s=(u*w[:,None]).sum(0); L_=np.linalg.norm(s)
            if L_>0: v=N[k,j]*(1-q)+s/L_*q; d["n"][3*k+j]=tuple(v/np.linalg.norm(v)); m+=1
    say("calm shine",n,m)
def desliver(n,H=.0016):     # needle triangles along a crease show as a dotted line: cut the neighbour there instead and drop the needle
    d=PD[n]; ns=d["nsurf"]; F=[list(f) for f in d["f"][:ns]]; N=[[np.array(q,float) for q in d["n"][3*k:3*k+3]] for k in range(ns)]; v=[np.array(p,float) for p in d["v"]]; K=[tuple(np.round(p,5)) for p in v]; cut_=0; edge_=0
    if any(len(f)!=3 for f in d["f"][:2*ns]) or len(d["f"])<2*ns: return
    ids={}; W=np.array([ids.setdefault(k,len(ids)) for k in K]); VA=np.array(v); F=np.array(F); N=np.array(N); t0_=time.time()
    _no=set()
    for _ in range(300):
        P=VA[F]; l=np.linalg.norm(np.roll(P,-1,1)-P,axis=2); am=l.argmax(1); L_=l.max(1)+1e-12; h=np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1)/L_; ok=(h<H)&(h/L_<.09)&np.array([tuple(sorted(q)) not in _no for q in W[F].tolist()])
        if not ok.any(): break
        k=int(np.where(ok,h,9).argmin()); a=int(am[k]); f=F[k].tolist(); A_,B_,M_=f[a],f[(a+1)%3],f[(a+2)%3]; WF=W[F]; g=[int(q) for q in np.where((WF==W[A_]).any(1)&(WF==W[B_]).any(1))[0] if q!=k]
        kill=[k]; new=[];nn=[]
        if K[A_]!=K[B_] and K[M_] not in (K[A_],K[B_]):
            for q in g:
                r=F[q].tolist(); j=next(i for i in range(3) if {K[r[i]],K[r[(i+1)%3]]}=={K[A_],K[B_]}); p0,p1,p2=r[j],r[(j+1)%3],r[(j+2)%3]; t=float(np.clip((v[M_]-v[p0])@(v[p1]-v[p0])/((v[p1]-v[p0])@(v[p1]-v[p0])),0,1)); nm=N[q][j]*(1-t)+N[q][(j+1)%3]*t; nm/=np.linalg.norm(nm)
                new+=[[p0,M_,p2],[M_,p1,p2]]; nn+=[[N[q][j],nm,N[q][(j+2)%3]],[nm,N[q][(j+1)%3],N[q][(j+2)%3]]]; kill.append(q)
            edge_+=not g
        def _alt(t): p=VA[t]; q=np.linalg.norm(np.roll(p,-1,0)-p,axis=1).max(); return np.linalg.norm(np.cross(p[1]-p[0],p[2]-p[0]))/(q+1e-12)
        if new and min(_alt(t) for t in new)<=max(1.5*h[k],.0002): _no.add(tuple(sorted(W[F[k]].tolist()))); continue      # would only make another needle
        m_=np.ones(len(F),bool); m_[kill]=False; F=np.concatenate([F[m_],np.array(new,int).reshape(-1,3)]); N=np.concatenate([N[m_],np.array(nn,float).reshape(-1,3,3)]); cut_+=1
    F=F.tolist()
    b=len(v); V=[tuple(p) for p in v]; V+=[(-p[0],p[1],p[2]) for p in V]; R=[(b+f[0],b+f[2],b+f[1]) for f in F]; o=3*2*ns
    d["n"]=[tuple(q) for t in N for q in t]+[(-t[i][0],t[i][1],t[i][2]) for t in N for i in (0,2,1)]+list(d["n"][o:]); d["f"]=[tuple(f) for f in F]+R+list(d["f"][2*ns:]); d["v"]=V; d["nsurf"]=len(F); say("needles",n,cut_,"at an outline",edge_)
for n in ("hood","fender","doorF","doorR","frame","bumperF","bumperR"): desliver(n)
def needleshade(n,H=.0022):     # a needle that has to stay takes the shading of the face across its long edge, so it cannot glint
    d=PD[n]; ns=d["nsurf"]; F=np.array(d["f"][:ns]); K=[tuple(np.round(p,5)) for p in d["v"]]; ids={}; W=np.array([ids.setdefault(k,len(ids)) for k in K]); V=np.array(d["v"],float); P=V[F]; l=np.linalg.norm(np.roll(P,-1,1)-P,axis=2); am=l.argmax(1); L_=l.max(1)+1e-12; h=np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1)/L_; bad=(h<H)&(h/L_<.12); WF=W[F]; c=0
    for k in np.where(bad)[0]:
        a=int(am[k]); A_,B_=WF[k][a],WF[k][(a+1)%3]; g=[q for q in np.where((WF==A_).any(1)&(WF==B_).any(1))[0] if q!=k]; g=sorted(g,key=lambda q:bad[q])
        if not g: continue
        r=int(g[0]); x=np.array(d["n"][3*r+int(np.where(WF[r]==A_)[0][0])],float); y=np.array(d["n"][3*r+int(np.where(WF[r]==B_)[0][0])],float); m=x+y; m/=np.linalg.norm(m)
        for j,q in ((a,x),((a+1)%3,y),((a+2)%3,m)): d["n"][3*int(k)+j]=tuple(q)
        c+=1
    say("needle shading",n,c)
# boot: both sides of the cross seam become one even curve
def evenedge(n,pick,X1=.50):
    L=np.abs(np.array(max(PD[n]["loops"],key=len),float)*[1,1,1]); seg=[(a,b) for a,b in zip(L,np.roll(L,-1,0)) if abs(a[0]-b[0])>1e-6]; xs=np.linspace(.004,X1,44); Q=[]
    for x in xs: q=[a+(b-a)*(x-a[0])/(b[0]-a[0]) for a,b in seg if (a[0]-x)*(b[0]-x)<=0]; Q.append(max(q,key=lambda p:p[pick]))
    Q=np.array(Q); A_=np.stack([xs**(2*k) for k in range(4)],1); C=np.linalg.lstsq(A_,Q[:,1:],rcond=None)[0]; D_=A_@C-Q[:,1:]
    def f(p):
        x=min(abs(p[0]),X1); q=[_it(x,xs,Q[:,1]),_it(x,xs,Q[:,2])]; g=math.hypot(p[1]-q[0],p[2]-q[1]); w=_sm(1-g/.05)*_sm((X1+.05-abs(p[0]))/.05); return (p[0],p[1]+_it(x,xs,D_[:,0])*w,p[2]+_it(x,xs,D_[:,1])*w)
    movep(n,f); say("even edge",n,"largest wave mm",round(1000*float(np.abs(D_).max()),1))
evenedge("trunk",1); evenedge("trunkM",2)
# door handles: a scooped cup in the door skin behind each grip. The skin round it is cut out and laid again with a fine grid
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
            if b1[0]>yc_-hl and b0[0]<yc_+hl and b1[1]>zc-RZ-.012 and b0[1]<zc+RZ+.012 and q[:,2].max()<.93: C.append(k)
        cut.append(C)
    C=cut[0]; cs=set(C); cnt={}
    kp=lambda i:tuple(np.round(V[i],5))
    for k in C:
        f=d["f"][k]
        for a,b in ((f[0],f[1]),(f[1],f[2]),(f[2],f[0])): e=(kp(a),kp(b)); cnt[frozenset(e)]=cnt.get(frozenset(e),[])+[e]
    be=[v[0] for v in cnt.values() if len(v)==1]; pts={}; 
    for e in be:
        for p in e: pts.setdefault(p,len(pts))
    inner={kp(i) for k in C for i in d["f"][k]}-set(pts); 
    for p in inner: 
        if dep(p[1],p[2])==0: pts.setdefault(p,len(pts))
    old=BVHTree.FromPolygons([Vector(p) for p in V],[tuple(d["f"][k]) for k in C]); nb=len(pts); X=list(pts)
    CUPS[n]=old; hit=lambda y,z:old.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0]
    t=np.linspace(0,2*pi,40001); c_,s_=np.cos(t),np.sin(t); E_=np.stack([np.sign(c_)*np.abs(c_)**(2/3.2),np.sign(s_)*np.abs(s_)**(2/2.4)],1); a_=np.r_[0,np.cumsum(np.hypot(*(np.diff(E_,axis=0)*[hl,RZ]).T))]; q_=np.linspace(0,a_[-1],4401)[:-1]; _ev=np.stack([np.interp(q_,a_,E_[:,k]) for k in (0,1)],1)     # evenly spaced points on the oval
    for r in (1.10,1.0,.95,.90,.84,.77,.68,.56,.36):      # rings of the oval
        m=44 if r>.4 else 22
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
