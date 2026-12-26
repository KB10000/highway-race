# rigparts.py (exec'd by rigsplit.py): what an open door or lid shows on the BMV M44. Points from the fitted outlines (cache/*.pkl). x is mirrored.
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
_d=lp("doorF"); i0=min(range(len(_d)),key=lambda i:(_d[i]-Vector((.802,-.648,.918))).length); st=1 if _d[(i0+3)%len(_d)].z<_d[i0].z-.004 or _d[(i0+3)%len(_d)].y<_d[i0].y-.01 else -1; RING=[]
for k in range(len(_d)):
    p=_d[(i0+st*k)%len(_d)]
    if not RING or (p-RING[-1]).length>.016: RING.append(p)
    if p.y>.28 and p.z>.940: break
m_=len(RING); OUTW=[]; print("RING",m_,[round(c,3) for c in RING[0]],[round(c,3) for c in RING[-1]])
for i,p in enumerate(RING):
    t=RING[min(i+1,m_-1)]-RING[max(i-1,0)]; o=Vector((0,t.z,-t.y)).normalized(); c=p-Vector((.85,-.21,.62)); OUTW.append(o if o.y*c.y+o.z*c.z>0 else -o)
low_=lambda p:p.z<.32 and p.y<.305 and p.y>-.735
XC=lambda z:ipl(z,[.42,.60,.80,.94],[.752,.752,.752,.742])
r1=[];r2=[];r3=[]
for p,o in zip(RING,OUTW):
    y,z=min(max(p.y,-.623),.298),min(max(p.z,.450),.936)
    if low_(p): r1.append(Vector((p.x-.018,p.y,.3440))); r2.append(Vector((.800,p.y,.3440)))
    else: r1.append(p+Vector((-.013,0,0))-o*.0030); q=Vector((p.x-.045 if p.z<.86 else p.x-.022,p.y,max(p.z,.344)))-o*.012; r2.append(q)
    r3.append(Vector((XC(z),y,z)))
cen=Vector((.8,-.21,.62)); sheet("DoorShell","Trim",[RING,r1,r2,r3],lambda m:Vector((-.35,m.y-cen.y,m.z-cen.z)) if m.x>.80 else Vector((-1,(m.y-cen.y)*.8,(m.z-cen.z)*.8)),mirror="side")
#---- jamb round the opening
j0=[];j1=[];j2=[];j3=[]; XPJ=lambda z:ipl(z,[.30,.60,.93,.97],[.744,.740,.734,.730])
for p,o in zip(RING,OUTW):
    q=p+o*.0125
    if low_(p): j0.append(Vector((p.x-.006,p.y,p.z-.0045))); j1.append(Vector((p.x-.016,p.y,p.z-.004))); j2.append(Vector((.8050,p.y,.2900))); j3.append(Vector((.7990,p.y,.3260)))
    else:
        j0.append(p+Vector((-.0140,0,0))+o*(.0110 if p.y<-.5 and p.z<.90 else .0045)); j1.append(p+Vector((-.046,(-.056 if p.z<.56 or p.z>.80 else -.042) if p.y<0 else 0,0))+o*.0100)
        if p.y<0: j2.append(Vector((max(.770,p.x-.092),min(q.y-.062,-.700),q.z))); j3.append(Vector((.733,-.640,min(max(q.z,.330),.965))))
        else: j2.append(Vector((max(.770,p.x-.075),q.y,q.z))); j3.append(Vector((XPJ(q.z),.3215,max(q.z,.330))))
sheet("Trim","Trim",[j0,j1,j2,j3],lambda m:Vector((.45,cen.y-m.y,(cen.z-m.z)*1.3)),mirror=True)
sheet("Chrome","Chrome",[[(x,ipl(x,[.76,.83],[.332,.352])-.0015,z) for z in (.600,.650)] for x in (.785,.810)],lambda m:Vector((.1,-1,0)),mirror=True)      # striker plate
#---- load space: gutter round the lid opening
_u=sorted([p for p in lp("rearglass") if p.y<1.40],key=lambda p:p.x); _s=sorted([p for p in lp("rearglass") if p.x>.50 and 1.36<p.y<1.93],key=lambda p:p.y); _t=sorted([p for p in lp("lidT") if p.x>.600 and p.y>2.05],key=lambda p:p.y)
_l=[Vector(c) for c in ((.6035,2.306,.925),(.592,2.319,.880),(.580,2.331,.835))]; _b=sorted([p for p in lp("lidB") if p.x>.44 and p.z<.80],key=lambda p:-p.z); _e=sorted([p for p in lp("lidB") if p.x<=.44 and p.z<.660],key=lambda p:-p.x)
RAW=[]
for g in (_u,_s,_t,_l,_b,_e):
    for p in g:
        if not RAW or (p-RAW[-1]).length>.030: RAW.append(p.copy())
