# front.py (Mersedez C63): upper grille with upright slats, own mark, lower intake with the black wing frame, headlamp insides. Runs inside asm.py
exec(open(D+"/kit63.py").read())
tag("d_front")
H_=halves("bumper_F"); say("front outlines",[(len(h),h.min(0).round(2).tolist(),h.max(0).round(2).tolist()) for h in H_])
hg=next(h for h in H_ if h[:,2].min()>.44 and h[:,2].max()<.74); hi=next(h for h in H_ if h[:,2].max()<.46 and h[:,2].min()>.21)
GP=ccw(relax(resample(full(hg),124),1)); IP=ccw(relax(resample(full(hi),170),1)); GY=spany(GP); IY=spany(IP)
FRM=[(.0045,.030),(.0040,.0040),(.0005,.0012),(-.0040,.0010),(-.0062,.0040),(-.0070,.0110),(-.0072,.1300)]
frame("Trim",GP,ringy(GP,GP[:,1]),FRM,False)
gi=inset(GP,.0072)
b=gi.copy(); b[:,1]=[GY(p[0],p[2])+.128 for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=lambda x,z:GY(x,z)+.128)
CS=(0,-2.2440,.5865); AX=Vector((0,-1,.10)).normalized(); RS=.0985
def slat(x,z0,z1,n=11):
    R=[]
    for t in np.linspace(0,1,n):
        z=z0+(z1-z0)*t; y=GY(x,z)+.0065-.0050*math.sin(pi*t); R.append([(x+a,y+d,z) for a,d in ((-.0030,.0330),(-.0052,.0160),(-.0078,.0060),(-.0066,.0016),(-.0026,0),(.0026,0),(.0066,.0016),(.0078,.0060),(.0052,.0160),(.0030,.0330))])
    add_bm("Chrome",loft(R),True,40)
gz_=lambda x:(lambda r:(max(zspan(x-.008,gi)[0],zspan(x+.008,gi)[0],r[0])+.0005,min(zspan(x-.008,gi)[1],zspan(x+.008,gi)[1],r[1])-.0005))(zspan(x,gi))
for x in (.1285,.1945,.2595,.3255,.3915): a,b=gz_(x); slat(x,a,b)
a,b=gz_(.0620); slat(.0620,a,CS[2]-math.sqrt(RS**2-.054**2)-.003,5); slat(.0620,CS[2]+math.sqrt(RS**2-.054**2)+.003,b,5)
for z in np.linspace(.508,.690,6):      # cross vanes behind the slats, tipped down
    e=xspan(z,gi)[1]-.003; e2=xspan(z-.008,gi)[1]-.003; e=min(e,e2,xspan(z+.002,gi)[1]-.003); add_bm("GrilleMesh",loft([[(x,GY(x,z)+.046,z-.0035),(x,GY(x,z)+.043,z),(x,GY(x,z)+.046,z+.0025),(x,GY(x,z)+.082,z-.0040),(x,GY(x,z)+.082,z-.0075)] for x in np.linspace(-e,e,13)]),False,30)
for k in range(17):      # cooler fins far behind
    z=.492+.0135*k; r=xspan(z,gi)
    if r and r[1]>.05: e=r[1]-.004; add_bm("Trim",loft([[(x,GY(x,z)+.112,z-.0035),(x,GY(x,z)+.106,z),(x,GY(x,z)+.112,z+.0035)] for x in np.linspace(-e,e,7)],False,False,False),False,20)
