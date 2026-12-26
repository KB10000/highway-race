# front.py : grille, lower and side intakes, fog lamps, headlamp insides, own mark. Runs inside asm.py after details.py. Numbers: cache/front_slices.txt and loops.py
from mathutils.geometry import tessellate_polygon as _tess
_ed=lambda t:np.array([[float(q) for q in p.split(",")] for p in t.split()])
G_=_ed("0.000,-2.287,0.298 0.068,-2.286,0.299 0.128,-2.284,0.301 0.198,-2.280,0.301 0.269,-2.274,0.301 0.347,-2.266,0.305 0.366,-2.263,0.308 0.384,-2.260,0.312 0.400,-2.259,0.333 0.412,-2.259,0.361 0.433,-2.257,0.428 0.452,-2.252,0.496 0.461,-2.246,0.537 0.463,-2.243,0.556 0.459,-2.240,0.573 0.447,-2.233,0.590 0.418,-2.223,0.618 0.387,-2.214,0.645 0.372,-2.211,0.655 0.340,-2.213,0.659 0.300,-2.216,0.6615 0.200,-2.223,0.665 0.100,-2.227,0.667 0.000,-2.229,0.668")
L_=_ed("0.000,-2.300,0.231 0.092,-2.299,0.231 0.185,-2.294,0.231 0.279,-2.285,0.231 0.375,-2.271,0.231 0.425,-2.258,0.231 0.466,-2.238,0.231 0.538,-2.193,0.234 0.609,-2.148,0.237 0.678,-2.099,0.240 0.744,-2.044,0.244 0.807,-1.985,0.248 0.836,-1.952,0.2475 0.8415,-1.951,0.282 0.839,-1.979,0.371 0.833,-1.993,0.416 0.8303,-1.9966,0.430 0.825,-2.0045,0.4414 0.8145,-2.015,0.4466 0.802,-2.027,0.449 0.783,-2.0386,0.4462 0.761,-2.051,0.440 0.680,-2.107,0.428 0.616,-2.149,0.415 0.574,-2.173,0.406 0.548,-2.186,0.397 0.533,-2.193,0.389 0.521,-2.197,0.377 0.510,-2.200,0.362 0.488,-2.206,0.325 0.477,-2.211,0.313 0.464,-2.219,0.305 0.412,-2.247,0.286 0.380,-2.256,0.284 0.282,-2.269,0.284 0.187,-2.278,0.284 0.093,-2.282,0.284 0.000,-2.284,0.284")
def full(h): return np.vstack([h,(h[1:-1]*[-1,1,1])[::-1]])   # runs anticlockwise seen from the front (x right, z up)
def inset(P,d):
    a=np.roll(P,1,0)-P; b=np.roll(P,-1,0)-P; a=a[:,[0,2]]; b=b[:,[0,2]]; a/=np.linalg.norm(a,axis=1)[:,None]; b/=np.linalg.norm(b,axis=1)[:,None]
    n1=np.stack([a[:,1],-a[:,0]],1); n2=np.stack([-b[:,1],b[:,0]],1); m=n1+n2; m/=np.maximum((m*n2).sum(1),.55)[:,None]*1.0; Q=P.copy(); Q[:,0]+=m[:,0]*d; Q[:,2]+=m[:,1]*d; return Q
def bucket(part,h,prof,back="Shadow",ang=38,yb=None):
    """prof = (inset, forward/back offset) rings from the panel edge inwards and back; last ring is closed with a plate. returns the inner ring"""
    P=full(h); R=[inset(P,d)+[0,y,0] for d,y in prof]; 
    if yb: R[-1][:,1]=[yb(x) for x in R[-1][:,0]]
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    add_bm(part,bm,False,ang); bm=BM(); q=R[-1]; w=[bm.verts.new(p) for p in q]
    for t in _tess([[Vector((p[0],p[2],0)) for p in q]]):
        A,B,C=(Vector(q[i]) for i in t); bm.faces.new([w[i] for i in (t if (B-A).cross(C-A).y<0 else t[::-1])])
    add_bm(back,bm,False,20); return R[-2] if len(R)>2 else R[-1]
