# front.py (Mersedez C3, W204 avantgarde front with the AMG bumper): three-blade chrome grille with the own mark, lower intakes, fog lamps, headlamp insides. Runs inside asm.py
exec(open(D+"/kit63.py").read())
tag("d_front")
lerp3=lambda x,X,S:[tuple(float(np.interp(x,X,[s[k][c] for s in S])+((x-X[-1])*(S[-1][k][c]-S[-2][k][c])/(X[-1]-X[-2]) if x>X[-1] else (x-X[0])*(S[1][k][c]-S[0][k][c])/(X[1]-X[0])*.55 if x<X[0] else 0)) for c in (0,1)) for k in range(len(S[0]))]
def swept(part,xs,f,mirror=True,ang=34,cap0=True,cap1=True): add_bm(part,loft([[(x,y,z) for y,z in f(x)] for x in xs],cap0,cap1),mirror,ang)
def YS(P):      # like ringy, but outside the opening it follows the skin that lies there
    r_=ringy(P,P[:,1])
    def f(x,z):
        h=SKIN.ray_cast(Vector((x,-3,z)),Vector((0,1,0))); y=r_(x,z)
        return h[0].y+min(.03,.007*(1/max(abs(h[1].y),.2)-1)) if h[0] is not None and abs(h[0].y-y)<.06 else y
    return f
# ---- grille opening: edge of the bonnet above, inner edge of the bumper fingers and the V below
HL=np.array(PD["hood"]["loops"][0],float); BLs=sorted([np.array(l,float) for l in PD["bumper_F"]["loops"]],key=lambda l:-len(l)); BO=BLs[0]
def run(P,a,b):      # part of a loop between the points nearest to a and b (x,z), the short way
    d=lambda q:int(np.hypot(P[:,0]-q[0],P[:,2]-q[1]).argmin()); i,j=d(a),d(b); n=len(P); f=[P[(i+k)%n] for k in range((j-i)%n+1)]; g=[P[(i-k)%n] for k in range((i-j)%n+1)]; L=lambda q:np.linalg.norm(np.diff(np.array(q),axis=0),axis=1).sum(); return np.array(f if L(f)<L(g) else g)
gs=run(BO,(0,.512),(.430,.687)); gt=run(HL[HL[:,1]<-1.6],(.443,.732),(0,.761)); say("grille side",len(gs),"top",len(gt))
gh=np.vstack([gs,gt]); gh[0,0]=0; gh[-1,0]=0
GP=ccw(relax(resample(full(gh),150),1)); GY=spany(GP)
gi=inset(GP,.0035)
frame("Trim",GP,ringy(GP,GP[:,1]),[(.0060,.026),(.0055,.0080),(.0010,.0058),(-.0030,.0075),(-.0036,.0200),(-.0040,.1000)],False,40)
b=inset(GP,.0038).copy(); YB=lambda x,z:-2.028+.34*abs(x)**1.35; b[:,1]=[YB(p[0],p[2]) for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=YB)
# chrome blades, measured heights and depths at three stations
XS=[.12,.25,.38]
T1=[[(-2.030,.7515),(-2.070,.7515),(-2.0775,.7475),(-2.0855,.7300),(-2.0950,.7000),(-2.0925,.6935),(-2.050,.6920)],[(-2.000,.7455),(-2.040,.7455),(-2.0485,.7415),(-2.0560,.7280),(-2.0660,.7000),(-2.0630,.6935),(-2.020,.6920)],[(-1.965,.7360),(-2.004,.7360),(-2.0130,.7325),(-2.0200,.7200),(-2.0300,.7000),(-2.0270,.6940),(-1.984,.6920)]]
def t1(x):      # upper blade: ends in a rounded corner, never above the bonnet edge
    S=lerp3(x,XS,T1); zt=float(np.interp(x,gt[::-1,0],gt[::-1,2]))-.0030; k=zt/S[0][1] if S[0][1]>zt else 1; S=[(y,z if z<.70 else .70+(z-.70)*min(1,(zt-.70)/(S[0][1]-.70))) for y,z in S]
    e=max(0,(x-.4120)/.0230); 
    if e>0: q=math.sqrt(max(0,1-min(e,1)**2)); c=.7130; S=[(y+.012*(1-q),c+(z-c)*(.30+.70*q)) for y,z in S]
    return S
