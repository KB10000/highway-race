# front.py (exec'd by asm.py): Porshe 992 front: lamps, side intakes, centre intake, sensors, crest, wipers
f3=lambda *a:Vector(a)
def lin(x,X,Y): return float(np.interp(x,X,Y))
YF=lambda x:lin(abs(x),(0,.15,.25,.33,.42,.5,.6,.7,.76,.8,.83,.88),(-2.235,-2.229,-2.218,-2.205,-2.181,-2.139,-2.078,-2.009,-1.968,-1.940,-1.900,-1.84))
YG=lambda x:lin(abs(x),(.34,.6,.84),(-1.985,-1.866,-1.745))
YS=lambda x:lin(abs(x),(.36,.42,.5,.6,.7,.76,.82),(-2.119,-2.112,-2.074,-2.026,-1.975,-1.941,-1.902))
def duct(part,rings,mirror=True,ang=30,cap=False):
    """open tunnel seen from inside: faces look at the axis"""
    bm=BM(); R=[[bm.verts.new(p) for p in r] for r in rings]; k=len(R[0])
    for a,b in zip(R,R[1:]):
        c=sum((v.co for v in a+b),Vector())/(2*k)
        for i in range(k):
            f=bm.faces.new((a[i],a[(i+1)%k],b[(i+1)%k],b[i])); f.normal_update()
            if f.normal.dot(c-f.calc_center_median())<0: f.normal_flip()
    if cap: f=bm.faces.new(R[-1]); f.normal_update(); (f.normal.dot(sum((v.co for v in R[0]),Vector())/k-f.calc_center_median())<0) and f.normal_flip()
    add_bm(part,bm,mirror,ang)
def quadsheet(part,P,up,mirror=True,ang=60):      # rows of points -> sheet that faces `up`
    bm=BM(); R=[[bm.verts.new(p) for p in r] for r in P]
    for a,b in zip(R,R[1:]):
        for i in range(len(a)-1): f=bm.faces.new((a[i],a[i+1],b[i+1],b[i])); f.normal_update(); f.normal.dot(Vector(up))<0 and f.normal_flip()
    add_bm(part,bm,mirror,ang)
def bar(part,path,sec,mirror=True,ang=35,cap=True): add_bm(part,loft([[Vector(p)+Vector(s) for s in sec] for p in path],cap,cap),mirror,ang)
#---- side intakes: tunnel, radiator with fins, three blades, post
Xs=np.linspace(.372,.820,10)
duct("Trim",[[(.386,YF(.386)+.055,.245),(.822,YF(.822)+.030,.245),(.822,YF(.822)+.030,.452),(.386,YF(.386)+.055,.425)],[(.372,YG(.372),.245),(.838,YG(.838),.245),(.838,YG(.838),.440),(.372,YG(.372),.430)]])
quadsheet("GrilleMesh",[[(x,YG(x)-.002,z) for x in np.linspace(.366,.842,6)] for z in (.242,.435)],(-.45,-1,0))
for x in np.linspace(.385,.825,23): add_bm("GrilleMesh",loft([[(x-.0035,YG(x)-.001,z),(x+.0035,YG(x)-.001,z),(x,YG(x)-.013,z)] for z in (.246,.430)],False,False),True,30)
for z in np.linspace(.262,.42,7): bar("GrilleMesh",[(x,YG(x)-.012,z) for x in np.linspace(.374,.832,4)],[(0,.008,-.003),(0,-.004,0),(0,.008,.003)],cap=False)
for z in (.367,.323,.283):      # aerofoil blades
    bar("Trim",[(x,YS(x),z) for x in np.linspace(.372,.812,10)],[(0,-.004,.000),(0,.002,.0042),(0,.022,.0040),(0,.040,-.0005),(0,.022,-.0040),(0,.002,-.0042)],ang=40)
    add_bm("Trim",lathe((.612,YS(.612)+.030,z-.012),(0,0,1),[(.007,0),(.007,.024)],8,True,True),True)
