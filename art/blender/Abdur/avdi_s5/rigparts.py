# rigparts.py (exec'd by rigsplit.py): what an open door or lid shows on the S5. Points from rim.py. x is mirrored.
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
def resam(P,m):
    P=[Vector(p) for p in P]; t=[0]
    for a_,b_ in zip(P,P[1:]): t.append(t[-1]+(b_-a_).length)
    return [Vector([ipl(t[-1]*k/(m-1),t,[p[i] for p in P]) for i in range(3)]) for k in range(m)]
#---- front door: edge between skin and inner card, one ring over front, foot and rear
FR=[(.794,-.782,.909),(.831,-.802,.865),(.861,-.817,.820),(.872,-.824,.781),(.889,-.833,.718),(.900,-.836,.672),(.903,-.836,.616),(.895,-.829,.498),(.885,-.821,.390),(.875,-.814,.328),(.881,-.809,.288),(.872,-.803,.262)]
BO=[(.863,-.748,.254),(.866,-.661,.256),(.870,-.487,.262),(.874,-.313,.267),(.888,-.220,.266),(.891,-.035,.271),(.894,.149,.277),(.894,.205,.280)]
RR=[(.899,.231,.300),(.903,.229,.341),(.886,.226,.405),(.899,.226,.486),(.906,.227,.551),(.911,.230,.672),(.903,.238,.736),(.890,.245,.780),(.877,.252,.823),(.867,.260,.865),(.845,.269,.897),(.812,.281,.938)]
CE=sorted({(round(c.z,4),round(c.x,4)) for p in NEW['DoorTrim_L'][0] for c,_ in p if abs(c.y-YC)<2e-4}); CZ=[]
for z,x in CE:
    if not CZ or z-CZ[-1][0]>.004: CZ.append((z,x))
print('PART card edge',CZ)
cen=Vector((.8,-.28,.6)); ring=FR+BO+RR; r1=[];r2=[];r3=[]
for k,(x,y,z) in enumerate(ring):
    if k<len(FR): r1.append((x-.012,y+.004,z)); r2.append((.800 if z<.88 else .785,y+.030,max(z,.352))); r3.append((.766,-.638,min(max(.372,z),.93)))
    elif k<len(FR)+len(BO): r1.append((x-.010,y,z+.006)); r2.append((.822,y,.344)); r3.append((.705,min(max(y,-.638),YC),.348))
    else: r1.append((x-.012,y-.004,z)); r2.append((.800,min(y-.02,.205),max(z,.352))); r3.append((ipl(z,[q[0] for q in CZ],[q[1] for q in CZ])+.001,YC,min(max(z,.360),.945)))
