# trace.py D chart.. : find pressed lines in the measured surface direction, link them into chains, save cache/cr_<chart>.npz and a numbered picture
import sys
D,*CS=sys.argv[sys.argv.index("--")+1:]; W=D+"/cache"
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json"))
def jm(n,L,g=2):
    J=np.zeros(L.shape); Dr=np.zeros(L.shape,int)
    for k,d in enumerate(((g,0),(0,g),(g,g),(g,-g))):
        a=np.stack([shift(n[...,i],*d,0.) for i in range(3)],-1); b=np.stack([shift(n[...,i],-d[0],-d[1],0.) for i in range(3)],-1)
        q=(np.abs(a).sum(2)>0)&(np.abs(b).sum(2)>0)&(shift(L,*d,-1)==L)&(shift(L,-d[0],-d[1],-1)==L); v=np.where(q,np.degrees(np.arccos(np.clip((a*b).sum(2),-1,1))),0); m=v>J; J[m]=v[m]; Dr[m]=k
    return J,Dr
def wh(q,lam=60.):
    n=len(q); X=np.arange(q[0,0],q[-1,0]+1); Y=np.interp(X,q[:,0],q[:,1]); m=np.interp(X,q[:,0],q[:,2]); n=len(X); D2=np.diff(np.eye(n),2,axis=0)
    w=np.ones(n)
    for _ in range(3): Z=np.linalg.solve(np.diag(w)+lam*D2.T@D2,w*Y); w=1/(1+((Y-Z)/.9)**2)
    a=(Z[6]-Z[0])/6; b=(Z[-1]-Z[-7])/6; e=np.arange(1,5)
    return np.c_[np.r_[X[0]-e[::-1],X,X[-1]+e],np.r_[Z[0]-a*e[::-1],Z,Z[-1]+b*e],np.r_[m[:1].repeat(4),m,m[-1:].repeat(4)]]
for c in CS:
    s=Scan(W,c,names); PN=[i for i,n in enumerate(names) if n in ("shell","bumpF","bumpR","doorF","doorR","fender","hood","roof","lidT","lidB","skirt")]; L=np.where(np.isin(s.L,PN),s.L,-1)
    J,Dr=jm(s.N,L); JJ,II=J.shape; OUT=[]
    for ax in (0,1):     # ax 0: lines running along u ; 1: along v
        A=J if ax==0 else J.T; n=A.shape[0]; act=[]; done=[]
        T=6.5
        for i in range(A.shape[1]):
            col=A[:,i]; pk=[]
            cand=np.where(col>T)[0]
            for j in cand:
                a,b=max(j-3,0),min(j+4,n)
                if col[j]>=col[a:b].max() and (not pk or j-pk[-1][0]>3): w=col[max(j-2,0):j+3]; pk.append((float((w*np.arange(max(j-2,0),max(j-2,0)+len(w))).sum()/w.sum()),col[j]))
            used=set(); na=[]
            for ch in act:
                y=ch[-1][1]+(ch[-1][1]-ch[-8][1])/7*(i-ch[-1][0]) if len(ch)>8 else ch[-1][1]; best=min(((abs(p[0]-y),k) for k,p in enumerate(pk) if k not in used),default=(9,0))
                if best[0]<2.2: used.add(best[1]); ch.append((i,pk[best[1]][0],pk[best[1]][1])); na.append(ch)
                elif i-ch[-1][0]<9: na.append(ch)
                else: done.append(ch)
            act=na+[[(i,*p)] for k,p in enumerate(pk) if k not in used]
        done+=act
        for ch in done:
            if len(ch)<24: continue
            q=np.array(ch); sl=np.abs(np.polyfit(q[:,0],q[:,1],1)[0])
            if sl>1.15: continue
            q=q[:,:3].copy(); q=wh(q,dict(side=4000.,rear=300.,front=1500. if len(q)>150 else 200.).get(c,60.)); P=q[:,:2] if ax==0 else q[:,1::-1]; OUT.append((P,float(np.median(q[:,2])),ax))
    OUT.sort(key=lambda x:-len(x[0])*x[1]); OUT=OUT[:90]; kp=[]; occ=np.zeros((JJ,II),bool); brd=dil(L<0,3) if c!='side' else dil(L<0,4)
    for P,m,ax in OUT:
        ij=np.clip(np.round(P).astype(int),0,[II-1,JJ-1]); 
        if (occ[ij[:,1],ij[:,0]]).mean()>.4 or brd[ij[:,1],ij[:,0]].mean()>.45: continue
        kp.append((P,m,ax)); o=np.zeros_like(occ); o[ij[:,1],ij[:,0]]=True; occ|=dil(o,1)
    OUT=kp
    img=np.zeros((JJ,II,4),np.float32); img[...,3]=1; img[...,:3]=np.clip(J/25,0,1)[...,None]; img[L<0,:3]=(.1,.1,.25); rng=np.random.RandomState(2)
    sv={}
    for k,(P,m,ax) in enumerate(OUT):
        col=rng.rand(3)*.6+.4
        for x,y in P: img[min(max(int(round(y)),0),JJ-1),min(max(int(round(x)),0),II-1),:3]=col
        sv[f"c{k}"]=P; uv=lambda p:(round(float(s.u[0]+p[0]*s.h),3),round(float(s.v[0]+p[1]*s.h),3)); print("CR",c,k,"HV"[ax],len(P),f"{m:.0f}deg",uv(P[0]),uv(P[len(P)//2]),uv(P[-1]))
    np.savez(f"{W}/cr_{c}.npz",**sv)
    im=bpy.data.images.new("l",II,JJ); im.pixels.foreach_set(img.ravel()); im.scale(II*2 if II<900 else II,JJ*2 if II<900 else JJ); im.filepath_raw=f"{W}/cr_{c}.png"; im.file_format="PNG"; im.save()
