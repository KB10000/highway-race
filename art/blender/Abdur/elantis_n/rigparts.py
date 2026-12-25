# rigparts.py (exec'd by rigsplit.py): what an open door or boot shows. Points are measured on the car (meas.py, meas2.py). x is mirrored.
from mathutils.bvhtree import BVHTree
def sheet(name,mat,rows,to,sharp=38,mirror=False):
    """grid of points -> faces looking towards to(centre) (a direction)"""
    for sg in ((1,-1) if mirror else (1,)):
        R=[[Vector((p[0]*sg,p[1],p[2])) for p in r] for r in rows]; Q=[]
        for a,b in zip(R,R[1:]):
            for c in range(len(a)-1):
                for tri in ((a[c],b[c],b[c+1]),(a[c],b[c+1],a[c+1])):
                    n=(tri[1]-tri[0]).cross(tri[2]-tri[0])
                    if n.length<1e-9: continue
                    n.normalize(); m=sum(tri,Vector())/3; d=Vector(to(Vector((m.x*sg,m.y,m.z)))); d.x*=sg
                    if n.dot(d)<0: tri=tri[::-1]; n=-n
                    Q.append((tri,n))
        at=collections.defaultdict(list)
        for tri,n in Q:
            for p in tri: at[tuple(round(c,5) for c in p)].append(n)
        out=[]
        for tri,n in Q:
            out.append([(p.copy(),(sum((m for m in at[tuple(round(c,5) for c in p)] if m.dot(n)>math.cos(math.radians(sharp))),Vector())).normalized()) for p in tri])
        nm=name+("_L" if sg>0 else "_R") if mirror=="side" else name
        NEW[nm][0]+=out; NEW[nm][1]=NEW[nm][1] or MATS[mat]
ipl=lambda x,X,Y: Y[0] if x<=X[0] else Y[-1] if x>=X[-1] else next(Y[i]+(Y[i+1]-Y[i])*(x-X[i])/(X[i+1]-X[i]) for i in range(len(X)-1) if X[i]<=x<=X[i+1])
#---- front door: the edge between the skin and the inner card, front, foot and rear in one ring
FR=[(.840,-.900,.846),(.862,-.922,.779),(.880,-.934,.700),(.888,-.929,.584),(.887,-.920,.485),(.883,-.910,.404),(.879,-.896,.328),(.872,-.880,.272)]
BO=[(.862,-.838,.263),(.853,-.672,.269),(.850,-.496,.275),(.848,-.309,.281),(.847,-.123,.287),(.846,.064,.293),(.846,.203,.302)]
RR=[(.868,.196,.360),(.874,.189,.457),(.876,.186,.525),(.878,.184,.600),(.879,.184,.643),(.873,.187,.750),(.880,.193,.814),(.863,.198,.861),(.838,.206,.908),(.820,.204,.952)]
FR=[(x,y-.006,z-.002) for x,y,z in FR]; BO=[(x,y,z-.003) for x,y,z in BO]; RR=[(x+.005,y+.0070,z) for x,y,z in RR]; ring=FR+BO+RR; CE=sorted({(round(c.z,4),round(c.x,4)) for p in NEW['DoorTrim_L'][0] for c,_ in p if abs(c.y-YC)<2e-4}); CZ=[]
for z,x in CE:
    if not CZ or z-CZ[-1][0]>.004: CZ.append((z,x))
print('PART card edge',CZ); cen=Vector((.8,-.36,.6)); r1=[];r2=[];r3=[]
for x,y,z in ring:
    r1.append((x-.012 if z>.34 else x-.006,y+(.004 if y<-.86 else -.002 if y>.185 else 0),z+(.006 if z<.34 else 0)))
    if (x,y,z) in FR: r2.append((.812 if z<.8 else .806,y+.016,max(z,.352))); r3.append((.7745,-.662,max(.362,min(z,.90))))
    elif (x,y,z) in BO: r2.append((.828,y,.350)); r3.append((.7600,min(max(y,-.655),YC),.3520+.012*max(0,y+.4)))
    else: r2.append((.800,min(y,.190),max(z,.352))); r3.append((ipl(z,[q[0] for q in CZ],[q[1] for q in CZ])+.001,YC,max(z,.372)))
