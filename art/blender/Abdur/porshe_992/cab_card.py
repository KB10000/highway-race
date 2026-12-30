# cab_card.py (Porshe 992): door card from measured sections: rail, pocket, armrest, pleated insert, swell, long bright strip, sweeping pull handle
def ipm(y,T): return float(np.interp(y,[t[0] for t in T],[t[1] for t in T]))
FX=[(-.560,.690),(-.460,.652),(-.380,.641),(-.200,.643),(0,.650),(.100,.656),(.200,.669),(.300,.682),(.380,.690),(.450,.692)]
FZ=[(-.560,.470),(-.460,.424),(-.200,.425),(.150,.425),(.220,.448),(.300,.520),(.380,.615),(.450,.690)]
XN=[(-.560,.700),(-.460,.680),(-.380,.674),(-.330,.658),(-.250,.640),(-.150,.634),(0,.636),(.100,.641),(.200,.647),(.300,.657),(.400,.668),(.450,.676)]
XR=[(-.560,.706),(-.460,.686),(-.380,.683),(-.300,.692),(-.200,.702),(.050,.702),(.200,.692),(.300,.686),(.450,.680)]
XH=[(-.560,.712),(-.460,.694),(-.380,.686),(-.200,.693),(.050,.694),(.200,.691),(.300,.688),(.450,.682)]
XW=[(-.560,.712),(-.460,.692),(-.380,.681),(-.300,.676),(-.100,.671),(.100,.669),(.300,.666),(.450,.664)]
TZ_=[(-.560,.862),(-.460,.876),(-.300,.884),(0,.890),(.200,.896),(.450,.903)]
def crow(y):
    f,z=ipm(y,FX),ipm(y,FZ); n,r,h,w,t=ipm(y,XN),ipm(y,XR),ipm(y,XH),ipm(y,XW),ipm(y,TZ_); k=max(0,min(1,(.30-y)/.12))*max(0,min(1,(y+.36)/.08)); up=max(0,z-.425); pb=f+.004+k*.038; e=min(1,max(0,(.44-y)/.10))
    Z=[z,z+.040,z+.060,z+.066,max(.516,z+.070),max(.538,z+.076),max(.560,z+.082),max(.582,z+.088),max(.588,z+.092),max(.604,z+.098),.716,.748,.798,.810,t-.030,t,t-.003]
    for i in range(10,-1,-1): Z[i]=min(Z[i],Z[i+1]-.002)
    return list(zip([f,f-.007,f-.003,pb,pb,n+.006,n,n+.008,r,r+.001,h,w+.002,w,w+.012,w+.003,.709 if y>-.40 else .709+(-.40-y)*.18,.7335 if y>-.42 else .7335+(-.42-y)*.20],Z))
tag('cardF'); ys=np.r_[-.548,-.520,-.490,-.460,np.linspace(-.430,.420,28),.445]; Q=np.array([crow(y) for y in ys],float); t_=Q.copy(); t_[1:-1]=.25*Q[:-2]+.5*Q[1:-1]+.25*Q[2:]; Q=t_
for i,y in enumerate(ys):
    if y<-.250: Q[i,3:,0]=np.maximum(Q[i,3:,0],np.interp(y,[-.345,-.250],[.6745,.634]))      # room for the end of the dash
    for j in range(17): Q[i,j,0]=min(Q[i,j,0],(outx(y,max(Q[i,j,1],.36)) or .87)-(.034 if j<15 else .022))
at=lambda y,j:np.array([float(np.interp(y,ys,Q[:,j,0])),float(np.interp(y,ys,Q[:,j,1]))])
def onr(y,z,js):      # x of the card at height z between the rows js
    r=[at(y,k) for k in js]; return float(np.interp(z,[p[1] for p in r],[p[0] for p in r]))
