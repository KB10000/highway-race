"""Class-A style surface: the smoothest sheet through the measurements, not a copy of the reference's flat facets."""
def coarse(A,G,q):
    J,I=A.shape; j,i=J//q,I//q; a=np.where(G,A,0)[:j*q,:i*q].reshape(j,q,i,q).sum((1,3)); n=G[:j*q,:i*q].reshape(j,q,i,q).sum((1,3)).astype(float)
    return np.where(n>0,a/np.maximum(n,1),np.nan),n/(q*q)
def fitfield(r,good,dom,h,sym=False,lu=600.,lv=60.,thr=.0045,q=3,it=900,floor=.02,crm=None):
    """good: trusted pixels, dom: everywhere the sheet must exist. Returns a full-resolution, curvature-continuous height map."""
    jj,ii=np.where(dom); J0,J1=max((jj.min()//q-8),0)*q,min(jj.max()+10*q,r.shape[0]); I0,I1=(0 if sym else max(ii.min()//q-8,0)*q),min(ii.max()+10*q,r.shape[1])
    R,wt=coarse(np.nan_to_num(r[J0:J1,I0:I1]),good[J0:J1,I0:I1]&~np.isnan(r[J0:J1,I0:I1]),q); D,_=coarse(dom[J0:J1,I0:I1].astype(float),dom[J0:J1,I0:I1],q); D=~np.isnan(D); D=dil(D,3)
    if sym: R=np.concatenate([R[:,::-1],R],1); wt=np.concatenate([wt[:,::-1],wt],1); D=np.concatenate([D[:,::-1],D],1)
    x=inpaint(np.where(wt>.3,R,np.nan),D&~(wt>.3),300); x=np.where(np.isnan(x),0,x); wt=np.where(wt>.3,wt,0)*D
    gy,gx=np.gradient(inpaint(np.where(D,x,np.nan),~D,0)); gr=np.nan_to_num(np.hypot(gx,gy))/(h*q); gr=sum(shift(gr,a,b,0.) for a in (-1,0,1) for b in (-1,0,1))/9; soft_=(1+gr**2)**-1.5   # at glancing angles a small surface error is a big height error
    k=3; dirs=(((0,1),lu),((1,0),lv),((1,1),.5*math.sqrt(lu*lv)),((1,-1),.5*math.sqrt(lu*lv))); L=[]
    xs=x.copy()
    Cq=np.zeros(D.shape,bool)
    if crm is not None:
        c_=crm[J0:J1,I0:I1]; j_,i_=c_.shape[0]//q,c_.shape[1]//q; Cq=c_[:j_*q,:i_*q].reshape(j_,q,i_,q).any((1,3))
        if sym: Cq=np.concatenate([Cq[:,::-1],Cq],1)
    for (a,b),lam in dirs:
        ok=D&shift(D,a,b,False)&shift(D,-a,-b,False); c=np.abs(shift(xs,a*k,b*k,np.nan)-2*xs+shift(xs,-a*k,-b*k,np.nan)); c=np.nan_to_num(c)
        c=np.where(ok,c,0); w=np.maximum(1/(1+(c/thr)**4),floor); w=np.where(Cq|shift(Cq,a,b,False)&shift(Cq,-a,-b,False),w*.0005,w); L.append((a,b,lam*w*ok*soft_))
    def A(v):
        o=wt*v+1e-7*v
        for a,b,w in L:
            e=w*(shift(v,a,b,0.)-2*v+shift(v,-a,-b,0.)); o+=shift(e,a,b,0.)-2*e+shift(e,-a,-b,0.)
        return o*D
    dg=wt+1e-7
    for a,b,w in L: dg=dg+4*w+shift(w,a,b,0.)+shift(w,-a,-b,0.)
    b_=wt*np.nan_to_num(R); e=b_-A(x*D); z=e/dg; p=z.copy(); rz=(e*z).sum(); r0=rz; x=x*D
    for n in range(it):
        Ap=A(p); al=rz/(p*Ap).sum(); x+=al*p; e-=al*Ap; z=e/dg; rn=(e*z).sum()
        if rn<1e-9*r0: break
        p=z+rn/rz*p; rz=rn
    dev=np.abs(x-R)[wt>0]; X=extrap(np.where(D,x,np.nan),dil(D,4),2); X=inpaint(X,np.isnan(X),0); X=np.nan_to_num(X)
    if sym: X=X[:,X.shape[1]//2-4:]   # keep four mirrored cells so the spline is even across the middle
    # cubic B-spline evaluation
    def basis(t): return (1-t)**3/6,(3*t**3-6*t*t+4)/6,(-3*t**3+3*t*t+3*t+1)/6,t**3/6
    def up(M,n,off):
        c=(np.arange(n)-(q-1)/2)/q+off; i=np.floor(c).astype(int); t=c-i; B=basis(t); return sum(B[m][:,None]*M[np.clip(i-1+m,0,len(M)-1)] for m in range(4))
    F=up(X,J1-J0,0); F=up(F.T,I1-I0,4 if sym else 0).T
    if crm is not None:   # next to a crease: straight-line interpolation, so the fold stays a fold
        def lin(M,n,off): c=(np.arange(n)-(q-1)/2)/q+off; i=np.floor(c).astype(int); t=(c-i)[:,None]; return (1-t)*M[np.clip(i,0,len(M)-1)]+t*M[np.clip(i+1,0,len(M)-1)]
        Fl=lin(X,J1-J0,0); Fl=lin(Fl.T,I1-I0,4 if sym else 0).T; c1=crm[J0:J1,I0:I1]; w=sum(dil(c1,k).astype(float) for k in (3,4,5,6,7))/5; F=F*(1-w)+Fl*w
    out=np.full(r.shape,np.nan); out[J0:J1,I0:I1]=F; Du=np.zeros(r.shape,bool); d=np.repeat(np.repeat(D[:,D.shape[1]//2:] if sym else D,q,0),q,1); Du[J0:J0+d.shape[0],I0:I0+d.shape[1]]=d; out[~Du]=np.nan
    return out,n,float(np.percentile(dev,50)*1000),float(np.percentile(dev,95)*1000),float(dev.max()*1000)
