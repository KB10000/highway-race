# doorcrease.py (exec'd by asm.py after lampfold.py, uses its _split): the hollow and the edge low on the doors get a soft round-over that runs straight across the door gaps
from mathutils import Vector
from mathutils.bvhtree import BVHTree
_DN=("fender","doorF","doorR"); _dt=[]
for n in _DN:
    d=PD[n]; ns=2*d["nsurf"]; _dt.append(BVHTree.FromPolygons([Vector(p) for p in d["v"]],[t for t in d["f"][:ns]]))
def _dray(y,z):
    r=[h for t in _dt for h in [t.ray_cast(Vector((2,y,z)),Vector((-1,0,0)),1.5)] if h[0]]; return max(r,key=lambda h:h[0].x) if r else None
_YG=np.arange(-.93,.985,.02)
def _path(lo,hi,sg):
    P=[]
    for y in _YG:
        c=_ip(y,[-.93,-.9,-.8,-.7,-.6,-.4,-.2,0,.15,.35,.6,.8,.95],lo); q=[(z,h[0].x) for z in np.arange(c-hi,c+hi,.002) if (h:=_dray(y,z))]; P.append(np.nan if len(q)<5 else min(q,key=lambda a:a[1]*sg)[0])
    P=np.array(P); c=np.array([_ip(y,[-.93,-.9,-.8,-.7,-.6,-.4,-.2,0,.15,.35,.6,.8,.95],lo) for y in _YG]); e=P-c; e=np.where(np.isfinite(e),e,np.nan)
    e=np.array([np.nanmedian(e[max(0,i-3):i+4]) for i in range(len(e))]); ok_=np.isfinite(e); e=np.interp(np.arange(len(e)),np.flatnonzero(ok_),e[ok_]); g=np.exp(-.5*(np.arange(-4,5)/2)**2); g/=g.sum(); return c+np.convolve(np.pad(e,4,mode="edge"),g,"valid")
