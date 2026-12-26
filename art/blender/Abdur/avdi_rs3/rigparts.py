# rigparts.py (exec'd by rigsplit.py): what an open door or lid shows on the RS3. Points from the fitted outlines (cache/*.pkl). x is mirrored.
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
import pickle
def lp(n): L=max(pickle.load(open(D+"/cache/%s.pkl"%n,"rb"))["loops"],key=len); return [Vector([float(c) for c in q]) for q in L]
def out_(n,f): P=[p for p in lp(n) if f(p)]; return P
#---- front door: edge between skin and inner card, one ring over front, foot and rear
_d=lp("doorF"); FR=sorted([p for p in _d if p.y<-.834 and p.z>.245 and p.z<.875],key=lambda p:-p.z); FR=[Vector((.772,-.820,.887))]+resam(FR,12)
BO=resam(sorted([p for p in _d if p.z<.262 and -.80<p.y<.19],key=lambda p:p.y),9)
RR=resam(sorted([p for p in _d if p.y>.200 and .285<p.z<.915],key=lambda p:p.z),12)+[Vector((.776,.240,.948))]
CE=sorted({(round(c.z,4),round(c.x,4)) for p in NEW['DoorTrim_L'][0] for c,_ in p if abs(c.y-YC)<2e-4}); CZ=[]
for z,x in CE:
    if not CZ or z-CZ[-1][0]>.004: CZ.append((z,x))
cen=Vector((.8,-.28,.6)); ring=FR+BO+RR; r1=[];r2=[];r3=[]
for k,(x,y,z) in enumerate(ring):
    if k<len(FR): r1.append((x-.013,y+.004,z)); r2.append((.780 if z<.86 else .752,y+.030,max(z,.352))); r3.append((.737,-.638,min(max(.372,z),.90)))
    elif k<len(FR)+len(BO): r1.append((x-.012,y,z+.006)); r2.append((.795,y,.344)); r3.append((.679,min(max(y,-.638),YC),.348))
    else: r1.append((x-.014,y-.004,z)); r2.append((min(.775,x-.03),min(y-.02,.200),max(z,.352))); r3.append((ipl(z,[q[0] for q in CZ],[q[1] for q in CZ])+.001,YC,min(max(z,.360),.945)))