for s in (1,-1):
    O=lambda c,s=s:Vector((-s,0,.12)); f=lambda j0,j1:[[(s*Q[i,j,0],y,Q[i,j,1]) for j in range(j0,j1+1)] for i,y in enumerate(ys)]
    skin("Interior",f(0,3),lambda c,s=s:Vector((-s,0,.6)),44); skin("Trim",f(3,4),O,44); skin("Interior",f(4,9),lambda c,s=s:Vector((-s,0,-.8 if c.z<ipm(c.y,FZ)+.05 or c.z<.552 else .9)),70); skin("DoorCards",f(9,10),O,44); skin("Interior",f(10,12),O,50); skin("Trim",f(12,14),O,30); skin("Interior",f(14,16),lambda c,s=s:Vector((-s,0,.9)),50)
    for i in (0,-1):      # closed ends back to the door skin
        y=ys[i]; e=1 if i else -1; skin("Interior",[[(s*x,y,z),(s*max((outx(y,max(z,.36)) or .87)-.026,x+.002),y,z)] for x,z in Q[i]],lambda c,e=e:Vector((0,e,0)),40)
    skin("Interior",[[(s*x,y,z) for x,z in ((.700,.800),(.700,.845),(.704,.870),(.709,.900),(.733,.900))] for y in np.linspace(.440,.525,5)],lambda c,s=s:Vector((-s,0,.6)),50)      # rail runs on to the door post
    yy=np.linspace(-.500,.425,20)      # long bright strip in the groove, light line under it
    def lay(part,j,t0,t1,Y,h):
        R=[]
        for y in Y:
            a,b=at(y,j),at(y,j+1); d=b-a; n=np.array((-d[1],d[0]))/np.linalg.norm(d); n=n if n[0]<0 else -n; p,q=a+d*t0,a+d*t1; R.append([(s*v[0],y,v[1]) for v in (p-n*.002,p+n*h,q+n*h,q-n*.002)])
        add_bm(part,loft(R),False,30)
    lay("InteriorTrim",13,.10,.55,yy,.0040); lay("Ambient",12,.45,.75,yy,.0014); lay("InteriorTrim",1,.20,.45,np.linspace(-.420,.180,14),.0016)
    for y0 in np.arange(-.250,.330,.062):      # diagonal pleats in the insert
        P=[]
        for t in np.linspace(.08,.92,6): y=y0+.075*t; p=at(y,9)*(1-t)+at(y,10)*t; P.append((s*p[0],y,p[1]))
        strips("Interior",P,(-s,0,.05),.0022,.0002,.0026)
    # release lever in its dish, on the swell
    yh=-.300; fr=lambda dy,t,h:(lambda p:(s*(p[0]-h),yh+dy,p[1]))(at(yh+dy,11)*(1-t)+at(yh+dy,12)*t)
    add_bm("Trim",loft([[fr(.052*k*math.cos(q),.50+.40*k*math.sin(q),h) for q in np.linspace(0,2*pi,28,False)] for k,h in ((1,-.001),(1,.0030),(.92,.0036),(.86,.0016))]),False,36)
    add_bm("Chrome",loft([[fr(u,.50+t,h) for t,h in ((-.14,.0020),(-.14,.0075),(0,.0110),(.14,.0075),(.14,.0020))] for u in (-.036,-.028,0,.026,.034)]),False,40)
    # sweeping pull handle: from the armrest up and forward to the swell
    P=[(at(y,k)+np.array((dx,dz)),y) for y,k,dx,dz in ((-.110,8,-.040,.004),(-.150,8,-.044,.014),(-.200,8,-.042,.034),(-.245,9,-.036,.044),(-.285,9,-.030,.072),(-.318,10,-.024,.004),(-.338,11,-.010,-.004),(-.346,11,.004,.006))]; C_=spl([(p[0],y,p[1]) for p,y in P],18); w=[.0085+.0040*math.sin(pi*i/17) for i in range(18)]
    R=[]
    for i,(p,w_) in enumerate(zip(C_,w)):
        d=np.array(C_[min(i+1,17)])-np.array(C_[max(i-1,0)]); d/=np.linalg.norm(d); a=np.array((1.,0,0)); a-=d*(a@d); a/=np.linalg.norm(a); b=np.cross(d,a); R.append([tuple((np.array(p)+a*.0065*math.cos(q)+b*w_*math.sin(q))*(s,1,1)) for q in np.linspace(0,2*pi,12,False)])
    add_bm("InteriorTrim",loft(R),False,50)
    # switch block on the armrest
    g=lambda y,t,h:(lambda p:(s*p[0],y,p[1]+h))(at(y,7)*(1-t)+at(y,8)*t)
    add_bm("Trim",loft([[g(y,t,h) for t,h in ((.12,-.003),(.12,.0040),(.86,.0040),(.86,-.003))] for y in np.linspace(-.085,.075,6)]),False,30)
    for k in range(4 if s>0 else 1): y=-.060+.034*k; add_bm("InteriorTrim",loft([[g(y+e,t,h) for t,h in ((.26,.0035),(.26,.0085),(.62,.0100),(.62,.0035))] for e in (-.011,.011)]),False,30)
    # speaker low in front, small sound slots near the mirror
    ysp,zsp=-.450,.560; onc=lambda y,z:onr(y,z,range(2,11)); xs0=min(onc(ysp+.052*math.cos(q),zsp+.052*math.sin(q)) for q in np.linspace(0,2*pi,24))-.0010
    add_bm("InteriorTrim",loft([[(s*x,ysp+r*math.cos(q),zsp+r*math.sin(q)) for q in np.linspace(0,2*pi,32,False)] for r,x in ((.0530,xs0+.022),(.0530,xs0-.0010),(.0515,xs0-.0022),(.0490,xs0-.0022))],False,False),False,40)
    add_bm("Trim",loft([[(s*x,ysp+r*math.cos(q),zsp+r*math.sin(q)) for q in np.linspace(0,2*pi,32,False)] for r,x in ((.0490,xs0-.0018),(.0300,xs0-.0040),(.0030,xs0-.0050))],False,True),False,50)
    for k in range(5): y0=-.480+.020*k; strips("Trim",[(s*(onr(y0+.016*t,.760+.030*t,(10,11,12))),y0+.016*t,.760+.030*t) for t in np.linspace(0,1,4)],(-s,0,0),.0030,.0008,.0004)
