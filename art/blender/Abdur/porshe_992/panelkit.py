"""Measured-panel builder: every body panel is its own trimmed surface patch.
A chart maps (u,v) to a ray; a scan holds the distance along it and which part is there."""
import bpy, bmesh, math, json
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
R=3.0; NERR=.082; BEV=2.5
def _a(x): return np.asarray(x,float)
def c_side(u,v): a=v/.7; z=0*a; return np.stack([.2+z,u+z,.7+z],-1), np.stack([np.cos(a),z,np.sin(a)],-1)
def c_top(u,v): z=0*u; return np.stack([u,v,z],-1), np.stack([z,z,z+1],-1)
def c_front(u,v): a=u/.9; z=0*a; return np.stack([z,z-1.35,v+z],-1), np.stack([np.sin(a),-np.cos(a),z],-1)
def c_rear(u,v): a=u/.9; z=0*a; return np.stack([z,z+1.30,v+z],-1), np.stack([np.sin(a),np.cos(a),z],-1)
def c_trunk(u,v): a=v/.6; z=0*a; return np.stack([u+z,z+1.55,z+.60],-1), np.stack([z,np.cos(a),np.sin(a)],-1)
def c_nose(u,v): a=v/.8; z=0*a; return np.stack([u+z,z-1.0,z+.20],-1), np.stack([z,-np.cos(a),np.sin(a)],-1)
def c_over(u,v): a=u/.9; z=0*a; return np.stack([z,v+z,z+.10],-1), np.stack([np.sin(a),z,np.cos(a)],-1)
def c_corn(u,v): z=0*u; d=1/math.hypot(.22,1); return np.stack([u+z,z-1.1,v+z],-1), np.stack([z+.22*d,z-d,z],-1)
def c_corr(u,v): z=0*u; d=1/math.hypot(.22,1); return np.stack([u+z,z+1.1,v+z],-1), np.stack([z+.22*d,z+d,z],-1)
def c_fr0(u,v): z=0*u; return np.stack([u+z,z-1.1,v+z],-1), np.stack([z,z-1.,z],-1)
def c_re0(u,v): z=0*u; return np.stack([u+z,z+1.1,v+z],-1), np.stack([z,z+1.,z],-1)
CH={"nose":c_nose,"fr0":c_fr0,"re0":c_re0,"corn":c_corn,"corr":c_corr,"deck":c_trunk,"over":c_over,"side":c_side,"top":c_top,"front":c_front,"rear":c_rear,"trunk":c_trunk}
class Scan:
    def __init__(s,W,name,names):
        z=np.load(f"{W}/scan_{name}.npz"); s.name=name; s.u=z["u"]; s.v=z["v"]; s.L=z["L"]; s.N=z["N"].astype(float); s.K=z['K'] if 'K' in z.files else None; T=z["T"].astype(float)
        s.r=(R-T) if name!="top" else (3.0-T)   # radius from the chart axis
        s.L=np.where(s.r<(np.where(s.u>1.2,.22,.45) if name=="side" else dict(front=.3,rear=.3).get(name,-9)),-1,s.L)
        s.h=s.u[1]-s.u[0]; s.names=names; s.fn=CH[name]
    def mask(s,*keys):
        m=np.zeros(s.L.shape,bool)
        for i,n in enumerate(s.names):
            if any(n==k or (k.endswith("*") and n.startswith(k[:-1])) for k in keys): m|=s.L==i
        return m
    def pos(s,u,v,r): o,d=s.fn(_a(u),_a(v)); return o+d*_a(r)[...,None]
def shift(a,dj,di,fill):
    b=np.full_like(a,fill); J,I=a.shape
    b[max(dj,0):J+min(dj,0),max(di,0):I+min(di,0)]=a[max(-dj,0):J+min(-dj,0),max(-di,0):I+min(-di,0)]; return b
def dil(m,n=1):
    for _ in range(n):
        m=m|shift(m,1,0,False)|shift(m,-1,0,False)|shift(m,0,1,False)|shift(m,0,-1,False)
    return m
def ero(m,n=1,edge=True):
    # edge=True: the border of the scan (centreline) does not eat the mask
    for _ in range(n):
        m=m&shift(m,1,0,edge)&shift(m,-1,0,edge)&shift(m,0,1,edge)&shift(m,0,-1,edge)
    return m
def comps(m):
    lab=np.zeros(m.shape,int); k=0; J,I=m.shape
    for j0,i0 in zip(*np.where(m)):
        if lab[j0,i0]: continue
        k+=1; st=[(j0,i0)]; lab[j0,i0]=k
        while st:
            j,i=st.pop()
            for a,b in ((j+1,i),(j-1,i),(j,i+1),(j,i-1)):
                if 0<=a<J and 0<=b<I and m[a,b] and not lab[a,b]: lab[a,b]=k; st.append((a,b))
    return lab,k
def clean(m,close=2,minc=400,minh=150,left0=True):
    jj,ii=np.where(m); g=close+3; a,b,c,d=max(jj.min()-g,0),jj.max()+g+1,max(ii.min()-g,0),ii.max()+g+1
    if (b-a)*(d-c)<.9*m.size: o=np.zeros_like(m); o[a:b,c:d]=clean(m[a:b,c:d],close,minc,minh,c==0); return o
    m=ero(dil(m,close),close); m=dil(ero(m,1),1)
    lab,k=comps(m); n=np.bincount(lab.ravel())
    for i in range(1,k+1):
        if n[i]<minc: m[lab==i]=False
    lab,k=comps(~m); n=np.bincount(lab.ravel()); out=set(lab[0])|set(lab[-1])|set(lab[:,-1])|(set() if left0 else set(lab[:,0]))   # open corners are not holes
    for i in range(1,k+1):
        if n[i]<minh and i not in out: m[lab==i]=True
    return m
def inpaint(r,bad,it=600):
    r=r.copy(); r[bad]=np.nan
    # fill outward from good pixels, then relax
    todo=bad.copy()
    for _ in range(400):
        if not todo.any(): break
        st=np.stack([shift(r,*d,np.nan) for d in ((1,0),(-1,0),(0,1),(0,-1))]); ok=~np.isnan(st); c=ok.sum(0)
        new=todo&(c>0); r[new]=(np.where(ok,st,0).sum(0)[new]/c[new]); todo&=~new
    for _ in range(it):
        a=.25*(shift(r,1,0,np.nan)+shift(r,-1,0,np.nan)+shift(r,0,1,np.nan)+shift(r,0,-1,np.nan)); ok=bad&~np.isnan(a); r[ok]=a[ok]
    return r
