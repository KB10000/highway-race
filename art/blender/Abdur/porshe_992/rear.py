# rear.py (exec'd by asm.py): Porshe 992 rear: light bar in its dark housing, lettering, oval tips, sensors, plate, slatted engine cover, wing
exec(open(D+"/kitm.py").read())
for c_,L_G in {"P":[[(.1,0),(.1,1),(.74,1),(.9,.86),(.9,.58),(.74,.44),(.1,.44)]],"O":[[(.28,1),(.72,1),(.9,.84),(.9,.16),(.72,0),(.28,0),(.1,.16),(.1,.84),(.28,1)]],"R":[[(.1,0),(.1,1),(.74,1),(.9,.86),(.9,.60),(.74,.46),(.1,.46)],[(.55,.46),(.9,0)]],"S":[[(.9,.84),(.76,1),(.24,1),(.1,.86),(.1,.64),(.24,.52),(.76,.48),(.9,.36),(.9,.14),(.76,0),(.24,0),(.1,.16)]],"H":[[(.1,0),(.1,1)],[(.9,0),(.9,1)],[(.1,.5),(.9,.5)]],"E":[[(.9,1),(.1,1),(.1,0),(.9,0)],[(.1,.5),(.8,.5)]],"U":[[(.1,1),(.1,.16),(.26,0),(.74,0),(.9,.16),(.9,1)]],"B":[[(.1,0),(.1,1),(.72,1),(.86,.88),(.86,.62),(.72,.5),(.1,.5)],[(.72,.5),(.9,.38),(.9,.12),(.74,0),(.1,0)]],"9":[[(.1,.1),(.26,0),(.74,0),(.9,.16),(.9,.84),(.74,1),(.26,1),(.1,.86),(.1,.6),(.26,.46),(.9,.46)]],"2":[[(.1,.84),(.26,1),(.74,1),(.9,.84),(.9,.64),(.1,.0),(.9,0)]]}.items(): GL.setdefault(c_,L_G)
tag("d_tail")
both=lambda R:[[(-p[0],p[1],p[2]) for p in r] for r in R[:0:-1]]+R      # half a car of cross-sections -> whole width
def sweep(part,R,ax=None,ang=40,cap=False):      # open sheet over the full width; ax: side it must face
    bm=loft(both(R),cap,cap,cap); bm.normal_update()
    if ax is not None and sum(f.normal.dot(Vector(ax))*f.calc_area() for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(part,bm,False,ang)
# ---- housing: ledge behind the bumper edge and an upright dark wall up to the lid
_l=np.array(max(PD["bumper_R"]["loops"],key=len),float); _i=[k for k in range(len(_l)) if _l[k][0]>-1e-6 and _l[k][2]>.705 and _l[k][1]>1.60 and _l[k][0]<.835]; _b=_l[_i]; _k=int(_b[:,0].argmin()); _b=_b if _b[0][0]<_b[-1][0] else _b[::-1]
BE=resample(_b,64,False); BE[0,0]=0; say("housing edge",BE[0].round(3),BE[-1].round(3))
def inw(P): T=np.gradient(P,axis=0); N_=np.c_[-T[:,1],T[:,0],T[:,0]*0]; N_/=np.linalg.norm(N_,axis=1)[:,None]; N_*=-np.sign(N_[0,1]); return N_      # flat direction into the car
IN=inw(BE); IN[0]=(0,-1,0); s_=np.clip((BE[:,0]-.40)/.05,0,1); DEP=.012+.030*s_*s_*(3-2*s_); zs=np.where(BE[:,0]<.45,.7785,BE[:,2]+.003); ztop=np.interp(BE[:,0],(0,.60,.70,.76,.83),(.826,.822,.815,.785,.772))
for _ in range(6): IN[1:-1]=(IN[:-2]+2*IN[1:-1]+IN[2:])/4
IN/=np.linalg.norm(IN,axis=1)[:,None]
sweep("Trim",[[tuple(p+i*.0015-[0,0,.004]),tuple(p+i*.003+[0,0,.0006]),tuple(p+i*d+[0,0,.0006])] for p,i,d in zip(BE,IN,DEP)],(0,0,1))
DK=np.array(spl([(0,2.170,.815),(.155,2.165,.814),(.309,2.144,.813),(.430,2.113,.811),(.514,2.077,.809),(.605,2.014,.805),(.650,1.966,.803),(.685,1.915,.803),(.730,1.835,.796),(.770,1.740,.788),(.795,1.660,.784)],120),float); ID=inw(DK); ID[0]=(0,-1,0); DW=DK+ID*.012
_q=np.array([DW[int(np.linalg.norm((DW-(p+i*.045))[:,:2],axis=1).argmin())] for p,i in zip(BE,IN)]); _q[0,0]=0
for _ in range(4): _q[1:-1]=(_q[:-2]+2*_q[1:-1]+_q[2:])/4
sweep("Trim",[[tuple(p+i*d+[0,0,.0006]),tuple(np.r_[(p+i*d)[:2],z]),(q[0],q[1],max(z+.0004,.7785 if p[0]<.70 else 0)),(q[0],q[1],q[2]+.010)] for p,i,d,z,q in zip(BE,IN,DEP,zs,_q)],(0,1,0),30)
underlay("Shadow","deck",.012,.012,.010); underlay("Shadow","refl",.006,.010,.006); underlay("Shadow","vent_R",.006,.010,.006)
sweep("Taillights",[[(x,y-.012,.9440),(x,y,.9440),(x,y+.0015,.9462),(x,y-.004,.9560),(x,y-.012,.9590)] for x,y in zip(np.linspace(0,.198,9),np.interp(np.linspace(0,.198,9),(0,.12,.20),(2.1675,2.1645,2.1595)))],None,50,True)
# ---- full-width light bar: smoked lens with a red strip
B0=np.array(spl([(0,2.187,.781),(.095,2.186,.781),(.189,2.178,.780),(.278,2.165,.7795),(.367,2.147,.778),(.433,2.127,.777),(.489,2.104,.777),(.537,2.081,.776),(.590,2.044,.775),(.644,1.991,.774),(.676,1.950,.774),(.702,1.905,.775),(.714,1.880,.777)],52),float); IB=inw(B0); IB[0]=(0,-1,0)
hB=np.interp(B0[:,0],(0,.3,.60,.69,.714),(.0245,.0240,.0200,.0130,.0040))
def BP(p,i,h,t,l=0.): return tuple(p+i*(.034*t**1.7*h/.0245-l)+[0,0,h*t])
sweep("TailLens",[[tuple(p+i*.030-[0,0,.002])]+[BP(p,i,h,t) for t in (-.04,.03,.12,.35,.62,.86,1.)]+[tuple(p+i*.052+[0,0,h])] for p,i,h in zip(B0,IB,hB)],(0,1,0),60)
sweep("Taillights",[[BP(p,i,h,.14,-.001),BP(p,i,h,.17,.0016),BP(p,i,h,.44,.0016),BP(p,i,h,.47,-.001)] for p,i,h in zip(B0[:-4],IB,hB)],None,50,True)
# ---- corner lens: red hook, amber-free, small white reversing light at its inner end
PL=BVHTree.FromPolygons([tuple(p) for p in PD["lampR"]["v"]],PD["lampR"]["f"][:PD["lampR"]["nsurf"]])
def onlens(part,P,hw,lift,n=26):      # raised strip on the lens; P=(x,z), looked at from behind
    Q=np.array(spl([(x,0,z) for x,z in P],n),float); R=[]; w_=np.interp(np.linspace(0,1,n),(0,.12,.88,1),(.35,1,1,.35))
    for p,w in zip(Q,w_):
        r=[]
        for o,l in ((-1,-.0012),(-.8,lift),(.8,lift),(1,-.0012)):
            h=PL.ray_cast(Vector((p[0],2.6,p[2]+o*hw*w)),Vector((0,-1,0)))
            if h[0] is None: break
            nn=h[1] if h[1].y>0 else -h[1]; r.append(tuple(h[0]+nn*l))
        if len(r)==4: R.append(r)
    say("lens strip",part,len(R)); add_bm(part,loft(R),True,45)
tag("d_brake"); onlens("Taillights",[(.560,.7385),(.620,.7364),(.682,.7349)],.0034,.0018); tag("d_signal"); onlens("Taillights",[(.690,.7348),(.725,.7352),(.765,.7380)],.0034,.0018,16); tag("d_reverse"); onlens("Headlights",[(.492,.7410),(.515,.7403),(.540,.7395)],.0030,.0016,10); tag("d_tail")
underlay("Shadow","lampR",.004,.010,.010)
# ---- word across the housing, model name on the bumper
yh=lambda x:float(np.interp(abs(x),BE[:,0],BE[:,1]))-.012
def hface(a,b): x=-a; g=Vector((-(yh(x+.004)-yh(x-.004))/.008,1,0)).normalized(); return (x,yh(x),.7625+b),g
tag("d_rear"); text3("Chrome","PORSHE",hface,.0430,.0205,.0380,.0052,.0085); text3("Trim","992",yface(rear_y,.0635,.7130,-1,1),.0190,.0150,.0070,.0030,.0016); text3("Trim","TURBO",yface(rear_y,-.0435,.7130,-1,1),.0190,.0150,.0070,.0030,.0016)
# ---- plate, camera grip, sensors
zp=.5520; pw,ph=.1500,.0720; Yr=lambda z:rear_y(0,z); sP=(Yr(zp+.06)-Yr(zp-.06))/.12; yp=max(rear_y(x,z) or 0 for x in(0,.08,.148) for z in(zp-.07,zp,zp+.07)); Yp=lambda b,y:max(yp,Yr(zp))+.0030+y
add_bm("Trim",loft([[(a,Yp(b,y),zp+b) for a,b in rrect(pw+i,ph+i,.008,2)] for i,y in ((.004,-.030),(.004,.0040),(.0028,.0054),(-.0005,.0054),(-.0005,.0030))],False,False),False,30); add_bm("InteriorTrim",loft([[(a,Yp(b,y),zp+b) for a,b in rrect(pw-.001,ph-.001,.006,2)] for y in (.0010,.0034)]),False,30)
text3("Trim","PRS 992".replace(" ",""),lambda a,b:((-a,Yp(b,.0034),zp+b),(0,1,0)),.0260,.0560,.0100,.0075,.0010)
zg=zp+ph+.012; add_bm("Trim",loft([[(x,rear_y(0,zg)+d,zg+e) for d,e in ((-.012,-.006),(.006,-.006),(.009,-.002),(.007,.005),(-.012,.006))] for x in np.linspace(-.045,.045,5)]),False,30); add_bm("Glass",lathe((0,rear_y(0,zg)+.004,zg-.004),(0,.6,-.8),[(.0055,0),(.0050,.003),(.0005,.0044)],14,False,True),False,50)
def rsens(x,z):
    y=rear_y(x,z)
    if y is None: say("no sensor",x,z); return
    g=Vector((-(rear_y(x+.006,z)-rear_y(x-.006,z))/.012,1,-(rear_y(x,z+.006)-rear_y(x,z-.006))/.012)).normalized(); c=Vector((x,y,z))-g*.001
    add_bm("Shadow",lathe(c,g,[(.0106,0),(.0102,.0014),(.0092,.0014)],18),True,30); add_bm("Body",lathe(c,g,[(.0092,.0014),(.0082,.0022),(.0046,.0026),(.0004,.0027)],18,False,True),True,60)
rsens(.310,.560); rsens(.700,.480)
# ---- oval tips with two round pipes inside
def rring(part,P,secs,mirror=True,ang=34,cap=None):
    R=[inset(P,-o)+[0,d,0] for o,d in secs]; bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces)
    if abs(t)<1e-7 or t<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(part,bm,mirror,ang)
    if cap: bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in R[-1]]); bm.normal_update(); f.normal.y<0 and f.normal_flip(); add_bm(cap,bm,mirror,20)