bar("Trim",[(.612,YS(.612)+.040,.246),(.612,YS(.612)+.040,.42)],[(-.007,0,0),(.007,0,0),(.007,.022,0),(-.007,.022,0)])
quadsheet("Shadow",[[(x,YF(x)+.040,z) for x in np.linspace(.47,X,10)] for z,X in ((.392,.842),(.460,.838),(.490,.824))],(.45,-1,0))      # closes the space behind the light bars
quadsheet("Shadow",[[(a,-1.866 if z<.46 else -1.850,z),(b,-1.820,z),(c,-1.744,z)] for z,a,b,c in ((.240,.836,.834,.834),(.300,.843,.840,.838),(.440,.844,.840,.838),(.470,.836,.836,.834),(.488,.822,.824,.826))],(-1,-.25,0))      # outer end of the intake, behind the light bars
quadsheet("Trim",[[(x,YF(x)+a,.392) for x in np.linspace(.47,.80,8)] for a in (.012,.040)],(0,0,-1))
_bt=BVHTree.FromPolygons([tuple(p) for p in PD["bumper_F"]["v"]],[tuple(f) for f in PD["bumper_F"]["f"][:2*PD["bumper_F"]["nsurf"]]])
def _in(y,z):      # 2.5 mm inside the bumper's skin
    q=[_bt.ray_cast(Vector((2,y+a,z+b)),Vector((-1,0,0)))[0] for a in (-.003,0,.003) for b in (-.003,0,.003)]; q=[h.x for h in q if h and h.x>.5]; return min(q)-.0025 if q else .84
quadsheet("Shadow",[[(_in(y,z),y,z) for y in (-1.895,-1.885,-1.875,-1.865,-1.855,-1.840,-1.815,-1.780,-1.745)] for z in (.440,.450,.460,.470,.480,.500,.520)],(-1,-.25,0))      # lining of the outer upper corner
#---- light bars: two round-edged strips, thin and slanted at the inner end
_dy=np.poly1d(np.polyfit((.507,.54,.58,.62,.66,.71,.755,.775),(-2.133,-2.109,-2.083,-2.060,-2.034,-1.999,-1.968,-1.953),3))
for zc,hh,x0 in ((.4385,.0082,.519),(.4095,.0085,.507)):
    R_=[]
    for x in np.r_[x0,x0+.004,x0+.012,np.linspace(x0+.028,.772,12),.775]:
        k=min(1,.30+(x-x0)/.018) if x<.77 else (1 if x<.774 else .7); R_.append([(x+.010*(b/hh)*(x<x0+.03),_dy(x)+a,zc+b*k) for a,b in ((.022,-hh),(.004,-hh),(.0008,-hh*.72),(-.0008,0),(.0008,hh*.72),(.004,hh),(.022,hh))])
    add_bm("Headlights",loft(R_),True,50)
quadsheet("Trim",[[(x,y,z) for x,y in ((.335,YF(.335)+.020),(.352,YF(.352)+.034),(.388,YF(.386)+.062))] for z in (.232,.45)],(.6,-1,0))      # closes the inner end behind the painted post
quadsheet("Trim",[[(x,y,z) for x in np.linspace(-.345,.345,12)] for y,z in ((-2.176,.2520),(-2.170,.2300))],(0,-1,0),False)
quadsheet("Shadow",[[(x,YF(x)+a,z) for x in np.linspace(.226,.345,6)] for z,a in ((.236,.030),(.262,.058),(.375,.060))],(0,-1,0))
#---- centre intake: tray, radiator, distance radar, camera, fog sensors
duct("Trim",[[(-.236,-2.176,.2515),(.236,-2.176,.2515),(.236,-2.176,.3665),(-.236,-2.176,.3665)],[(-.236,-2.062,.2515),(.236,-2.062,.2515),(.236,-2.062,.3665),(-.236,-2.062,.3665)]],False)
quadsheet("GrilleMesh",[[(x,-2.064,z) for x in (-.24,.24)] for z in (.249,.369)],(0,-1,0),False)
for x in np.linspace(.066,.228,12): add_bm("GrilleMesh",loft([[(x-.0035,-2.0635,z),(x+.0035,-2.0635,z),(x,-2.075,z)] for z in (.252,.366)],False,False),True,30)
for z in np.linspace(.266,.352,6): bar("GrilleMesh",[(.056,-2.075,z),(.236,-2.075,z)],[(0,.008,-.003),(0,-.004,0),(0,.008,.003)],cap=False)
RB=lambda hx,hz,cz,y,r=.008:[(x,y,cz+z) for x,z in rrect(hx,hz,r,2)]
add_bm("Trim",loft([RB(.054,.0480,.304,-2.066),RB(.054,.0480,.304,-2.158),RB(.050,.0440,.304,-2.163),RB(.044,.0385,.304,-2.163),RB(.041,.0355,.304,-2.157)]),False,30)
add_bm("Trim",lathe((0,-2.156,.303),(0,-1,0),[(.0345,0),(.0345,.010),(.0315,.0125),(.0285,.0100),(.0270,.006)],28,False,False),False,35)
add_bm("Carbon",lathe((0,-2.156,.303),(0,-1,0),[(.0275,.006),(.0250,.012),(.0180,.0175),(.0080,.0205),(.001,.021)],24,False,True),False,60)
add_bm("Trim",loft([RB(.019,.011,.3585,-2.10,.004),RB(.019,.011,.3585,-2.198,.004),RB(.0165,.0085,.3585,-2.201,.004)]),False,30)
add_bm("Glass",lathe((0,-2.2005,.3585),(0,-1,0),[(.0072,0),(.0066,.002),(.0035,.0032),(.0005,.0036)],16,False,True),False,60)
def yskin(x,z,fb=-2.2):
    y=front_y(x,z); return y if y is not None else fb