swept("Chrome",[0,.03,.06,.09,.12,.16,.20,.25,.29,.33,.36,.385,.405,.412,.418,.424,.429,.433,.4345],t1)
M1=[[(-2.052,.6670),(-2.088,.6650),(-2.105,.6570),(-2.117,.6490),(-2.1225,.6400),(-2.126,.6270),(-2.1235,.6215),(-2.105,.6215),(-2.056,.6400)],[(-2.020,.6665),(-2.054,.6650),(-2.071,.6580),(-2.084,.6500),(-2.0895,.6410),(-2.093,.6270),(-2.0905,.6215),(-2.072,.6215),(-2.024,.6400)],[(-1.986,.6610),(-2.018,.6600),(-2.034,.6545),(-2.046,.6475),(-2.0510,.6390),(-2.0535,.6265),(-2.0510,.6210),(-2.034,.6210),(-1.990,.6370)]]
swept("Chrome",np.linspace(.062,.4085,15),lambda x:lerp3(x,XS,M1))
swept("InteriorTrim",np.linspace(.075,.4000,13),lambda x:(lambda S:[(S[5][0]-.0006,S[5][1]+.0062),(S[5][0]-.0014,S[5][1]+.0050),(S[5][0]-.0011,S[5][1]+.0030),(S[5][0]+.0010,S[5][1]+.0022),(S[5][0]+.004,S[5][1]+.0040)])(lerp3(x,XS,M1)))      # fine line along the middle blade
LP_=relax(resample(rnd([(0,0,.5330),(.12,0,.5515),(.25,0,.5650),(.332,0,.5745),(.372,0,.5880),(.390,0,.6180),(.4085,0,.6900)],3,.012,.25,False),54,False),1,False)[:,[0,2]]
YL=lambda x,z:float(np.interp(x,[0,.12,.25,.33,.372,.392,.41],[-2.1580,-2.1370,-2.1020,-2.0750,-2.0560,-2.0420,-2.0235]))
LS_=[(.0190,.0560),(.0185,.0460),(.0150,.0390),(.0090,.0240),(.0010,.0050),(-.0030,.0008),(-.0100,0),(-.0135,.0018),(-.0150,.0060),(-.0150,.0400)]
band("Chrome",LP_,LS_,YL,True,30)
# behind the blades: black housing bars, upright ribs, fine lattice and the cooler
ex=lambda z:xspan(z,inset(GP,.0045))[1]
for z in (.6800,.6050,.5835): e=min(ex(z-.004),ex(z+.004)); add_bm("Trim",loft([[(x,YB(x,z)-.036,z-.0028),(x,YB(x,z)-.040,z),(x,YB(x,z)-.036,z+.0028),(x,YB(x,z)-.004,z+.0010),(x,YB(x,z)-.004,z-.0040)] for x in np.linspace(-e,e,17)]),False,30)
_gl=inset(GP,.0050)
for x in np.linspace(.048,.418,10):
    r=zspan(x,_gl); r2=zspan(min(x+.004,.4215),_gl)
    if r and r2: a,b_=max(r[0],r2[0])+.0005,min(r[1],r2[1])-.0005; add_bm("Trim",loft([[(x+u,YB(x,0)+d,z) for u,d in ((-.0020,-.004),(-.0034,-.024),(-.0020,-.030),(.0020,-.030),(.0034,-.024),(.0020,-.004))] for z in (a,b_)]),True,30)
for k in range(17):
    z=.545+.0118*k; 
    if zspan(0,GP)[0]+.012<z<.745: e=min(ex(z-.003),ex(z+.003)); add_bm("GrilleMesh",loft([[(x,YB(x,z)-.0035,z-.0030),(x,YB(x,z)-.0085,z),(x,YB(x,z)-.0035,z+.0030)] for x in np.linspace(-e,e,13)],False,False,False),False,20)