XT,ZT=.420,.3300; TY=lambda x,z:2.2460-.20*(x-XT)-.10*(z-ZT)
TB=lambda x,z:2.2280-.18*(x-XT)+.25*(z-ZT)
def oval(rx,rz,n=52,TY=TY): a=np.linspace(0,2*pi,n+1)[:-1]; P=np.stack([XT+rx*np.sign(np.cos(a))*np.abs(np.cos(a))**.92,a*0,ZT+rz*np.sign(np.sin(a))*np.abs(np.sin(a))**.92],1); P[:,1]=[TY(p[0],p[2]) for p in P]; return ccw(P)
OV=oval(.0730,.0480); rring("Trim",oval(.0880,.0620,52,TB),[(0,-.004),(-.0100,0),(-.0170,-.004),(-.0180,-.040)]); rring("Chrome",OV,[(-.0005,-.120),(0,-.020),(.0002,-.002),(-.0014,.0026),(-.0045,.0042),(-.0080,.0024),(-.0096,-.002),(-.0104,-.030)]); rring("Trim",OV,[(-.0104,-.030),(-.0120,-.075)],cap="Shadow")
for dx in (-.0290,.0290): add_bm("Chrome",lathe((XT+dx,2.1720,ZT),(0,1,0),[(.0265,0),(.0265,.030),(.0250,.032),(.0235,.030),(.0230,.004)],26),True,40); add_bm("Shadow",lathe((XT+dx,2.1720,ZT),(0,1,0),[(.0232,.006),(0,.0062)],22),True,40)
# ---- diffuser fins
DS=BVHTree.FromPolygons([tuple(p) for p in PD["diffuser"]["v"]],PD["diffuser"]["f"][:2*PD["diffuser"]["nsurf"]])
def dy(x,z):
    h=DS.ray_cast(Vector((x,3,z)),Vector((0,-1,0))); return h[0].y if h[0] else None