def span(ring,z):   # half width of the opening at height z
    r=[]; 
    for p,q in zip(ring,np.roll(ring,-1,0)):
        if (p[2]-z)*(q[2]-z)<=0 and p[2]!=q[2]: x=p[0]+(q[0]-p[0])*(z-p[2])/(q[2]-p[2]); r.append(x) if x>0 else None
    return min(r) if r else 0
def bar(part,X,sec,y,ang=30):   # section [(dy,z)] swept along X with y=f(x)
    add_bm(part,loft([[(x,y(x)+a,(b(x) if callable(b) else b)) for a,b in sec] for x in X]),False,ang)
fy=lambda x:I_(abs(x),[0,.1,.2,.3,.4,.46],[-.015,-.013,-.0075,0,.0195,.038])
def sbl(x,e,h): return x if abs(x)<e-1e-6 else math.copysign(span(GR,h)-.0010,x)     # ends follow the slanted frame
def upr(part,c,hx,hy,hz,*_): add_bm(part,loft([[(c[0]+a*hx,c[1]+b*hy,z) for a,b in ((-1,1),(-1,-1),(1,-1),(1,1))] for z in (c[2]-hz,c[2]+hz)],False,False),False,20)   # plain upright
tag("d_front")
GR=bucket("Trim",G_,[(.0004,.010),(.0004,.0025),(.0045,-.0005),(.0125,.0030),(.0150,.0120),(.0150,.085)],yb=lambda x:-2.150+fy(x)*1.0)
# blades: the lower edge leads, three open ones on top, the lower ones joined by a set-back panel
BL=[(.619,-2.240),(.571,-2.263),(.516,-2.276),(.459,-2.278),(.402,-2.277),(.351,-2.270)]
def bladex(z0,z1): return min(span(GR,z) for z in np.linspace(z0,z1,5))-.0012
sst=lambda t:(lambda q:q*q*(3-2*q))(min(max(t,0),1))
def kend(x,e): return .52+.48*sst((e-abs(x))/.095)     # the double nose narrows softly towards the frame
def bend(x,e): return .0035*(1-sst((e-abs(x))/.030))    # and leans back just before it
for z,y in BL:   # real depth: a deep dark shelf, a slim upper rib, a groove, and a rounded main nose that leads at the bottom
    e=bladex(z-.013,z+.013); X=[-e]+[-e+d for d in (.010,.022,.036,.052,.070,.092)]+list(np.linspace(-e+.13,e-.13,11))+[e-d for d in (.092,.070,.052,.036,.022,.010)]+[e]
    sw=lambda part,sec,f=lambda x,h:h,ang=50: add_bm(part,loft([[(sbl(x,e,z+f(x,h)),y+fy(x)+a+bend(x,e),z+f(x,h)) for a,h in sec] for x in X]),False,ang)
    sw("GrilleMesh",[(.042,.0120),(.0135,.0112),(.0112,.0098),(.0112,-.0112),(.0135,-.0124),(.042,-.0128)],ang=30)
    sw("Chrome",[(.0113,.0104),(.0072,.0102),(.0056,.0092),(.0053,.0078),(.0060,.0064),(.0076,.0056),(.0113,.0054)],lambda x,h:h-(1-kend(x,e))*.0100)
    sw("Chrome",[(.0113,.0010),(.0052,.0008),(.0022,-.0004),(.0006,-.0026),(0,-.0056),(.0006,-.0086),(.0022,-.0110),(.0052,-.0123),(.0113,-.0124)],lambda x,h:-.0124+(h+.0124)*kend(x,e))
