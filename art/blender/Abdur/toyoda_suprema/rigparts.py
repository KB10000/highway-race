# rigparts.py (exec by rigsplit.py): what an open door or lid shows on the Suprema. Points from the fitted outlines. x is mirrored.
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
def resam(P,m):
    P=[Vector(p) for p in P]; t=[0]
    for a_,b_ in zip(P,P[1:]): t.append(t[-1]+(b_-a_).length)
    return [Vector([ipl(t[-1]*k/(m-1),t,[p[i] for p in P]) for i in range(3)]) for k in range(m)]
import pickle
def lp(n): L=max(pickle.load(open(D+"/cache/%s.pkl"%n,"rb"))["loops"],key=len); return [Vector([float(c) for c in q]) for q in L]
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
#---- door: edge between skin and inner card, one ring over front, foot and rear
RING=[(.776,-.453,.866),(.800,-.467,.836),(.823,-.478,.808),(.859,-.490,.761),(.907,-.499,.702),(.915,-.502,.651),(.915,-.502,.585),(.913,-.502,.518),(.900,-.497,.440),(.888,-.492,.368),(.892,-.490,.328),(.905,-.487,.280),(.910,-.480,.242),(.911,-.409,.242),(.913,-.335,.242),(.913,-.246,.245),(.914,-.161,.250),(.913,-.076,.256),(.913,.013,.264),(.913,.082,.270),(.913,.150,.277),(.912,.219,.283),(.912,.298,.291),(.911,.377,.300),(.910,.433,.308),(.910,.489,.316),(.908,.546,.328),(.908,.580,.339),(.909,.615,.354),(.910,.644,.376),(.911,.668,.400),(.913,.716,.462),(.914,.740,.494),(.914,.764,.530),(.910,.804,.598),(.898,.839,.666),(.884,.858,.704),(.865,.871,.736),(.837,.879,.771),(.815,.872,.798),(.791,.849,.823),(.777,.830,.842),(.756,.803,.868),(.744,.779,.888)]
RING=[Vector(p) for p in RING]; m_=len(RING); OUTW=[]
for i,p in enumerate(RING):      # away from the middle of the opening, in the side plane
    t=RING[min(i+1,m_-1)]-RING[max(i-1,0)]; o=Vector((0,t.z,-t.y)).normalized(); c=p-Vector((.9,.17,.55)); o=o if o.y*c.y+o.z*c.z>0 else -o; OUTW.append(o)
CT=[(c,n) for p in NEW["DoorTrim_L"][0] for c,n in p]
def cardx(y,z):      # inner face of the card near its edge
    q=min(CT,key=lambda e:(e[0].y-y)**2+(e[0].z-z)**2+(.0004 if e[0].x>.72 else 0))[0]; return q.x
ZL=lambda y:ipl(y,[.10,.38,.49,.546,.615,.668,.705],[.281,.321,.341,.358,.394,.441,.483])
RINGs=[Vector((p.x,p.y,max(p.z,.2460))) for p in RING]; r1=[p+Vector((-.013,0,0))-o*.0035 for p,o in zip(RINGs,OUTW)]; r2=[Vector((max(.755,p.x-.060) if p.z<.80 else p.x-.022,p.y,p.z))-o*.012 for p,o in zip(RING,OUTW)]; r3=[]
for q,p in zip(r2,RING):
    if p.z<.33: q.z=max(q.z,.290)
for p in RING:
    y=min(max(p.y,-.420),.705); z=min(max(p.z,ZL(y)),.862); r3.append(Vector((min(cardx(y,z)+.024,.722),y,z)))
