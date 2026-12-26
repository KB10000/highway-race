# clean.py: tidy two places of the measured C3 scan before the panels are fitted: the plate recess of the boot lid (rebuilt from its own measured size as a clean shape) and a dent in the reference's rear bumper
import numpy as np, os, shutil
W="cache"
for n in ("trunk","rear","front"):
    if not os.path.exists(f"{W}/raw_{n}.npz"): shutil.copy(f"{W}/scan_{n}.npz",f"{W}/raw_{n}.npz")
sm=lambda t:np.clip(t,0,1)
# ---- rear bumper
z=dict(np.load(f"{W}/raw_rear.npz")); T=z["T"].astype(float); N=z["N"].astype(float); a,b,r0=12,196,143; X=np.arange(a,b+1); w=(X-a)/(b-a)
for y in range(76,139):      # the part next to the middle follows the clean row above the dent
    if T[y,b]>0 and np.isfinite(T[y,b]):
        d1=T[y,b]-T[r0,b]; S=np.arange(0,b+1)
        if abs(d1)<.2 and z["L"][r0,b]==z["L"][y,b]: T[y,S]=T[r0,S]+d1; n=np.repeat(N[y,b][None],len(S),0); n[:,0]*=N[r0,S,0]/(N[r0,b,0] or 1); N[y,S]=n/np.linalg.norm(n,axis=1)[:,None]; z["L"][y,S]=z["L"][y,b]
z["T"]=T.astype("float32"); z["N"]=N.astype("float32"); np.savez_compressed(f"{W}/scan_rear.npz",**z)
# ---- boot lid
z=dict(np.load(f"{W}/raw_trunk.npz")); T=z["T"].astype(float); L=z["L"]; I,J=np.meshgrid(np.arange(T.shape[1]),np.arange(T.shape[0])); lid=np.isin(L,(49,50))
top=np.interp(np.arange(T.shape[1]),[0,50,100,150,170],[171.5,173,176.5,179,180.5])      # underside of the chrome strip
xo=np.interp(np.arange(T.shape[0]),[60,96,100,130,160,182],[105,123,125,140,155,166])      # side edge of the recess
dx=(xo[:,None]-I)*.894; dy=J-96.; K=9.; q=np.stack([dx,dy]); sd=np.minimum(dx,dy); m=np.maximum(K-dx,0),np.maximum(K-dy,0); sd=np.where((dx<K)&(dy<K),K-np.hypot(*m),sd)      # distance inside a rounded outline
wid=np.where(dx<dy,20.,15.); wid=15+5*sm((dy-dx)/16+.5); reg=(J<198)&(J>84)&(I<262)
def fit(mask,du,dv):
    P=lambda i,j:np.stack([(i/250.)**(2*p)*((j-140)/60.)**k for p in range(du+1) for k in range(dv+1)],-1); A=P(I[mask],J[mask]); c=np.linalg.lstsq(A,T[mask],rcond=None)[0]; e=np.abs(A@c-T[mask])*1000; print("fit",mask.sum(),"mm p50 p95",np.round(np.percentile(e,[50,95]),2)); return (P(I,J)@c)