sheet("DoorShell","Trim",[ring,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.z>.36 or abs(m.y+.28)>.44 else Vector((-.5,0,-1)),mirror="side")
#---- jamb behind the open front door: front post, and the centre post up to the roof
sheet("Trim","Trim",[[(x-.016,y-.034,z) for x,y,z in FR],[(min(max(.765,x-.045),.775-max(0,z-.78)*.42),-.929,z) for x,y,z in FR],[(.695,-.931,z) for x,y,z in FR]],lambda m:Vector((.1,1,0)),mirror=True)
sheet("Trim","Trim",[[(x,y,z) for z in (.252,.45,.65,.80,.885)] for x,y in ((.695,-.931),(.6915,-.800),(.6915,-.690),(.6945,-.662))],lambda m:Vector((1,0,0)),mirror=True)
sheet("Trim","Trim",[[(.8035,y,.3165),(.8055,y,.2370),(.815 if y<-.73 else .8480,y,.2375)] for y in (-.905,-.740,-.700,-.30,0,.232)],lambda m:Vector((.6,0,1)),mirror=True)      # step between sill plate and body sill
pe=lambda z:(ipl(z,[.33,.90,.975,1.04,1.12,1.20,1.268],[.7234,.7023,.6946,.6849,.6657,.6388,.6099]),ipl(z,[.33,.93,.975,1.04,1.12,1.20,1.268],[.2145,.216,.226,.248,.270,.295,.309]))
sheet("Trim","Trim",[[(x-.0195,y+.0035,z) for x,y,z in RR],[(x-.036,min(y+.004,.250),z) for x,y,z in RR],[(pe(z)[0]+.020,pe(z)[1]+.004,z) for x,y,z in RR],[(*pe(z),z) for x,y,z in RR]],lambda m:Vector((-.1,-1,0)),mirror=True)
zu=[.948,.965,1.00,1.05,1.10,1.15,1.20,1.235,1.262]; dx=lambda z:ipl(z,[.956,1.021,1.087,1.151,1.215,1.277],[.770,.741,.714,.684,.651,.617])
sheet("Trim","Trim",[[(dx(z)-.0145,YS(z)+.0025,z) for z in zu],[(dx(z)-.022,YS(z)-.002,z) for z in zu],[(min(dx(z)-.026,pe(z)[0]),pe(z)[1],z) for z in zu]],lambda m:Vector((-.1,-1,0)),mirror=True)
#---- load space: gutter round the lid, tub, floor
UP,BK,IN,FW,LO=Vector((0,0,-1)),Vector((0,-1,0)),Vector((-1,0,0)),Vector((0,1,0)),Vector((0,0,1))
RG=[((0,1.829,1.051),UP,FW),((.17,1.823,1.050),UP,FW),((.32,1.806,1.047),UP,FW),((.44,1.785,1.043),UP,FW),((.54,1.751,1.037),UP,FW),((.603,1.722,1.032),UP,(IN+FW)/1.4),((.604,1.79,1.021),UP,IN),((.604,1.90,1.005),UP,IN),((.604,1.963,.996),UP,IN),((.600,2.022,.985),UP,IN),((.596,2.063,.937),(UP+BK)/1.4,IN),((.587,2.103,.885),BK,IN),((.577,2.114,.837),BK,IN),((.566,2.118,.797),BK,IN),((.543,2.103,.760),BK,IN),((.523,2.123,.713),BK,IN),((.500,2.141,.671),BK,(IN+LO)/1.4),((.460,2.153,.636),BK,(IN+LO)/1.4),((.408,2.161,.629),BK,LO),((.307,2.173,.629),BK,LO),((.17,2.183,.629),BK,LO),((0,2.187,.629),BK,LO)]
RG=[(Vector(p),d,w) for p,d,w in RG]; E1=[p+d*.0125 for p,d,w in RG]; G1=[p+d*.034+w*.004 for p,d,w in RG]; G2=[p+d*.047+w*.030 for p,d,w in RG]; mid_=Vector((0,1.95,.80))
for g in (G1,G2):      # even run past the tail lamp
    for _ in range(4): q=[v.copy() for v in g]; g[7:18]=[q[i]*.4+(q[i-1]+q[i+1])*.3 for i in range(7,18)]
for g in (E1,G1,G2): g[0].x=0; g[-1].x=0
sheet("Trim","Trim",[E1,G1,G2],lambda m:Vector((-m.x,1.95-m.y,.9 if m.z>.9 else .8-m.z)),sharp=75,mirror=True)
sheet("Trim","Trim",[G2[:6],[(p.x*.95,1.767,.986) for p in G2[:6]]],lambda m:Vector((0,0,-1)),mirror=True)
side_=[Vector((.550,1.3215,.985)),Vector((.550,1.55,.985)),Vector((.552,1.69,.975))]+G2[5:]; bot=[(min(x,.545),min(y,2.085),.500) for x,y,z in side_]
sheet("Interior","Interior",[side_,bot],lambda m:Vector((-m.x,1.75-m.y,.25)),mirror=True)
sheet("Interior","Interior",[[(x*k,y,z) for x,y,z in bot] for k in (1,0)],lambda m:Vector((0,0,1)),mirror=True)
sheet("Interior","Interior",[[(x,1.3220,z) for z in (.500,.985)] for x in (-.550,.550)],lambda m:Vector((0,1,0)))
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((2.135,.6345),(2.150,.6350))] for x in (-.030,.030)],lambda m:Vector((0,0,1)))       # latch plate
#---- inside of the lid, a hair under its parts
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
HT=tree([n for n in NEW if n.startswith("Hatch")]); U=[-1,-.8,-.55,-.28,0,.28,.55,.8,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.90)),Vector((0,0,1)),.4) for a_ in(-.008,0,.008) for b_ in(-.012,0,.012)) if h[0]),default=1.0)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,1.88,z+b_)),Vector((0,1,0)),.5) for a_ in(-.075,-.05,-.025,-.008,0,.008,.025,.05,.075) for b_ in(-.036,-.024,-.010,0,.010,.024,.036)) if h[0]),default=2.12)      # wide look: the ledge between the lamp tips lies deeper than the skin round it
yf=lambda x:ipl(abs(x),[0,.17,.32,.44,.54,.60],[1.826,1.820,1.803,1.782,1.748,1.722])
for t in (0,.08,.3,.55,.8,1): rows.append([(lambda x:(lambda y:(x,y,min(low(x,y)-.007,1.043)))(yf(x)+.020+(2.050-abs(x)*.05-yf(x)-.020)*t))(u*(.566 if t else .555)) for u in U])
for z,w in ((.965,.556),(.930,.552),(.900,.548),(.865,.542),(.830,.530),(.790,.515),(.745,.490),(.700,.465),(.655,.420)): rows.append([(u*w,back(u*w,z)-.007,z) for u in U])
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)),sharp=50)
#---- the window frame needs an inner face once the door is open
for s_ in "LR":
    ps=[p for p in NEW["DoorDark_"+s_][0] if FRAME.get(id(p))]; at=collections.defaultdict(list)
    for p in ps:
        for c,n in p: at[tuple(round(v,4) for v in c)].append(n)
    of=lambda c: (sum(at[tuple(round(v,4) for v in c)],Vector())).normalized()
    NEW["DoorDark_"+s_][0]+=[[(c-of(c)*.004,-n) for c,n in reversed(p)] for p in ps]