RAW[0].x=0; RAW[-1].x=0; n_=len(RAW); c0=Vector((0,1.95,.98)); O0=[];OP=[];E1=[];G1=[];G2=[];LT=[]; print("LID ring",n_)
BWX=lambda y:ipl(y,[1.396,1.60,1.75,1.80,1.862,2.12,2.235],[.72,.66,.60,.56,.615,.595,.560])
for i,p in enumerate(RAW):
    t=(RAW[min(i+1,n_-1)]-RAW[max(i-1,0)]).normalized(); up_=Vector((0,.28,.96)) if p.y<2.0 else Vector((0,.75,.66)) if p.z>.93 else Vector((.15,.98,.10)); nn=(up_-t*up_.dot(t)).normalized(); w=p-c0; w=w-t*w.dot(t); w=(w-nn*w.dot(nn)).normalized()
    OP.append(p+w*(.016 if p.y<1.93 and p.z>1.05 else .0045)-nn*(.0065 if p.y<1.93 and p.z>1.05 else .0050)); O0.append(p+w*(.0040 if p.y>2.26 and .86<=p.z<.992 else .036 if p.y<1.93 and p.z>1.05 else .036 if p.z<.86 and .20<p.x else .022 if p.z<1.0 else .0130)-nn*(.010 if p.z<.86 and .20<p.x else .0050)); E1.append(p+w*.0030-nn*.016); G1.append(p-w*.004-nn*.036); G2.append(p-w*.030-nn*.042); 
_bv=[];_bf=[]
for _p in NEW["Body"][0]: _b=len(_bv); _bv+=[q[0] for q in _p]; _bf.append(tuple(range(_b,_b+len(_p))))
_bt=BVHTree.FromPolygons(_bv,_bf)
for g in (O0,OP):      # never above the paint
    for q in g:
        if q.z>.86:
            h=[_bt.ray_cast(Vector((max(q.x,.001)+a,q.y+b,q.z+.05)),Vector((0,0,-1)),.12)[0] for a in (-.004,0,.004) for b in (-.004,0,.004)]; h=[c.z for c in h if c is not None]
            if h: q.z=min(q.z,min(h)-.0045)
for i,p in enumerate(RAW):      # deep in the joint beside the wing
    if p.y>2.26 and .86<=p.z<.992: O0[i]=OP[i]+(E1[i]-OP[i])*.55; OP[i]=OP[i]+(E1[i]-OP[i])*.35
for g in (O0,OP,E1,G1,G2): g[0].x=0; g[-1].x=0
sheet("Trim","Trim",[O0,OP,E1,G1,G2],lambda m:Vector((-m.x,(1.95-m.y)*.8,.9 if m.z>.95 else .5)),sharp=75,mirror=True)
_kq=[i for i in range(n_) if RAW[i].y>1.95]; sheet("Trim","Trim",[[g[i]-Vector((0,.0004,.0004)) for i in _kq] for g in (O0,OP,E1,G1)],lambda m:Vector((m.x*.6,(m.y-1.95),.25)),sharp=75,mirror=True)      # seen through the joint from outside
# from the gutter to the lining: roof end, sides down to the shelf and boot walls, sill
kr=[i for i,p in enumerate(RAW) if p.y<1.40 and p.x<.53]; ks=[i for i in range(n_) if i>=kr[-1] and RAW[i].z>.70]; kb=[i for i in range(n_) if i>=ks[-1]]
sheet("Interior","Interior",[[G2[i] for i in kr],[Vector((G2[i].x*.985,G2[i].y-.045,G2[i].z+.006)) for i in kr]],lambda m:Vector((0,.2,-1)),mirror=True)
def foot(g):
    y=min(g.y,2.225); zt=1.0660-max(0,y-1.70)*.10 if y<1.83 else ipl(y,[1.83,1.862,2.10,2.235],[1.000,.955,.855,.695]); x=BWX(y)-(.004 if y<1.83 else -.008)
    return Vector((min(x,g.x+.045),y,min(zt-.004,g.z-.006)))
