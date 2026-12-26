# rigparts.py (exec'd by rigsplit.py): what an open door or lid shows on the Mersedez C63. Points from the fitted outlines (cache/*.pkl). x is mirrored.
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
#---- door: edge between skin and inner card, one ring from the mirror foot down round to the rear top corner
_d=lp("door"); i0=min(range(len(_d)),key=lambda i:(_d[i]-Vector((.786,-.706,.926))).length); RING=[]
for k in range(len(_d)):
    p=_d[(i0+k)%len(_d)]
    if not RING or (p-RING[-1]).length>.016: RING.append(p)
    if p.y>.55 and p.z>.990: break
RING=RING[:-1]+[p]; m_=len(RING); OUTW=[]
for i,p in enumerate(RING):
    t=RING[min(i+1,m_-1)]-RING[max(i-1,0)]; o=Vector((0,t.z,-t.y)).normalized(); c=p-Vector((.85,-.06,.62)); OUTW.append(o if o.y*c.y+o.z*c.z>0 else -o)
r1=[p+Vector((-.013,0,0))-o*.0035 for p,o in zip(RING,OUTW)]; r2=[Vector((max(.772,p.x-.050) if p.z<.86 else p.x-.022,p.y,p.z))-o*.012 for p,o in zip(RING,OUTW)]; r3=[]
for k,(q,p) in enumerate(zip(r2,RING)):
    q.z=max(q.z,.334)
    if p.z<.345 and p.y<.48: r1[k]=Vector((.8200,p.y,.3310)); q.x=.798
for p in RING:
    y=min(max(p.y,-.652),.557); f=max(0,min(1,(p.y-.40)/.10)); z=min(max(p.z,.350+.130*f),.945); r3.append(Vector((ipl(z,[.35,.42,.70,.90],[.790,.795,.742,.736]),y,z)))