# own mark in its round housing
CS=(0,-2.1460,.6450); AX=Vector((0,-1,.16)).normalized()
add_bm("Trim",lathe(CS,AX,[(.0800,-.1000),(.0800,-.0150),(.0790,-.0060)],56),False,34)
add_bm("Chrome",lathe(CS,AX,[(.0800,-.0240),(.0836,-.0200),(.0850,-.0090),(.0846,.0010),(.0828,.0056),(.0796,.0072),(.0764,.0060),(.0746,.0020),(.0738,-.0060)],64),False,34)
add_bm("Trim",lathe(CS,AX,[(.0742,-.0050),(.0600,-.0066),(0,-.0070)],56),False,40); star("Chrome",tuple(Vector(CS)-AX*.0060),AX,.0752,.0165)
# ---- lower intake: middle opening down to the lip, then the two fog openings
LLp=np.array(max(PD["lip"]["loops"],key=len),float); sk=lambda x,z:front_y(x,z)
def yedge(x,z): q=np.vstack([BO,LLp]); d=np.hypot(q[:,0]-x,q[:,2]-z); i=np.argsort(d)[:2]; w=1/(d[i]+1e-6); return float((q[i,1]*w).sum()/w.sum())
lipz=lambda x:(lambda r:max(r) if r else .23)([a[2]+(b[2]-a[2])*(x-a[0])/(b[0]-a[0]) for a,b in zip(LLp,np.roll(LLp,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and a[0]!=b[0] and a[1]<-1.85])
say("lip top",[round(lipz(x),4) for x in (.01,.2,.4,.55,.7,.78)])
top_=run(BO,(0,.359),(.470,.262)); top_=top_[(top_[:,2]<.375)]; Pm=[(x,0,lipz(x)-.004) for x in np.linspace(.0,.462,14)]+[(p[0],0,p[2]) for p in top_[np.argsort(-top_[:,0])]]; Pm=np.array(Pm); Pm[0,0]=0; Pm[-1,0]=0
IP=ccw(resample(full(Pm),170)); IP[:,1]=[yedge(abs(p[0]),p[2]) for p in IP]; IP[:,1]=relax(np.stack([IP[:,0]*0,IP[:,1],IP[:,0]*0],1),10)[:,1]; IY=spany(IP)
frame("Trim",IP,YS(IP),[(.0085,.034),(.0080,.0085),(.0030,.0062),(-.0040,.0070),(-.0062,.0110),(-.0070,.0200),(-.0074,.1000)],False)
ii=inset(IP,.0074); b=ii.copy(); b[:,1]=[IY(p[0],p[2])+.099 for p in b]; bucket("Shadow",b,[(-.003,0),(-.003,.001)],yb=lambda x,z:IY(x,z)+.099)
comb("GrilleMesh",inset(IP,.0078),lambda x,z:IY(x,z)+.030,.0150,.0026,.016,False,0,.294)
z=.2940; e=xspan(z,ii)[1]-.002; add_bm("Trim",loft([[(x,IY(x,z)+.0290,z-.0080),(x,IY(x,z)+.0150,z-.0066),(x,IY(x,z)+.0125,z),(x,IY(x,z)+.0150,z+.0066),(x,IY(x,z)+.0290,z+.0080)] for x in np.linspace(-e,e,33)]),False,34)
for x in (.115,.255): r=zspan(x,ii); add_bm("Trim",loft([[(x+u,IY(x,z)+d,z) for u,d in ((-.0050,.0290),(-.0040,.0170),(0,.0155),(.0040,.0170),(.0050,.0290))] for z in np.linspace(r[0]+.001,r[1]-.001,7)]),True,30)
# fog openings
fg=run(BO,(.547,.240),(.804,.262)); fg=fg if fg[:,2].max()>.36 else run(BO[::-1],(.547,.240),(.804,.262)); fg=fg[np.argsort(range(len(fg)))]
Pf=np.vstack([fg if fg[0][0]>fg[-1][0] else fg[::-1],[(x,0,lipz(x)-.004) for x in np.linspace(fg[:,0].min()+.004,.800,9)]]); FP=ccw(resample(Pf,96)); FP[:,1]=[yedge(p[0],p[2]) for p in FP]; FP[:,1]=relax(np.stack([FP[:,0]*0,FP[:,1],FP[:,0]*0],1),4)[:,1]; FY=spany(FP)
say("fog opening",FP.min(0).round(3).tolist(),FP.max(0).round(3).tolist())
FC=(.7070,.3085); DF=lambda x,z:.012+.030*float(np.clip((x-.60)/.12,0,1))
fi=inset(FP,.0045)
frame("Trim",FP,YS(FP),[(.0085,.034),(.0080,.0085),(.0030,.0062),(-.0025,.0072),(-.0045,.0110)],True)
def plug(part,P,Y,hole,rh,mirror=True):      # sheet that fills an opening round a round hole
    c=np.array(hole); n=len(P); A=np.arctan2(P[:,2]-c[1],P[:,0]-c[0]); R=[]
    for t in (0,.25,.5,.75,1.): R.append([(lambda x,z:(x,Y(x,z),z))(*((np.array([p[0],p[2]])*(1-t))+(c+rh*np.array([math.cos(a),math.sin(a)]))*t)) for p,a in zip(P,A)])
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]
    for a,b in zip(v,v[1:]):
        for i in range(n): f=bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])); f.normal_update(); f.normal.y>0 and f.normal_flip()
    add_bm(part,bm,mirror,30)