sheet("DoorShell","Trim",[ring,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.z>.36 or abs(m.y+.28)>.44 else Vector((-.5,0,-1)),mirror="side")
#---- jamb behind the open front door: front post, and the centre post up to the roof
fr=[(x,y,z) for x,y,z in FR]
sheet("Trim","Trim",[[(x-.014,y-.045,z) for x,y,z in fr],[(min(max(.80,x-.045),.80-max(0,z-.78)*.42),-.905,z) for x,y,z in fr],[(.722,-.912,z) for x,y,z in fr]],lambda m:Vector((.1,1,0)),mirror=True)
sheet("Trim","Trim",[[(x,y,z) for z in (.262,.45,.65,.80,.909)] for x,y in ((.722,-.912),(.7185,-.800),(.7185,-.690),(.7215,-.662))],lambda m:Vector((1,0,0)),mirror=True)
zz=[.300,.341,.405,.486,.551,.672,.736,.780,.823,.865,.897,.938]
pe=lambda z:(ipl(z,[.33,.90,.975,1.04,1.12,1.20,1.268],[.752,.730,.722,.712,.692,.664,.634]),ipl(z,[.33,.93,.975,1.04,1.12,1.20,1.268],[.2145,.216,.226,.248,.270,.295,.309]))
sheet("Trim","Trim",[[(x-.004,y+.008,z) for (x,y,_),z in zip(RR,zz)],[(x-.030,min(y+.004,.250),z) for (x,y,_),z in zip(RR,zz)],[(pe(z)[0]+.020,pe(z)[1]+.004,z) for z in zz],[(*pe(z),z) for z in zz]],lambda m:Vector((-.1,-1,0)),mirror=True)
zu=[.938,.965,1.00,1.05,1.10,1.15,1.20,1.235,1.262]; dx=lambda z:ipl(z,[.93,.965,1.014,1.12,1.226,1.267],[.812,.776,.748,.697,.646,.621])
sheet("Trim","Trim",[[(dx(z)-.002,YS(z)+.0015,z) for z in zu],[(dx(z)-.014,YS(z)-.004,z) for z in zu],[(min(dx(z)-.018,pe(z)[0]),pe(z)[1],z) for z in zu]],lambda m:Vector((-.1,-1,0)),mirror=True)
#---- load space
E_=[(.562,1.310,1.249),(.569,1.46,1.203),(.576,1.615,1.154),(.578,1.778,1.099),(.574,1.88,1.066),(.572,1.909,1.053)]
G1=[(x-.022,y,z-.024) for x,y,z in E_]; G2=[(.505,1.36,1.205),(.491,1.47,1.172),(.494,1.615,1.128),(.497,1.755,1.082),(.495,1.86,1.044),(.500,1.905,1.020)]
sheet("Trim","Trim",[E_,G1,G2],lambda m:Vector((-.5,.1,1)),mirror=True)
E2=[(.572,1.909,1.053),(.606,1.95,1.026),(.615,1.992,1.010),(.616,2.06,.995),(.614,2.15,.983),(.607,2.195,.958),(.598,2.207,.925),(.592,2.216,.900),(.585,2.238,.860),(.572,2.262,.800),(.553,2.284,.768),(.520,2.300,.729),(.478,2.315,.684),(.454,2.323,.665),(.425,2.330,.655),(.34,2.343,.649),(.17,2.358,.649),(0,2.363,.647)]
T2=[(.560,1.880,.988),(.585,1.930,.985),(.588,1.985,.968),(.586,2.055,.955),(.580,2.130,.940),(.570,2.160,.920),(.562,2.170,.900),(.558,2.175,.880),(.550,2.190,.840),(.538,2.205,.785),(.520,2.215,.752),(.492,2.224,.714),(.460,2.232,.676),(.440,2.236,.660),(.415,2.240,.648),(.33,2.250,.640),(.17,2.262,.638),(0,2.266,.636)]
sheet("Trim","Trim",[E2,T2],lambda m:Vector((-m.x*.6,1.8-m.y,.9)),mirror=True)
side_=[(.585,1.3195,.992),(.585,1.60,.992),(.585,1.80,.990)]+T2[1:]; bot=[(min(x,.572),min(y,2.215),.500) for x,y,z in side_]
sheet("Interior","Interior",[side_,bot],lambda m:Vector((-m.x,1.75-m.y,.25)),mirror=True)
sheet("Interior","Interior",[[(x*k,y,z) for x,y,z in bot] for k in (1,0)],lambda m:Vector((0,0,1)),mirror=True)
sheet("Interior","Interior",[[(x,1.3200,z) for z in (.500,.985)] for x in (-.585,.585)],lambda m:Vector((0,1,0)))
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((2.285,.6425),(2.330,.6470))] for x in (-.030,.030)],lambda m:Vector((0,0,1)))       # latch plate
#---- boot opening: end cap of the pillar trim, wall down to the shelf, curtain at the corner
for s_ in (1,-1):      # end cap in the pillar trim's own colour and shade
    a_=[Vector((x*s_,y,z)) for x,y,z in ((.4785,1.857,1.0905),(.5060,1.850,1.0740),(.5345,1.843,1.0575))]; b_=[Vector((x*s_,y,z)) for x,y,z in ((.4950,1.878,1.0360),(.5200,1.882,1.0370),(.5450,1.886,1.0420))]; n_=Vector((-.30*s_,.45,.84)).normalized()
    for k_ in (0,1):
        for t_ in ((a_[k_],b_[k_],b_[k_+1]),(a_[k_],b_[k_+1],a_[k_+1])):
            g_=(t_[1]-t_[0]).cross(t_[2]-t_[0]); NEW["Interior"][0].append([(q,n_) for q in (t_ if g_.dot(Vector((0,1,.6)))>0 else t_[::-1])])