out=lid&reg&(J<top[None]+30)&((sd<-3)&(J<top[None]-2)|(J>top[None]+13)); base=fit(out,4,4); flo=fit(lid&(sd>wid+4)&(J<top[None]-3),2,3)
t=sm(sd/wid); S=1-(1-t)**2.2; S=S*sm((top[None]+2.5-J)/4.); ins=lid&(sd>0)&(J<top[None]+2.5); print("depth mm",np.round([(1000*(flo-base)[y,20]) for y in (112,130,150,170)],1)); T2=T.copy(); T2[ins]=(base+(flo-base)*S)[ins]
k=sm(np.maximum((I-225)/30.,(J-186)/10.)); near=lid&(sd<=0)&(J>80)&(J<198)&(I<255)&((J<top[None]+2.5)|(I>172)); T2[near]=(base*(1-k)+T*k)[near]
st=lid&(L!=49)&(J>=top[None]+2.5)&(J<top[None]+22)&(I<172); k=sm((J-top[None]-2.5-9)/10.); T2[st]=(base*(1-k)+T*k)[st]
ch=ins|near|st; u,v=z["u"],z["v"]; U,V=np.meshgrid(u,v); a=V/.6; r=3.0-T2; C=np.stack([U,1.75+0*U,.6+0*U],-1); D=np.stack([0*U,np.cos(a),np.sin(a)],-1); P=C+D*r[...,None]; n=np.cross(np.gradient(P,axis=1),np.gradient(P,axis=0)); n/=np.linalg.norm(n,axis=2)[...,None]+1e-12; n*=np.sign((n*D).sum(2))[...,None]; er=ch.copy()
for _ in range(2): er=er&np.roll(er,1,0)&np.roll(er,-1,0)&np.roll(er,1,1)|(er&(I==0))
N=z["N"].astype(float); N[ch]=n[ch]; z["K"]=er; z["T"]=T2.astype("float32"); z["N"]=N.astype("float32"); np.savez_compressed(f"{W}/scan_trunk.npz",**z)
# outline of the recess and the step under the strip, as fold lines
o=[]; 
for x in range(-4,124):
    pass
def ring(d,y1):      # the outline moved inwards by a share d of the wall width
    G=sd-d*wid; P=[]
    for x in range(-4,170):
        ys=np.where((G[84:181,max(x,0)]>0))[0]
        if len(ys): j=84+ys[0]; g0,g1=G[j-1,max(x,0)],G[j,max(x,0)]; P.append((x,j-1+(-g0)/(g1-g0)))
    P=[p for p in P if p[1]<112+d*8]
    for y in range(int(P[-1][1])+2,y1):
        xs=np.where(G[y,:190]>0)[0]; i=xs[-1]; g0,g1=G[y,i],G[y,i+1]; P.append((i+g0/(g0-g1),y))
    P=np.array(P); 
    for _ in range(6): P[1:-1]=.25*P[:-2]+.5*P[1:-1]+.25*P[2:]
    return P
np.savez(f"{W}/cr_recess.npz",c0=ring(0,180),c1=np.array([(x,np.interp(x,range(len(top)),top)+2.5) for x in range(-4,162)]),c2=np.array([(x,np.interp(x,range(len(top)),top)-1.5) for x in range(-4,150)]),c3=ring(.5,171),c4=ring(.98,168))

# ---- front bumper: the narrow strip between the lamp and the line under it: even out the measured directions along the line
z=dict(np.load(f"{W}/raw_front.npz")); N=z["N"].astype(float); L=z["L"]; u=z["u"]; h=u[1]-u[0]; v0=z["v"][0]; Kk=np.zeros(L.shape,bool); pts=[(.42,.504),(.5,.510),(.6,.519),(.7,.533),(.765,.542),(.85,.558),(.93,.576),(.96,.587)]
i0,i1=int(.40/h),int(.955/h); X=np.arange(i0,i1); yl=np.interp(X*h+u[0],*zip(*pts)); yl=(yl-v0)/h; lab=np.bincount(L[np.round(yl).astype(int)-8,X][L[np.round(yl).astype(int)-8,X]>=0]).argmax(); g=np.exp(-.5*(np.arange(-45,46)/16.)**2)
for d in range(3,34):
    j=np.round(yl+d).astype(int); ok=(L[j,X]==lab)&(np.abs(N[j,X]).sum(1)>0); S=np.stack([np.convolve(np.where(ok,N[j,X][:,k],0),g,"same") for k in range(3)],1); S/=np.linalg.norm(S,axis=1)[:,None]+1e-9; w=np.clip((X*h-.505)/.05,0,1)[:,None]*(1. if d<24 else max(0,(34-d)/10)); q=N[j,X]*(1-w)+S*w; q/=np.linalg.norm(q,axis=1)[:,None]+1e-9; N[j[ok],X[ok]]=q[ok]; Kk[j[ok],X[ok]]=(w[ok,0]>.02)
z["N"]=N.astype("float32"); z["K"]=Kk; np.savez_compressed(f"{W}/scan_front.npz",**z); print("front strip",int(Kk.sum()))