add_bm("Trim",lathe(CS,AX,[(.0900,-.0480),(.0945,-.0120),(.0985,-.0040),(.0985,.0010),(.0965,.0035),(.0915,.0040),(.0895,.0020),(.0885,-.0020)],48),False,34)
emblem(tuple(Vector(CS)-AX*.0030),AX,.0880,.0100,"Trim",48)
yc=GY(0,.700); add_bm("Trim",lathe((0,yc+.012,.6990),(0,-1,.05),[(.0088,-.020),(.0088,.006),(.0075,.0085),(.0055,.0085),(.0050,.0070)],16),False,40); add_bm("Screens",lathe((0,yc+.012,.6990),(0,-1,.05),[(.0050,.0070),(.0025,.0082),(0,.0084)],12),False,60)
Yp=lambda x,z:min(GY(x+q,z) for q in (-.03,0,.03)); block("InteriorTrim",.2925,.5670,.0360,.0090,GY,-.0062,.0004); text3("Trim","AMV",yface(lambda x,z:GY(x,z)-.0062,.2925,.5670,1,-1),.0125,.0095,.0035,.0022,.0010,.15)
# bonnet mark
z_=(SKIN.ray_cast(Vector((0,-2.066,2)),Vector((0,0,-1)))); emblem(tuple(z_[0]+Vector((0,0,.0004))),z_[1] if z_[1].z>0 else -z_[1],.0265,.0040)
# ---- lower intake
FRI=[(.0045,.030),(.0040,.0040),(.0005,.0012),(-.0045,.0012),(-.0068,.0045),(-.0076,.0120),(-.0080,.1160)]
frame("Trim",IP,ringy(IP,IP[:,1]),FRI,False); ii=inset(IP,.0080)
b=ii.copy(); b[:,1]=[IY(p[0],p[2])+.114 for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=lambda x,z:IY(x,z)+.114)
comb("GrilleMesh",inset(IP,.0086),lambda x,z:IY(x,z)+.070,.0182,.0030,.018,False,0,.300)
_p=relax(resample(rnd([(0,0,.3480),(.250,0,.3480),(.300,0,.3380),(.430,0,.2700),(.480,0,.2640),(.8035,0,.2620)],3,.02,.25,False),40,False),2,False)[:,[0,2]]
WS=[(-.0200,.062),(-.0212,.0140),(-.0190,.0070),(-.0075,.0040),(.0050,.0040),(.0085,.0075),(.0195,.0095),(.0214,.0160),(.0200,.062)]
_p[-1][0]=min(xspan(z,ii)[1] for z in (.243,.262,.283))-.002; _p=[q for q in _p if q[0]<=_p[-1][0]]; band("Trim",_p,WS,IY,True,30)
wz=lambda x:float(np.interp(x,[q[0] for q in _p],[q[1] for q in _p]))
for x in (0,.076,.152,.228,.304):      # ribs of the middle inlet
    a=zspan(x,ii)[0]+.001; b_=wz(x)-.0235-(.006 if x>.25 else 0); R=[[(x+u,IY(x,z)+d,z) for u,d in ((-.0022,.058),(-.0040,.026),(-.0024,.0205),(.0024,.0205),(.0040,.026),(.0022,.058))] for z in np.linspace(a,b_,4)]; b_-a>.02 and add_bm("Trim",loft(R),x>0,30)
z=.2830; xe=.355; add_bm("Trim",loft([[(x,IY(x,z)+.0600,z-.0030),(x,IY(x,z)+.0600,z+.0030),(x,IY(x,z)+.0680,z+.0030),(x,IY(x,z)+.0680,z-.0030)] for x in np.linspace(-xe,xe,15)]),False,30)
for z,x0,d0,h in ((.3420,.392,.0120,.0052),):      # flat blade across the outer inlet
    x1=min(xspan(z+q,ii)[1] for q in (-.008,0,.006))-.0015; X=np.linspace(x0,x1,17); add_bm("Trim",loft([[(x,IY(x,z)+d0+.044,z-h*.5),(x,IY(x,z)+d0+.004,z-h),(x,IY(x,z)+d0,z-h*.2),(x,IY(x,z)+d0+.004,z+h*.8),(x,IY(x,z)+d0+.044,z+h*.9)] for x in X]),True,30)
for x in (.560,.680):      # upright guides behind the blade
    a=wz(x)+.0230; b_=zspan(x,ii)[1]-.001; add_bm("Trim",loft([[(x+u,IY(x,z)+d,z) for u,d in ((-.0020,.068),(-.0030,.0605),(.0030,.0605),(.0020,.068))] for z in (a,b_)]),True,30)
