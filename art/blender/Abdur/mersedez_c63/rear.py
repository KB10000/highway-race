# rear.py (Mersedez C63): diffuser fins, four pipes, reflectors, corner vents, tail lamp lights, plate, letters, mark. Runs after front.py
tag("d_rear")
def dy2(x,z): return rear_y(x,z) or 2.40
# ---- pipes: bezel in the black valance, two shaped tips a side
HB=[l for l in PD["diffuser"]["loops"] if .35<np.array(l)[:,0].min() and len(l)>8]; EP=ccw(relax(resample(np.array(HB[0],float),84),1)); say("pipe opening",len(HB),EP.min(0).round(3).tolist(),EP.max(0).round(3).tolist())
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
rring("Trim",EP,[(.0050,-.014),(.0045,-.0030),(.0008,.0016),(-.0035,.0012),(-.0050,-.0040),(-.0052,-.1300)],cap="Shadow")
def tip(P4,ye,rk):      # one shaped tip: rolled chrome edge, thin wall, dark throat with a round pipe behind
    P=ccw(rnd(np.array([(x,0,z) for x,z in P4],float),3,.004,.25)); Y=lambda p:ye+rk*(p[0]-P[:,0].mean()); Q=P.copy(); Q[:,1]=[Y(p) for p in P]; rring("Chrome",Q,[(-.0005,-.100),(0,-.0200),(.0002,.0040),(-.0012,.0072),(-.0035,.0085),(-.0058,.0072),(-.0070,.0035),(-.0074,-.0300)]); rring("InteriorTrim",Q,[(-.0074,-.0300),(-.0078,-.0800)],cap="Shadow")
    c=P.mean(0); add_bm("Chrome",lathe((c[0],ye-.0795,c[2]),(0,1,0),[(.0250,0),(.0250,.0260),(.0236,.0275),(.0222,.0260),(.0222,.0040)],24),True,40); add_bm("Shadow",lathe((c[0],ye-.0795,c[2]),(0,1,0),[(.0222,.0040),(0,.0042)],24),True,40)
ZL,ZH=EP[:,2].min()+.0085,EP[:,2].max()-.0085
tip([(.4035,ZL),(.5130,ZL),(.5130,ZH),(.4035,ZH)][:0] or [(.4040,ZL+.002),(.5185,ZL),(.5085,ZH),(.4040,ZH-.002)],2.4180,-.16)
tip([(.5265,ZL),(.6500,ZL),(.6190,ZH),(.5165,ZH)],2.3840,-.46)
# ---- fins under the middle
for x in (.145,.275):
    R=[]
    for z in np.linspace(.405,.2795,10):
        t=(.405-z)/.1255; y=dy2(x,z); e=.0015+.030*t**1.2; w=.0055*(.5+.5*t); R.append([(x-w,y-.006,z),(x-w*.85,y+e*.8,z),(x-w*.35,y+e,z),(x+w*.35,y+e,z),(x+w*.85,y+e*.8,z),(x+w,y-.006,z)])
    add_bm("Trim",loft(R),True,40)
yl=lambda x:dy2(x,.2830); R=[]      # lower blade of the valance
for x in np.linspace(-.655,.655,33): y=yl(abs(x)); R.append([(x,y-.060,.2700),(x,y+.002,.2700),(x,y+.0065,.2730),(x,y+.0020,.2766),(x,y-.060,.2766)])
add_bm("Trim",loft(R),False,30)
# ---- reflectors and corner vents
LL=PD["bumper_R"]["loops"]; RF=next(np.array(l,float) for l in LL if .40<np.array(l)[:,0].min()<.5 and np.array(l)[:,0].max()<.72); VT=next(np.array(l,float) for l in LL if np.array(l)[:,0].min()>.74 and np.array(l)[:,0].max()<.85)
RFP=ccw(relax(resample(RF,40),1)); rring("Trim",RFP,[(.0040,-.0060),(.0010,-.0020),(-.0016,-.0024),(-.0022,-.0090)],cap="Trim"); rring("TailLens",RFP,[(-.0028,-.0085),(-.0028,-.0030),(-.0042,-.0014),(-.0060,-.0008)],cap="TailLens")
def pocket(P,rows,wall,back):      # opening on a corner: rings follow the panel's own direction
    N=[]; 
    for p in P: h=SKIN.find_nearest(Vector(p)); n=h[1]; N.append(np.array(n if n.x+n.y>0 else -n))
    N=relax(np.array(N),4); N/=np.linalg.norm(N,axis=1)[:,None]; T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; O=np.cross(T,N); O/=np.linalg.norm(O,axis=1)[:,None]; c=P.mean(0); O*=np.sign(((P-c)*O).sum()); mN=N.mean(0); mN/=np.linalg.norm(mN); R=[P+O*o-mN*d for o,d in rows]; bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; m=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(m): f=bm.faces.new([a[i],a[(i+1)%m],b[(i+1)%m],b[i]]); f.normal_update(); f.normal.dot(Vector(-O[i]+mN*.4))<0 and f.normal_flip()
    add_bm(wall,bm,True,40); bm=BM(); w=[bm.verts.new(p) for p in R[-1]]; u=np.cross(mN,[0,0,1]); u/=np.linalg.norm(u); q=np.cross(mN,u)
    for t in _tess([[Vector((p@u,p@q,0)) for p in R[-1]]]):
        f=bm.faces.new([w[i] for i in t]); f.normal_update(); f.normal.dot(Vector(mN))<0 and f.normal_flip()
    add_bm(back,bm,True,20); return R,O,mN