def pdc(x,z,part="Trim",r=.0092):      # parking sensor: thin ring and flat cap
    y=yskin(x,z); a=(yskin(x+.01,z)-yskin(x-.01,z))/.02; b=(yskin(x,z+.01)-yskin(x,z-.01))/.02; n=Vector((a,-1,b)).normalized()
    add_bm("Shadow",lathe(Vector((x,y,z))-n*.001,n,[(r+.0014,0),(r+.0010,.0014),(r,.0014)],18),True,30); add_bm(part,lathe(Vector((x,y,z))-n*.001,n,[(r,.0014),(r-.001,.0022),(r*.5,.0026),(.0004,.0027)],18,False,True),True,60)
pdc(.297,.389); pdc(.72,.225,"Body")
_h=BVHTree.FromPolygons([tuple(v) for v in PD["frame"]["v"]],PD["frame"]["f"]).ray_cast(Vector((.262,-3,.300)),Vector((0,1,0)))[0]; FY=(_h.y if _h else -2.19)-.001
add_bm("Trim",lathe((.285,FY+.012,.325),(0,-1,0),[(.0245,0),(.0245,.013),(.0225,.0155),(.0165,.0165),(.0140,.0150),(.0130,.006)],26,False,False),True,40); add_bm("Carbon",lathe((.285,FY+.012,.325),(0,-1,0),[(.0140,.004),(.0110,.012),(.0050,.0165),(.0005,.0172)],18,False,True),True,60)
#---- head lamps
P,N=loopof("lamp_F"); N=N/np.linalg.norm(N,axis=1)[:,None]; q=resample(np.hstack([P,N]),44); P=relax(q[:,:3],1); N=q[:,3:]; N/=np.linalg.norm(N,axis=1)[:,None]; C=P.mean(0); AX=N.mean(0); AX/=np.linalg.norm(AX); FW=np.array([.16,-1,.10]); FW/=np.linalg.norm(FW); DN=-(.35*AX+.65*FW); DN/=np.linalg.norm(DN); say("lamp",C.round(3),AX.round(2))
rg=lambda s,d,e=0.:[tuple(p) for p in C+(P-C)*s+DN*d-N*e]
duct("Trim",[rg(1.010,0,.0035),rg(.972,0,.0060),rg(.955,0,.0040),rg(.940,0,.0075)],ang=60); duct("Carbon",[rg(.940,0,.0075),rg(.925,.012,.006),rg(.900,.014,.006)],ang=40)
duct("Trim",[rg(.900,.014,.006),rg(.875,.050,.004),rg(.845,.052,.004),rg(.80,.092,0),rg(.64,.118,0)],ang=40,cap=True)
UP=np.array([0,0,1.])-FW*FW[2]; UP/=np.linalg.norm(UP); RT=np.cross(FW,UP); RT*=np.sign(RT[0])      # RT points outward
def reach(a,b):
    o=C+RT*a+UP*b-FW*.12; h=LC_.ray_cast(Vector(o),Vector(FW)); return (h[3]-.12) if h[0] is not None else .0
LC_=BVHTree.FromPolygons([tuple(v) for v in PD["lamp_F"]["v"]],PD["lamp_F"]["f"][:2*PD["lamp_F"]["nsurf"]])
at=lambda a,b,d:C+RT*a+UP*b+FW*d
D0=min(reach(a,b) for a,b in ((0,.030),(0,-.03),(.03,0),(-.03,0)))-.030
def plate(part,ca,cb,hw,hh,r,d0,d1,bev=.004,k=1.,tilt=0.):
    c_,s_=math.cos(tilt),math.sin(tilt); R=[]
    for d,i in ((d0,0),(d1-bev,0),(d1,bev)): R.append([tuple(at(ca+x*c_-y*s_,cb+x*s_+y*c_,d)) for x,y in rrect(hw-i,hh-i,max(r-i,.001),3)])
    add_bm(part,loft(R),True,32)