def med(a,k=1):
    """Median over a (2k+1) square, ignoring gaps: removes stray scan points, keeps creases."""
    st=[shift(a,j,i,np.nan) for j in range(-k,k+1) for i in range(-k,k+1)]
    with np.errstate(all="ignore"):
        import warnings; warnings.simplefilter("ignore"); m=np.nanmedian(np.stack(st),0)
    return np.where(np.isnan(a),a,m)
def extrap(r,ext,k=4):
    """Continue the surface straight past the panel edge, using the slope just inside it."""
    r=r.copy(); D=[(a,b) for a in (-1,0,1) for b in (-1,0,1) if a or b]
    for _ in range(200):
        nan=np.isnan(r)&ext
        if not nan.any(): break
        num=np.zeros(r.shape); den=np.zeros(r.shape)
        for a,b in D:
            p=shift(r,a,b,np.nan); q=shift(r,a*(k+1),b*(k+1),np.nan); e=p+np.clip((p-q)/k,-.002,.002); w=1./math.hypot(a,b); ok=~np.isnan(e); num[ok]+=w*e[ok]; den[ok]+=w
        new=nan&(den>0)
        if not new.any(): break
        r[new]=num[new]/den[new]
    return r
def fair(r,valid,it=160,tau=.00035):
    """Remove scan facets but keep real creases: relax only where the surface is already nearly straight."""
    r=r.copy(); r[~valid]=np.nan
    for _ in range(it):
        for d in ((1,0),(0,1),(1,1),(1,-1)):
            c=.5*(shift(r,*d,np.nan)+shift(r,-d[0],-d[1],np.nan))-r
            w=np.exp(-(c/tau)**2); w=np.where(np.isnan(c),0,w); r=r+.35*w*np.nan_to_num(c)
    return r
def loops(m):
    """Boundary loops of a pixel mask as corner-lattice polygons (outer CCW, holes CW)."""
    J,I=m.shape; M=np.zeros((J+2,I+2),bool); M[1:-1,1:-1]=m; nxt={}
    for j,i in zip(*np.where(M)):
        if not M[j-1,i]: nxt.setdefault((i,j),[]).append((i+1,j))
        if not M[j,i+1]: nxt.setdefault((i+1,j),[]).append((i+1,j+1))
        if not M[j+1,i]: nxt.setdefault((i+1,j+1),[]).append((i,j+1))
        if not M[j,i-1]: nxt.setdefault((i,j+1),[]).append((i,j))
    out=[]
    while nxt:
        s=next(iter(nxt)); p=s; L=[]
        while True:
            L.append(p); q=nxt[p].pop(); 
            if not nxt[p]: del nxt[p]
            p=q
            if p==s: break
        out.append(np.array(L,float)-1.5)   # pixel-centre coords
    return out
def spl(rows,n):
    """Smooth curve through rows of numbers (Catmull-Rom), n samples."""
    P=np.array(rows,float); P=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); out=[]
    for t in np.linspace(0,len(rows)-1,n):
        i=min(int(t),len(rows)-2); f=t-i; a,b,c,d=P[i:i+4]; out.append(.5*(2*b+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3))
    return [tuple(x) for x in out]
def dp(P,tol):
    def rec(a,b):
        if b<=a+1: return []
        A,B=P[a],P[b]; d=B-A; n=np.hypot(*d)
        q=P[a+1:b]-A; e=np.abs(q[:,0]*d[1]-q[:,1]*d[0])/n if n>1e-9 else np.hypot(*q.T)
        k=int(e.argmax())
        if e[k]<=tol: return []
        k+=a+1; return rec(a,k)+[k]+rec(k,b)
    return [0]+rec(0,len(P)-1)+[len(P)-1]
def smooth_loop(P,fixed,tol=1.15,keepx0=None,maxseg=26):
    """Pixel staircase -> clean outline: mid-edge points, light smoothing away from corners, simplify."""
    n=len(P); Q=.5*(P+np.roll(P,-1,0))
    k=7; a=np.roll(Q,k,0)-Q; b=np.roll(Q,-k,0)-Q
    ang=np.degrees(np.arccos(np.clip((a*b).sum(1)/(np.hypot(*a.T)*np.hypot(*b.T)+1e-9),-1,1)))
    corner=np.zeros(n,bool)
    for i in np.argsort(ang):
        if ang[i]<138 and not corner[np.arange(i-9,i+10)%n].any(): corner[i]=True
    on0=(Q[:,0]<=0) if keepx0 else np.zeros(n,bool)
    S=Q.copy()
    for _ in range(14):
        m=.25*np.roll(S,1,0)+.5*S+.25*np.roll(S,-1,0); mv=~(corner|on0); S[mv]=m[mv]
    S[on0,0]=0
    st=int(np.argmax(corner)) if corner.any() else int(S[:,0].argmin()); S=np.roll(S,-st,0); corner=np.roll(corner,-st); S=np.vstack([S,S[:1]])
    cs=list(np.where(corner)[0]) or [0]; 
    if cs[0]!=0: cs=[0]+cs
    cs.append(n); idx=[]
    for a,b in zip(cs[:-1],cs[1:]): idx+= [a+i for i in dp(S[a:b+1],tol*.5)][:-1]
    G=S[idx]; out=[]
    for p,q in zip(G,np.roll(G,-1,0)):
        m=max(1,int(math.ceil(np.hypot(*(q-p))/maxseg))); out+= [p+(q-p)*t/m for t in range(m)]
    G=np.array(out); keep=np.hypot(*(np.roll(G,-1,0)-G).T)>.6; return G[keep]
