# surround.py: black frame round the side windows: an even strip whose sections are measured in the scan
tag("p_surround"); R=RSCAN_; SS=Scan(W,"side",LB_); _m=dil(ero(SS.mask("surr"),0),1); _sh=SS.mask("shell"); _in=~SS.mask("surr","shell","beltF","beltR")
J_,I__=np.where(_m&dil(_sh,2)); P=np.stack([I__,J_],1).astype(float)      # pixels next to the body colour
c0=np.array([P[:,0].mean(),P[:,1].min()+20.]); lab_,k_=comps(dil(_m&dil(_sh,2),2)); n_=np.bincount(lab_.ravel()); n_[0]=0; P=P[lab_[J_,I__]==n_.argmax()]
i0=int(P[:,0].argmin()); left=np.ones(len(P),bool); cur=P[i0]; path=[cur]      # walk along the edge from the front foot
while True:
    d=np.linalg.norm(P-cur,axis=1); left&=d>5.; dd=np.where(left,d,9e9); j=int(dd.argmin())
    if dd[j]>16: break
    cur=P[j]; path.append(cur)
path=np.array(path); say("window edge",len(path),[round(float(SS.u[0]+p[0]*SS.h),2) for p in path[[0,-1]]])
def sm1(a,n=6,ends=True):
    a=np.array(a,float)
    for _ in range(n): b=a.copy(); b[1:-1]=.25*a[:-2]+.5*a[1:-1]+.25*a[2:]; a=b
    return a
path=sm1(path,3); Q=resample(np.c_[path[:,0],path[:,0]*0,path[:,1]],92,False)[:,[0,2]]; T=np.gradient(Q,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N2=np.stack([T[:,1],-T[:,0]],1)      # to the inside of the window
WI=[]
surr=SS.mask("surr")
for q,n in zip(Q,N2):
    w=0
    for s_ in np.arange(2,40,.5):
        i,j=int(round(q[0]+n[0]*s_)),int(round(q[1]+n[1]*s_))
        if not(0<=j<surr.shape[0] and 0<=i<surr.shape[1]): break
        if surr[j,i]: w=s_
        elif s_-w>3: break
    WI.append(max(w,3.))
med=lambda a,k:np.array([np.median(a[max(0,i-k):i+k+1]) for i in range(len(a))]); WI=sm1(med(np.array(WI),4),8); say("frame width mm",(WI[::12]*2.5).round(0).tolist())
_r=np.where(surr,SS.r,np.nan); _r=inpaint(_r,np.isnan(_r)&dil(surr,8),40)
def at(p): 
    i,j=p; i0,j0=int(i),int(j); a,b=i-i0,j-j0; g=_r[j0:j0+2,i0:i0+2]; r=float(np.nansum(g*np.array([[(1-a)*(1-b),a*(1-b)],[(1-a)*b,a*b]])*np.isfinite(g))/max(1e-9,(np.array([[(1-a)*(1-b),a*(1-b)],[(1-a)*b,a*b]])*np.isfinite(g)).sum())); return SS.pos(SS.u[0]+i*SS.h,SS.v[0]+j*SS.h,r)
FR_=(0.,.12,.35,.65,.90,1.); G=np.array([[at(q+n*(w*f)) for f in FR_] for q,n,w in zip(Q,N2,WI)])
for k in range(len(FR_)):
    for c_ in range(3): G[:,k,c_]=sm1(med(G[:,k,c_],2) if c_==0 else G[:,k,c_],10 if c_==0 else 3+int(14*FR_[k]))
RW_=[]
for g,gn in zip(G,np.gradient(G[:,2],axis=0)):
    a=Vector(g[-1]-g[0]).normalized(); t_=Vector(gn).normalized(); nn=a.cross(t_).normalized(); nn=nn if nn.x>0 else -nn; r=[Vector(g[0])-a*.0015-nn*.012,Vector(g[0])-a*.0010-nn*.0006]+[Vector(q) for q in g[1:]]+[Vector(g[-1])+a*.0010-nn*.010]; RW_.append([tuple(x) for x in r])
bm=loft(RW_,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,44)

# door pillar cover: flat face with a raised rib down each edge, measured rows
tag("p_pillarB"); pm=ero(SS.mask("pilB"),1); rows=[j for j in range(pm.shape[0]) if pm[j].sum()>8]; lo,hi=rows[0],rows[-1]; J2=np.array(rows[2:-2]); say("pillar rows",len(rows),round(float(SS.v[0]+lo*SS.h),3),round(float(SS.v[0]+hi*SS.h),3))
ia=np.array([np.where(pm[j])[0][0]-1 for j in J2],float); ib=np.array([np.where(pm[j])[0][-1]+1 for j in J2],float); ca,cb=np.polyfit(J2,med(ia,5),2),np.polyfit(J2,med(ib,5),2); jj,ii=np.where(pm); rr=SS.r[jj,ii]; mj,mi=jj.mean(),ii.mean(); A_=lambda i,j:np.stack([np.ones_like(i),(i-mi)/50,(j-mj)/50,((j-mj)/50)**2,((j-mj)/50)**3],-1); cf=np.linalg.lstsq(A_(ii.astype(float),jj.astype(float)),rr,rcond=None)[0]; say("pillar fit mm",round(float(np.abs(A_(ii.astype(float),jj.astype(float))@cf-rr).mean()*1000),2))
RW_=[]; upj=np.sign(SS.pos(SS.u[0],SS.v[0]+SS.h,1.)[2]-SS.pos(SS.u[0],SS.v[0],1.)[2])
for j in np.linspace(lo-(9 if upj>0 else 3),hi+(3 if upj>0 else 9),15):
    a,b=np.polyval(ca,j),np.polyval(cb,j); w=b-a; row=[]
    for f,o in ((0,-.010),(0,.0002),(.02,.0014),(.075,.0014),(.095,-.0008),(.5,-.0004),(.905,-.0008),(.925,.0014),(.98,.0014),(1,.0002),(1,-.010)):
        i=np.float64(a+w*f); row.append(tuple(SS.pos(SS.u[0]+i*SS.h,SS.v[0]+j*SS.h,float(A_(i,np.float64(j))@cf)+o)))
    RW_.append(row)
bm=loft(RW_,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,34)