MZ=-.004
plate("Trim",0,MZ,.036,.066,.020,D0-.07,D0-.004,.006); plate("Trim",0,MZ,.066,.030,.014,D0-.07,D0-.010,.006)      # cross-shaped carrier
plate("Carbon",0,MZ,.0335,.0275,.013,D0-.02,D0+.002,.003); plate("Headlights",0,MZ,.0270,.0210,.010,D0-.01,D0+.007,.005)
for a in (1,-1):
    for b in (1,-1):
        d=min(D0+.004,reach(a*.047,MZ+b*.041)-.016); plate("Trim",a*.047,MZ+b*.041,.0165,.0125,.005,d-.05,d,.003,tilt=a*b*.28); plate("Headlights",a*.047,MZ+b*.041,.0115,.0078,.0034,d-.01,d+.0035,.002,tilt=a*b*.28)
for b in (1,-1): d=min(D0-.002,reach(0,MZ+b*.050)-.016); plate("Chrome",0,MZ+b*.0475,.0190,.0065,.0055,d-.02,d+.002,.002)
for i in range(8):      # ribs on the floor of the bowl
    a=-.050+i*.0143; z0=[at(a,-.070-.0045*0,D0-.058),at(a,-.058,D0-.066)]
#---- crest, wipers
def hoodp(x,s,l=0.):      # a spot on the bonnet, s metres behind its front edge
    y=-2.10+s; h=SKIN.ray_cast(Vector((x,y,2)),Vector((0,0,-1))); return Vector(h[0])+Vector(h[1])*l, Vector(h[1])
def shield(part,w,h,l0,l1,yc,half=0):
    pts=[(0,-1),(.34,-.80),(.66,-.48),(.88,-.05),(.95,.42),(1,.80),(.60,.86),(.30,.80),(0,.92)]; pts=pts+[(-x,y) for x,y in pts[-2:0:-1]]; c,n=hoodp(0,0+yc); u=Vector((1,0,0)); v=u.cross(n)*-1; v=n.cross(u); R=[]
    for l,k in ((l0,1.),(l1-.0006,1.),(l1,.93)): R.append([c+u*(x*w*k)+v*(y*h*k)+n*l for x,y in pts])
    add_bm(part,loft(R),False,35)
tag("d_crest"); cy=.125; shield("Chrome",.0265,.0335,-.004,.0022,cy); shield("Accents",.0235,.0300,.001,.0030,cy); shield("Trim",.0110,.0140,.002,.0042,cy)
c_,n_=hoodp(0,cy); add_bm("Chrome",loft([[c_+Vector((1,0,0))*x+n_.cross(Vector((1,0,0)))*y+n_*l for x,y in ((0,-.009),(.006,0),(0,.009),(-.006,0))] for l in (.004,.0054)]),False,20)      # our own mark: a diamond, not the horse
tag("d_front")
def gz(x,y,l):
    h=SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1))); return h[0]+h[1]*l
def even(P):      # a point that fell into the joint between cowl and glass goes back on the line of its neighbours
    for _ in range(3):
        for i in range(1,len(P)-1):
            m=(P[i-1]+P[i+1])/2
            if P[i].z<m.z-.003: P[i]=m
    return P
for x0,y0,x1,y1 in ((.50,-.880,-.075,-.800),(-.085,-.925,-.585,-.660)):      # wipers lie on the glass
    B_=even([gz(x0+(x1-x0)*t,y0+(y1-y0)*t+.018*math.sin(pi*t)*-1,.0055) for t in np.linspace(.06,1,13)]); add_bm("Trim",loft([[p+Vector((0,a,b)) for a,b in ((-.004,-.0035),(.004,-.0035),(.0022,.005),(-.0022,.005))] for p in B_]),False,40)
    A_=[gz(x0+(x1-x0)*t,y0+(y1-y0)*t-.018+.010*t,.012+.006*math.sin(pi*t)) for t in np.linspace(-.02,.62,7)]; A_=even(A_); add_bm("Trim",loft([[p+Vector((0,a*w,b)) for a,b in ((-1,-.003),(1,-.003),(.8,.004),(-.8,.004))] for p,w in zip(A_,np.linspace(.011,.006,7))]),False,40); add_bm("Trim",lathe(A_[0]+Vector((0,-.004,-.010)),(0,-.3,1),[(.015,0),(.015,.012),(.011,.018)],14,False,True),False,35)
underlay("Shadow","marker",.010,.010,.010); skirt("lamp_F",lambda p,o:True,.012,.0075)