for x in (0,.082,.164,.232):
    zz=[z for z in np.linspace(.262,.400,12) if dy(x,z)]; ym=max(dy(x,z) for z in zz); R=[]
    for z in zz: y=dy(x,z); yo=max(y+.004,ym-.012-.10*abs(z-.33)); R.append([(x-.0035,y-.008,z),(x-.0028,yo-.002,z),(x,yo,z),(x+.0028,yo-.002,z),(x+.0035,y-.008,z)])
    add_bm("Carbon",loft(R),x>0,40)
# ---- engine cover between rear glass and wing
tag("d_cover"); _dx=((0,.1,.2,.3,.4,.44,.47,.51,.56),(0,.001,.006,.014,.027,.032,.040,.051,.068))
ZC=lambda x,y:float(np.interp(y,(1.56,1.60,1.64,1.68,1.72,1.76,1.80,1.84,1.88,1.92,1.96),(1.042,1.030,1.016,1.005,.992,.981,.969,.955,.938,.918,.898)))-float(np.interp(abs(x),*_dx))
YE=lambda x:float(np.interp(x,(0,.102,.199,.273,.346,.457,.492,.52),(1.638,1.638,1.633,1.626,1.617,1.596,1.560,1.555)))-.006
XE=lambda y:float(np.interp(y,(1.549,1.615,1.812,1.87),(.490,.498,.552,.560)))-.004
def patch(part,G,up=(0,0,1),mirror=True,ang=50): quadsheet(part,G,up,mirror,ang)
Yc=1.742; X_=np.r_[np.linspace(0,.44,14),.455,.470]
G=[]
for t in np.linspace(0,1,7): G.append([(x,(lambda y:y)(YE(x)+(Yc-YE(x))*t),ZC(x,YE(x)+(Yc-YE(x))*t)-(.003 if t==0 else 0)) for x in X_])
patch("Trim",G); patch("Trim",[[(x,Yc+a,ZC(x,Yc)-b) for x in X_] for a,b in ((0,0),(.003,-.0 +.003),(.003,.050))],(0,1,0))
patch("Trim",[[(x,y,ZC(min(x,.47),y)-.0+(-(x-.47)*1.0 if x>.47 else 0)) for x in (.470,.485,XE(y))] for y in np.linspace(1.580,1.860,13)]); patch("Trim",[[(x,y,ZC(x,y)) for x in (.455,.470)] for y in np.linspace(Yc,1.860,6)])
patch("Trim",[[(.455,y,ZC(.455,y)-b) for b in (0,.055)] for y in np.linspace(Yc,1.90,7)],(-1,0,0))
patch("Shadow",[[(x,y,ZC(x,y)-.050) for x in np.linspace(0,.458,8)] for y in np.linspace(Yc-.004,1.975,7)])
patch("Shadow",[[(.458,y,ZC(.458,y)-d) for y in np.linspace(Yc-.004,1.975,7)] for d in (.050,.003)],(-1,0,0)); patch("Shadow",[[(x,1.975,ZC(x,1.975)-d) for x in np.linspace(0,.458,8)] for d in (.050,.003)],(0,-1,0)); patch("Shadow",[[(x,Yc-.004,ZC(x,Yc-.004)-d) for x in np.linspace(0,.458,8)] for d in (.050,.003)],(0,1,0))      # closed all round: no looking out sideways through the slats
for x in np.arange(.022,.45,.0440):
    yb=1.955-.05*(x/.44)**2; R=[]
    for y in np.linspace(Yc-.002,yb,9): z=ZC(x,y)+.0012-(.004 if y>yb-.004 else 0); R.append([(x-.0032,y,z-.044),(x-.0026,y,z-.0012),(x-.0010,y,z),(x+.0010,y,z),(x+.0026,y,z-.0012),(x+.0032,y,z-.044)])
    add_bm("Trim",loft(R),True,40)