def fair_loop(P,keepx0,lam=1500.,tol=.35,maxseg=26,k=15,deg=140):
    """Wobbly pixel outline -> one flowing line: corners stay put, everything between is the smoothest curve through the points."""
    n=len(P); Q=.5*(P+np.roll(P,-1,0)); on0=(Q[:,0]<=0) if keepx0 else np.zeros(n,bool); S=Q.copy()
    for _ in range(10): S=np.where(on0[:,None],S,.25*np.roll(S,1,0)+.5*S+.25*np.roll(S,-1,0))
    k=min(k,n//8); a=np.roll(S,k,0)-S; b=np.roll(S,-k,0)-S
    ang=np.degrees(np.arccos(np.clip((a*b).sum(1)/(np.hypot(*a.T)*np.hypot(*b.T)+1e-9),-1,1))); corner=np.zeros(n,bool)
    corner|=on0&~(np.roll(on0,1)&np.roll(on0,-1))
    for i in np.argsort(ang):
        if ang[i]<deg and not on0[i] and not corner[np.arange(i-k,i+k+1)%n].any(): corner[i]=True
    st=int(np.argmax(corner)) if corner.any() else 0; Q=np.roll(Q,-st,0); corner=np.roll(corner,-st); on0=np.roll(on0,-st); Q[on0,0]=0
    def wh(X,per=False,e0=False,e1=False):
        """Smoothest curve near X; ends stay put, except on the centreline where it continues into its mirror image."""
        h=80; m0=len(X)
        if m0<5: return X
        a0=min(h,m0-1) if e0 else 0; a1=min(h,m0-1) if e1 else 0; Y=np.vstack([X[a0:0:-1]*[-1,1],X,X[-2:-2-a1:-1]*[-1,1]]); m=len(Y); A=np.zeros((m,m)); i=np.arange(m if per else m-2)
        for p,cp in enumerate((1,-2,1)):
            for q,cq in enumerate((1,-2,1)): np.add.at(A,((i+p)%m,(i+q)%m),lam*cp*cq)
        w=np.ones(m)
        if not per:
            if not e0: w[0]=1e9
            if not e1: w[-1]=1e9
        A[np.arange(m),np.arange(m)]+=w; Z=np.linalg.solve(A,w[:,None]*Y)[a0:a0+m0]
        if e0: Z[0,0]=0
        if e1: Z[-1,0]=0
        return Z
    if not corner.any(): Q=wh(Q,True); cs=[0,n]
    else: cs=list(np.where(corner)[0])+[n]
    Q=np.vstack([Q,Q[:1]]); idx=[]
    for a,b in zip(cs[:-1],cs[1:]):
        if corner.any() and not on0[a:b].all(): Q[a:b+1]=wh(Q[a:b+1],False,bool(on0[a]),bool(on0[b%n])); Q[0 if b==n else b]=Q[b]; Q[n]=Q[0]
        idx+=[a+i for i in dp(Q[a:b+1],tol)][:-1]
    G=Q[idx]; out=[]
    for p,q in zip(G,np.roll(G,-1,0)):
        m=max(1,int(math.ceil(np.hypot(*(q-p))/maxseg))); out+=[p+(q-p)*t/m for t in range(m)]
    G=np.array(out); return G[np.hypot(*(np.roll(G,-1,0)-G).T)>.6]
def inset(P,d,keepx0):
    a=P-np.roll(P,1,0); b=np.roll(P,-1,0)-P; a/=np.hypot(*a.T)[:,None]; b/=np.hypot(*b.T)[:,None]
    na=np.c_[-a[:,1],a[:,0]]; nb=np.c_[-b[:,1],b[:,0]]; m=na+nb; l=(m*na).sum(1); m=m/np.clip(l,.5,None)[:,None]
    Q=P+m*d
    if keepx0: z=P[:,0]<=1e-6; Q[z,0]=0
    return Q
def bil(A,x,y):
    J,I=A.shape; x=np.clip(x,0,I-1.001); y=np.clip(y,0,J-1.001); i=x.astype(int); j=y.astype(int); fx=x-i; fy=y-j
    return A[j,i]*(1-fx)*(1-fy)+A[j,i+1]*fx*(1-fy)+A[j+1,i]*(1-fx)*fy+A[j+1,i+1]*fx*fy
class Patch:
    """One panel: its trimmed outline in chart pixels, plus a fair height field that runs past the edge."""
    def __init__(s,sc,mask,fill=None,gap=.0012,tol=1.15,tau=.00035,it=160,margin=8,sym=False,minh=150,maxseg=40,minc=400,close=2,edge=3,open=1,nsig=.035,ek=8,steep=0,ridge=None,soft=0,flat=0,line=0,field=None,fieldn=None,creases=None,crm=None,own=False):
        s.sc=sc; m=clean(mask,close,minc,minh)
        if open>1: m=m&dil(ero(m,open),open+1); m=clean(m,0,minc,minh)
        if steep:   # trim the turned-in fringe of the scan; the clean fold replaces it
            mg=mask if fill is None else mask&~fill; gy,gx=np.gradient(inpaint(np.where(mg,sc.r,np.nan),~mg&dil(m,3),0)); g=np.hypot(gx,gy)/sc.h; g=np.where(np.isnan(g),9,g)
            near=m&~ero(m,12)
            if sc.name=="front": near&=sc.v[:,None]<.46
            if sc.name in ("side","over"):
                U,Vv=np.meshgrid(sc.u,sc.v); q=sc.pos(U,Vv,np.nan_to_num(sc.r)); near&=np.hypot(np.abs(q[...,1])-1.225,q[...,2]-.350)<.45
            m=clean(m&~(near&(g>steep)),2,minc,minh)
        s.m=m; s.sym=sym; s.ridge=ridge; s.soft=soft; s.cr=creases; s.crm=crm
        good=mask&ero(m,edge) if fill is None else mask&ero(m,edge)&~fill
        jj,ii=np.where(m); s.box=(max(jj.min()-margin,0),min(jj.max()+margin+1,m.shape[0]),max(ii.min()-margin,0),min(ii.max()+margin+1,m.shape[1]))
        a,b,c,d=s.box; M=m[a:b,c:d]; G=good[a:b,c:d]; ext=dil(M,margin)
        r=np.where(G,sc.r[a:b,c:d],np.nan)
        if sym and c==0: r[:,:3]=r[:,3:4]
        inn=ero(M,edge)&~G
        pad=min(80,r.shape[1]-1) if sym and c==0 else 0   # work on the mirrored centreline, so no seam is left down the middle
        ex=lambda A:np.concatenate([A[:,pad:0:-1],A],1)
        if inn.any(): q=inpaint(ex(r),ex(inn),500)[:,pad:]; r[inn]=q[inn]
        if flat:   # the middle strip had a badge on it: rebuild it as a smooth arc from the clean metal either side
            n=int(flat/sc.h); s0=med((r[:,n:n+1]-r[:,n-0:n+1])+np.nan_to_num((r[:,n+12:n+13]-r[:,n:n+1])/12),2)[:,0]; x=np.arange(n)[None,:]; r[:,:n]=r[:,n:n+1]-(s0/(2*n))[:,None]*(n*n-x*x)
        r=med(med(ex(r)))[:,pad:]; r=extrap(r,ext,ek); r=fair(ex(r),ex(ext&~np.isnan(r)),it,tau)[:,pad:]; s.r=inpaint(r,np.isnan(r),0); s.M=M; s.smooth=field is not None
        if s.smooth: f=field[a:b,c:d]; s.r=np.where(np.isnan(f),s.r,f); s.r=s.relief(s.r,np.where(G,sc.r[a:b,c:d],np.nan),True); f=fieldn[a:b,c:d]; s.rn=np.where(np.isnan(f),s.r,f)
        s.L=[]
        for P in loops(M):
            if len(P)<24: continue
            kx=sym and c==0
            Q=fair_loop(P,kx,line,maxseg=maxseg) if line else smooth_loop(P,None,tol,kx,maxseg); s.L.append(inset(Q,gap/sc.h,kx))
        s.own=own; s.gd=G&ero(M,edge); s.N0=sc.N[a:b,c:d]; s.nf=s.nfield(ext,nsig)
        if s.cr and s.smooth:
            for k in range(3): s.nf[...,k]=s.relief(s.nf[...,k],np.where(G&(np.abs(s.N0).sum(2)>0),s.N0[...,k],np.nan),False)
            s.nf/=np.linalg.norm(s.nf,axis=2)[...,None]+1e-12
        s.KN=np.zeros(s.r.shape,bool)
        if getattr(sc,'K',None) is not None:      # places rebuilt as a clean shape keep their exact directions
            s.KN=sc.K[a:b,c:d]&(np.abs(s.N0).sum(2)>0); s.nf=np.where(s.KN[...,None],s.N0,s.nf)
        if s.sym and s.box[2]==0: s.nf[:,:4]=s.nf[:,4:5]*[0,1,1]; s.nf[:,:4]/=np.linalg.norm(s.nf[:,:4],axis=2)[...,None]+1e-12
        s.L=[s.refine(l) for l in s.L]
    def relief(s,F,A,delta,hw=9,sg=7.):
        """Beside a pressed line the measured shape counts (evened out along the line), not the smooth sheet."""
        if not s.cr: return F
        J,I=F.shape; a0,_,c0,_=s.box; acc=np.zeros((J,I)); W=np.zeros((J,I)); X=A-F if delta else A; k=np.arange(-20,21); g=np.exp(-.5*(k/sg)**2)
        for L in s.cr:
            L=np.array(L)-[c0,a0]; H=np.ptp(L[:,0])>np.ptp(L[:,1]); u=L[:,0] if H else L[:,1]; v=L[:,1] if H else L[:,0]; n=int(np.ptp(u))+1
            if n<8: continue
            o_=np.argsort(u); ui=np.arange(int(np.ceil(u.min())),int(u.max())+1); vi=np.interp(ui,u[o_],v[o_]); Q=[]
            sl=np.gradient(vi) if len(vi)>2 else vi*0; cs=1/np.sqrt(1+sl**2)
            for d in range(-hw,hw+1):
                y=vi+d; j=np.floor(y).astype(int); t=y-j; B=X if H else X.T; ok=(ui>=0)&(ui<B.shape[1])&(j>=0)&(j+1<B.shape[0]); q=np.full(len(ui),np.nan); q[ok]=B[j[ok],ui[ok]]*(1-t[ok])+B[j[ok]+1,ui[ok]]*t[ok]
                w=~np.isnan(q); z=np.where(w,q,0); pz=np.pad(z,20,mode="constant"); pw=np.pad(w.astype(float),20,mode="constant"); nu=np.convolve(pz,g,"valid"); de=np.convolve(pw,g,"valid"); Q.append(np.where(de>1.5,nu/np.maximum(de,1e-9),np.nan))
            Q=np.array(Q)      # rows = distance from the line
            ww=np.array([1. if abs(d)<=4 else .5+.5*math.cos(math.pi*(abs(d)-4)/(hw+1-4)) for d in range(-hw,hw+1)])
            for i,x in enumerate(ui):
                lo=int(math.ceil(vi[i]-hw)); 
                for y in range(lo,lo+2*hw):
                    d=y-vi[i]+hw; m=int(d); t=d-m
                    if m<0 or m+1>=len(Q): continue
                    q=Q[m,i]*(1-t)+Q[m+1,i]*t; w=ww[m]*(1-t)+ww[m+1]*t
                    e=min(1.,(min(i,len(ui)-1-i)+1)/6.) 
                    if q!=q: continue
                    (yy,xx)=(y,x) if H else (x,y)
                    if 0<=yy<J and 0<=xx<I: acc[yy,xx]+=q*w*e; W[yy,xx]+=w*e
        m=W>0; o=F.copy(); b=np.minimum(1,W[m]); o[m]=F[m]+b*acc[m]/W[m] if delta else F[m]*(1-b)+b*acc[m]/W[m]; return o
    def mid_(s,S,N,c0):
        if s.sym and c0==0 and len(S)>6 and S[0][0]<1.2: S[0]=[0.,S[1][1]]; N[0]=N[3]*[0,1,1]; N[0]/=np.linalg.norm(N[0])+1e-9      # a line meets its mirror image on the centre line
    def sideN(s,L,dr,bev,sg=12.):
        """the settled surface direction on one side of a pressed line, evened out along it"""
        J,I=s.N0.shape[:2]; sg=30. if s.sc.name=='rear' else sg; acc=np.zeros((len(L),3)); w=np.zeros(len(L))
        for d in (1.,1.25,1.5):
            q=L+dr*(d*bev)[:,None]; i=np.round(q).astype(int); ok=(i[:,0]>=0)&(i[:,1]>=0)&(i[:,0]<I)&(i[:,1]<J); k=np.where(ok)[0]; n=s.N0[i[k,1],i[k,0]]; g=(np.abs(n).sum(1)>0)&s.M[i[k,1],i[k,0]]; acc[k[g]]+=n[g]; w[k[g]]+=1
        st=np.hypot(*np.diff(L,axis=0).T).mean(); h=int(3*sg/st); g=np.exp(-.5*(np.arange(-h,h+1)*st/sg)**2); a=np.stack([np.convolve(np.pad(acc[:,k],h),g,"valid") for k in range(3)],1); return a/(np.linalg.norm(a,axis=1)[:,None]+1e-9)
    def refine(s,l,tol=.0022):
        """Split outline edges wherever the real surface leaves the straight line between two points."""
        out=[]
        def rec(p,q,d):
            n=max(2,int(np.hypot(*(q-p))/2)); t=np.linspace(0,1,n+1)[1:-1]
            if d>6 or not len(t): return []
            X=p+(q-p)*t[:,None]; z=bil(s.r,X[:,0],X[:,1]); a,b=bil(s.r,np.array([p[0],q[0]]),np.array([p[1],q[1]]))
            e=np.abs(z-(a+(b-a)*t)); k=int(e.argmax())
            if e[k]<tol or np.hypot(*(q-p))<5: return []
            return rec(p,X[k],d+1)+[X[k]]+rec(X[k],q,d+1)
        for p,q in zip(l,np.roll(l,-1,0)): out+=[p]+rec(p,q,0)
        return np.array(out)
    def nfield(s,ext,sig):
        """Surface normal per pixel, then an edge-aware blur: flats go smooth, real creases stay crisp."""
        J,I=s.r.shape; a,_,c,_=s.box; yy,xx=np.mgrid[0:J,0:I]; U=s.sc.u[0]+(xx+c)*s.sc.h; V=s.sc.v[0]+(yy+a)*s.sc.h
        p=s.sc.pos(U,V,np.nan_to_num(s.rn if s.smooth else s.r)); n=np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0)); n/=np.linalg.norm(n,axis=2)[...,None]+1e-12
        _,d=s.sc.fn(U,V); n*=np.where((n*d).sum(2)<0,-1,1)[...,None]; ok=ext&~np.isnan(s.r); n[~ok]=0
        g=s.gd&(np.abs(s.N0).sum(2)>0)&(not s.own); n[g]=s.N0[g]
        if not s.gd.all() and not s.own:   # carry the measured direction a little way out, so seams and edges shade cleanly
            bad=ok&~g; nr=bad&dil(g,14); k_=[inpaint(np.where(g,n[...,k],np.nan),nr,40) for k in range(3)]; q_=np.stack(k_,-1); w_=(nr&~np.isnan(q_[...,0]))[...,None]; n=np.where(w_,q_,n); n/=np.linalg.norm(n,axis=2)[...,None]+1e-12
        if s.sym and c==0: n[:,0,0]=0   # the centreline faces straight ahead
        def nb(dj,di):
            q=np.stack([shift(n[...,k],dj,di,0.) for k in range(3)],-1)
            if s.sym and c==0 and di>0: q[:,:di]=n[:,di:0:-1]*[-1,1,1]   # mirror across the centreline
            return q
        n=np.stack([np.nan_to_num(med(np.where(ok,n[...,k],np.nan),2)) for k in range(3)],-1); n/=np.linalg.norm(n,axis=2)[...,None]+1e-12
        # neighbours count only in opposite pairs, so a steady curve is never biased, not even next to an edge
        for st in ((1,2,1) if s.smooth else (1,2,3,1,2,4,6,9,13,18,12,8,5,3,2,1,1)):
            acc=n.copy(); w=ok.astype(float)
            for dj,di in ((st,0),(0,st),(st,st),(st,-st)):
                q=nb(dj,di); p_=nb(-dj,-di); ok2=(np.abs(q).sum(2)>0)&(np.abs(p_).sum(2)>0)
                d1=np.maximum(0,1-(q*n).sum(2)); d2=np.maximum(0,1-(p_*n).sum(2)); g=np.exp(-(d1+d2)/((.0025 if s.cr is not None else .5) if s.smooth else sig))*ok2
                acc+=(q+p_)*g[...,None]; w+=2*g
            n=acc/(np.linalg.norm(acc,axis=2)[...,None]+1e-12)
        for st in (1,2,3)[:s.soft]:   # give panel creases a small pressed radius
            acc=n*2
            for d in ((st,0),(-st,0),(0,st),(0,-st)): q=nb(*d); acc+=np.where((np.abs(q).sum(2)>0)[...,None],q,n)
            n=acc/(np.linalg.norm(acc,axis=2)[...,None]+1e-12)
        return n
    def world(s,P):
        x,y=P[:,0],P[:,1]; a,_,c,_=s.box; return s.sc.pos(s.sc.u[0]+(x+c)*s.sc.h,s.sc.v[0]+(y+a)*s.sc.h,bil(s.r,x,y))
    def normal(s,P,e=1.6):
        n=np.stack([bil(s.nf[...,k],P[:,0],P[:,1]) for k in range(3)],-1)
        if s.sym: n[P[:,0]+s.box[2]<=1e-6,0]=0
        return n/(np.linalg.norm(n,axis=1)[:,None]+1e-12)
    def inside(s,V,F):
        C=V[np.array(F)].mean(1); c=np.zeros(len(F),bool)
        for l in s.L:
            for (x0,y0),(x1,y1) in zip(l,np.roll(l,-1,0)):
                if y0==y1: continue
                t=((y0>C[:,1])!=(y1>C[:,1])); c^=t&(C[:,0]<(x1-x0)*(C[:,1]-y0)/(y1-y0)+x0)
        return [f for f,k in zip(F,c) if k]
    def crease(s,lines,k=5,win=5,step=9,rows=(-5,0,5)):
        """Points laid in neat rows along a measured crease (chart coords), so triangles follow it instead of sawing across."""
        a,_,c0,_=s.box; J,I=s.r.shape; h=s.sc.h; c=np.abs(shift(s.r,k,0,np.nan)-2*s.r+shift(s.r,-k,0,np.nan)); c=np.nan_to_num(c); out=[]; inn=ero(s.M,3,edge=False)
        for L in lines:
            L=np.array(L); x0,x1=(L[0,0]-s.sc.u[0])/h-c0,(L[-1,0]-s.sc.u[0])/h-c0; xs=np.arange(max(x0,0),min(x1,I-1)).astype(int); y=[]
            for i in xs:
                j=int(round((np.interp(s.sc.u[0]+(i+c0)*h,L[:,0],L[:,1])-s.sc.v[0])/h-a)); lo=max(j-win,0); q=c[lo:j+win+1,i]; y.append(float((q*np.arange(lo,lo+len(q))).sum()/q.sum()) if q.sum()>0 else j)
            y=np.array(y); w=15; y=np.convolve(np.pad(y,w,mode="edge"),np.ones(2*w+1)/(2*w+1),"valid")
            if s.sym and c0==0 and L[0,0]==0:   # give the centreline the same rows of points
                for d in rows:
                    v=float(y[w])+d
                    for q,l in enumerate(s.L):
                        for e in range(len(l)):
                            a_,b_=l[e],l[(e+1)%len(l)]
                            if a_[0]<=1e-6 and b_[0]<=1e-6 and min(a_[1],b_[1])+1<v<max(a_[1],b_[1])-1: s.L[q]=np.insert(l,e+1,[0.,v],0); break
            for n in range(0,len(xs),step):
                for d in rows:
                    p=(float(xs[n]),float(y[n]+d)); 
                    if 0<=int(p[1])<J and inn[int(p[1]),int(p[0])]: out.append(p)
        return np.array(out).reshape(-1,2)
    def cornern(s,V,T):
        T=np.array(T); nv=s.normal(V)[T]
        if not s.cr: return nv
        if s.smooth:      # corners on the bevel rows take the direction measured there
            if not hasattr(s,"near"):
                J,I=s.r.shape; cm=np.zeros((J,I),bool); a0,_,c0,_=s.box
                for L in s.cr:
                    L=np.array(L)-[c0,a0]; L=np.vstack([L[:-1]+(L[1:]-L[:-1])*t for t in np.linspace(0,1,7)[:-1]]); q=np.round(L).astype(int); q=q[(q[:,0]>=0)&(q[:,1]>=0)&(q[:,0]<I)&(q[:,1]<J)]; cm[q[:,1],q[:,0]]=True
                s.near=dil(cm,6)
            J,I=s.r.shape; i=np.clip(np.round(V).astype(int),0,[I-1,J-1]); nr=s.near[i[:,1],i[:,0]][T]; o=np.where(nr[...,None],nv,s._cn(V,T,nv))
            RK_=list(s.rk or {}); RN_=[np.array(x) for x in (s.rk or {}).values()]; nz_=dil(s.near,4); nrv=nz_[i[:,1],i[:,0]]&~s.KN[i[:,1],i[:,0]]
            for k,v in enumerate(V):
                q=s.rk.get((round(float(v[0]),2),round(float(v[1]),2))) if s.rk else None
                if q is None and s.rk and nrv[k]:      # a free corner close to a fold leans to the direction of its own side
                    mid=s.sym and s.box[2]==0 and v[0]<.5; vx=8. if mid else v[0]; d,j=min((math.hypot(vx-a,v[1]-b),n) for n,(a,b) in enumerate(RK_)); w=min(max((d-2.)/7.,0),1); n0=nv[T==k]
                    if w<1 and len(n0): q=RN_[j]*(1-w)+n0[0]*w; q=q*[0,1,1] if mid else q; q=q/np.linalg.norm(q)
                if q is not None: o[T==k]=q
            return o
        if not hasattr(s,"cb"):   # shading right beside a crease is taken from its own side: fill a 4 px band from outside, never across the line
            J,I=s.r.shape; cm=np.zeros((J,I),bool); a0,_,c0,_=s.box; Q=[]
            for L in s.cr:
                L=np.array(L)-[c0,a0]; L=np.vstack([L[:-1]+(L[1:]-L[:-1])*t for t in np.linspace(0,1,7)[:-1]]); Q.append(L); q=np.round(L).astype(int); q=q[(q[:,0]>=0)&(q[:,1]>=0)&(q[:,0]<I)&(q[:,1]<J)]; cm[q[:,1],q[:,0]]=True
            cm|=shift(cm,1,0,False); band=dil(cm,4); kn=~band; nf=np.where(kn[...,None],s.nf,0.); w=kn.astype(float)
            for _ in range(9):
                a_=nf*0; b_=w*0
                for d in ((1,0),(-1,0),(0,1),(0,-1)): a_+=np.stack([shift(nf[...,k],*d,0.) for k in range(3)],-1); b_+=shift(w,*d,0.)
                new=(w==0)&(b_>0)&~cm; nf[new]=a_[new]/b_[new][:,None]; w[new]=1
            s.cb=np.where((w>0)[...,None],nf,s.nf); from mathutils.kdtree import KDTree; P=np.vstack(Q) if Q else np.zeros((0,2)); s.ck=KDTree(len(P)); [s.ck.insert((*p,0),i) for i,p in enumerate(P)]; s.ck.balance(); s.cq=len(P)
        if s.cq:
            base=s._cn(V,T,nv); C=V[T].mean(1); out=base.copy()
            for k,t in enumerate(T):
                pc,_,dc=s.ck.find((*C[k],0)); d=C[k]-np.array(pc[:2])
                for m in range(3):
                    if dc<.05 or s.ck.find((*V[t[m]],0))[2]>4: continue
                    p=V[t[m]]; pn=np.array(s.ck.find((*p,0))[0][:2]); q=pn+d/dc*4.2 if s.ck.find((*p,0))[2]<1.2 else p+(C[k]-p)*.3; n=np.array([bil(s.cb[...,j],q[:1],q[1:])[0] for j in range(3)]); ln=np.linalg.norm(n); ln>.5 and out.__setitem__((k,m),n/ln)
            return out
        return s._cn(V,T,nv)
    def _cn(s,V,T,nv):
        C=V[T].mean(1)[:,None]; A=V[T]; D=C-A; ln=np.hypot(D[...,0],D[...,1])[...,None]; q=A+D*np.minimum(.62,6./(ln+1e-9)); nq=s.normal(q.reshape(-1,2)).reshape(-1,3,3)
        return np.where(((nq*nv).sum(-1)>.9975)[...,None],nv,nq)
    def tri(s,err=.0012,maxt=4000,grid=None):
        s.nerr=.05 if s.own else NERR; nf2=s.nf[::2,::2]
        cr=s.crease(s.ridge) if s.ridge else None
        LL=s.L
        if s.sym and s.box[2]==0 and s.cr:      # where a pressed line meets its mirror image, the outline has no corner of its own
            yc=[float(np.array(L)[np.abs(np.array(L)[:,0]).argmin(),1]-s.box[0]) for L in s.cr if np.abs(np.array(L)[:,0]).min()<1.5]; LL=[]
            for l in s.L:
                l=np.array(l); n=len(l); keep=[not(l[i][0]<.5 and l[i-1][0]<.5 and l[(i+1)%n][0]<.5 and any(abs(l[i][1]-y)<7 for y in yc)) for i in range(n)]; LL.append(l[keep])
        pts=np.vstack(LL); ed=[]; o=0
        for l in LL: k=len(l); ed+=[(o+i,o+(i+1)%k) for i in range(k)]; o+=k
        J,I=s.M.shape; extra=np.zeros((0,2)); inner=ero(s.M,3,edge=False); CP=[]; ced=[]
        a_,_,c_,_=s.box; s.cs=bool(s.cr); inn2=ero(s.M,2,edge=bool(s.sym and c_==0)); inn7=ero(s.M,8,edge=bool(s.sym and c_==0))
        ROW=[]; tk=[]; FAR=[]
        CRS=[np.array(L) for L in (s.cr or [])]
        for li,L in enumerate(CRS):      # two rows, one either side of every line: a pressed line has a small radius
            L=np.array(L); t=np.gradient(L,axis=0); t/=np.hypot(*t.T)[:,None]+1e-9; nn_=np.stack([-t[:,1],t[:,0]],1)
            oth=[M for k,M in enumerate(CRS) if k!=li]; bev=np.full(len(L),BEV)
            if oth: OT=np.vstack(oth); dd=np.array([np.hypot(OT[:,0]-x,OT[:,1]-y).min() for x,y in L]); bev=np.clip(.34*dd,.7,BEV); h=np.ones(9)/9; bev=np.convolve(np.pad(np.array([bev[max(i-6,0):i+7].min() for i in range(len(L))]),4,mode="edge"),h,"valid")
            for sg_ in (-1,1): ROW.append((L+nn_*(sg_*bev)[:,None],s.sideN(L-[c_,a_],nn_*sg_,bev)))
            if s.smooth:      # a further row on either side, where the settled surface takes over: keeps the change of shading straight
                for sg_ in (-1,1):
                    Q=L+nn_*sg_*9.; far=np.ones(len(L),bool) if not oth else np.array([np.hypot(OT[:,0]-x,OT[:,1]-y).min()>6. for x,y in Q]); q=np.clip(Q-[c_,a_],0,[I-1.01,J-1.01]); FAR.append((Q,s.normal(q)*far[:,None],far))
        s.rk={}
        for L,RN,FR in [(l,r,None) for l,r in ROW]+FAR:
            L=np.array(L)-[c_,a_]; ok=np.array([0<=x<I and 0<=y<J and inn2[int(min(max(y,0),J-1)),int(min(max(x,0),I-1))] for x,y in L]); i=0
            if tk: TK=np.vstack(tk); ok&=np.array([np.min(np.hypot(TK[:,0]-x,TK[:,1]-y))>1.1 for x,y in L])
            if FR is not None: ok&=FR&np.array([0<=x<I and 0<=y<J and inn7[int(min(max(y,0),J-1)),int(min(max(x,0),I-1))] for x,y in L])&((np.min([np.hypot(L[:,0]-t[0],L[:,1]-t[1]) for t in TK],axis=0)>3.5) if tk else True)
            if ok.any(): tk.append(L[ok])
            while i<len(L):
                if not ok[i]: i+=1; continue
                j=i
                while j+1<len(L) and ok[j+1]: j+=1
                if j-i>=5:
                    S_=L[i:j+1].copy(); RS=RN[i:j+1].copy(); s.mid_(S_,RS,c_); idx=dp(S_,.45); G=[]
                    for a,b in zip(idx[:-1],idx[1:]):
                        m=max(1,int(math.ceil((b-a)*np.hypot(*(S_[1]-S_[0]))/22))); G+=[a+int((b-a)*t/m) for t in range(m)]
                    G.append(idx[-1]); [s.rk.__setitem__((round(float(S_[g][0]),2),round(float(S_[g][1]),2)),RS[g]) for g in G if RS[g]@RS[g]>.5]; G=[S_[g] for g in G]; b0=len(CP); CP+=G; ced+=[(b0+k,b0+k+1) for k in range(len(G)-1)]
                i=j+1
        nb_=len(pts)
        if CP: pts=np.vstack([pts,np.array(CP)]); ed=ed+[(nb_+a,nb_+b) for a,b in ced]
        if grid:
            g=grid/s.sc.h; yy,xx=np.mgrid[g/2:J:g,g/2:I:g]; q=np.c_[xx.ravel(),yy.ravel()]; q=q[inner[q[:,1].astype(int),q[:,0].astype(int)]]; extra=q
        if s.ridge: extra=np.vstack([extra,cr])
        yy,xx=np.mgrid[0:J:2,0:I:2]; J2,I2=yy.shape; rs=s.r[::2,::2]; ins=inner[::2,::2]
        cosk=np.ones((J,I)) 
        nn=s.nf; bend=np.zeros((J,I))   # ask for a closer fit along creases, so their highlights run straight
        for d in ((4,0),(0,4)): bend=np.maximum(bend,1-(shift(nn[...,0],*d,0)*nn[...,0]+shift(nn[...,1],*d,0)*nn[...,1]+shift(nn[...,2],*d,0)*nn[...,2]))
        wt=np.where(dil(bend>.05,2),2.2,1.)[::2,::2]
        for rnd in range(14):
            A=np.vstack([pts,extra]); V,E,Fc,ov,_,_=delaunay_2d_cdt([Vector(p) for p in A],ed,[],3,1e-5)
            V=np.array([tuple(v) for v in V]); F=[f for f in Fc if len(f)==3]; F=s.inside(V,F)
            z=bil(s.r,V[:,0],V[:,1]); Z=np.full((J2,I2),np.nan); nc_=s.cornern(V,F) if s.smooth else None; AE=np.zeros((J2,I2)); tid=np.full((J2,I2),-1)
            for k,(a,b,c) in enumerate(F):
                p,q,w=V[a],V[b],V[c]; x0=max(int(min(p[0],q[0],w[0])/2),0); x1=min(int(max(p[0],q[0],w[0])/2)+2,I2); y0=max(int(min(p[1],q[1],w[1])/2),0); y1=min(int(max(p[1],q[1],w[1])/2)+2,J2)
                if x1<=x0 or y1<=y0: continue
                X=xx[y0:y1,x0:x1]; Y=yy[y0:y1,x0:x1]; D=(q[0]-p[0])*(w[1]-p[1])-(w[0]-p[0])*(q[1]-p[1])
                if abs(D)<1e-9: continue
                l1=((X-p[0])*(w[1]-p[1])-(w[0]-p[0])*(Y-p[1]))/D; l2=((q[0]-p[0])*(Y-p[1])-(X-p[0])*(q[1]-p[1]))/D; l0=1-l1-l2
                t=(l0>=-1e-6)&(l1>=-1e-6)&(l2>=-1e-6); zz=l0*z[a]+l1*z[b]+l2*z[c]
                Z[y0:y1,x0:x1][t]=zz[t]
                if s.smooth:
                    nn_=l0[...,None]*nc_[k,0]+l1[...,None]*nc_[k,1]+l2[...,None]*nc_[k,2]; nn_/=np.linalg.norm(nn_,axis=2)[...,None]+1e-12; AE[y0:y1,x0:x1][t]=np.linalg.norm(nn_-nf2[y0:y1,x0:x1],axis=2)[t]
                tid[y0:y1,x0:x1][t]=k
            e=np.where(ins,np.maximum(np.abs(Z-rs)*(1 if s.smooth else wt),AE/s.nerr*err),0); e=np.nan_to_num(e)
            if s.smooth and s.cr and hasattr(s,'near'): e=np.where(s.near[::2,::2],0,e)
            if e.max()<err or len(F)>=maxt: break
            o_=np.argsort(-e.ravel()); seen=set(); new=[]; cap=min(400,max(1,(maxt-len(F))//2))
            for k in o_[:60000]:
                j,i=divmod(int(k),I2)
                if e[j,i]<err: break
                t=tid[j,i]
                if t in seen: continue
                seen.add(t); new.append((2*i,2*j))
                if len(new)>=cap: break
            if not new: break
            extra=np.vstack([extra,new])
        s.V=V; s.F=F; s.emax=float(e.max()); return V,F
class Mesh:
    """Triangle soup with authored normals, per part name."""
    def __init__(s): s.v=[];s.n=[];s.f=[]
    def add(s,v,n,f,mirror=True):
        b=len(s.v); s.v+=[tuple(x) for x in v]; s.f+=[tuple(i+b for i in t) for t in f]; s.n+=[tuple(x) for x in n]
        if mirror:
            b=len(s.v); s.v+=[(-x,y,z) for x,y,z in v]; o=0
            for t in f:
                k=len(t); s.f.append(tuple(i+b for i in reversed(t))); s.n+=[(-x,y,z) for x,y,z in reversed([tuple(q) for q in n[o:o+k]])]; o+=k
    def obj(s,name,mat):
        me=bpy.data.meshes.new(name); me.from_pydata(s.v,[],s.f); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.update()
        if s.n: me.normals_split_custom_set(s.n)
        o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat); return o
    def ntri(s): return sum(len(f)-2 for f in s.f)
def smooth_n(n,fix):
    """Average the fold direction along the outline, but not across real corners."""
    for _ in range(16):
        a=np.roll(n,1,0); b=np.roll(n,-1,0); wa=((a*n).sum(1)>-.2)[:,None]; wb=((b*n).sum(1)>-.2)[:,None]
        n=n+.5*wa*(a-n)*.5+.5*wb*(b-n)*.5; n/=np.linalg.norm(n,axis=1)[:,None]+1e-12
    return n
def emit(M,p,err,maxt,flange=.012,grid=None,flange_skip=None,lift=0.):
    """Surface + a folded return edge all round (so shut gaps have depth and nothing is paper thin)."""
    V,F=p.tri(err,maxt,grid); P=p.world(V); N=p.normal(V); P=P+N*lift
    G=[]
    for a,b,c in F:
        n=np.cross(P[b]-P[a],P[c]-P[a]); G.append((a,b,c) if (n*(N[a]+N[b]+N[c])).sum()>0 else (a,c,b))
    T=np.array(G); C=V[T].mean(1)[:,None]; A=V[T]; D=C-A; ln=np.hypot(D[...,0],D[...,1])[...,None]
    q=(A+D*np.minimum(1,np.minimum(3.5,.6*ln)/(ln+1e-9))).reshape(-1,2); nq=p.normal(q,1.2); nv=p.normal(V)[T.reshape(-1)]; M.add(P,p.cornern(V,T).reshape(-1,3) if p.smooth else np.where(((nq*nv).sum(1)>(.90 if p.soft else .975))[:,None],nv,nq),G)   # one shared direction per corner, split only at real creases
    if flange:
        for l in p.L:
            A=p.world(l); n=p.normal(l); n=smooth_n(n,p.sym and l[:,0]<=1e-6); A=A+n*lift; k=len(l); B=A-n*flange
            w=np.roll(A,-1,0)-A; w/=np.linalg.norm(w,axis=1)[:,None]+1e-12; side=np.cross(w,n)
            inn=p.world(inset(l,1.5,p.sym))-A+n*lift
            if (inn*side).sum()>0: side=-side
            vn=lambda p_,q_: (lambda m: m/np.linalg.norm(m))(side[p_]+side[q_]) if (side[p_]*side[q_]).sum()>.8 else side[p_]   # smooth along the fold, sharp at corners
            v=[];nn=[];f=[]
            for i in range(k):
                j=(i+1)%k
                if p.sym and l[i,0]<=1e-6 and l[j,0]<=1e-6: continue
                b=len(v); v+=[A[i],A[j],B[j],B[i]]; ni,nj=vn(i,i-1),vn(i,j); nn+=[ni,ni,nj,ni,nj,nj]; f+=[(b,b+3,b+2),(b,b+2,b+1)]
            v=np.array(v)
            if not len(v): continue
            # outward = away from the panel interior
            a0=np.cross(v[f[0][1]]-v[f[0][0]],v[f[0][2]]-v[f[0][0]])
            if (a0*nn[0]).sum()<0: f=[(a,c,b) for a,b,c in f]; nn=[nn[q] for e in range(0,len(nn),3) for q in (e,e+2,e+1)]
            M.add(v,nn,f)
    return P,N