sheet("Trim","Trim",[[(.4910,1.33,1.2150),(.4860,1.47,1.1820),(.4890,1.615,1.1380),(.4920,1.755,1.0910),(.4925,1.860,1.0420),(.5000,1.906,1.0185)],[(.541,1.33,1.0500),(.541,1.47,1.0490),(.541,1.615,1.0455),(.535,1.755,1.0375),(.519,1.860,1.0240),(.512,1.906,1.0125)]],lambda m:Vector((-1,0,.4)),mirror=True)
sheet("Trim","Trim",[[(.5000,1.906,1.0190),(.5480,1.908,1.0310),(.5715,1.910,1.0520)],[(.5050,1.902,.9850),(.5450,1.900,.9860),(.5700,1.905,.9865)]],lambda m:Vector((0,1,0)),mirror=True)
#---- inside of the lid, a hair under its parts
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
HT=tree([n for n in NEW if n.startswith("Hatch") and n!="HatchLining"]); U=[-1,-.8,-.55,-.28,0,.28,.55,.8,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.93)),Vector((0,0,1)),.4) for a_ in(-.008,0,.008) for b_ in(-.012,0,.012)) if h[0]),default=1.0)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,1.95,z+b_)),Vector((0,1,0)),.5) for a_ in(-.008,0,.008) for b_ in(-.010,0,.010)) if h[0]),default=2.3)
for y,w in ((2.02,.596),(2.06,.598),(2.10,.596),(2.145,.590)): rows.append([(u*w,y,min(low(u*w,y)-.008,1.014)) for u in U])
for z,w in ((.955,.575),(.905,.560),(.860,.545),(.800,.525),(.755,.500),(.710,.465),(.672,.420)): rows.append([(u*w,back(u*w,z)-.008,z) for u in U])
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)),sharp=50)
#---- one-piece frame inside the lid, round the rear glass: hinge end, both sides, corners, foot
BT=tree([n for n in NEW if not n.startswith("Hatch") and n not in("RearGlass","BrakeLight3")]); HL=tree([n for n in NEW if n in("Hatch","HatchDark","RearGlass")])
def up(x,y): return min((h[0].z for h in (HL.ray_cast(Vector((x+a_,y+b_,.93)),Vector((0,0,1)),.5) for a_ in(-.006,0,.006) for b_ in(-.006,0,.006)) if h[0]),default=9)
def dn(x,y): return max((h[0].z for h in (BT.ray_cast(Vector((x+a_,y+b_,up(x,y)+.004)),Vector((0,0,-1)),.6) for a_ in(-.005,0,.005) for b_ in(-.005,0,.005)) if h[0]),default=0)
LF=[(.506,1.256,.536,1.256),(.4935,1.310,.543,1.305),(.4815,1.385,.549,1.383),(.4775,1.440,.553,1.455),(.489,1.500,.558,1.534),(.4935,1.600,.565,1.615),(.496,1.700,.567,1.697),(.498,1.778,.568,1.778),(.4985,1.820,.566,1.844),(.495,1.867,.561,1.885),(.490,1.893,.562,1.913),(.483,1.915,.578,1.942),(.472,1.932,.594,1.972),(.458,1.944,.596,2.030),(.436,1.955,.520,2.030),(.400,1.965,.430,2.030),(.340,1.976,.350,2.030),(.240,1.986,.245,2.030),(.120,1.991,.122,2.030),(0,1.993,0,2.030)]
fr_=[]
for i,(xi,yi,xo,yo) in enumerate(LF):
    r=[]; foot=max(0,min(1,(yo-1.90)/.10))
    for t in (0,.10,.30,.70,.90,1):
        x,y=xi+(xo-xi)*t,yi+(yo-yi)*t; L=up(x,y); B=dn(x,y); g=max(L-B,0)
        side=L-(.003 if t in(0,1) else min(.015,.5*g)); end=min(L-.003,1.0152)
        z=side*(1-foot)+foot*((up(xi,yi)-.004)*(1-t)+end*t if t else side)
        r.append((x,y,min(max(z,B+min(.005,.5*g)),L-min(.002,.4*g))))
    fr_.append(r); print("LIDF",i,[round(q[2],3) for q in r],round(min(q[2]-dn(q[0],q[1]) for q in r),4))
sheet("HatchInner","Trim",fr_,lambda m:Vector((0,-.2,-1)),mirror=True,sharp=40)
sheet("HatchInner","Trim",[[(x,y,z) for y,z in ((2.300,.690),(2.300,.6545))] for x in (-.022,.022)],lambda m:Vector((0,-1,0)))
#---- the window frame needs an inner face once the door is open
for s_ in "LR":
    ps=[p for p in NEW["DoorDark_"+s_][0] if FRAME.get(id(p))]; at=collections.defaultdict(list)
    for p in ps:
        for c,n in p: at[tuple(round(v,4) for v in c)].append(n)
    of=lambda c: (sum(at[tuple(round(v,4) for v in c)],Vector())).normalized()
    NEW["DoorDark_"+s_][0]+=[[(c-of(c)*.004,-n) for c,n in reversed(p)] for p in ps]