# inner shell of each door, and closed edges round it; the matching faces on the body
L=np.array(max(PD["door"]["loops"],key=len),float); L=L if L[:,0].mean()>0 else L*[-1,1,1]; L=np.array(resample(L,90),float)
cyz=L[:,1:].mean(0); A=L[:,1:]-cyz; nx=np.roll(A,-1,0)-np.roll(A,1,0); N2=np.c_[nx[:,1],-nx[:,0]]; N2/=np.linalg.norm(N2,axis=1)[:,None]; N2*=np.sign(((N2*A).sum(1)).sum())      # outwards in the side view
def ring(o,xa,xb,part,face,keep):
    P=L.copy(); P[:,1:]+=N2*o; n=len(P); X0=np.array([p[0]+(xa(p) if callable(xa) else xa) for p in P])
    for s in (1,-1):
        run=[]; 
        for i in range(n+1):
            k=i%n; ok=keep(P[k])
            if ok: run.append(k)
            if (not ok or i==n) and len(run)>1:
                R=[[(s*(X0[k]),P[k,1],P[k,2]),(s*min(X0[k]-.004,xb(P[k])),P[k,1],P[k,2])] for k in run]; c0=cyz; skin(part,R,lambda c,f=face:Vector((0,(c.y-c0[0])*f,(c.z-c0[1])*f)),50); run=[]
            elif not ok: run=[]
yr=lambda z:(lambda y:(min(y),max(y)))([a[1]+(b[1]-a[1])*(z-a[2])/(b[2]-a[2]) for a,b in zip(L,np.roll(L,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]])
R=[]
for z in np.linspace(L[:,2].min()+.022,.852,10): a,b=yr(z); R.append([((outx(v,z) or .85)-.026,v,z) for v in np.linspace(a+.014,b-.014,10)])
for s in (1,-1): skin("Interior",[[(s*x,y,z) for x,y,z in r] for r in R],lambda c,s=s:Vector((-s,0,0)),50)
for i,e in ((-1,1),(0,-1)):      # flat inner panel from the ends of the card to the edge of the door
    y0=ys[i]-e*.006; Z_=np.linspace(.440,.8585,16); rw=[]
    for z in Z_:
        lo,hi=yr(z); y1=(hi if e>0 else lo)-e*.0135
        if (y1-y0)*e>.004: rw.append([(.7365,y,z) for y in np.linspace(y0,y1,4)])
    for s in (1,-1): skin("Interior",[[(s*x,y,z) for x,y,z in r] for r in rw],lambda c,s=s:Vector((-s,0,0)),50)
for i,e in ((-1,1),(0,-1)):      # smooth caps over both ends of the card
    q=np.array(Q[i],float); y=ys[i]+e*.0035; rw=[]
    for z in np.linspace(q[:,1].min()+.001,q[:,1].max()-.001,30):
        X=[a_[0]+(b_[0]-a_[0])*(z-a_[1])/(b_[1]-a_[1]) for a_,b_ in zip(q,q[1:]) if (a_[1]-z)*(b_[1]-z)<=0 and abs(a_[1]-b_[1])>1e-6]
        if X: x0=min(X)-.0015; rw.append([(x0,y,z),(max(.7375,x0+.002),y,z)])
    for s in (1,-1): skin("Trim",[[(s*x,v,z) for x,v,z in r] for r in rw],lambda c,e=e:Vector((0,e,0)),40)
for s in (1,-1):      # end and underside of the rail
    skin("Trim",[[(s*x,.5255,z),(s*.7375,.5255,z)] for x,z in ((.7000,.800),(.7000,.845),(.7040,.870),(.7090,.8995))],lambda c:Vector((0,1,0)),40); skin("Trim",[[(s*x,y,.800) for x in (.700,.7375)] for y in (.436,.5255)],lambda c:Vector((0,0,-1)),40)
tag('cardE'); ring(-.0120,lambda p:max(-.010,min([outx(p[1]+a,p[2]+b) or p[0]-.007 for a in (-.004,0,.004) for b in (-.004,0,.004)])-.0025-p[0]),lambda p:float(np.interp(p[2],(.355,.425),(.7975,.735))),"Trim",1,lambda p:p[2]<.862)      # edge of the door
tag('pillar'); ring(.0100,lambda p:min(-.003,max(-.024,min([outx(p[1]+a,p[2]+b) or p[0]-.009 for a in (-.004,0,.004) for b in (-.004,0,.004)])-.003-p[0])),lambda p:.700,"Trim",-1,lambda p:p[2]<.872 and not(p[2]<.330 and p[1]>-.62 and p[1]<.30))      # door opening of the body
tag()