cen=Vector((.8,.17,.55)); sheet("DoorShell","Trim",[RINGs,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.x>.76 else Vector((-1,(m.y-cen.y)*.8,(m.z-cen.z)*.8)),mirror="side")
KT=lambda y: ZL(y)-.024 if y<.71 else .530
#---- jamb round the opening: from the edge of the wings, sill and quarter in to the cabin trim
j0=[p+Vector((-.0145,0,0))+o*.0045 for p,o in zip(RING,OUTW)]; j1=[p+Vector((-.040,0,0))+o*.0085 for p,o in zip(RING,OUTW)]; j2=[]; j3=[]
for p,o in zip(RING,OUTW):
    q=p+o*.0105
    if p.z<.33 and p.y<.62: j2.append(Vector((.838,min(max(q.y,-.512),.62),min(q.z,.262)))); j3.append(Vector((.832,min(max(q.y,-.512),.62),.262)))
    elif p.y<0: j2.append(Vector((max(.735,p.x-.10),q.y,q.z))); j3.append(Vector((.707,-.512,min(q.z,.866))))
    else: j2.append(Vector((max(.752,min(.800,p.x-.05)),q.y,q.z))); j3.append(Vector((.7365,min(q.y,.866),q.z)))
sheet("Trim","Trim",[j0,j1,j2,j3],lambda m:Vector((.45,cen.y-m.y,(cen.z-m.z)*1.3)),mirror=True)
sheet("Trim","Trim",[[(x,y,z) for z in (.240,.45,.65,.80,.880)] for x,y in ((.7070,-.512),(.7070,-.425))],lambda m:Vector((1,0,0)),mirror=True)
sheet("Trim","Trim",[[(.7365,y,.258+(KT(y)-.258)*t) for t in (0,.5,1)] for y in (.13,.25,.38,.49,.546,.615,.668,.705,.725,.80,.870)],lambda m:Vector((1,0,0)),mirror=True)
sheet("Trim","Trim",[[(.7365,y,z) for z in (.530,.65,.78,.870)] for y in (.770,.870)],lambda m:Vector((1,0,0)),mirror=True)
sheet("Trim","Trim",[[(.600,.866,z),(.7365,.866,z)] for z in (.258,.45,.65,.870)],lambda m:Vector((0,-1,0)),mirror=True)
rboxes=[((.800,.8720,.600),(.030,.004,.070)),]
sheet("Chrome","Chrome",[[(.800,y,z) for z in (.575,.625)] for y in (.861,.8625)],lambda m:Vector((1,-1,0)),mirror=True)
#---- load space: gutter round the lid opening, corner walls, loading ledge
RG=[(0,1.049,1.218),(.110,1.049,1.216),(.284,1.040,1.210),(.448,1.032,1.195),(.492,1.034,1.186),(.518,1.050,1.172),(.536,1.078,1.153),(.543,1.110,1.140),(.543,1.236,1.096),(.522,1.340,1.071),(.487,1.472,1.035),(.465,1.610,.990),(.496,1.655,.945),(.534,1.692,.899),(.584,1.743,.875),(.606,1.816,.862),(.606,1.900,.850),(.606,1.940,.838)]
RG=[Vector(p) for p in RG]; IW=[Vector((0,1,0)) if p.y<1.05 and p.x<.49 else Vector((-1,0,0)) for p in RG]
g0=[p-Vector((0,0,.0035))-w*(.0080 if w.y else .0030) for p,w in zip(RG,IW)]; g1=[p-Vector((0,0,.0190))-w*(.0110 if w.y else .0060) for p,w in zip(RG,IW)]; [setattr(g[0],"x",0) for g in (g0,g1)]
sheet("Trim","Trim",[g0,g1],lambda m:Vector((-m.x,1.45-m.y,0)),sharp=60,mirror=True)
gb=[Vector((.720,1.600,.790)),Vector((.700,1.655,.790)),Vector((.690,1.692,.790)),Vector((.680,1.743,.790)),Vector((.660,1.816,.795)),Vector((.645,1.900,.800)),Vector((.632,1.940,.808))]
sheet("Trim","Trim",[g1[11:],gb],lambda m:Vector((-1,0,.4)),sharp=60,mirror=True)
def topedge(n,x,f):
    L=lp(n); r=[]
    for a,b in zip(L,L[1:]+L[:1]):
        if (a.x-x)*(b.x-x)<=0 and abs(a.x-b.x)>1e-7: q=a.lerp(b,(x-a.x)/(b.x-a.x)); r+=[q] if f(q) else []
    return max(r,key=lambda q:q.z) if r else None
rows=[]
for x in (0,.07,.15,.22,.285,.32,.38,.44,.50,.55,.60,.635):
    e=topedge("bumper_R",x,lambda q:q.z>.70) if x<.30 else topedge("lamp_R",x,lambda q:q.z>.69); e=e or rows[-1][-1]
    zt=e.z-.013; rows.append([Vector((x,1.755,.7865)),Vector((x,1.80,min(.795,zt))),Vector((x,1.80+(e.y-1.80)*.55,min(.805,zt))),Vector((x,e.y-.022,zt)),Vector((x,e.y-.007,e.z-.006))])
sheet("Trim","Trim",rows,lambda m:Vector((0,-.2,1)),sharp=50,mirror=True)
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((1.985,.8085),(2.010,.8090))] for x in (-.030,.030)],lambda m:Vector((0,0,1)))
#---- inside of the lid, a hair under its parts
HT=tree([n for n in NEW if n.startswith("Hatch") and n!="HatchLining"]); U=[-1,-.85,-.68,-.5,-.25,0,.25,.5,.68,.85,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.60)),Vector((0,0,1)),.7) for a_ in(-.010,0,.010) for b_ in(-.012,0,.012)) if h[0]),default=None)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,1.80,z+b_)),Vector((0,1,0)),.5) for a_ in(-.03,-.012,0,.012,.03) for b_ in(-.018,-.008,0,.008,.018)) if h[0]),default=None)
yf=lambda x:ipl(abs(x),[0,.148,.269,.331,.374,.395,.447,.484,.53],[1.852,1.848,1.833,1.811,1.775,1.74,1.62,1.60,1.69])
yb=lambda x:ipl(abs(x),[0,.151,.303,.395,.541,.584],[2.070,2.062,2.030,1.995,1.935,1.915])
for t in (0,.12,.32,.55,.8,1):
    r=[]
    for u in U: x=u*.540; y=yf(x)+(yb(x)-yf(x))*t; z=low(x,y); r.append((x,y,(z or .90)-.008))
    rows.append(r)
last=rows[-1]
for t in (.35,.7,1):
    r=[]
    for (x,y,z) in last: zz=z+(.812-z)*t if z>.815 else z-.0005*t; b_=back(x,zz); r.append((x,min(b_-.007 if b_ else y,y+.045),zz))
    rows.append(r)
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-.7,-1)),sharp=50)
#---- lid lining: outside faces of the inner frame are covered by the skin; close its rear edge to the inner panel
#---- the window frame needs an inner face once the door is open
for s_ in "LR":
    ps=[p for p in NEW["DoorDark_"+s_][0] if FRAME.get(id(p))]; at=collections.defaultdict(list)
    for p in ps:
        for c,n in p: at[tuple(round(v,4) for v in c)].append(n)
    of=lambda c: (sum(at[tuple(round(v,4) for v in c)],Vector())).normalized()
    NEW["DoorDark_"+s_][0]+=[[(c-of(c)*.004,-n) for c,n in reversed(p)] for p in ps]

sheet("Trim","Trim",[[(x,1.934,z) for z in (.780,.812,zt)] for x,zt in ((.560,.822),(.592,.836),(.612,.842),(.640,.832))],lambda m:Vector((0,1,0)),mirror=True)      # behind the corner where lid, wing and lamp meet