_LINES=dict(hollow=(_path([.300,.302,.325,.333,.345,.366,.383,.398,.406,.414,.428,.430,.405],.016,1),.036,.018),edge=(_path([.262,.265,.284,.292,.297,.305,.312,.320,.326,.340,.351,.361,.366],.012,-1),.007,.007))
def doorcrease():
    S_={}
    for k,(P,up,dn) in _LINES.items():
        Q=[]
        for off in (up+.004,-dn-.004):
            m=[]
            for y,z in zip(_YG,P):
                h=[h for a in (0,.004) if (h:=_dray(y,z+off+a*np.sign(off)))]; m.append(np.mean([[*q[1]] for q in h],0) if h else [np.nan]*3)
            m=np.array(m); m=m*np.sign(np.nan_to_num(m[:,:1],nan=1.)); m=np.stack([np.nanmedian(m[max(0,i-4):i+5],0) for i in range(len(m))]); fin=np.isfinite(m[:,0]); m=np.stack([np.interp(_YG,_YG[fin],c[fin]) for c in m.T],1); g=np.exp(-.5*(np.arange(-6,7)/3)**2); g/=g.sum()
            m=np.stack([np.convolve(np.pad(c,6,mode="edge"),g,"valid") for c in m.T],1); Q.append(m/np.linalg.norm(m,axis=1)[:,None])
        S_[k]=Q
    for n in _DN:
        d=PD[n]; V=[tuple(p) for p in d["v"]]; F=[tuple(t) for t in d["f"]]; N=[[tuple(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; ns=2*d["nsurf"]; srf=[k<ns for k in range(len(F))]; n0=len(F)
        for k,(P,up,dn) in _LINES.items():
            z=lambda y,P=P:float(np.interp(y,_YG,P))
            for o_ in (up,0.,-dn): V,F,N,own=_split(V,F,N,lambda p,o_=o_:p[2]-z(p[1])-o_); srf=[srf[q] for q in own]
        nN=[]
        for t,nn,s_ in zip(F,N,srf):
            c=np.mean([V[i] for i in t],0)
            for i,m in zip(t,nn):
                p=V[i]; o=m
                if s_ and -.95<p[1]<1.03:
                    for k,(P,up,dn) in _LINES.items():
                        u=p[2]-float(np.interp(p[1],_YG,P)); cu_=c[2]-float(np.interp(c[1],_YG,P))
                        if not -dn-1e-4<=u<=up+1e-4 or not -dn<cu_<up: continue
                        sg=1 if p[0]>0 else -1; a_,b_=[np.array([np.interp(p[1],_YG,Q[:,j]) for j in range(3)])*[sg,1,1] for Q in S_[k]]
                        w=(u+dn)/(up+dn); w=min(1,max(0,w)); q=b_*(1-w)+a_*w; e=min(1,min(u+dn,up-u)/(.3*min(up,dn))); e=max(0,e); f_=min(1,max(0,min((p[1]+.95)/.05,((1.03-p[1])/.03 if k=='hollow' else (.90-p[1])/.10)))); q=np.array(m)*(1-e*f_)+q/np.linalg.norm(q)*e*f_; o=tuple(q/np.linalg.norm(q))
                nN.append(o)
        o=sorted(range(len(F)),key=lambda k:not srf[k]); d["v"]=V; d["f"]=[F[k] for k in o]; d["n"]=[nN[3*k+i] for k in o for i in range(3)]; d["nsurf"]=(sum(srf)+1)//2; say("doorcrease",n,n0,"->",len(F))
say("hollow z",_LINES["hollow"][0][::8].round(3).tolist()); say("edge z",_LINES["edge"][0][::8].round(3).tolist()); doorcrease()
# even shading over the whole door side: read on a grid, averaged far along the car and little up and down, written back
def sidefair(y0=-1.02,y1=1.08,z0=.285,z1=.775,hy=.015,hz=.0075,sy=.300,sz=.022,fd=(.46,.06)):
    Y=np.arange(y0,y1,hy); Z=np.arange(z0,z1,hz); G=np.full((len(Y),len(Z),3),np.nan); T_=[]
    for n in _DN:
        d=PD[n]; ns=2*d["nsurf"]; T_.append((BVHTree.FromPolygons([Vector(p) for p in d["v"]],d["f"][:ns]),d))
    arch=lambda y,z:min(math.hypot(y+1.4125,z-.352),math.hypot(y-1.4125,z-.352))
    for i,y in enumerate(Y):
        for j,z in enumerate(Z):
            if arch(y,z)<.455: continue
            for t,d in T_:
                h=t.ray_cast(Vector((2,y,z)),Vector((-1,0,0)),1.5)
                if h[0]:
                    k=h[2]; a,b,c=[np.array(d["v"][q]) for q in d["f"][k]]; p=np.array(h[0]); e0,e1,e2=b-a,c-a,p-a; m=np.array([[e0@e0,e0@e1],[e0@e1,e1@e1]]); 
                    try: u,v=np.linalg.solve(m,[e2@e0,e2@e1])
                    except np.linalg.LinAlgError: continue
                    q=[np.array(x) for x in d["n"][3*k:3*k+3]]; o=q[0]*(1-u-v)+q[1]*u+q[2]*v; G[i,j]=o/np.linalg.norm(o); break
    M=np.isfinite(G[...,0]).astype(float); H=np.nan_to_num(G); S0=M.copy(); YY,ZZ=np.meshgrid(Y,Z,indexing="ij")
    def conv(a,h,s,ax):
        r=int(3*s/h); g=np.exp(-.5*(np.arange(-r,r+1)*h/s)**2); return np.apply_along_axis(lambda c:np.convolve(np.pad(c,r),g,"valid"),ax,a)
    # local straight-line fit along the car keeps the slope at the ends
    w=lambda f:conv(conv(f,hz,sz,1),hy,sy,0); s_0=w(M)+1e-9; s_1=w(M*YY); s_2=w(M*YY**2); R=np.zeros_like(G)
    for c in range(3):
        a0=w(H[...,c]); a1=w(H[...,c]*YY); my=s_1/s_0; var=s_2/s_0-my**2+1e-6; sl=(a1/s_0-my*a0/s_0)/var; R[...,c]=a0/s_0+sl*(YY-my)
    R/=np.linalg.norm(R,axis=2)[...,None]; ch=[]
    for n in _DN:
        d=PD[n]; ns=2*d["nsurf"]; N=list(d["n"])
        for k,t in enumerate(d["f"][:ns]):
            for m,i in enumerate(t):
                x,y,z=d["v"][i]; e=min((y-y0-.02)/.05,(y1-.02-y)/.05,(z-z0-.003)/.012,(z1-.01-z)/.05,(arch(y,z)-fd[0])/fd[1]); hz_=float(np.interp(y,_YG,_LINES['hollow'][0])); e=min(e,max((z-hz_-.040)/.05,min(1,(y-.80)/.07))); e=max(0,min(1,e)); e=e*e*(3-2*e)
                if e<=0: continue
                fi,fj=(y-y0)/hy,(z-z0)/hz; a,b=min(int(fi),len(Y)-2),min(int(fj),len(Z)-2); u,v=fi-a,fj-b; q=R[a,b]*(1-u)*(1-v)+R[a+1,b]*u*(1-v)+R[a,b+1]*(1-u)*v+R[a+1,b+1]*u*v; q=q*[1 if x>0 else -1,1,1]; q/=np.linalg.norm(q); o=np.array(N[3*k+m])
                if o@q<(.90 if y<.80 else .5): continue
                r=o*(1-e)+q*e; r/=np.linalg.norm(r); ch.append(math.degrees(math.acos(min(1,r@o)))); N[3*k+m]=tuple(r)
        d["n"]=N
    say("sidefair corners",len(ch),"median",round(float(np.median(ch)),2),"max",round(max(ch),1))
sidefair()
sidefair(y0=-1.86,y1=-.60,z0=.53,z1=.845,hy=.012,sy=.110,sz=.034,fd=(.458,.05))     # front wing above and behind the wheel
def creaseend(n="doorR"):     # rear end of the low crease with the slopes measured on the real shape: sharp until y .87, then it opens out and dies away
    d=PD[n]; ns=2*d["nsurf"]; P=_LINES["edge"][0]; N=list(d["n"]); c_=0
    U=lambda y:_ip(y,[.74,.87,.90,.94,.985],[.31,.29,.18,.02,-.08]); L=lambda y:_ip(y,[.74,.86,.94,.985],[-.19,-.17,-.12,-.10]);
    sk=[0,0]; Yb=np.arange(.74,1.0,.02); ac=[[] for _ in Yb]
    for k,f in enumerate(d["f"][:ns]):     # usual front-to-back lean of the skin just above and below the strip
        for i,j in enumerate(f):
            x,y,z=d["v"][j]; u=abs(z-float(np.interp(y,_YG,P)))
            if .018<u<.060 and .73<y<1.0 and abs(x)>.86 and abs(N[3*k+i][0])>.8: ac[int(np.argmin(abs(Yb-y)))].append(N[3*k+i][1])
    m_=np.array([np.median(q) if len(q)>3 else np.nan for q in ac]); ok_=np.isfinite(m_); m_=np.interp(Yb,Yb[ok_],m_[ok_]); m_=np.convolve(np.pad(m_,2,mode="edge"),[.1,.2,.4,.2,.1],"valid"); say("lean",m_.round(3).tolist())
    for k,f in enumerate(d["f"]):
        A_,B_,C_=[np.array(d["v"][j]) for j in f[:3]]; g=np.cross(B_-A_,C_-A_); g=g/(np.linalg.norm(g)+1e-12)
        if abs(g[0])<.75 or g[0]*A_[0]<0 or abs(A_[0])<.86: continue     # outer skin only, whatever its place in the list
        sk[0]+=k>=ns
        zc=np.mean([d["v"][j][2]-float(np.interp(d["v"][j][1],_YG,P)) for j in f])
        for i,j in enumerate(f):
            x,y,z=d["v"][j]; u=z-float(np.interp(y,_YG,P)); e=min(1,max(0,(y-.75)/.05))*min(1,max(0,(.055-u)/.025))*min(1,max(0,(u+.040)/.020))
            if e<=0: continue
            w=float(zc>0); nz=L(y)*(1-w)+U(y)*w; o=np.array(N[3*k+i])
            sk[1]+=abs(o[0])<.6
            ny=float(np.interp(y,Yb,m_)); q=np.array([math.copysign(math.sqrt(1-nz*nz-ny*ny),x),ny,nz]); q=o*(1-e)+q*e; q=q/np.linalg.norm(q); N[3*k+i]=tuple(q); c_+=1
    d["n"]=N; say("creaseend",c_,"outside surface list",sk)
creaseend()
def creasefront():     # front half of the low crease, slopes measured on the real shape: sharp from just behind the wheel, turning over to the flat door skin above it
    z0=lambda y:_ip(y,[-.94,-.88,-.82,-.76,-.70,-.64,-.56,-.46,-.30,-.10],[.300,.308,.319,.3295,.3370,.340,.347,.355,.369,.383]); c_=0; Yb=np.arange(-.95,-.05,.03); ac=[[] for _ in Yb]
    for n in ("fender","doorF"):     # extra edges along the crease, so the light bends in straight lines and not from triangle to triangle
        d=PD[n]; ns=2*d["nsurf"]; F=[tuple(f) for f in d["f"]]; N=[[tuple(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; V=[tuple(p) for p in d["v"]]; srf=[k<ns for k in range(len(F))]; n0=len(F)
        for o_ in (0.,.010,.024,.055):
            fn=lambda p,o_=o_:p[2]-z0(p[1])-o_
            pick=[k for k,f in enumerate(F) if srf[k] and all(-.97<V[j][1]<-.03 and abs(V[j][0])>.84 for j in f) and min(fn(V[j]) for j in f)<-1e-5 and max(fn(V[j]) for j in f)>1e-5]; S=set(pick)
            V,F2,N2,own=_split(V,[F[k] for k in pick],[N[k] for k in pick],fn); V=[tuple(p) for p in V]
            F=[f for k,f in enumerate(F) if k not in S]+[tuple(f) for f in F2]; N=[q for k,q in enumerate(N) if k not in S]+[list(q) for q in N2]; srf=[s for k,s in enumerate(srf) if k not in S]+[True]*len(F2)
        o=sorted(range(len(F)),key=lambda k:not srf[k]); d["v"]=V; d["f"]=[F[k] for k in o]; d["n"]=[tuple(N[k][i]) for k in o for i in range(3)]; d["nsurf"]=(sum(srf)+1)//2; say("creasefront edges",n,n0,"->",len(F))
    fl=lambda d,f:(lambda g:g/(np.linalg.norm(g)+1e-12))(np.cross(np.subtract(d["v"][f[1]],d["v"][f[0]]),np.subtract(d["v"][f[2]],d["v"][f[0]])))
    for n in ("fender","doorF"):
        d=PD[n]
        for k,f in enumerate(d["f"]):
            for i,j in enumerate(f):
                x,y,z=d["v"][j]
                if .06<z-z0(y)<.12 and -.97<y<-.05 and abs(x)>.86 and abs(d["n"][3*k+i][0])>.8: ac[int(np.argmin(abs(Yb-y)))].append(d["n"][3*k+i][1])
    m=np.array([np.median(q) if len(q)>3 else np.nan for q in ac]); ok=np.isfinite(m); m=np.interp(Yb,Yb[ok],m[ok]); m=np.convolve(np.pad(m,2,mode="edge"),[.1,.2,.4,.2,.1],"valid"); say("front lean",m.round(3).tolist())
    for n in ("fender","doorF"):
        d=PD[n]; N=list(d["n"])
        for k,f in enumerate(d["f"]):
            g=fl(d,f); p0=d["v"][f[0]]
            if abs(g[0])<.75 or g[0]*p0[0]<0 or abs(p0[0])<.86: continue
            zc=np.mean([d["v"][j][2]-float(np.interp(d["v"][j][1],_YG,_LINES["edge"][0])) for j in f])
            for i,j in enumerate(f):
                x,y,z=d["v"][j]; u=z-float(np.interp(y,_YG,_LINES["edge"][0])); v=z-z0(y); e=min(1,max(0,(y+.90)/.07),max(0,(-.12-y)/.20))*min(1,max(0,(.055-v)/.028))*min(1,max(0,(u+.036)/.020))
                if e<=0: continue
                nz=float(np.interp(v,[-.024,-.010,0,.010,.024,.055],[_ip(y,[-.90,-.86,-.82,-.10],[.04,.16,.24,.23]),.13,0,-.13,-.165,-.13])) if zc>0 else -.265
                o=np.array(N[3*k+i]); ny=float(np.interp(y,Yb,m)); q=np.array([math.copysign(math.sqrt(1-nz*nz-ny*ny),x),ny,nz]); q=o*(1-e)+q*e; N[3*k+i]=tuple(q/np.linalg.norm(q)); c_+=1
        d["n"]=N
    say("creasefront",c_)
creasefront()