VTP=relax(resample(VT,36),1); R,O,mN=pocket(VTP,[(.0040,.0035),(.0005,.0010),(-.0012,.0030),(-.0022,.0400)],"Trim","Shadow")
for z in np.linspace(VT[:,2].min()+.034,VT[:,2].max()-.034,4):      # small vanes in the vent
    Q=VTP-O*.0026-mN*.012; r=[a+(b-a)*(z-a[2])/(b[2]-a[2]) for a,b in zip(Q,np.roll(Q,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]
    if len(r)>=2: a,b=r[0],r[-1]; add_bm("GrilleMesh",loft([[tuple(p+[0,0,.0022]),tuple(p+[0,0,-.0004]),tuple(p-mN*.026+[0,0,-.0060]),tuple(p-mN*.026+[0,0,-.0030])] for p in (a,b)]),True,30)
for x,z in ((.250,.520),(.600,.500)):
    y=rear_y(x,z); g=Vector((-(rear_y(x+.006,z)-rear_y(x-.006,z))/.012,1,-(rear_y(x,z+.006)-rear_y(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
# ---- tail lamps: two bright loops and a middle bar just proud of the dark lens, cut at the boot line
tag("d_tail")
for n in ("lamp_R","lamp_T"): underlay("Shadow",n,.014,.010,.010)
_v=[];_f=[]
for n in ("lamp_R","lamp_T"): d=PD[n]; b=len(_v); _v+=[tuple(p) for p in d["v"]]; _f+=[tuple(i+b for i in t) for t in d["f"][:d["nsurf"]]]
TB=BVHTree.FromPolygons(_v,_f); PL={n:BVHTree.FromPolygons([tuple(p) for p in PD[n]["v"]],PD[n]["f"][:PD[n]["nsurf"]]) for n in ("lamp_R","lamp_T")}
def ray_(B,u,v): a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return B.ray_cast(Vector((0,1.45,v))+d*3,-d)
m=SR.mask("lensR"); U0=[];
for i,u in enumerate(SR.u):
    j=np.where(m[:,i]&(SR.v>.70))[0]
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
A1,A2=ua+.030,ub-.030
say("tail runs",lightline("Taillights",loopc(A1+.012,A2,.55,.86,.040,.050),.0042,.0026,True),lightline("Taillights",loopc(A1,A2,.14,.45,.012,.050),.0042,.0026,True),lightline("Amber",np.array([(u,vz(u,.50)) for u in np.linspace(A1+.130,A2-.060,30)]),.0030,.0022,False))
tag("d_reverse"); lightline("Headlights",np.array([(u,vz(u,.50)) for u in np.linspace(A1+.046,A1+.112,9)]),.0050,.0026,False); tag("d_tail")
# ---- high brake light under the glass edge comes with the cabin; plate, mark, letters
tag("d_boot"); zb=.8370; yb_=max(rear_y(x,zb+q) or 0 for x in (0,.04) for q in (-.04,0,.04)); sl=(rear_y(0,zb+.05)-rear_y(0,zb-.05))/.1; ax=Vector((0,1,-sl)).normalized(); say("boot mark",round(yb_,3),round(sl,3)); emblem((0,rear_y(0,zb)+.0014,zb),ax,.0465,.0060,"Trim",40)
text3("Chrome","AMV",yface(rear_y,-.295,.7830,-1,1),.0230,.0190,.0060,.0040,.0022,.18); text3("Chrome","K63",yface(rear_y,.295,.7830,-1,1),.0210,.0230,.0070,.0044,.0022,0)
tag("d_rear")
zp=.6320-.105; pw,ph=.156,.0560; yp=max(dy2(x,z) for x in(0,.07,.15) for z in(zp-.05,zp,zp+.05))
R=[[(a,yp+y,zp+b) for a,b in rrect(pw+i,ph+i,.006,2)] for i,y in ((.005,-.006),(.005,.0050),(.0035,.0066),(-.0005,.0066),(-.0005,.0040))]; add_bm("Trim",loft(R,False,False),False,30); add_bm("InteriorTrim",loft([[(a,yp+y,zp+b) for a,b in rrect(pw-.001,ph-.001,.005,2)] for y in (.0010,.0042)]),False,30)
text3("Trim","K63 AMV",lambda a,b:((-a,yp+.0042,zp+b),(0,1,0)),.0270,.0520,.0070,.0062,.0012)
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