YF=lambda x,z:FY(*clampin((x,z),fi))+.0110+.030*float(np.clip(1-abs(math.hypot(x-FC[0],z-FC[1])-.052)/.07,0,1))**2
plug("Trim",fi,YF,FC,.0520); yf=min(YF(FC[0]+.052*math.cos(a),FC[1]+.052*math.sin(a)) for a in np.linspace(0,6.283,13)); say("fog lamp y",round(yf,3))
fc=(FC[0],yf-.004,FC[1]); fa=(.12,-1,0)
add_bm("Trim",lathe(fc,fa,[(.0535,-.060),(.0535,-.0050),(.0525,.0010),(.0500,.0024),(.0476,.0008),(.0470,-.0050)],40),True,36)
add_bm("Chrome",lathe(fc,fa,[(.0474,-.0060),(.0470,.0000),(.0452,.0022),(.0425,.0016),(.0405,-.0020),(.0385,-.0120),(.0300,-.0270),(.0180,-.0350),(.0075,-.0370)],40),True,40)
add_bm("Trim",lathe(fc,fa,[(.0075,-.0370),(.0085,-.0250),(.0078,-.0190),(0,-.0180)],16),True,40)
add_bm("LampCover",lathe(fc,fa,[(.0425,.0010),(.0300,.0034),(.0150,.0046),(0,.0050)],32),True,70)
b=inset(FP,.0030).copy(); Y7=lambda x,z:FY(*clampin((x,z),fi))+.085; b[:,1]=[Y7(p[0],p[2]) for p in b]; bucket("Shadow",b,[(-.004,-.060),(-.003,0),(-.003,.001)],yb=Y7,mirror=True)
for X in (np.linspace(.472,.543,5),np.linspace(.806,.850,4)):      # dark backing where the bumper posts meet the lip
    add_bm("Shadow",loft([[(x,(sk(x,z+dz) or yedge(x,z))+d,z+dz) for z in (lipz(x),) for dz,d in ((-.010,.012),(.006,.012),(.014,.013),(.014,.017),(-.010,.016))] for x in X]),True,30)
for x,z in ((.600,.452),(.260,.436)):      # parking sensors
    y=sk(x,z); g=Vector(((sk(x+.006,z)-sk(x-.006,z))/.012,-1,(sk(x,z+.006)-sk(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y,z),g,[(.0095,-.004),(.0095,.0006),(.0083,.0015),(.0068,.0015),(.0062,.0009),(0,.0013)],16),True,35)
# ---- headlamps: dark housing, reflector lamp, projector lamp, eyebrow, amber corner
underlay("Shadow","lamp_F",.018,.012,.010)
tag("d_headlamp")
d=PD["lamp_F"]; LB=BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:d["nsurf"]]); LPA,LNA=loopof("lamp_F")
def cover(x,z): h=LB.ray_cast(Vector((x,-3,z)),Vector((0,1,0))); return h[0].y if h[0] else None
LPc=ccw(resample(LPA,110)); _lin=inset(relax(LPc,2),.010); _yl=ringy(LPc,LPc[:,1]); cov=lambda x,z:cover(x,z) or _yl(x,z); FL=lambda x,z:cov(*clampin((x,z),_lin))
YH=lambda x:I_(x,[.45,.50,.56,.62,.70,.76,.81],[-1.945,-1.905,-1.872,-1.850,-1.800,-1.722,-1.690])
bm=BM(); rows=[]
for o,k in ((.0015,0),(.0040,1),(.0075,2),(.0105,3)):
    r=inset(relax(LPc,1),o); rows.append([bm.verts.new((p[0],q[1]+.003 if k==0 else FL(p[0],p[2])+.006 if k==1 else max(FL(p[0],p[2])+.008,(FL(p[0],p[2])+YH(p[0]))/2) if k==2 else max(YH(p[0]),FL(p[0],p[2])+.010),p[2])) for p,q in zip(r,LPc)])