# deep uprights between all blades, slanted front edge; cross bars further back
_ZB=[z for z,_ in BL]; _GP=[(GR[:,2].max()-.0010,BL[0][0]+.0125,BL[0][1])]+[(a-.0133,b+.0125,yb) for (a,_),(b,yb) in zip(BL,BL[1:])]+[(BL[5][0]-.0133,GR[:,2].min()+.0010,BL[5][1])]
def topz(x):
    r=[p[2]+(q[2]-p[2])*(x-p[0])/(q[0]-p[0]) for p,q in zip(GR,np.roll(GR,-1,0)) if (p[0]-x)*(q[0]-x)<=0 and p[0]!=q[0]]; return max(r),min(r)
for gi,(h1,h0,yb) in enumerate(_GP):
    for x in np.arange(.0125,.46,.0250):
        t1,t0=topz(x) if x<GR[:,0].max() else (0,1); a1,a0=min(h1,t1-.0012),max(h0,t0+.0012)
        if a1-a0<.008 or x+.004>min(span(GR,a1),span(GR,a0)) or (gi==5 and .318<x<.372) or (gi==4 and x<.125) or (gi==2 and x<.045): continue
        for s in (1,-1): c=s*x; Y=yb+fy(x); add_bm("GrilleMesh",loft([[(c-.0016,Y+d1,z),(c-.0004,Y+d0,z),(c+.0004,Y+d0,z),(c+.0016,Y+d1,z),(c+.0016,Y+.046,z),(c-.0016,Y+.046,z)] for z,d0,d1 in ((a0,.0165,.0200),(a1,.0165,.0200))],False,False),False,25)
    zc=(h0+h1)/2; e=min(span(GR,zc-.003),span(GR,zc+.003))-.002; hh=(h1-h0)
    for zz in ([zc] if hh<.036 else [zc-hh/6,zc+hh/6]):
        X=np.linspace(-e,e,11); add_bm("GrilleMesh",loft([[(x,yb+fy(x)+a,zz+b) for a,b in ((.0600,.0016),(.0490,.0010),(.0480,0),(.0490,-.0010),(.0600,-.0016))] for x in X]),False,30)
# radiator core behind everything
_z=np.arange(GR[:,2].min()+.006,GR[:,2].max()-.006,.0052); bm=BM(); _r=[]
for k,z in enumerate(_z): e=span(GR,z)-.0030; _r.append([bm.verts.new((x,-2.1635+fy(x)+(.0050 if k%2 else 0),z)) for x in np.linspace(-e,e,9)])
for a,b in zip(_r,_r[1:]):
    for k in range(8): bm.faces.new([a[k],a[k+1],b[k+1],b[k]])
add_bm("Trim",bm,False,20)
# radar panel in the middle between the fourth and fifth blade: raised rim round a smooth plate
h1,h0=BL[3][0]-.0136,BL[4][0]+.0128; yb=BL[4][1]
for w,part,ya,zi in ((.1180,"GrilleMesh",.0130,0),(.1080,"Screens",.0118,.0040)):
    X=np.linspace(-w,w,9); add_bm(part,loft([[(x,yb+fy(x)+a,z) for a,z in ((.0400,h1-zi),(ya+.0012,h1-zi),(ya,h1-zi-.0014),(ya,h0+zi+.0014),(ya+.0012,h0+zi),(.0400,h0+zi))] for x in X]),False,40)
# slim bright frame round the whole grille, corners rounded
_F=inset(full(G_),.0092)
for _ in range(2): _F=np.vstack([np.stack([.78*a+.22*b,.22*a+.78*b]) if np.linalg.norm(a-b)>.012 else ((a+b)/2)[None] for a,b in zip(_F,np.roll(_F,-1,0))])
_F=np.array([p for p,q in zip(_F,np.roll(_F,1,0)) if np.linalg.norm(p-q)>.0008]); _in=inset(_F,.0010)-_F; _in[:,1]=0; _in/=np.linalg.norm(_in,axis=1)[:,None]
_sec=[(-.0034,.0016),(-.0034,-.0014),(-.0022,-.0034),(-.0002,-.0044),(.0018,-.0036),(.0030,-.0014),(.0034,.0024)]
bm=BM(); _v=[[bm.verts.new(p+n*d+np.array([0,y,0])) for d,y in _sec] for p,n in zip(_F,_in)]
for a,b in zip(_v,_v[1:]+_v[:1]):
    for k in range(6): bm.faces.new([a[k],a[k+1],b[k+1],b[k]])
bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Chrome",bm,False,60)
for s in (1,-1):   # parking sensors on the set-back panel
    yh=BL[4][1]+fy(.345)+.0095; h0,h1=BL[5][0]+.0131,BL[4][0]-.0135; add_bm("Trim",loft([[(s*x,yh+a,z) for a,z in ((.030,h1),(0,h1),(0,h0),(.030,h0))] for x in ((.3265,.3635) if s>0 else (.3635,.3265))]),False,30)   # housing between the two lowest blades
    c=(s*.345,yh,(h0+h1)/2); add_bm("Trim",lathe(c,(0,-1,0),[(.0135,0),(.0135,.0050),(.0118,.0066),(.0092,.0066),(.0086,.0052)],16,False,True),False,35)
# own mark: five linked rings in chrome on a dark carrier (Abdur 2026-12-25), bent with the grille
MZ=.5965; MR=.0365; MP=1.34*MR; mb=lambda x:fy(x)-fy(0)
def link(cx,cz,r,w,d,y,part,n=34):
    R=[]; rc=r-w/2; pr=[(w/2,d),(w/2,.0030),(w*.40,.0011),(w*.20,.0002),(-w*.20,.0002),(-w*.40,.0011),(-w/2,.0030),(-w/2,d)]
    for i in range(n):
        a=2*pi*i/n; q=lambda rr,yy:(lambda X:(X,y+yy+mb(X),cz+rr*math.sin(a)))(cx+rr*math.cos(a)); R.append([q(rc+o,h) for o,h in pr])
    bm=BM(); v=[[bm.verts.new(p) for p in c] for c in R]
    for a,b in zip(v,v[1:]+v[:1]):
        for i in range(7): bm.faces.new([a[i],a[i+1],b[i+1],b[i]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.7); t>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,60)
for i in range(5): link((i-2)*MP,MZ,MR,.0074,.006,-2.2850+(.0016 if i%2 else 0),"Chrome")
q=MR*.94; c_=math.acos(MP/2/q); T_=[]       # carrier: one dark outline round the five rings
for i in range(5):
    a0=pi if i==0 else pi-c_; a1=0 if i==4 else c_; T_+=[((i-2)*MP+q*math.cos(a),q*math.sin(a)) for a in np.linspace(a0,a1,9)[(0 if i==0 else 1):]]
