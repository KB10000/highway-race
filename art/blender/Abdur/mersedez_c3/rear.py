# rear.py (Mersedez C3): two oval tips, tail lamp lights, chrome strip, plate, letters, mark. Runs after front.py
tag("d_rear")
def dy2(x,z): return rear_y(x,z) or 2.40
def rring(part,P,secs,mirror=True,ang=34,cap=None):      # loop P (x,y,z), sections (outwards, back) seen from behind; Y taken from the loop
    R=[inset(P,-o)+[0,d,0] for o,d in secs]; bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    bm.normal_update(); c=P.mean(0); t=0
    for f in bm.faces: m=f.calc_center_median(); t+=f.normal.y*f.calc_area()
    if abs(t)<1e-7 or t<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(part,bm,mirror,ang)
    if cap:
        bm=BM(); w=[bm.verts.new(p) for p in R[-1]]
        for t in _tess([[Vector((p[0],p[2],0)) for p in R[-1]]]): bm.faces.new([w[i] for i in t])
        bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y<0]; add_bm(cap,bm,mirror,20)
# ---- one oval tip a side, set in the cut-out of the bumper
def oval(cx,cz,rx,rz,y0,sl,n=44): return ccw(np.array([(cx+rx*math.cos(a),y0+sl*(rx*math.cos(a)),cz+rz*math.sin(a)) for a in np.linspace(0,2*pi,n,False)]))
EO=oval(.5480,.3080,.0600,.0480,2.3720,-.12)
rring("Chrome",EO,[(-.0008,-.1700),(0,-.0300),(.0002,.0020),(-.0012,.0056),(-.0038,.0070),(-.0062,.0056),(-.0074,.0016),(-.0078,-.0400)]); rring("InteriorTrim",EO,[(-.0078,-.0400),(-.0100,-.0850),(-.0100,-.1300)],cap="Shadow")
c=EO.mean(0); add_bm("Trim",lathe((c[0],2.2750,c[2]),(0,1,0),[(.0300,0),(.0300,.0200),(.0286,.0220),(.0270,.0200),(.0270,.0020)],28),True,40); add_bm("Shadow",lathe((c[0],2.2750,c[2]),(0,1,0),[(.0270,.0030),(0,.0032)],24),True,40)
for x,z in ((.230,.520),(.560,.520)):
    y=rear_y(x,z); g=Vector((-(rear_y(x+.006,z)-rear_y(x-.006,z))/.012,1,-(rear_y(x,z+.006)-rear_y(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
# ---- tail lamps: two bright loops and a middle bar just proud of the dark lens, cut at the boot line
tag("d_tail")
for n in ("lamp_R",): underlay("Shadow",n,.014,.010,.010)
_v=[];_f=[]
for n in ("lamp_R",): d=PD[n]; b=len(_v); _v+=[tuple(p) for p in d["v"]]; _f+=[tuple(i+b for i in t) for t in d["f"][:d["nsurf"]]]
TB=BVHTree.FromPolygons(_v,_f); PL={n:BVHTree.FromPolygons([tuple(p) for p in PD[n]["v"]],PD[n]["f"][:PD[n]["nsurf"]]) for n in ("lamp_R",)}
def ray_(B,u,v): a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return B.ray_cast(Vector((0,1.45,v))+d*3,-d)
m=SR.mask("taillight_euro_L|*"); U0=[];
for i,u in enumerate(SR.u):
    j=np.where(m[:,i]&(SR.v>.60))[0]
    if len(j)>6: U0.append((u,SR.v[j[0]],SR.v[j[-1]]))
U0=np.array(U0); 
for _ in range(6): U0[1:-1]=.25*U0[:-2]+.5*U0[1:-1]+.25*U0[2:]
ua,ub=U0[0,0],U0[-1,0]; say("tail span",round(ua,3),round(ub,3)); vz=lambda u,t:float(np.interp(u,U0[:,0],U0[:,1])*(1-t)+np.interp(u,U0[:,0],U0[:,2])*t)
def loopc(u0,u1,t0,t1,sl0,sl1,r=.35):      # closed loop between two height fractions, leaning ends, round corners
    P=[(u0+sl0,vz(u0+sl0,t1)),(u1-sl1,vz(u1-sl1,t1)),(u1,vz(u1,(t0+t1)/2)),(u1-sl1*.8,vz(u1-sl1*.8,t0)),(u0+sl0*.55,vz(u0+sl0*.55,t0)),(u0,vz(u0,(t0+t1)/2))]; Q=[]
    for (a,b),(c,e),k in zip(P,P[1:]+P[:1],range(6)):
        for s in np.linspace(0,1,10 if k in(0,3) else 3,False):
            u=a+(c-a)*s; Q.append((u,vz(u,t1 if k==0 else t0) if k in(0,3) else b+(e-b)*s))
    return relax(resample(relax(np.array(Q),2),70),1)
def lightline(part,P,w,lift,closed):
    n=len(P); T=(np.roll(P,-1,0)-np.roll(P,1,0)) if closed else np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N2=np.stack([-T[:,1],T[:,0]],1); runs=[]; cur=[]; last=None
    for i in list(range(n))+([0] if closed else []):
        rows=None
        for nm,B in PL.items():
            r=[]
            for o,l in ((-w,-.0014),(-w*.86,lift*.7),(-w*.4,lift),(w*.4,lift),(w*.86,lift*.7),(w,-.0014)):
                h=ray_(B,*(P[i]+N2[i]*o)); 
                if h[0] is None: break
                q=h[1] if h[1].y+h[1].x>0 else -h[1]; r.append(tuple(h[0]+q*l))
            if len(r)==6: rows=(nm,r); break
        if rows is None or (last and rows[0]!=last): 
            if len(cur)>1: runs.append(cur)
            cur=[]
        last=rows[0] if rows else None
        if rows: cur.append(rows[1])
    if len(cur)>1: runs.append(cur)
    for r in runs: add_bm(part,loft(r),True,40)
    return len(runs)
LO=np.array(max(PD["lamp_R"]["loops"],key=len),float); LUV=np.array([(.9*math.atan2(p[0],p[1]-1.45),0,p[2]) for p in LO]); LUV=ccw(resample(LUV,120)); LI=inset(relax(LUV,3),.0165); LK=inset(relax(LUV,3),.0290)
kt=U0[U0[:,0]>ua+.42*(ub-ua)]; kt=kt[kt[:,0]<ub-.03]; kb=U0[(U0[:,0]<ub-.42*(ub-ua))&(U0[:,0]>ua+.02)]; ct,cb=np.polyfit(kt[:,0],kt[:,2],1),np.polyfit(kb[:,0],kb[:,1],2); vz=lambda u,t:float((np.polyval(cb,u) if u<kb[-1,0] else np.polyval(cb,kb[-1,0])+(u-kb[-1,0])*np.polyval(np.polyder(cb),kb[-1,0]))*(1-t)+np.polyval(ct,u)*t)
def rows_(t,f0,f1,w,l,part,n=40):      # light line at an even share of the lamp height, ends follow the lamp edge; f0..f1 = share of its length
    U=[u for u in np.linspace(ua,ub,400) if inside((u,vz(u,t)),LK)]; a,b=U[0],U[-1]; return lightline(part,np.array([(u,vz(u,t)) for u in np.linspace(a+(b-a)*f0,a+(b-a)*f1,n)]),w,l,False)
say("tail runs",lightline("Taillights",relax(resample(LI,90),2)[:,[0,2]],.0046,.0028,True),*[rows_(t,0,1,.0032,.0022,"Taillights") for t in (.79,.69,.27)],*[rows_(t,0,1,.0014,.0016,"Trim") for t in (.605,.365)],rows_(.485,.44,1,.0120,.0018,"Amber"))
tag("d_reverse"); rows_(.485,0,.41,.0120,.0018,"Headlights",12); tag("d_tail")
# ---- boot lid: chrome strip over the plate, mark, letters
tag("d_boot"); R=[]
def stepz(x):
    Z=np.arange(.935,.868,-.001); Y=[rear_y(x,z) or 0 for z in Z]; k=int(np.argmax([a-b if a and b else 0 for a,b in zip(Y,Y[4:])])); return Z[k]
XQ=np.linspace(0,.398,15); ZQ=np.polyval(np.polyfit(XQ,[stepz(x) for x in XQ],2),XQ); say("strip z",ZQ[[0,-1]].round(4).tolist())
for x,z in list(zip(XQ,ZQ))+[(.4035,ZQ[-1]+.0010),(.4060,ZQ[-1]+.0030)]:
    e=1 if x<.40 else .6; f=lambda q:rear_y(x,q) or rear_y(x,q+.004); y=[f(z+q) for q in (.0040,.0100,.0190)]; R.append([(x,y[0]-.0100,z-.0040),(x,y[0]+.0030*e,z-.0040),(x,y[0]+.0058*e,z-.0010),(x,y[1]+.0060*e,z+.0100),(x,y[2]+.0040*e,z+.0180),(x,y[2]-.0010,z+.0200)])
bm=loft([[(-p[0],p[1],p[2]) for p in r] for r in R[:0:-1]]+R,True,True); add_bm("Chrome",bm,False,30)
zb=.9720; sl=(rear_y(0,zb+.04)-rear_y(0,zb-.03))/.07; ax=Vector((0,1,-sl)).normalized(); say("boot mark",round(sl,3)); emblem((0,rear_y(0,zb)+.0014,zb),ax,.0385,.0056,"Trim",44)
text3("Chrome","C3",yface(rear_y,.4700,.9560,-1,1),.0250,.0265,.0080,.0052,.0024,0)
tag("d_boot"); zp=.8220; pw,ph=.2560,.0540; yp=max(rear_y(x,z) or 0 for x in(0,.12,.25) for z in(zp-.05,zp,zp+.05))+.0010
R=[[(a,yp+y,zp+b) for a,b in rrect(pw+i,ph+i,.006,2)] for i,y in ((.005,-.014),(.005,.0050),(.0035,.0066),(-.0005,.0066),(-.0005,.0040))]; add_bm("Trim",loft(R,False,False),False,30); add_bm("InteriorTrim",loft([[(a,yp+y,zp+b) for a,b in rrect(pw-.001,ph-.001,.005,2)] for y in (.0010,.0042)]),False,30)
text3("Trim","MRZ 737",lambda a,b:((-a,yp+.0042,zp+b),(0,1,0)),.0440,.0720,.0130,.0095,.0012)
for x in (.105,): add_bm("Headlights",loft([[(x+a,rear_y(x+a,.8800)+.0060+d,.8840-d*.8) for d in (0,.010)]+[(x+a,rear_y(x+a,.8800)+.0060+d,.8790-d*.8) for d in (.010,0)] for a in (-.024,.024)]),True,30)
tag("d_rear")
# closing strip behind the gap between boot lid and bumper
TL=np.array(max(PD["trunk"]["loops"],key=len),float); BL=np.array(max(PD["bumper_R"]["loops"],key=len),float)
def edge_(P,x,f,pick):      # point of an outline at |x|
    r=[a+(b-a)*(x-a[0])/(b[0]-a[0]) for a,b in zip(P,np.roll(P,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and a[0]!=b[0]]; r=[p for p in r if f(p)]; return pick(r,key=lambda p:p[2]) if r else None
R=[];K=[]
for x in np.linspace(.0,.485,20):      # painted top of the bumper runs on under the lid, dark wall behind it
    a=edge_(BL,x,lambda p:p[1]>2.0 and p[2]>.55,max); b=edge_(TL,x,lambda p:p[1]>2.0 and p[2]<.80,min)
    if a is None or b is None: continue
    y1=min(b[1]-.012,a[1]-.022); z1=min(a[2]-.0045,b[2]-.0085); R.append([(x,a[1]+.0002,a[2]-.0012),(x,a[1]-.004,a[2]-.0016),(x,a[1]+(y1-a[1])*.5,(a[2]+z1)/2-.0004),(x,y1,z1)]); K.append([(x,y1+.001,z1-.0002),(x,y1-.004,z1+.010),(x,y1-.004,b[2]+.022)])
for pt_,Q,up in (("Body",R,2),("Shadow",K,1)):
    bm=loft(Q,False,False,False); bm.normal_update(); sum(f.normal[up] for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(pt_,bm,True,40)
tag()