for x,z in ((.60,.480),(.255,.445)):      # parking sensors
    y=front_y(x,z); g=Vector(((front_y(x+.006,z)-front_y(x-.006,z))/.012,-1,(front_y(x,z+.006)-front_y(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
# ---- headlamps
underlay("Shadow","lamp_F",.018,.012,.010)
tag("d_headlamp")
d=PD["lamp_F"]; LB=BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:d["nsurf"]]); LPA,LNA=loopof("lamp_F")
def cover(x,z): h=LB.ray_cast(Vector((x,-3,z)),Vector((0,1,0))); return h[0].y if h[0] else None
LPc=ccw(resample(LPA,110)); _lin=inset(relax(LPc,2),.010); _yl=ringy(LPc,LPc[:,1]); cov=lambda x,z:cover(x,z) or _yl(x,z); FL=lambda x,z:cov(*clampin((x,z),_lin))
DPH=lambda x:I_(x,[.46,.55,.60,.72,.79,.83],[.045,.080,.140,.120,.075,.050])
bm=BM(); rows=[]
for o,k in ((.0015,0),(.0040,.0060),(.0075,.5),(.0105,1.02)):
    r=inset(relax(LPc,1),o); rows.append([bm.verts.new((p[0],q[1]+.003 if k==0 else FL(p[0],p[2])+(k if k<.1 else DPH(p[0])*k),p[2])) for p,q in zip(r,LPc)])
for r in rows:
    for v in r:
        h=LB.find_nearest(v.co); n=h[1] if h[1].y<0 else -h[1]; e=(v.co-h[0]).dot(n)
        if e>-.0030 and (v.co-h[0]).length<.03: v.co-=n*(e+.0030)
for a,b in zip(rows,rows[1:]):
    for q in range(len(a)): bm.faces.new((a[q],a[(q+1)%len(a)],b[(q+1)%len(a)],b[q]))
for f in bm.faces:
    f.normal_update(); c=f.calc_center_median(); m=Vector((LPc[:,0].mean(),0,LPc[:,2].mean())); (f.normal.dot(Vector((m.x-c.x,-.05,m.z-c.z)))<0) and f.normal_flip()
add_bm("Trim",bm,True,45)
fl=inset(relax(LPc,1),.0100); xs=np.linspace(fl[:,0].min()-.018,fl[:,0].max()+.018,36); bm=BM(); pr=None
for i,x in enumerate(xs[1:-1]):
    x=min(max(x,fl[:,0].min()+.0004),fl[:,0].max()-.0004); a,b=zspan(x,fl); cur=[bm.verts.new((x,FL(x,z)+DPH(x)-(.004 if i%2 else 0),z)) for z in np.linspace(a,b,6)]
    if pr: [bm.faces.new((pr[k],cur[k],cur[k+1],pr[k+1])) for k in range(5)]
    pr=cur
bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y>0]; add_bm("Shadow",bm,True,15)
def rr2(cx,cz,w,h,r,n=5): return [(cx+x,cz+z) for x,z in rrect(w,h,r,n)]
def unit(cx,cz,w,h,r,part,dome):      # one light unit: bright hood, dark throat, lens
    y=max(cov(cx+a*w,cz+b*h) for a in(-1,0,1) for b in(-1,0,1))+.0060; lay=lambda i,dy:[(x,y+dy,z) for x,z in rr2(cx,cz,w-i,h-i,max(r-i,.002))]
    R=[lay(0,.030),lay(0,.0030),lay(.0014,.0006),lay(.0032,0),lay(.0050,.0010),lay(.0062,.0060),lay(.0075,.0220)]; bm=BM(); vs=[[bm.verts.new(p) for p in q] for q in R]
    for i,(a,b) in enumerate(zip(vs,vs[1:])):
        for k in range(len(a)):
            f=bm.faces.new((a[k],a[(k+1)%len(a)],b[(k+1)%len(a)],b[k])); f.normal_update(); c=f.calc_center_median(); out=Vector((c.x-cx,0,c.z-cz)); s=f.normal.dot(out) if i==0 else -f.normal.y if i in(1,2,3) else -f.normal.dot(out); s<0 and f.normal_flip()
    add_bm("Chrome",bm,True,30); bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in lay(.0074,.0215)]); f.normal_update(); f.normal.y>0 and f.normal_flip(); add_bm("Trim",bm,True)
    if dome:
        rl=min(w,h)-.0135; c=(cx,y+.0212,cz); add_bm("InteriorTrim",lathe(c,(0,-1,0),[(rl+.0040,0),(rl+.0040,.0050),(rl+.0010,.0066),(rl,.0055)],28),True,40); add_bm(part,lathe(c,(0,-1,0),[(rl,.0052),(rl*.94,.0095),(rl*.78,.0142),(rl*.52,.0178),(rl*.24,.0194),(0,.0198)],28),True,60)
    else: bm=loft([[(x,y+dy,z) for x,z in rr2(cx,cz,w-i,h-i,max(r-i,.0015))] for i,dy in ((.0090,.0212),(.0090,.0130),(.0105,.0112))],False,True); bm.normal_update(); add_bm(part,bm,True,30)
    return y
tag("d_low"); say("low beam y",round(unit(.6440,.6440,.0475,.0485,.020,"Headlights",True),3))
tag("d_high"); [unit(x,z,.0145,h,.007,"Headlights",False) for x,z,h in ((.7225,.6660,.0430),(.7615,.6800,.0390))]
tag("d_drl"); LS=relax(LPc,2); P_=inset(LS,.0120); c0=min(range(len(P_)),key=lambda i:P_[i][0]*.55+P_[i][2]); c1=min(range(len(P_)),key=lambda i:-P_[i][0]*.9-P_[i][2]*1.2)      # eyebrow: from the inner lower corner up and along the top edge
def brow(o,f0,f1,m):
    q=inset(LS,o); n=len(q); up=[q[(c0-k)%n] for k in range((c0-c1)%n+1)]; dn=[q[(c0+k)%n] for k in range((c1-c0)%n+1)]; P=up if np.mean([p[2] for p in up])>np.mean([p[2] for p in dn]) else dn; P=relax(resample(np.array(P),80,False),3,False); return resample(P[int(80*f0):int(80*f1)],m,False)[:,[0,2]]
LIT=[(-.0044,.016),(-.0044,.0072),(-.0024,.0056),(.0024,.0056),(.0044,.0072),(.0044,.016)]
band("Headlights",brow(.0125,.03,.97,44),LIT,cov,True,40,3)
tag("d_signal"); band("Amber",brow(.0245,.40,.86,22),[(-.0030,.018),(-.0030,.0085),(-.0016,.0070),(.0016,.0070),(.0030,.0085),(.0030,.018)],cov,True,40,3)
tag("d_headlamp"); band("InteriorTrim",brow(.0190,.06,.93,36),[(-.0010,.030),(-.0010,.0080),(.0010,.0080),(.0010,.030)],cov,True,40)
tag("d_front")