O_=T_+[(x,-z) for x,z in T_[::-1][1:-1]]
bm=BM(); f=[bm.verts.new((x,-2.2800+mb(x),MZ+z)) for x,z in O_]; g=[bm.verts.new((x,-2.2560+mb(x),MZ+z)) for x,z in O_]; n=len(O_)
for i in range(n): bm.faces.new([f[i],f[(i+1)%n],g[(i+1)%n],g[i]])
for t in _tess([[Vector((x,z,0)) for x,z in O_]]): bm.faces.new([f[i] for i in t])
bm.normal_update(); t=[q for q in bm.faces if abs(q.normal.y)>.9]; t[0].normal.y>0 and [q.normal_flip() for q in t]; w=[q for q in bm.faces if abs(q.normal.y)<=.9]
for q in w: c=q.calc_center_median(); i=min(range(5),key=lambda i:abs(c.x-(i-2)*MP)); (q.normal.x*(c.x-(i-2)*MP)+q.normal.z*(c.z-MZ))<0 and q.normal_flip()
add_bm("GrilleMesh",bm,False,30)
# camera under the mark
h0,h1=BL[2][0]+.0130,BL[1][0]-.0132; add_bm("Trim",loft([[(x,-2.2740,z0_) ,(x,-2.2500,z0_),(x,-2.2500,h1),(x,-2.2740,h1)] for x,z0_ in ((-.034,h1-.012),(-.022,h0),(.022,h0),(.034,h1-.012))]),False,30)
add_bm("Trim",lathe((0,-2.2740,(h0+h1)/2),(0,-1,0),[(.0115,0),(.0115,.0030),(.0095,.0042),(.0072,.0030)],16),False,35); add_bm("Screens",lathe((0,-2.2740,(h0+h1)/2),(0,-1,0),[(.0072,.0030),(.0040,.0044),(0,.0048)],14),False,50)
# red tag, blank, on the third blade
def tagbox(x0,z,y,s=1,part="Accents",g_=0):
    bm=BM(); q=[(-.030-g_*1.4,-.0085-g_),(.022+g_*.6,-.0085-g_),(.030+g_*1.4,.0080+g_),(-.022-g_*.6,.0080+g_)]; f=[bm.verts.new((x0+a,y-.0014,z+b)) for a,b in q]; g=[bm.verts.new((x0+a*1.0,y+.0100,z+b)) for a,b in q]; bm.faces.new(f)
    for i in range(4): bm.faces.new([g[i],g[(i+1)%4],f[(i+1)%4],f[i]])
    bm.normal_update(); t=[q for q in bm.faces if len(q.verts)==4 and abs(q.normal.y)>.7]; t and t[0].normal.y>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,20)
tagbox(-.310,.5150,-2.276+fy(.31)-.0018); tagbox(-.310,.5150,-2.276+fy(.31)-.0008,1,"Chrome",.0016)
# lower intake: one dark opening from side to side
ly=lambda x:I_(abs(x),[0,.2,.3,.4,.46,.56,.70,.78,.84],[-2.283,-2.275,-2.266,-2.248,-2.225,-2.172,-2.078,-2.009,-1.950])
LR=bucket("Trim",L_,[(.0004,.012),(.0004,.0035),(.0040,.0010),(.0085,.0040),(.0095,.0110),(.0095,.070)],yb=lambda x:ly(x)+.075)
e=.408; X=np.linspace(-e,e,13); bar("GrilleMesh",X,[(.050,.2605),(.014,.2600),(.011,.2570),(.014,.2540),(.050,.2535)],ly)
for x in np.arange(.0125,.405,.0250):
    for s in (1,-1):
        for z,hz in ((.2675,.0060),(.2475,.0055)): upr("GrilleMesh",(s*x,ly(x)+.036,z),.0020,.018,hz,.0004,0)
def sbar(part,X,sec,y,ang=30):
    for s in (1,-1): bar(part,[s*x for x in X][::s],sec,y,ang)