cen=Vector((.8,-.06,.62)); sheet("DoorShell","Trim",[RING,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.x>.80 else Vector((-1,(m.y-cen.y)*.8,(m.z-cen.z)*.8)),mirror="side")
#---- jamb round the opening
j0=[p+Vector((-.0140,0,0))+o*.0045 for p,o in zip(RING,OUTW)]; j1=[p+Vector((-.038,0,0))+o*.0085 for p,o in zip(RING,OUTW)]; j2=[]; j3=[]
for k,(p,o) in enumerate(zip(RING,OUTW)):
    q=p+o*.0105; yy=min(max(q.y,-.752),.655)
    if p.z<.345 and p.y<.48: j0[k]=p+Vector((-.004,0,0))+o*.0040; j1[k]=Vector((.8150,yy,q.z)); j2.append(Vector((.8120,yy,.2630))); j3.append(Vector((.8100,yy,.2620)))
    elif p.y<0: j2.append(Vector((max(.735,p.x-.10),q.y,q.z))); j3.append(Vector((.693,-.751,min(q.z,.925))))
    else: j2.append(Vector((max(.752,min(.800,p.x-.05)),q.y,q.z))); j3.append(Vector((.722,min(q.y,.660),q.z)))
sheet("Trim","Trim",[j0,j1,j2,j3],lambda m:Vector((.45,cen.y-m.y,(cen.z-m.z)*1.3)),mirror=True)
sheet("Chrome","Chrome",[[(.800,y,z) for z in (.620,.670)] for y in (.6405,.6415)],lambda m:Vector((1,-1,0)),mirror=True)
#---- load space: gutter round the lid opening, joined to the lining of the boot
OP=[(0,1.989,1.079),(.091,1.985,1.079),(.202,1.969,1.078),(.329,1.933,1.078),(.408,1.903,1.077),(.464,1.875,1.075),(.496,1.849,1.077),(.518,1.818,1.081),(.541,1.766,1.093),(.576,1.773,1.069),(.602,1.792,1.043),(.622,1.816,1.021),(.635,1.846,1.006),(.641,1.887,.994),(.641,1.968,.978),(.639,2.054,.961),(.627,2.107,.952),(.619,2.164,.929),(.606,2.208,.893),(.574,2.261,.844),(.530,2.310,.779),(.513,2.326,.757),(.487,2.356,.727),(.447,2.384,.708),(.389,2.407,.702),(.263,2.433,.704),(.134,2.448,.705),(0,2.451,.707)]
OP=[Vector(p) for p in OP]; E1=[];G1=[];G2=[];LT=[]; n_=len(OP); c0=Vector((0,2.10,.93))
for i,p in enumerate(OP):
    t=(OP[min(i+1,n_-1)]-OP[max(i-1,0)]).normalized(); f=max(0,min(1,(p.z-.80)/.12)); d=Vector((0,-(1-f),-f)); d=(d-t*d.dot(t)).normalized(); w=c0-p; w=w-t*w.dot(t); w=(w-d*w.dot(d)).normalized()
    E1.append(p+d*.0120-w*.0065); G1.append(p+d*.034-w*.001); G2.append(p+d*.047+w*.028)
for g in (G1,G2):
    for _ in range(4): q=[v.copy() for v in g]; g[7:23]=[q[i]*.4+(q[i-1]+q[i+1])*.3 for i in range(7,23)]
for i,p in enumerate(OP):       # lower edge: the lid's lip lies flat, so the gutter stays low until it is behind it
    if p.z<.74: G1[i]=Vector((min(p.x,.520),max(p.y-.088,2.322),p.z-.004)); G2[i]=Vector((min(p.x,.520),max(p.y-.112,2.305),p.z+.014))
for g in (E1,G1,G2): g[0].x=0; g[-1].x=0
for i,(p,g) in enumerate(zip(OP,G2)):
    if i<9: LT.append(Vector((g.x*.97,ipl(g.x,[0,.440,.540,.60],[1.893,1.893,1.832,1.800]),1.010)))
    elif p.z<.76: LT.append(Vector((min(g.x,.540),2.299,.676)))
    else: y=min(max(g.y,1.80),2.268); LT.append(Vector((ipl(y,[1.86,1.90,2.18,2.27],[.530,.590,.590,.550]),y,min(g.z-.012,ipl(y,[1.82,1.86,1.90,2.27],[1.0,.94,.80,.70])))))
E0=[p+(e-p)*.30+(e-g)*.03 for p,e,g in zip(OP,E1,G1)]; E0[0].x=0; E0[-1].x=0
sheet("Trim","Trim",[E0,E1,G1,G2],lambda m:Vector((-m.x,2.1-m.y,.9 if m.z>.93 else .8-m.z)),sharp=75,mirror=True)
k0=next(i for i,p in enumerate(OP) if p.z<.76); sheet("Trim","Trim",[G2[:9],LT[:9]],lambda m:Vector((0,.5,1)),mirror=True); sheet("Trim","Trim",[G2[k0:],LT[k0:]],lambda m:Vector((0,-1,.6)),mirror=True)
side_=[Vector((.545,1.4185,1.005)),Vector((.545,1.60,1.005)),Vector((.545,1.74,1.005)),LT[8].copy()]+G2[8:k0+1]+[Vector((.540,2.299,.676))]
wb=lambda y:ipl(y,[1.86,1.90,2.18,2.27],[.500,.560,.560,.520]); bot=[Vector((wb(p.y),min(p.y,2.270),.4120)) for p in side_]; bot[-2]=bot[-1]=Vector((.520,2.270,.4120))
sheet("Interior","Interior",[side_,[Vector((min(a.x,.5*(a.x+b.x)+.03),(a.y+b.y)/2,b.z+(a.z-b.z)*.55)) for a,b in zip(side_,bot)],bot],lambda m:Vector((-1,(1.9-m.y)*.6,.1)),sharp=50,mirror=True)
sheet("Trim","Trim",[[(x,-.7505,z) for z in (.262,.33,.42)] for x in (.690,.760,.838)],lambda m:Vector((0,1,0)),mirror=True)
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((2.395,.7010),(2.412,.7030))] for x in (-.030,.030)],lambda m:Vector((0,-.3,1)))       # latch plate
#---- side walls where the tail lamp is cut by the lid
LL=[(.604,2.209,.893),(.574,2.261,.844),(.530,2.310,.779),(.515,2.324,.761)]
sheet("Trim","Trim",[[(x+.004,y-.004,z) for x,y,z in LL],[(x+.004,y-.075,z) for x,y,z in LL]],lambda m:Vector((-1,.2,0)),mirror=True)
sheet("HatchDark","Trim",[[(x-.004,y-.003,z) for x,y,z in LL],[(x-.010,y-.050,z) for x,y,z in LL]],lambda m:Vector((1,.2,0)),mirror=True)
#---- inside of the lid, a hair under its parts
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
HT=tree([n for n in NEW if n.startswith("Hatch")]); U=[-1,-.9,-.75,-.55,-.28,0,.28,.55,.75,.9,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.85)),Vector((0,0,1)),.5) for a_ in(-.008,0,.008) for b_ in(-.012,0,.012)) if h[0]),default=1.0)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,1.95,z+b_)),Vector((0,1,0)),.6) for a_ in(-.05,-.025,-.008,0,.008,.025,.05) for b_ in(-.030,-.015,0,.015,.030)) if h[0]),default=2.25)
yf=lambda x:ipl(abs(x),[0,.2,.36,.464,.508,.537,.58,.62],[1.990,1.968,1.923,1.876,1.836,1.775,1.790,1.830]); yb=lambda x:ipl(abs(x),[0,.36,.42,.50,.60],[2.315,2.285,2.255,2.215,2.150])
for t in (0,.08,.3,.55,.8,1): rows.append([(lambda x:(lambda y:(x,y,min(low(x,y)-.007,1.085)))(yf(x)+.026+(yb(x)-yf(x)-.026)*t))(u*(.590 if t else .565)) for u in U])
for z,w in ((.945,.592),(.915,.584),(.890,.572),(.860,.552),(.830,.532),(.800,.508),(.772,.488),(.752,.466),(.738,.440)): rows.append([(u*w,min(back(u*w,z)-(.007 if z>.79 else .016),rows[-1][i][1]+.06),z) for i,u in enumerate(U)])
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)),sharp=50)
#---- the window frame needs an inner face once the door is open
for s_ in "LR":
    ps=[p for p in NEW["DoorDark_"+s_][0] if FRAME.get(id(p))]; at=collections.defaultdict(list)
    for p in ps:
        for c,n in p: at[tuple(round(v,4) for v in c)].append(n)
    of=lambda c: (sum(at[tuple(round(v,4) for v in c)],Vector())).normalized()
    NEW["DoorDark_"+s_][0]+=[[(c-of(c)*.004,-n) for c,n in reversed(p)] for p in ps]