sheet("DoorShell","Trim",[ring,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.z>.36 or abs(m.y)>.6 else Vector((-.5,0,-1)),mirror="side")
# hinges and the lock on the edge
#---- pillar behind the front door, seen when it is open
sheet("Trim","Trim",[[(x0,y0,z) for z in (.338,.42,.52,.62,.72,.80,.86,.905)] for x0,y0 in ((.868,.2085),(.806,.2010),(.722,.1965),(.716,.2960))],lambda m:Vector((-.3,-1,0)),mirror=True)
#---- boot tub
E_=[(.603,1.859,1.092),(.644,1.891,1.036),(.681,1.921,1.002),(.724,1.962,.979),(.748,1.987,.960),(.768,2.014,.943),(.708,2.096,.922),(.592,2.166,.905),(.540,2.240,.790),(.490,2.288,.730),(.290,2.306,.708),(.0,2.316,.706)]
top=[(.612,1.859,.985),(.618,1.891,.965),(.620,1.921,.945),(.620,1.962,.925),(.620,1.987,.910),(.618,2.014,.895),(.600,2.096,.870),(.560,2.150,.845),(.520,2.170,.745),(.460,2.180,.700),(.290,2.186,.690),(.0,2.188,.690)]
C_=Vector((0,1.75,.7)); IN=lambda m:Vector((-m.x,C_.y-m.y,.25))
sheet("Trim","Trim",[E_,top],lambda m:Vector((-m.x*.6,C_.y-m.y,1.)),mirror=True)
side_=[(.600,1.345,.985),(.606,1.60,.985),(.610,1.80,.985)]+top; bot=[(min(x,.575 if y<2.1 else x),min(y,2.165),.372) for x,y,z in side_]
sheet("Interior","Interior",[side_,bot],IN,mirror=True)
fl=[(x,y,z) for x,y,z in bot if y<2.16]; sheet("Interior","Interior",[[(x*k,y,z) for x,y,z in bot] for k in (1,0)],lambda m:Vector((0,0,1)),mirror=True)
sheet("Interior","Interior",[[(x,1.346,z) for z in (.372,.985)] for x in (-.598,.598)],lambda m:Vector((0,1,0)))
sheet("Chrome","Chrome",[[(x,y,.7125) for y in (2.196,2.240)] for x in (-.030,.030)],lambda m:Vector((0,0,1)))       # latch plate on the rear sill
#---- inner side of the lid: follows the parts of the lid from below
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
HT=tree([n for n in NEW if n.startswith("Hatch")]); U=[-1,-.8,-.55,-.28,0,.28,.55,.8,1]; rows=[]
W_=lambda y: ipl(y,[1.86,1.89,1.92,1.96,1.985,2.014,2.10,2.14],[.592,.634,.670,.712,.736,.752,.690,.600])
for y in (1.880,1.905,1.95,2.00,2.06,2.10):
    r=[]
    for u in U:
        x=u*W_(y); zlo=ipl(y,[1.86,1.89,1.92,1.96,1.985,2.014,2.10],[1.04,.99,.965,.95,.935,.92,.905]); h=HT.ray_cast(Vector((x,y,zlo-.02)),Vector((0,0,1)),.4); r.append((x,y,(h[0].z if h[0] else 1.09)-.012))
    rows.append(r)
for z,w in ((.955,.585),(.90,.560),(.85,.535),(.80,.525),(.752,.480)):
    r=[]
    for u in U: x=u*w; h=HT.ray_cast(Vector((x,1.95,z)),Vector((0,1,0)),.5); r.append((x,min((h[0].y if h[0] else 2.2)-.012,2.26),z))
    rows.append(r)
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)))
sheet("HatchInner","Trim",[[(x,y,z) for y,z in ((2.215,.742),(2.215,.722))] for x in (-.022,.022)],lambda m:Vector((0,-1,0)))
#---- closed ends where the light bar parts at the shut line
for y0,y1,z0,z1 in ((2.135,2.196,.790,.900),):
    sheet("Trim","Trim",[[(.5865,y0,z0),(.5865,y0,z1)],[(.5865,y1+.028,z0),(.5865,y1,z1)]],lambda m:Vector((-1,0,0)),mirror=True)
    sheet("HatchDark","Trim",[[(.5835,y0+.045,z0+.012),(.5835,y0+.045,z1)],[(.5835,y1+.028,z0+.012),(.5835,y1,z1)]],lambda m:Vector((1,0,0)),mirror=True)
#---- the window frame and sail need an inner face once the door is open
for s_ in "LR":
    ps=[p for p in NEW["DoorDark_"+s_][0] if FRAME.get(id(p))]; at=collections.defaultdict(list)
    for p in ps:
        for c,n in p: at[tuple(round(v,4) for v in c)].append(n)
    of=lambda c: (sum(at[tuple(round(v,4) for v in c)],Vector())).normalized()
    NEW["DoorDark_"+s_][0]+=[[(c-of(c)*.004,-n) for c,n in reversed(p)] for p in ps]

#---- curved hinge arms of the boot lid
AR=[(1.905,1.060),(1.900,1.000),(1.862,.950),(1.790,.932),(1.735,.965),(1.722,1.010)]
def arm(x,w,h):
    out=[]
    for i,(y,z) in enumerate(AR):
        a=AR[max(i-1,0)]; b=AR[min(i+1,len(AR)-1)]; t=Vector((0,b[0]-a[0],b[1]-a[1])).normalized(); n=Vector((0,-t.z,t.y)); c=Vector((x,y,z)); X=Vector((1,0,0))
        out.append([c+X*w+n*h,c+X*w-n*h,c-X*w-n*h,c-X*w+n*h,c+X*w+n*h])
    return out
A_=arm(.548,.007,.011); mid=[sum(r[:4],Vector())/4 for r in A_]
sheet("HatchDark","Trim",A_,lambda m:m-min(mid+[(a+b)/2 for a,b in zip(mid,mid[1:])],key=lambda c:(c-m).length),sharp=30,mirror=True)

#---- rubber lip over the joint between the scuttle panel and the windscreen foot
import numpy as np
PX=np.array([(.3445,-1.0627),(.4102,-1.0451),(.4717,-1.0252),(.5286,-1.0018),(.5966,-.9752),(.6392,-.9548),(.6692,-.9372),(.7116,-.9176),(.745,-.9020)]); KF=np.linalg.lstsq(np.stack([PX[:,0]**0,PX[:,0]**2,PX[:,0]**4],1),PX[:,1],rcond=None)[0]
L_=[Vector((x,float(KF[0]+KF[1]*x*x+KF[2]*x**4),0)) for x in np.linspace(0,.750,26)]
TT=tree(["Trim"]); R_=[]
for p in L_:
    r=[]
    for d,h in ((-.0065,.0002),(-.0035,.0026),(.0,.0034),(.0035,.0026),(.0065,.0002)):
        q=TT.ray_cast(Vector((p.x,p.y+d,1.25)),Vector((0,0,-1)),.5); r.append((p.x,p.y+d,(q[0].z if q[0] else 0)+h))
    R_.append(r)
print("PART lip",[tuple(round(c,3) for c in r[2]) for r in R_[::5]])
sheet("Trim","Trim",R_,lambda m:Vector((0,0,1)),sharp=80,mirror=True)