# long fin across each side intake, then the shelf above it
XF=[.436,.450,.470,.52,.58,.64,.70,.75,.793,.8035]; zt=lambda x:I_(x if x>0 else -x,[.436,.450,.470,.80],[.2895,.2945,.3030,.3105]); 
sbar("Trim",XF,[(.055,zt),(.0060,lambda x:zt(x)),(0,lambda x:zt(x)-.005),(.0004,.2840),(.0060,.2790),(.055,.2790)],ly)
# upper pocket: flat shield towards the middle, open pocket with the fog lamp outside
top=lambda x:I_(abs(x),[.488,.510,.521,.533,.548,.574,.616,.680,.761,.80],[.325,.362,.377,.389,.397,.406,.415,.428,.440,.450])-.0125
sy=lambda x:I_(abs(x),[.49,.56,.64,.70,.78],[-2.2010,-2.1640,-2.1140,-2.0720,-2.0090])
PK=[(.612,.3165),(.624,.3225),(.632,.332),(.636,.345),(.640,.367),(.650,.383),(.662,.397),(.673,.4075),(.700,.4120),(.730,.4140),(.7560,.4155),(.7615,.4100),(.7620,.390),(.7620,.350),(.7620,.3230),(.7570,.3165),(.720,.3165),(.660,.3165)]
SHO=[(.503,.3140),(.560,.3140),(.620,.3140),(.680,.3140),(.730,.3140),(.7638,.3140)]; SHO=SHO+[(x,top(x)) for x in (.7638,.730,.690,.650,.612,.574,.545,.532,.519,.508,.503)]
BZX=[.62,.65,.68,.70,.72,.74,.76,.78]; BZZ=[.315,.33,.35,.37,.39,.40,.41,.42]; BZ=np.array([[-2.118,-2.108,-2.086,-2.070,-2.057,-2.045,-2.031,-2.012],[-2.112,-2.101,-2.070,-2.046,-2.040,-2.041,-2.031,-2.013],[-2.112,-2.104,-2.056,-2.030,-2.030,-2.034,-2.035,-2.017],[-2.120,-2.112,-2.055,-2.030,-2.030,-2.034,-2.037,-2.020],[-2.128,-2.112,-2.078,-2.042,-2.036,-2.038,-2.037,-2.024],[-2.130,-2.114,-2.095,-2.070,-2.049,-2.043,-2.037,-2.026],[-2.132,-2.116,-2.094,-2.078,-2.068,-2.055,-2.040,-2.029],[-2.135,-2.118,-2.095,-2.080,-2.068,-2.055,-2.040,-2.030]])
def bz(x,z): c=[float(np.interp(x,BZX,r)) for r in BZ]; return float(np.interp(z,BZZ,c))
FC=(.7220,.3660)
def ringtop(x):   # upper edge of the opening at x
    r=[p[2]+(q[2]-p[2])*(x-p[0])/(q[0]-p[0]) for p,q in zip(LR,np.roll(LR,-1,0)) if (p[0]-x)*(q[0]-x)<=0 and p[0]!=q[0]]; return max(r)
