# rigparts.py (exec'd by rigsplit.py): what an open door or lid shows on the Mersedez C3. Points from the fitted outlines (cache/*.pkl). x is mirrored.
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
#---- front door: edge between skin and inner card, one ring from the mirror foot down round to the rear top corner
_d=lp("doorF"); i0=min(range(len(_d)),key=lambda i:(_d[i]-Vector((.814,-.744,.885))).length); RING=[]
for k in range(len(_d)):
    p=_d[(i0+k)%len(_d)]
    if not RING or (p-RING[-1]).length>.016: RING.append(p)
    if p.y>.30 and p.z>.955: break
RING=RING[:-1]+[p]; m_=len(RING); OUTW=[]
for i,p in enumerate(RING):
    t=RING[min(i+1,m_-1)]-RING[max(i-1,0)]; o=Vector((0,t.z,-t.y)).normalized(); c=p-Vector((.85,-.21,.62)); OUTW.append(o if o.y*c.y+o.z*c.z>0 else -o)
low_=lambda p:p.z<.32 and p.y<.315 and p.y>-.755
r1=[p+Vector((-.013,0,0))-o*.0035 for p,o in zip(RING,OUTW)]; r2=[Vector((max(.780,p.x-.050) if p.z<.86 else p.x-.022,p.y,p.z))-o*.012 for p,o in zip(RING,OUTW)]; r3=[]
for k,(q,p) in enumerate(zip(r2,RING)):
    q.z=max(q.z,.340)
    if low_(p): r1[k]=Vector((.8250,p.y,.3370)); q.x=.808