for y in np.arange(1.762,1.945,.0300):
    R=[]
    for x in np.linspace(0,.455,9): z=ZC(x,y)-.017; R.append([(x,y-.010,z+.0020),(x,y+.010,z-.0060),(x,y+.0105,z-.0085),(x,y-.0095,z-.0010)])
    add_bm("Trim",loft(both(R)),False,40)
# ---- wing: thin blade with a turned-up trailing edge and pointed ends, on two short struts
tag("d_wing"); W_X=(0,.062,.115,.177,.238,.299,.363,.427,.519,.589,.625,.655,.676,.686)
TEy=(2.177,2.177,2.174,2.169,2.162,2.153,2.139,2.123,2.090,2.052,2.024,1.990,1.955,1.925); TEz=(.973,.973,.9735,.973,.971,.970,.968,.965,.959,.953,.9500,.9470,.9445,.9430)
LEy=(1.962,1.961,1.959,1.955,1.947,1.938,1.926,1.909,1.884,1.876,1.877,1.881,1.889,1.905); LEz=(.966,.9655,.965,.964,.962,.960,.957,.951,.940,.9365,.9365,.9375,.939,.9410)
u_=np.r_[np.linspace(0,.60,22),np.linspace(.615,.686,9)]; cs=lambda v:np.interp(u_,np.linspace(0,.686,60),np.array(spl([(x,q) for x,q in zip(W_X,v)],600),float)[:,1][[int(np.abs(np.array(spl([(x,q) for x,q in zip(W_X,v)],600),float)[:,0]-t).argmin()) for t in np.linspace(0,.686,60)]])
R=[]
for x,ty,tz,ly,lz in zip(u_,cs(TEy),cs(TEz),cs(LEy),cs(LEz)):
    c=ty-ly; k=min(1.,((.692-x)/.10))**.6 if x>.592 else 1.; th=.0150*k; ql=lambda t:(ly+c*t,lz+(tz-lz)*t); r=[]
    for t,h in ((0,-.30*th),(.02,0),(.12,.0012*k),(.40,0),(.70,-.0010*k),(.88,.0012*k),(.965,.0062*k),(.995,.0066*k),(1.,.0040*k),(1.,-.35*th),(.985,-.60*th),(.75,-1.05*th),(.40,-1.15*th),(.10,-.95*th),(.015,-.60*th)): y,z=ql(t); r.append((x,y,z+h))
    R.append(r)
bm=loft(both(R),True,True); bm.normal_update(); add_bm("Body",bm,False,42)
R=[[(.415+a,2.020+b,z) for a,b in rrect(.012,.055,.010,3)] for z in (.900,.9470)]; add_bm("Trim",loft(R),True,35)
tag()
_zt=lambda x,y:min([q for q in (outz(x+a,y+b) for a in (-.008,0,.008) for b in (-.008,0,.008)) if q] or [.80])-.0060
quadsheet("Shadow",[[(x,1.655-(x-.62)*.10,.735+(_zt(x,1.655-(x-.62)*.10)-.735)*k) for x in np.linspace(.62,.850,8)] for k in (0,.5,1)],(0,1,0))      # closes the shoulder above the tail lamp from inside