for s in (1,-1):
    # shield with a real opening, its rolled edge, and the bowl that runs back to the fog lamp
    loop=[Vector((x,z,0)) for x,z in SHO]; hole_=[Vector((x,z,0)) for x,z in PK]; al=SHO+PK; bm=BM(); v=[bm.verts.new((s*x,sy(x),z)) for x,z in al]
    for t in _tess([loop,hole_]):
        a,b,c=(al[i] for i in t); w=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); bm.faces.new([v[i] for i in (t if (w>0)==(s>0) else t[::-1])])
    m=len(SHO); e_=[bm.verts.new((s*x,sy(x)+.05,z)) for x,z in SHO]
    for i in range(m): q=[v[(i+1)%m],v[i],e_[i],e_[(i+1)%m]]; bm.faces.new(q if s>0 else q[::-1])
    add_bm("Trim",bm,False,30)
    n=len(PK); R=[[(x,sy(x),z) for x,z in PK]]
    for zz in (.3300,.3440,.3580,.3720,.3860,.3990):   # louvres on the shield, between its edge and the fog lamp pocket
        xa=float(np.interp(zz,[top(x) for x in (.503,.508,.519,.532,.545,.574,.612)],[.503,.508,.519,.532,.545,.574,.612]))+.010; xb=float(np.interp(zz,[.3225,.332,.345,.367,.383,.397,.4075],[.624,.632,.636,.640,.650,.662,.673]))-.008
        if xb-xa<.02: continue
        XX=np.linspace(xa,xb,6); add_bm("GrilleMesh",loft([[(s*x,sy(x)+a*min(1,(min(x-xa,xb-x)/.012+.25)) if a<0 else sy(x)+a,zz+b) for a,b in ((.0020,.0030),(-.0030,.0020),(-.0062,-.0012),(-.0050,-.0028),(.0020,-.0030))] for x in XX]),False,30)
    for k,l in ((.05,.004),(.30,0),(.55,0),(.80,0)):
        row=[]
        for x,z in PK:
            d=np.array([x-FC[0],z-FC[1]]); cr=np.array(FC)+d/np.linalg.norm(d)*.0375; p=np.array([x,z])*(1-k)+cr*k; y0=sy(x) if k==.05 else bz(*p); row.append((p[0],max(y0+l,sy(p[0])+.002) if k>.05 else y0+l,p[1]))
        R.append(row)
    R.append([(FC[0]+.0375*(x-FC[0])/math.hypot(x-FC[0],z-FC[1]),-2.0260+.28*.0375*(x-FC[0])/math.hypot(x-FC[0],z-FC[1]),FC[1]+.0375*(z-FC[1])/math.hypot(x-FC[0],z-FC[1])) for x,z in PK])
    bm=BM(); v=[[bm.verts.new((s*x,y,z)) for x,y,z in r] for r in R]
    for a,b in zip(v,v[1:]):
        for i in range(n): q=[a[i],a[(i+1)%n],b[(i+1)%n],b[i]]; bm.faces.new(q if s<0 else q[::-1])
    bm.normal_update(); sum(g.normal.y*g.calc_area() for g in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("GrilleMesh",bm,False,48)
    # fog lamp: bezel, bowl, lens
    ax=Vector((s*.28,-1,0)).normalized(); c=(s*FC[0],-2.0210,FC[1]); add_bm("Trim",lathe(c,ax,[(.0380,0),(.0380,.0085),(.0355,.0115),(.0325,.0100),(.0315,.0030)],22),False,35); add_bm("Chrome",lathe(c,ax,[(.0312,.0030),(.0300,.0080),(.0262,.0050)],22),False,30); add_bm("LampCover",lathe(c,ax,[(.0262,.0040),(.0220,.0105),(.0130,.0155),(0,.0170)],18),False,40)
    # upright blade at the outer end: rounded face that turns back into the slot beside it, and the plate that closes the slot (measured: cache/in_ref.blend.txt)
    BX=[(.7652,-1.9750),(.7652,-2.0190),(.7675,-2.0212),(.7750,-2.0135),(.7850,-2.0045),(.7920,-1.9970),(.7970,-1.9880),(.8005,-1.9770),(.8030,-1.9620),(.8040,-1.9360)]; sh_=lambda z:-.17*(z-.315)
    add_bm("Trim",loft([[(s*x,y+sh_(z)+.0025,z) for x,y in BX for z in [.3120+(ringtop(x)-.3125)*t]][::s] for t in (0,.25,.5,.75,1)]),False,34)
    ZS=[z for z in (.3000,.330,.360,.385,.400,.412,.422) if span(LR,z)>.812]; bm=BM(); w_=[[bm.verts.new((s*x,-1.9380-.25*(z-.30),z)) for x in (.8035,span(LR,z)-.0006)] for z in ZS]
    for p_,q_ in zip(w_,w_[1:]): bm.faces.new([p_[0],p_[1],q_[1],q_[0]][::s])
    add_bm("Trim",bm,False,30)
# headlamp insides, on the fitted lamp sheet
tag("d_headlamp")
_q=np.load(W+"/field_lampF.npz"); _LF,_LN=_q["F"],_q["F2"]; say("lamp sheet",_LF.shape,_LN.shape)
_lay=True
def lp0(x,z):      # layout coordinates (curved sheet) -> x and height on the car
    j=(z-SF.v[0])/SF.h; i=(x-SF.u[0])/SF.h; j0,i0=int(j),int(i); q=_LF[j0:j0+2,i0:i0+2]; a,b=j-j0,i-i0; r=float(np.array([(1-a)*(1-b),(1-a)*b,a*(1-b),a*b])@q.ravel()) if np.isfinite(q).all() else float(np.nanmedian(_LF[max(j0-3,0):j0+4,max(i0-3,0):i0+4])); return np.array(SF.pos(np.array(x),np.array(z),np.array(r)))
def lp(x,z,lift=0.): p=lp0(x,z) if _lay else (x,0,z); return np.array([p[0],headY(p[0],p[2]),p[2]])      # point on the folded lens (headfold.py)
def ln_(x,z): h=.004; a=lp(x+h,z)-lp(x-h,z); b=lp(x,z+h)-lp(x,z-h); n=np.cross(a,b); n=n if n[1]<0 else -n; return n/np.linalg.norm(n)
say('lamp layout',[tuple(np.round(lp0(x,z)[[0,2]],3)) for x,z in ((.56,.70),(.76,.735),(.818,.65),(.8155,.69),(.765,.683))],'fold',[round(headF(x),4) for x in (.52,.56,.6,.64,.68,.72,.76)])
def onl(x,z,l): return lp(x,z)+ln_(x,z)*l
def lstrip(part,C0,C1,n,l0,l1,ang=40):   # strip between two curves [(x,z)] lying from depth l0 (back) to l1 (front)
    def rs(C): C=np.array(C,float); t=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; q=np.linspace(0,t[-1],n); return np.stack([np.interp(q,t,C[:,k]) for k in (0,1)],1)
    A,B=rs(C0),rs(C1); R=[[onl(*a,l0),onl(*a,l1),onl(*b,l1),onl(*b,l0)] for a,b in zip(A,B)]; add_bm(part,loft(R),True,ang)
# daytime light: along the lower edge, stepping up at the outer end; amber line above it
lstrip("Headlights",[(.500,.632),(.535,.6135),(.560,.6085),(.640,.6110),(.720,.6165),(.8030,.6243)],[(.505,.6395),(.540,.6215),(.562,.6165),(.640,.6190),(.720,.6245),(.7945,.6315)],16,-.0108,-.0062)
lstrip("Headlights",[(.8030,.6243),(.818,.6500),(.8155,.6900)],[(.7945,.6315),(.8085,.6530),(.8065,.6900)],7,-.0108,-.0062)
for a,b in ((.560,.594),(.604,.638),(.648,.682),(.692,.726),(.736,.770)):   # short teeth above the line
    z=lambda x:.6225+(x-.56)*.075; lstrip("Headlights",[(a,z(a)),(b,z(b))],[(a+.006,z(a)+.0085),(b+.006,z(b)+.0085)],3,-.0108,-.0072)
_lay=False; _ax=np.linspace(.535,.690,9); lstrip("Amber",[(x,headF(x)-.0095) for x in _ax],[(x,headF(x)-.0050) for x in _ax],9,-.0108,-.0074); _lay=True
for x,z,r in ((.612,.6600,.0185),(.690,.6680,.0205),(.765,.6765,.0205)):   # three projector units
    n=Vector(ln_(x,z)); c=Vector(onl(x,z,-.0112)); add_bm("Chrome",lathe(c,n,[(r,0),(r,.0042),(r-.0022,.0052),(r-.0044,.0038)],20),True,35); add_bm("Screens",lathe(c,n,[(r-.0042,.0036),(r*.62,.0062),(r*.3,.0074),(0,.0078)],16),True,50)
for x,z,r in ((.612,.6600,.0185),(.690,.6680,.0205),(.765,.6765,.0205)):   # second ring outside each projector, and cooling ribs between them
    n=Vector(ln_(x,z)); c=Vector(onl(x,z,-.0112)); add_bm("GrilleMesh",lathe(c,n,[(r+.0052,-.001),(r+.0046,.0020),(r+.0032,.0020),(r+.0024,.0004)],24),True,40)
for xa,xb,za in ((.640,.660,.6630),(.7185,.7365,.6715)):
    for x in np.linspace(xa,xb,4): lstrip("GrilleMesh",[(x-.0008,za-.013),(x+.0008,za-.013)],[(x+.0012,za+.013),(x+.0028,za+.013)],2,-.0112,-.0078,25)