for p in RING: y=min(max(p.y,-.652),.312); z=min(max(p.z,.348),ipl(y,[-.65,-.4,-.1,.2,.31],[.880,.900,.922,.942,.950])); r3.append(Vector((ipl(z,[.35,.86,.95],[.798,.794,.772]),y,z)))
cen=Vector((.8,-.21,.62)); sheet("DoorShell","Trim",[RING,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.x>.80 else Vector((-1,(m.y-cen.y)*.8,(m.z-cen.z)*.8)),mirror="side")
#---- jamb round the opening
j0=[p+Vector((-.0140,0,0))+o*.0045 for p,o in zip(RING,OUTW)]; j1=[p+Vector((-.038,0,0))+o*.0085 for p,o in zip(RING,OUTW)]; j2=[]; j3=[]
XPJ=lambda z:ipl(z,[.30,.60,.93,.97],[.744,.738,.738,.734])
for k,(p,o) in enumerate(zip(RING,OUTW)):
    q=p+o*.0105; yy=min(max(q.y,-.752),.348)
    if low_(p): j0[k]=p+Vector((-.004,0,0))+o*.0040; j1[k]=Vector((.8250,yy,.2760)); j2.append(Vector((.8030,yy,.3000))); j3.append(Vector((.8000,yy,.3240)))
    elif p.y<0: j2.append(Vector((max(.735,p.x-.10),q.y,q.z))); j3.append(Vector((.690,-.751,min(q.z,.900))))
    else: j2.append(Vector((max(.760,min(.800,p.x-.05)),q.y,q.z))); j3.append(Vector((XPJ(q.z),.347,q.z)))
sheet("Trim","Trim",[j0,j1,j2,j3],lambda m:Vector((.45,cen.y-m.y,(cen.z-m.z)*1.3)),mirror=True)
zu=[.966,.985,1.02,1.06,1.10,1.15,1.20,1.25,1.30,1.345]; YS=lambda z:.3735+(z-.968)*.19; dx=lambda z:ipl(z,[.966,1.005,1.089,1.177,1.26,1.347,1.392],[.808,.788,.752,.712,.670,.619,.592]); XPU=lambda z:ipl(z,[.93,.97,1.06,1.15,1.25,1.31,1.35],[.738,.734,.698,.658,.612,.582,.560])
sheet("Trim","Trim",[[(dx(z)-.0145,YS(z)+.0025,z) for z in zu],[(dx(z)-.026,YS(z)-.001,z) for z in zu],[(min(dx(z)-.030,XPU(z)),.3535,z) for z in zu]],lambda m:Vector((-.05,-1,0)),mirror=True)
sheet("Chrome","Chrome",[[(x,.3425,z) for z in (.600,.650)] for x in (.800,.826)],lambda m:Vector((.1,-1,0)),mirror=True)      # striker plate
sheet("Trim","Trim",[[(x,-.7880,z) for z in (.262,.33,.42)] for x in (.690,.760,.838)],lambda m:Vector((0,1,0)),mirror=True)
sheet("Trim","Trim",[[(.8110,y,.862),(.8005,y,.881),(.7940,y,.8965)] for y in (-.905,-.870,-.840,-.810,-.772)],lambda m:Vector((1,0,.2)),mirror=True)      # dark strip behind the pillar foot
_gp=[p for p in lp("doorR") if p.y<.374 and .80<p.z<.968]; _gp.sort(key=lambda p:p.z)
sheet("Trim","Trim",[[p+Vector((-.0125,g,0)) for p in _gp] for g in (-.0035,.010,.024)],lambda m:Vector((1,0,.2)),mirror=True)      # behind the gap between the doors at the belt line
#---- load space: gutter round the lid opening, joined to the lining of the boot
_t=[p for p in lp("trunk")]; FRt=sorted([p for p in _t if 1.79<p.y<1.92 and p.z>1.068],key=lambda p:p.x); SDt=sorted([p for p in _t if p.x>.45 and not any((p-q).length<1e-6 for q in FRt)],key=lambda p:-p.z); BTt=sorted([p for p in _t if p.z<.660 and p.x<.45],key=lambda p:-p.x)
BTt=[p for p in BTt if p.y>2.32]; FRt=[p for p in FRt if p.x<.01 or p.x>.05]; NF=len(FRt)-1; OP=[]; c0=Vector((0,2.08,.93)); RAW=FRt+SDt+BTt; n_=len(RAW)
for i,p in enumerate(RAW):
    t=(RAW[min(i+1,n_-1)]-RAW[max(i-1,0)]).normalized(); w=p-c0; w=w-t*w.dot(t); f=max(0,min(1,(p.z-.90)/.12)); d=Vector((0,-(1-f),-f)); d=(d-t*d.dot(t)).normalized(); w=(w-d*w.dot(d)).normalized(); OP.append(p+w*.0045)
OP[0].x=0; OP[-1].x=0; E1=[];G1=[];G2=[];LT=[]
for i,p in enumerate(OP):
    t=(OP[min(i+1,n_-1)]-OP[max(i-1,0)]).normalized(); f=max(0,min(1,(p.z-.90)/.12)); d=Vector((0,-(1-f),-f)); d=(d-t*d.dot(t)).normalized(); w=c0-p; w=w-t*w.dot(t); w=(w-d*w.dot(d)).normalized()
    E1.append(p+d*.0120-w*.0065); G1.append(p+d*.034-w*.001); G2.append(p+d*.047+w*.028)
k0=next(i for i,p in enumerate(OP) if p.z<.70 and i>NF)
for g in (G1,G2):
    for _ in range(4): q=[v.copy() for v in g]; g[NF-1:k0]=[q[i]*.4+(q[i-1]+q[i+1])*.3 for i in range(NF-1,k0)]
for i,p in enumerate(OP):       # lower edge: flat sill in front of the lid's lip
    if i>=k0: G1[i]=Vector((min(p.x,.452),p.y-.040,p.z-.010)); G2[i]=Vector((min(p.x,.445),max(p.y-.075,2.283),p.z-.008))
for g in (E1,G1,G2): g[0].x=0; g[-1].x=0
for i,(p,g) in enumerate(zip(OP,G2)):
    if i<=NF: LT.append(Vector((min(p.x*.96,.625),p.y-.050-(.0 if p.x<.6 else -.030),1.040)))
    elif i>=k0: LT.append(Vector((min(g.x,.440),2.282,.6440)))
    else: LT.append(g.copy())
E0=[p+(e-p)*.30+(e-g)*.03 for p,e,g in zip(OP,E1,G1)]; E0[0].x=0; E0[-1].x=0
sheet("Trim","Trim",[E0,E1,G1,G2],lambda m:Vector((-m.x,2.08-m.y,.9 if m.z>.95 else .8-m.z)),sharp=75,mirror=True)
sheet("Trim","Trim",[G2[:NF+1],LT[:NF+1]],lambda m:Vector((0,.5,1)),mirror=True); sheet("Trim","Trim",[G2[k0:],LT[k0:]],lambda m:Vector((0,-.3,1)),mirror=True)
side_=[LT[NF].copy()]+G2[NF:k0+1]; XBW=lambda y:ipl(y,[1.78,1.812,2.12,2.275],[.560,.655,.635,.575]); bot=[Vector((min(XBW(min(p.y,2.27)),p.x+.030),min(p.y-.004,2.262),min(ipl(p.y,[1.79,1.812,2.15,2.275],[1.030,.950,.820,.660])-.004,p.z-.012))) for p in side_]
sheet("Interior","Interior",[side_,bot],lambda m:Vector((-1,(1.95-m.y)*.6,.1)),sharp=50,mirror=True)
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((2.316,.6525),(2.332,.6530))] for x in (-.030,.030)],lambda m:Vector((0,-.1,1)))       # latch plate
#---- inside of the lid, a hair under its parts
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
HT=tree([n for n in NEW if n.startswith("Hatch")]); U=[-1,-.9,-.75,-.55,-.28,0,.28,.55,.75,.9,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.85)),Vector((0,0,1)),.5) for a_ in(-.008,0,.008) for b_ in(-.012,0,.012)) if h[0]),default=1.0)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,2.02,z+b_)),Vector((0,1,0)),.6) for a_ in(-.05,-.025,-.008,0,.008,.025,.05) for b_ in(-.030,-.015,0,.015,.030)) if h[0]),default=2.28)
yf=lambda x:ipl(abs(x),[0,.2,.30,.39,.47,.54,.59,.66],[1.917,1.905,1.894,1.878,1.862,1.845,1.827,1.799]); yb=lambda x:ipl(abs(x),[0,.30,.45,.55,.64],[2.275,2.262,2.235,2.200,2.150])
for t in (0,.08,.3,.55,.8,1): rows.append([(lambda x:(lambda y:(x,y,min(low(x,y)-.007,1.080)))(yf(x)+.026+(yb(x)-yf(x)-.026)*t))(u*(.628 if t else .600)) for u in U])
for z,w in ((.995,.606),(.965,.590),(.930,.570),(.895,.551),(.860,.532),(.825,.514),(.790,.497),(.755,.478),(.720,.458),(.690,.440),(.672,.430)): rows.append([(u*w,min(back(u*w,z)-(.007 if z>.72 else .016),rows[-1][i][1]+.06),z) for i,u in enumerate(U)])
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)),sharp=50)