for r in rows:
    for v in r:
        h=LB.find_nearest(v.co); n=h[1] if h[1].y<0 else -h[1]; e=(v.co-h[0]).dot(n)
        if e>-.0030 and (v.co-h[0]).length<.03: v.co-=n*(e+.0030)
for a,b in zip(rows,rows[1:]):
    for q in range(len(a)): bm.faces.new((a[q],a[(q+1)%len(a)],b[(q+1)%len(a)],b[q]))
mc=Vector((LPc[:,0].mean(),0,LPc[:,2].mean()))
for f in bm.faces: f.normal_update(); c=f.calc_center_median(); (f.normal.dot(Vector((mc.x-c.x,-.05,mc.z-c.z)))<0) and f.normal_flip()
add_bm("Trim",bm,True,45)
fl=inset(relax(LPc,1),.0100); x0_,x1_=fl[:,0].min()+.0004,fl[:,0].max()-.0004; bm=BM(); pr=None
for x in np.linspace(x0_,x1_,30):      # back wall
    a,b=zspan(x,fl); cur=[bm.verts.new((x,max(YH(x),FL(x,z)+.010),z)) for z in np.linspace(a,b,6)]
    if pr: [bm.faces.new((pr[k],cur[k],cur[k+1],pr[k+1])) for k in range(5)]
    pr=cur
bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y>0]; add_bm("Shadow",bm,True,15)
def ribs(c,r,h0,h1,n=8,part="Chrome"):      # small raised lugs round a lamp ring
    for i in range(n):
        a=2*pi*i/n+pi/n; q=[(c[0]+math.cos(a+s)*rr,c[1]+dy,c[2]+math.sin(a+s)*rr) for s,rr,dy in ((-.055,r-.001,h1),(-.055,r+.0014,h0),(.055,r+.0014,h0),(.055,r-.001,h1))]; p=[(c[0]+math.cos(a+s)*(r-.0062),c[1]+dy,c[2]+math.sin(a+s)*(r-.0062)) for s,dy in ((-.055,h1),(-.055,h0-.0016),(.055,h0-.0016),(.055,h1))]; add_bm(part,loft([q,p]),True,40)