sheet("Interior","Interior",[[G2[i] for i in ks],[foot(G2[i]) for i in ks]],lambda m:Vector((-1,(1.9-m.y)*.5,.15)),sharp=50,mirror=True)
sheet("Trim","Trim",[[G2[i] for i in kb],[Vector((min(G2[i].x,.555),2.238,.6420)) for i in kb]],lambda m:Vector((0,-.2,1)),mirror=True)
sheet("Chrome","Chrome",[[(x,y,z) for y,z in ((2.300,.6380),(2.318,.6385))] for x in (-.030,.030)],lambda m:Vector((0,-.1,1)))       # latch plate
#---- inside of the lid: black border under the glass, moulded cover below it
def tree(names):
    V=[];F=[]
    for n in names:
        for p in NEW[n][0]: b=len(V); V+=[q[0] for q in p]; F.append(tuple(range(b,b+len(p))))
    return BVHTree.FromPolygons(V,F)
RG=tree(["RearGlass"]); GL=[p for p in RAW if p.z>1.058 and p.y<2.03]; gz=lambda x,y:min((h[0].z for h in (RG.ray_cast(Vector((max(x,.001)+a,y+b,2)),Vector((0,0,-1))) for a in (0,-.010,.006) for b in (0,.010,-.010)) if h[0]),default=None)
_gl=[p for p in lp("rearglass") if p.x>.002 or p.y<1.42 or p.y>2.15]; _gc=Vector((0,1.78,0)); _gl=sorted([p for p in _gl],key=lambda p:math.atan2(p.x,p.y-1.78)); _gs=[]
_gl=resam(_gl,41)
for p in _gl:
    if not _gs or (p-_gs[-1]).length>.045: _gs.append(p.copy())
_gs[0].x=0; _gs[-1].x=0; B1=[];B2=[]
for i,p in enumerate(_gs):
    t=_gs[min(i+1,len(_gs)-1)]-_gs[max(i-1,0)]; w=Vector((-t.y,t.x,0)).normalized(); w=w if w.dot(Vector((-p.x,1.78-p.y,0)))>0 else -w
    f=lambda d:(lambda x,y:Vector((x,y,(gz(x,y) or p.z)-.0062)))(max(0,p.x+w.x*d) if 0<i<len(_gs)-1 else 0,p.y+w.y*d); B1.append(f(.005)); B2.append(f(.034))
sheet("HatchDark","Trim",[B1,B2],lambda m:Vector((0,0,1)),mirror=True); sheet("HatchInner","Trim",[[p-Vector((0,0,.002)) for p in B1],[p-Vector((0,0,.002)) for p in B2]],lambda m:Vector((0,0,-1)),mirror=True)
HT=tree([n for n in NEW if n.startswith("Hatch") and n!="HatchInner"]); U=[-1,-.9,-.75,-.55,-.28,0,.28,.55,.75,.9,1]; rows=[]
def low(x,y): return min((h[0].z for h in (HT.ray_cast(Vector((x+a_,y+b_,.93)),Vector((0,0,1)),.4) for a_ in(-.008,0,.008) for b_ in(-.012,0,.012)) if h[0]),default=1.03)
def back(x,z): return min((h[0].y for h in (HT.ray_cast(Vector((x+a_,2.02,z+b_)),Vector((0,1,0)),.6) for a_ in(-.05,-.025,-.008,0,.008,.025,.05) for b_ in(-.030,-.015,0,.015,.030)) if h[0]),default=2.30)
yf=lambda x:ipl(abs(x),[0,.139,.250,.392,.487,.518,.575],[2.150,2.146,2.135,2.112,2.070,2.050,2.030])
for t in (0,.25,.6,1): rows.append([(lambda x:(lambda y:(x,y,min(low(x,y)-.007,1.050)))(yf(x)+(2.235-yf(x))*t))(u*.572) for u in U])
for z,w in ((.985,.566),(.950,.560),(.915,.552),(.880,.540),(.845,.528),(.810,.514),(.775,.500),(.740,.486),(.705,.470),(.672,.455)): rows.append([(u*w,min(back(u*w,z)-(.008 if z>.72 else .014),rows[-1][i][1]+.06),z) for i,u in enumerate(U)])
sheet("HatchInner","Trim",rows,lambda m:Vector((0,-1,-.6)),sharp=50)
