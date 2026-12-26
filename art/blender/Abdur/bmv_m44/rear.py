# rear.py (BMV M44): folded L-shaped tail lights over wing and lid, tips, reflectors, mark, letters, plate. Runs after front.py
tag("d_rear")
def rring(part,P,secs,mirror=True,ang=34,cap=None):      # loop P (x,y,z), sections (outwards, back) seen from behind
    R=[inset(P,-o)+[0,d,0] for o,d in secs]; bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces)
    if abs(t)<1e-7 or t<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(part,bm,mirror,ang)
    if cap:
        bm=BM(); w=[bm.verts.new(p) for p in R[-1]]
        for t in _tess([[Vector((p[0],p[2],0)) for p in R[-1]]]): bm.faces.new([w[i] for i in t])
        bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y<0]; add_bm(cap,bm,mirror,20)
TPY=lambda x,z:2.4500-.22*max(0,x-.44)-.10*(z-.325)
TP=[(.6607,.2917),(.6490,.2790),(.4485,.2790),(.4307,.2917),(.4380,.3440),(.4630,.3710),(.5970,.3710),(.6296,.3440)]
TP=ccw(relax(resample(rnd([(x,0,z) for x,z in TP],2,.008,.22),84),1)); TP[:,1]=[TPY(p[0],p[2]) for p in TP]
rring("Chrome",TP,[(-.0008,-.1300),(0,-.0260),(.0002,-.0020),(-.0012,.0022),(-.0040,.0034),(-.0070,.0020),(-.0084,-.0020),(-.0090,-.0320)]); rring("Trim",TP,[(-.0090,-.0320),(-.0130,-.0800),(-.0150,-.1200)],cap="Shadow")
add_bm("InteriorTrim",lathe((.5480,2.3150,.3230),(0,1,0),[(.0400,0),(.0400,.0400),(.0385,.0420),(.0365,.0400),(.0360,.0060)],32),True,40); add_bm("Shadow",lathe((.5480,2.3150,.3230),(0,1,0),[(.0362,.0080),(0,.0082)],28),True,40)
def sensor(x,z):
    y=rear_y(x,z); g=Vector((-(rear_y(x+.006,z)-rear_y(x-.006,z))/.012,1,-(rear_y(x,z+.006)-rear_y(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
sensor(.304,.5235); sensor(.700,.523) if rear_y(.700,.523) else None
R=[]      # red reflector let into the dark corner
for t in np.linspace(0,1,13):
    x=.7450+(.5400-.7450)*t; z=.4800-.0140*t; h_=.0125*(1 if 0<t<1 else .7); y=[rear_y(x,z+q) or 2.40 for q in (-h_,0,h_)]; R.append([(x,y[0]-.004,z-h_),(x,y[0]+.0016,z-h_),(x,y[0]+.0034,z-h_*.7),(x,y[2]+.0034,z+h_*.7),(x,y[2]+.0016,z+h_),(x,y[2]-.004,z+h_)])
add_bm("TailLens",loft(R),True,30)
DS=BVHTree.FromPolygons([tuple(p) for p in PD["diff"]["v"]],PD["diff"]["f"][:PD["diff"]["nsurf"]])
def finline(part,P,w,lift,wall=.004):      # raised rib on the diffuser, P = (x,z) seen from behind
    Q=resample(rnd(np.array([(x,0,z) for x,z in P],float),2,.010,.18,False),44,False); T=np.gradient(Q,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; R=[]
    for p,t in zip(Q,T):
        r=[]
        for o,l in ((-1,-wall),(-.96,lift*.75),(-.7,lift),(.7,lift),(.96,lift*.75),(1,-wall)):
            x,z=p[0]-t[2]*o*w,p[2]+t[0]*o*w; h=DS.ray_cast(Vector((x,4,z)),Vector((0,-1,0))); r.append((x,(h[0].y if h[0] else 2.44)+l,z))
        R.append(r)
    add_bm(part,loft(R),True,36)
XQ_=np.array([.01,.30,.55,.60]); LQ=lambda v,x:float(np.polyval(np.polyfit(XQ_**2,v,2),x*x)); R=[]      # black lip along the lid
for x in np.linspace(0,.606,27):
    e=max(0,(x-.560)/.046); k=1-.80*e**2.5; y0,z0,y1,z1,y2,z2=(LQ(v,x) for v in ([2.357,2.331,2.250,2.214],[1.052,1.047,1.034,1.029],[2.404,2.377,2.294,2.252],[1.0655,1.0595,1.0405,1.0335],[2.401,2.374,2.291,2.251],[1.053,1.047,1.029,1.025]))
    zt=lambda f:z2+(z1-z2)*k*f; R.append([(x,y0-.002,z0-.0065),(x,y0,z0),(x,y0+.006,z0+.0045*k),(x,y0+(y1-y0)*.55,z0+(zt(1)-z0)*.80+.0010),(x,y1-.004,zt(1)+.0014),(x,y1,zt(.86)),(x,y1+.0004,zt(.45)),(x,y2,z2),(x,y2-.010,z2-.0065)])
add_bm("Trim",loft([[(-p[0],p[1],p[2]) for p in r] for r in R[:0:-1]]+R),False,36)
finline("Trim",[(.3900,.2760),(.3330,.3830),(.1500,.3830),(.1450,.2760)],.0062,.0130)
# ---- tail lamps
tag("d_tail"); LN=("lamp_R","lamp_I")
for n in LN: underlay("Shadow",n,.014,.010,.010)
PL={n:BVHTree.FromPolygons([tuple(p) for p in PD[n]["v"]],PD[n]["f"][:PD[n]["nsurf"]]) for n in LN}
def lampline(part,P,W_,lift,n=70):      # bar of changing width that lies on the lens; P = (x,z) seen from behind
    P=np.array(P,float); Q=rnd(np.c_[P[:,0],P[:,0]*0,P[:,1]],2,.010,.2,False); s0=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; Q=resample(Q,n,False); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; w=np.interp(s/s[-1],s0/s0[-1],W_); T=np.gradient(Q,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; runs=[];cur=[];last=None
    for p,t,wi in zip(Q,T,w):
        rows=None
        for nm,B in PL.items():
            r=[]
            for o,l in ((-1,-.0014),(-.90,lift*.7),(-.6,lift),(.6,lift),(.90,lift*.7),(1,-.0014)):
                h=B.ray_cast(Vector((p[0]-t[2]*o*wi,4,p[2]+t[0]*o*wi)),Vector((0,-1,0)))
                if h[0] is None: break
                q=h[1] if h[1].y>0 else -h[1]; r.append(tuple(h[0]+q*l))
            if len(r)==6: rows=(nm,r); break
        if rows is None or (last and rows[0]!=last):
            if len(cur)>1: runs.append(cur)
            cur=[]
        last=rows[0] if rows else None
        if rows: cur.append(rows[1])
    if len(cur)>1: runs.append(cur)
    for r in runs: add_bm(part,loft(r),True,40)
    return len(runs)
say("tail runs",lampline("Taillights",[(.7800,.9230),(.7780,.8800),(.7760,.8430),(.7205,.8400),(.6800,.8560),(.6310,.8800),(.6020,.8825),(.5040,.8805),(.3500,.8755)],[.0125,.0135,.0135,.0125,.0110,.0095,.0070,.0062,.0030],.0026,110))
for k,(z0,z1) in enumerate(((.9130,.9020),(.9015,.8965),(.8900,.8925))):      # fine bright ribs above the red light, amber on the wing side
    lampline("Amber" if k<2 else "Trim",[(.7550,z0),(.6120,z1)] if k<2 else [(.7500,z0),(.6600,z1)],[.0040,.0036],.0018,16)
tag("d_brake"); lampline("Taillights",[(.7850,.8130),(.7200,.8120),(.6700,.8300),(.6300,.8500),(.6060,.8560)],[.0034]*5,.0022,34); lampline("Taillights",[(.5900,.8580),(.3900,.8600)],[.0034]*2,.0022,16); tag("d_tail")
tag("d_reverse"); lampline("Headlights",[(.5880,.9030),(.4300,.8930)],[.0062,.0030],.0020,20); tag("d_tail")
# ---- lid: mark, letters, plate
tag("d_boot"); zb=.9500; sl=(rear_y(0,zb+.03)-rear_y(0,zb-.03))/.06; ax=Vector((0,1,-sl)).normalized(); say("boot mark",round(sl,3)); roundel((0,rear_y(0,zb)+.0006,zb),ax,.0470,.0056)
text3("Chrome","M44",yface(rear_y,-.4550,.9560,-1,1),.0300,.0250,.0070,.0050,.0024,0)
zp=.8030; pw,ph=.1560,.0540; yp=max(rear_y(x,z) or 0 for x in(0,.12,.23) for z in(zp-.05,zp,zp+.05))+.0010; say("plate y",round(yp,3),[round(rear_y(x,z),3) for x in (0,.23) for z in (zp-.05,zp+.05)])
sP=(rear_y(0,zp+.045)-rear_y(0,zp-.045))/.09; Yp=lambda b,y:rear_y(0,zp)+.0060+sP*b+y
add_bm("Trim",loft([[(a,Yp(b,y),zp+b) for a,b in rrect(pw+i,ph+i,.006,2)] for i,y in ((.005,-.014),(.005,.0050),(.0035,.0066),(-.0005,.0066),(-.0005,.0040))],False,False),False,30); add_bm("InteriorTrim",loft([[(a,Yp(b,y),zp+b) for a,b in rrect(pw-.001,ph-.001,.005,2)] for y in (.0010,.0042)]),False,30)
text3("Trim","BMV 440",lambda a,b:((-a,Yp(b,.0042),zp+b),tuple(Vector((0,1,-sP)).normalized())),.0275,.0560,.0090,.0075,.0012)
add_bm("Trim",loft([[(x,Yp(ph+.020,.002)+d,zp+ph+e) for d,e in ((-.010,.012),(.012,.012),(.014,.016),(.012,.024),(-.010,.024))] for x in np.linspace(-.17,.17,9)]),False,30)      # grip bar with the plate lights
for x in (.105,): add_bm("Headlights",loft([[(x+a,Yp(ph+.020,.002)+d,zp+ph+e) for d,e in ((.000,.0110),(.009,.0110),(.009,.0125),(.000,.0125))] for a in (-.020,.020)]),True,30)
_l=[p for p in np.array(max(PD["lidT"]["loops"],key=len),float) if p[2]<.925 and p[1]>2.30]; _l=np.array(sorted(_l,key=lambda p:p[0])); _t=np.array(sorted([p for p in np.array(max(PD["lidB"]["loops"],key=len),float) if p[2]>.836 and p[0]<.36],key=lambda p:p[0]))
R=[];K=[]      # painted underside of the upper lid skin and the lower skin running up to it: no dark band above the plate
for x in np.linspace(0,.345,18):
    yo,zo=np.interp(x,_l[:,0],_l[:,1]),np.interp(x,_l[:,0],_l[:,2]); R.append([(x,yo-.0005,zo+.0006),(x,yo-.0060,zo-.0016),(x,2.3300,zo-.0016)])
    if x<=.35: yb,zb_=np.interp(x,_t[:,0],_t[:,1]),np.interp(x,_t[:,0],_t[:,2]); K.append([(x,yb-.0004,zb_-.0008),(x,yb-.0050,zo-.0010)])
for Q,ax_ in ((R,(0,0,-1)),(K,(0,1,0))):
    Q=[[(-p[0],p[1],p[2]) for p in r] for r in Q[:0:-1]]+Q; bm=loft(Q,False,False,False); bm.normal_update()
    if sum(f.normal.dot(Vector(ax_))*f.calc_area() for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm("Body",bm,False,40)
tag("d_rear")
# painted ledge under the lid that turns up both sides of it to the tail lamps, dark wall behind
_t=np.array(max(PD["lidB"]["loops"],key=len),float); _i=[k for k,p in enumerate(_t) if (p[2]<.70 and p[1]>2.36 and p[0]<.52) or (p[0]>.50 and p[2]<.832)]; _e=_t[_i]; _e=_e[np.argsort(_e[:,0]+3*np.maximum(0,_e[:,2]-.66))]; _e[0,0]=0
def _par(P): s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; return s/s[-1]
_DE=resample(_e,900,False); _DF=resample(FOLD,900,False)
def qcut_(P): return int(np.argmax(P[:,0]>=.44)),int(np.argmax((P[:,2]>=.70)&(P[:,0]>.48)))
(qa_,qb_),(qc_,qd_)=qcut_(_DF),qcut_(_DE); FO=np.concatenate([_DF[np.linspace(0,qa_,26).astype(int)[:-1]],_DF[np.linspace(qa_,qb_,18).astype(int)[:-1]],_DF[np.linspace(qb_,899,19).astype(int)]])      # partners: same x along the ledge, same height up the side
LE=[]
for k_,p in enumerate(FO):
    if k_<25: i=int(np.abs(_DE[:qc_+1,0]-p[0]).argmin())
    elif k_<42: i=int(qc_+(qd_-qc_)*(k_-25)/17)
    else: i=qd_+int(np.abs(_DE[qd_:,2]-p[2]).argmin())
    LE.append(_DE[i])
LE=np.array(LE); LE=np.concatenate([LE[:1],.25*LE[:-2]+.5*LE[1:-1]+.25*LE[2:],LE[-1:]]); T=np.gradient(LE,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]+1e-9; IN=np.stack([T[:,2]*0-T[:,2],T[:,0]*0,T[:,0]],1); IN/=np.linalg.norm(IN,axis=1)[:,None]+1e-9      # IN: towards the lid
R=[];K=[]
for f_,e_,i_ in zip(FO,LE,IN):
    q=e_-i_*.0062-[0,.0120,0]; md=f_*.45+q*.55-i_*.0010; R.append([tuple(f_-i_*.0002-[0,.0002,0]),tuple(f_*.93+q*.07-i_*.0006),tuple(md),tuple(q)]); K.append([tuple(q+[0,.0010,0]),tuple(q+i_*.0100-[0,.0040,0]),tuple(q+i_*(.0320 if q[2]<.775 else .0130)-[0,.0040+(.004 if q[2]>.775 else 0),0])])
R[0]=[(0,p[1],p[2]) for p in R[0]]; K[0]=[(0,p[1],p[2]) for p in K[0]]
for pt_,Q in (("Body",R),("Shadow",K)):
    bm=loft(Q,False,False,False); bm.normal_update(); s=0
    for f in bm.faces:
        c=f.calc_center_median(); k=int(np.abs(LE-np.array(c)).sum(1).argmin()); s+=f.normal.dot(Vector(IN[k]) if pt_=="Body" else Vector((0,1,0)))*f.calc_area()
    if s<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(pt_,bm,True,50)
tag()