tag("d_high"); c1=(.5345,-1.9210,.6215); a1=(0,-1,0)
add_bm("Trim",lathe(c1,a1,[(.0455,-.052),(.0455,-.0060),(.0465,-.0050)],40),True,40)
add_bm("Chrome",lathe(c1,a1,[(.0468,-.0110),(.0470,-.0020),(.0458,.0020),(.0436,.0028),(.0420,.0010),(.0412,-.0050),(.0400,-.0130)],40),True,36); ribs((c1[0],c1[1],c1[2]),.0466,-.0016,.0090)
add_bm("InteriorTrim",lathe(c1,a1,[(.0400,-.0130),(.0372,-.0270),(.0310,-.0390),(.0215,-.0470),(.0100,-.0500)],36),True,60)
add_bm("Headlights",lathe(c1,a1,[(.0100,-.0500),(.0100,-.0330),(.0082,-.0270),(.0045,-.0238),(0,-.0230)],18),True,60)
tag("d_low"); c2=(.6590,-1.8950,.6440); yy=max(cov(c2[0]+.055*math.cos(a),c2[2]+.055*math.sin(a)) for a in np.linspace(0,6.283,17)); c2=(c2[0],max(c2[1],yy+.012),c2[2]); say("projector y",round(c2[1],3))
add_bm("Trim",lathe(c2,a1,[(.0560,-.060),(.0560,-.0100),(.0575,-.0080)],44),True,40)
add_bm("Chrome",lathe(c2,a1,[(.0578,-.0150),(.0582,-.0030),(.0568,.0020),(.0542,.0030),(.0522,.0010),(.0512,-.0060),(.0490,-.0100),(.0462,-.0085),(.0448,-.0110),(.0440,-.0180)],44),True,36); ribs(c2,.0578,-.0016,.0100)
add_bm("Trim",lathe(c2,a1,[(.0440,-.0180),(.0425,-.0300),(.0400,-.0310)],40),True,40)
add_bm("InteriorTrim",lathe(c2,a1,[(.0405,-.0330),(.0402,-.0230),(.0384,-.0205),(.0366,-.0220),(.0362,-.0250)],40),True,40)
add_bm("Headlights",lathe(c2,a1,[(.0364,-.0240),(.0345,-.0165),(.0290,-.0095),(.0200,-.0045),(.0100,-.0018),(0,-.0010)],36),True,70)
tag("d_drl"); z0=lambda x:I_(x,[.470,.507,.604,.707,.760,.800],[.6735,.6810,.6905,.7075,.7255,.7440])      # eyebrow that closes the lamp towards the bonnet, with a bright line along its edge
fb=inset(relax(LPc,1),.0052); bm=BM(); pr=None; X=np.linspace(max(fb[:,0].min()+.002,.503),.7900,30); ed_=[]
for x in X:
    r=zspan(x,fb); a,b=min(z0(x),r[1]-.0010),r[1]; cur=[]
    for t in np.linspace(0,1,6): z=a+(b-a)*t; y=FL(x,z)+.0042+.0148*(1-t)**1.1; cur.append(bm.verts.new((x,y,z)))
    y=FL(x,a)+.0190; ed_.append((x,y,a)); cur=[bm.verts.new((x,y+.030,a+.0010)),bm.verts.new((x,y+.0022,a-.0020))]+cur
    if pr: [bm.faces.new((pr[k],cur[k],cur[k+1],pr[k+1])) for k in range(len(cur)-1)]
    pr=cur
bm.normal_update(); [f.normal_flip() for f in bm.faces if (f.normal.y>0 if abs(f.normal.y)>.3 else f.normal.z>0)]; add_bm("InteriorTrim",bm,True,30)
ed_=ed_[1:-2]; add_bm("Headlights",loft([[(x,y-.0008,z+.0006),(x,y-.0034,z+.0016),(x,y-.0044,z+.0048),(x,y-.0030,z+.0080),(x,y+.0016,z+.0086)] for x,y,z in ed_]),True,40)
tag("d_signal"); XA=np.linspace(.7080,.7790,9); R=[]      # amber corner
for x in XA:
    r=zspan(x,inset(relax(LPc,1),.0125)); a=max(r[0],.5900+(x-.708)*.12); b=min(z0(x)-.0065,r[1]-.001); y=max(FL(x,(a+b)/2)+.030,YH(x)-.012); R.append([(x,y+.006,a),(x,y,a+.002),(x,y-.0015,(a+b)/2),(x,y,b-.002),(x,y+.006,b)])
add_bm("Amber",loft(R,False,False,False),True,30); yb=np.interp(.752,XA,[r[2][1] for r in R]); add_bm("Amber",lathe((.7500,yb+.001,.6680),(.35,-1,0),[(.0150,0),(.0145,.0050),(.0110,.0085),(.0050,.0102),(0,.0105)],20),True,60)
tag("d_headlamp"); RR=[]      # trim piece between projector and amber corner
for z in np.linspace(.5920,.6960,9): x=.7070-.010*(1-((z-.644)/.052)**2)*-1; RR.append([(x-.004,max(YH(x)-.020,FL(x,z)+.012),z),(x,max(YH(x)-.026,FL(x,z)+.010),z),(x+.004,max(YH(x)-.020,FL(x,z)+.012),z),(x,YH(x)+.004,z)])
add_bm("Chrome",loft(RR),True,40)
tag("d_front")
