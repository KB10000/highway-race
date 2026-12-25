# Elantis N cabin: own parts, placed from cabin measurements (driver sits on +x, nose is -y).
from mathutils import Matrix
XS=.360   # seat and wheel centre line
def beltz(y): return float(np.interp(y,[-.72,-.55,-.3,0,.3,.5,.8,1.0,1.1],[.8955,.915,.938,.9622,.9836,.9957,1.0108,1.0193,1.023]))
def inner(y,z=None):
    y=min(max(y,-.66),.98); return (outx(y,beltz(y)-.05 if z is None else z) or .80)
if "Lining" not in ms: ms["Lining"]=Mesh()
def rbox(c,s,r=.008,part="Interior",ang=32,rot=None):
    """Box with rounded edges along its long faces."""
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); 
    for v in bm.verts: v.co=Vector((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))
    if r: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=min(r,min(s)*.45),segments=1,affect="EDGES",profile=.5)
    if rot: bmesh.ops.transform(bm,matrix=Matrix.Rotation(rot,4,"X"),verts=bm.verts[:])
    bmesh.ops.translate(bm,vec=Vector(c),verts=bm.verts[:]); add_bm(part,bm,False,ang)
UF=(-1,-.97,-.88,-.74,-.62,-.565,-.51,-.26,0,.26,.51,.565,.62,.74,.88,.97,1); UB=(.94,.5,-.5,-.94)
def pillow(cx,hw,rows,bol):
    """Upholstered panel. rows: (y,z, ny,nz, width, front depth, back depth, bolster, pleat). Seams sit at the edge of the centre insert."""
    R=[]
    for y,z,ny,nz,wk,tf,tb,bk,pl in rows:
        r=[]
        for u in UF:
            a=abs(u); d=tf*max(0,1-a**7)**.5
            if .60<a<.99: d+=bol*bk*math.sin(pi*(a-.60)/.40)**.8*(1 if a<.80 else .9)
            if abs(a-.565)<.01: d-=.007
            if a<.52: d+=pl
            r.append((cx+hw*wk*u,y+ny*d,z+nz*d))
        for u in UB: d=-tb*(1-abs(u)**5)**.5; r.append((cx+hw*wk*u,y+ny*d,z+nz*d))
        R.append(r)
    add_bm("Interior",loft(R),False,62)
    for sd in (-1,1):   # light piping laid in the seam
        bm=BM(); row=[]
        for y,z,ny,nz,wk,tf,tb,bk,pl in rows[2:-1]:
            d=tf*(1-.565**7)**.5+.0012; x=cx+hw*wk*.565*sd; row.append([bm.verts.new((x+e,y+ny*(d+l),z+nz*(d+l))) for e,l in ((-.0034,-.002),(0,.0022),(.0034,-.002))])
        for p,q in zip(row,row[1:]):
            for k in (0,1):
                f=bm.faces.new((p[k],p[k+1],q[k+1],q[k])); f.normal_update()
                if f.normal.dot(Vector((0,rows[4][2],rows[4][3])))<0: f.normal_flip()
        add_bm("InteriorTrim",bm,False,60)
def lerp(t,xs,ys_): return float(np.interp(t,xs,ys_))
def soft(t,xs,ys_): return float(np.mean([np.interp(np.clip(t+q,0,1),xs,ys_) for q in (-.16,-.12,-.08,-.04,0,.04,.08,.12,.16)]))
SX,SY=zip(*spl([(0,.90),(.15,.975),(.45,1.),(.70,.945),(.86,.855),(.95,.74),(1.,.60)],60))
#================================================================ helpers for measured sections
def ip(t,T): xs,ys_=zip(*T); return float(np.interp(t,xs,ys_))
def table(t,T):
    """row of points at t, blended between the measured stations (same number of points everywhere)"""
    K=[k for k,_ in T]
    if t<=K[0]: return [tuple(p) for p in T[0][1]]
    if t>=K[-1]: return [tuple(p) for p in T[-1][1]]
    i=next(i for i in range(len(K)-1) if K[i]<=t<=K[i+1]); f=(t-K[i])/(K[i+1]-K[i]); return [tuple(a+(b-a)*f for a,b in zip(p,q)) for p,q in zip(T[i][1],T[i+1][1])]
def smooth_row(P,keep,n):
    """rounds a measured outline between its sharp corners"""
    out=[]; K=[0]+[k for k in keep if 0<k<len(P)-1]+[len(P)-1]
    for a,b,m in zip(K,K[1:],n): out+=(spl(P[a:b+1],m)[:-1] if b-a>1 else [tuple(np.array(P[a])+(np.array(P[b])-np.array(P[a]))*q/m) for q in range(m)])
    return out+[P[-1]]
def skin(part,R,out,ang=35,close=False):
    """open sheet through rows of points, facing the direction out(centre)"""
    bm=BM(); V=[[bm.verts.new(p) for p in r] for r in R]
    for a,b in zip(V,V[1:]):
        for i in range(len(a)-(0 if close else 1)):
            j=(i+1)%len(a); q=[]
            for v in (a[i],b[i],b[j],a[j]):
                if all((v.co-w.co).length>1e-5 for w in q): q.append(v)
            if len(q)<3: continue
            f=bm.faces.new(q); f.normal_update(); (f.normal.dot(out(f.calc_center_median()))<0) and f.normal_flip()
    add_bm(part,bm,False,ang)
def tube_(part,P,r,n=8,ang=60,cap=True):
    P=[Vector(p) for p in P]; R=[]; up=None
    for i,p in enumerate(P):
        d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); up=(up-d*up.dot(d)).normalized() if up else d.orthogonal().normalized(); w=d.cross(up); q=r[i] if isinstance(r,(list,tuple)) else r
        R.append([tuple(p+(up*math.cos(a)+w*math.sin(a))*q) for a in np.linspace(0,2*pi,n,False)])
    add_bm(part,loft(R,cap,cap),False,ang)
def button(part,c,n,r,h,m=16,ch=.0012): add_bm(part,lathe(tuple(c),tuple(n),[(r,-.004),(r,h-ch),(r-ch,h)],m,False,True),False,40)
tag('dash')
#================================================================ DASH, outlines measured every few centimetres
LIP=[(-.70,-.632),(-.60,-.628),(-.45,-.620),(-.30,-.612),(-.17,-.609),(-.08,-.611),(0,-.625),(.08,-.640),(.17,-.655),(.25,-.659),(.50,-.660),(.60,-.645),(.70,-.640)]
FRT=[(-.70,-.925),(-.60,-.950),(-.45,-1.000),(-.30,-1.030),(-.17,-1.048),(0,-1.058),(.17,-1.048),(.30,-1.030),(.45,-1.000),(.60,-.950),(.70,-.925)]
KNEE=[(-.70,-.592),(-.45,-.602),(-.17,-.580),(-.10,-.600),(0,-.607),(.12,-.620),(.17,-.608),(.30,-.618),(.50,-.614),(.70,-.594)]
def dash0(x):
    l,f,k=ip(x,LIP),ip(x,FRT),ip(x,KNEE); e=max(0,(abs(x)-.55)/.15)
    return [(f,.972-.010*e),(f+.055,.964-.014*e),(f+.10,.945-.012*e),(-.800,.938-.014*e),(-.718,.923-.010*e),(l-.052,.906-.008*e),(l-.018,.884-.004*e),(l-.002,.866),(l,.850),(l-.006,.838),(l-.016,.832),
            (l-.020,.796),(l-.026,.788),(l-.018,.781),((l+k)/2+.006,.770),(k,.755),(k-.001,.744),(k-.024,.708),(k-.068,.660),(k-.145,.589),(k-.20,.568),(k-.34,.568)]
en=lambda x,q:q if abs(x)>.695 else 0
DX=[.70,.692,.66,.60,.52,.45,.36,.25,.17,.08,0,-.08,-.17,-.25,-.36,-.45,-.52,-.60,-.66,-.692,-.70]
def dash(x):
    x=max(-.70,min(.70,x)); i=next((i for i in range(len(DX)-1) if DX[i]>=x>=DX[i+1]),0); t=(DX[i]-x)/(DX[i]-DX[i+1]); return [(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t) for a,b in zip(dash0(DX[i]),dash0(DX[i+1]))]
en=lambda x,q:q if abs(x)>.695 else 0
add_bm("Trim",loft([[(x,y-en(x,.008),z-en(x,.006)) for y,z in dash(x)[:13]] for x in DX]),False,38)
add_bm("Interior",loft([[(x,y-en(x,.008),z-en(x,.006)) for y,z in dash(x)[12:]] for x in DX]),False,38)
def fy(x,z): d=dash(x)[8:20]; return float(np.interp(-z,[-q[1] for q in d],[q[0] for q in d]))
# seam along the pad and the soft inlay line on the passenger side
def onpad(x,k,l=.0008): d=dash(x); a=np.array(d[int(k)]); b=np.array(d[int(k)+1]); y,z=a+(b-a)*(k-int(k)); return (x,y+.3*l,z+l)
for k in (4.6,4.72): skin("Interior",[[onpad(x,k),onpad(x,k+.035)] for x in np.linspace(-.66,-.16,12)],lambda c:Vector((0,.3,1)),60)
# air band: dark slot across the car with slats, turning vanes and sliders
xb=[.672,.60,.52,.45,.36,.25,.17,.08,0,-.08,-.17,-.30,-.45,-.60,-.672]
def band(z0,z1,l0,l1,part,X=xb): add_bm(part,loft([[(x,fy(x,z0)+l0,z0),(x,fy(x,z0)+l1,z0),(x,fy(x,z1)+l1,z1),(x,fy(x,z1)+l0,z1)] for x in X]),False,30)
band(.7985,.8305,-.004,.0008,"Shadow")
band(.7945,.7985,-.002,.0085,"InteriorTrim"); band(.8305,.8335,-.002,.0055,"Trim")
for z in (.8060,.8145,.8230): band(z,z+.0024,0,.0060,"Trim")
for x0,x1 in ((.590,.665),(.09,.17),(-.10,-.02),(-.665,-.590)):   # outlets with vanes behind the slats
    for x in np.linspace(x0,x1,7): rbox((x,fy(x,.814)+.0022,.8145),(.0022,.0030,.030),0,"Interior")
for x in (.628,.13,-.06,-.628): rbox((x,fy(x,.8145)+.0085,.8152),(.020,.0070,.0090),.002,"InteriorTrim")
rbox((.035,fy(.035,.8145)+.0055,.8145),(.036,.010,.030),.003,"Trim"); skin("Accents",[[(.035+a*.006,fy(.035,.8145)+.0110,.8145+b*.005) for a in (-1,1)] for b in (-1,1)],lambda c:Vector((0,1,0)),60)   # hazard switch
# ambient light strip under the band
band(.7905,.7925,-.001,.0040,"Ambient")
tag('display')
#---------------------------------------------------------------- one long glass display on the pad edge
def dy(x,z): return ip(x,LIP)+.004-(z-.846)*.155
DZ0,DZ1=.8475,.9795
def dout(k,l,part,ang=30,back=False):
    """outline of the display (trapezoid with rounded corners) k metres inside the edge, l in front of it"""
    P=[(-.138+k,DZ0+k),(.625-k,DZ0+k),(.652-k*1.05,DZ0+.022+k*.3),(.600-k*1.2,DZ1-k),(-.112+k,DZ1-k)]; return P
def rcorner(P,r,m=4):
    out=[]; n=len(P)
    for i in range(n):
        p=np.array(P[i]); a=np.array(P[i-1])-p; b=np.array(P[(i+1)%n])-p; q=min(r,np.linalg.norm(a)*.4,np.linalg.norm(b)*.4); a=a/np.linalg.norm(a)*q; b=b/np.linalg.norm(b)*q
        for t in np.linspace(0,1,m): out.append(tuple(p+a*(1-t)**2+b*t**2))
    return out
def plate3(part,O,f,ang=30,cap=True,cap0=True):
    """loft of outlines given as [(list of (u,v)), depth]; f(u,v,d) gives the point"""
    add_bm(part,loft([[f(u,v,d) for u,v in o] for o,d in O],cap0,cap),False,ang)
fd=lambda x,z,d:(x,dy(x,z)+d,z)
plate3("Trim",[(rcorner(dout(0,0,0),.012),-.020),(rcorner(dout(0,0,0),.012),-.002),(rcorner(dout(.0025,0,0),.010),0)],fd,28,False,False)
def fan_(part,P,f,d):   # flat face split in strips so that it follows the bend of the display
    xs=sorted({round(float(q),5) for q in list(np.linspace(min(p[0] for p in P),max(p[0] for p in P),17))+[p[0] for p in P]}); xs[0]+=1e-5; xs[-1]-=1e-5; R=[]
    for x in xs:
        z=[]; 
        for (a,b),(c_,e) in zip(P,P[1:]+P[:1]):
            if (a-x)*(c_-x)<=0 and abs(a-c_)>1e-9: z.append(b+(e-b)*(x-a)/(c_-a))
        if z: R.append([f(x,min(z),d),f(x,max(z),d)])
    skin(part,R,lambda c:Vector((0,1,.15)),60)
fan_("Trim",rcorner(dout(.0025,0,0),.010),fd,0); fan_("Screens",rcorner(dout(.0070,0,0),.008),fd,.0014)
# pictures on the display: dials, bars, map, tiles
def dq(part,Q,d=.0023): skin(part,[[fd(Q[0][0],Q[0][1],d),fd(Q[1][0],Q[1][1],d)],[fd(Q[3][0],Q[3][1],d),fd(Q[2][0],Q[2][1],d)]],lambda c:Vector((0,1,.15)),60)
def dline(part,a,b,w,d=.0023):
    e=np.array([b[0]-a[0],b[1]-a[1]]); e=e/np.linalg.norm(e)*w/2; n=(-e[1],e[0]); dq(part,[(a[0]-n[0],a[1]-n[1]),(b[0]-n[0],b[1]-n[1]),(b[0]+n[0],b[1]+n[1]),(a[0]+n[0],a[1]+n[1])],d)
def dial(cx_,cz__,r,n,frac,part="InteriorTrim"):
    A_=lambda t:math.radians(225-270*t)
    for i in range(n+1):
        a=A_(i/n); big=i%2==0; dline("Accents" if i/n>.80 else part,(cx_-r*(.80 if big else .87)*math.cos(a),cz__+r*(.80 if big else .87)*math.sin(a)),(cx_-r*math.cos(a),cz__+r*math.sin(a)),.0022 if big else .0012)
    Q=[A_(t) for t in np.linspace(0,frac,max(3,int(12*frac)))]
    for a,b in zip(Q,Q[1:]): dq("Ambient",[(cx_-r*1.06*math.cos(a),cz__+r*1.06*math.sin(a)),(cx_-r*1.06*math.cos(b),cz__+r*1.06*math.sin(b)),(cx_-r*1.11*math.cos(b),cz__+r*1.11*math.sin(b)),(cx_-r*1.11*math.cos(a),cz__+r*1.11*math.sin(a))])
    a=A_(frac); dline("Accents",(cx_,cz__),(cx_-r*.74*math.cos(a),cz__+r*.74*math.sin(a)),.0026,.0027)
dial(.475,.908,.043,12,.30); dial(.300,.908,.043,12,.42)
for k,w in enumerate((.040,.052,.046,.034)): dq("InteriorTrim",[(.3875+w/2,.880+k*.0150),(.3875-w/2,.880+k*.0150),(.3875-w/2,.8855+k*.0150),(.3875+w/2,.8855+k*.0150)])
dline("Trim",(.208,.856),(.208,.971),.0030)
for a,b in (((.170,.880),(.120,.905)),((.120,.905),(.085,.940)),((.120,.905),(.030,.893)),((.060,.898),(.045,.955)),((.085,.940),(.095,.966))): dline("InteriorTrim",a,b,.0024)
dline("Ambient",(.120,.905),(.030,.893),.0040,.0027); dline("Accents",(.124,.901),(.116,.909),.0070,.0031)
for k in range(4): dq("InteriorTrim",[(-.030,.873+k*.0235),(-.095,.873+k*.0235),(-.095,.888+k*.0235),(-.030,.888+k*.0235)],.0021); dq("Screens",[(-.0315,.8745+k*.0235),(-.0935,.8745+k*.0235),(-.0935,.8865+k*.0235),(-.0315,.8865+k*.0235)],.0026); dline("InteriorTrim",(-.040,.8805+k*.0235),(-.062-.008*(k%2),.8805+k*.0235),.0024,.0031)
tag('dash')
# hood over the driver's part
R=[]
for t in (-1,-.94,-.82,-.62,-.36,0,.36,.62,.82,.94,1):
    x=.375+.215*t; u=(1-abs(t)**3.4); yl=ip(x,LIP); zt=.930+.100*u; R.append([(x,-.900,.930),(x,-.800,.934+.026*u),(x,-.720,.930+.062*u),(x,yl+.002,zt-.004),(x,yl+.030*u+.004,zt),(x,yl+.048*u+.004,zt-.006*u),(x,yl+.034*u+.003,zt-.022*u),(x,yl-.030,.9845*u+.915*(1-u)),(x,yl-.030,.905),(x,-.800,.905)])
add_bm("Trim",loft(R),False,48)
#---------------------------------------------------------------- climate panel, start button, trays
def cf(x,t):   # face of the panel, t from the top edge (0) to the bottom edge (1)
    return (x,-.594-.10*x+t*.060,.771-.083*t)
def cface(P,l): return [tuple(Vector(cf(x,t))+Vector((0,.80,.60))*l) for x,t in P]
CO=lambda e:rcorner([(-.118+e,0+e*8),(.146-e,0+e*8),(.112-e*.7,1-e*8),(-.098+e*.7,1-e*8)],.018,4)
B=[(x*.94+.0005,-.665,z) for x,_,z in [cf(*p) for p in CO(0)]]
add_bm("Interior",loft([[ (x,-.640,z+.004) for x,y,z in cface(CO(0),0)],cface(CO(0),-.004),cface(CO(.0025),0)],True,True),False,35)
Pn=Vector((0,.80,.60)).normalized()
for x,t in ((.092,.36),(-.078,.36)):
    c=Vector(cf(x,t)); add_bm("Screens",lathe(tuple(c),tuple(Pn),[(.0185,-.002),(.0185,.0012)],20,False,True),False,40); add_bm("InteriorTrim",lathe(tuple(c),tuple(Pn),[(.0150,.0),(.0150,.0125),(.0135,.0145),(.0105,.0148),(.0098,.0135)],20,False,True),False,40); skin("Ambient",[cface([(x-.0010,t-.13),(x+.0010,t-.13)],.0154),cface([(x-.0010,t-.05),(x+.0010,t-.05)],.0154)],lambda c:Pn,60)
def ctile(part,x0,x1,t0,t1,l=.0012,g=.0008): plate3(part,[(rcorner([(x0+g,t0),(x1-g,t0),(x1-g,t1),(x0+g,t1)],.004,2),-.001),(rcorner([(x0+g,t0),(x1-g,t0),(x1-g,t1),(x0+g,t1)],.004,2),l)],lambda x,t,d:cface([(x,t)],d)[0],25)
ctile("Screens",-.050,.064,.20,.54,.0008)
for k,x in enumerate((.050,.020,-.010,-.036)): skin("InteriorTrim",[cface([(x-.008,.33+.05*(k%2)),(x+.004,.33+.05*(k%2))],.0016),cface([(x-.008,.41),(x+.004,.41)],.0016)],lambda c:Pn,60)
xs=np.linspace(-.094,.112,7)
for a,b in zip(xs,xs[1:]): ctile("Trim",a,b,.70,.93,.0022)
for i,(a,b) in enumerate(zip(xs,xs[1:])): skin("Ambient" if i in(0,5) else "InteriorTrim",[cface([((a+b)/2-.006,.79),((a+b)/2+.006,.79)],.0028),cface([((a+b)/2-.006,.82),((a+b)/2+.006,.82)],.0028)],lambda c:Pn,60)
c=Vector((-.012,fy(-.012,.771)+.004,.7735)); n=Vector((0,.8,.6)).normalized()   # start button
add_bm("InteriorTrim",lathe(tuple(c),tuple(n),[(.0150,-.008),(.0150,.0030),(.0130,.0045)],20,False,False),False,35); add_bm("Accents",lathe(tuple(c),tuple(n),[(.0130,.0045),(.0118,.0030),(.0112,.0050),(.0,.0055)],20,False,False),False,35)
tag('console')
#================================================================ CONSOLE
def cz_(y): return ip(y,[(-.66,.548),(-.52,.549),(-.47,.575),(-.05,.578),(.05,.575)])
WR=[(-.660,.790),(-.600,.7755),(-.560,.7665),(-.520,.7545),(-.470,.7385),(-.420,.7235),(-.370,.7065),(-.320,.6915),(-.270,.6765),(-.200,.6570),(-.120,.6385),(-.050,.622)]
WX=[(-.66,.146),(-.56,.137),(-.47,.133),(-.37,.127),(-.27,.118),(-.20,.108),(-.12,.098),(-.05,.092),(.34,.080),(.42,.080)]
R=[]   # passenger side wall that runs up into the dash
for y,z in WR: x=ip(y,WX); f=cz_(y); R.append([(-x,y,.250),(-x,y,z-.016),(-x+.0018,y,z-.004),(-x+.0070,y,z),(-x+.0140,y,z-.001),(-x+.0190,y,z-.008),(-x+.0225+.02*(z-f),y,(z+f)/2),(-x+.036,y,f+.014),(-x+.044,y,f-.004),(-x+.044,y,.250)])
add_bm("Interior",loft(R),False,38)
skin("Ambient",[[(-ip(y,WX)+.0206,y,z-.0135),(-ip(y,WX)+.0212,y,z-.0170)] for y,z in WR[1:-1]],lambda c:Vector((1,0,0)),60)   # light line inside the wall
DXR=[(-.66,.112),(-.52,.106),(-.30,.0985),(-.12,.092),(-.05,.091),(.05,.084)]
R=[]   # floor of the console with a raised rim on the driver's side
CY=[-.660,-.600,-.530,-.495,-.470,-.440,-.300,-.2901]
def crow(y): x=ip(y,DXR); f=cz_(y); w=-ip(y,WX)+.040; return [(w,y,.250),(w,y,f),(x-.034,y,f),(x-.026,y,f+.0005),(x-.021,y,max(f,.572)+.004),(x-.006,y,max(f,.572)+.005),(x,y,max(f,.572)),(x+.002,y,.250)]
add_bm("Interior",loft([crow(y) for y in CY]),False,30)
add_bm("Interior",loft([[(x,y,z if z>.3 else .25) for x,y,z in crow(y)] for y in (-.052,-.020)]),False,30)
for a_,b_ in ((-ip(-.2,WX)+.036,-.0655),(.029,None)):   # both sides of the cup holders
    R=[]
    for y in (-.2900,-.20,-.12,-.052): x=ip(y,DXR); x0=a_ if b_ else a_; x1=b_ if b_ else x; f=cz_(y); R.append([(x0,y,.250),(x0,y,f),(x1-(0 if b_ else .006),y,f+(0 if b_ else .005)),(x1,y,f),(x1,y,.250)] if b_ else [(x0,y,.250),(x0,y,f),(x0+.004,y,f),(x-.026,y,f+.0005),(x-.021,y,f+.009),(x-.006,y,f+.010),(x,y,f+.004),(x+.002,y,.250)])
    add_bm("Interior",loft(R),False,30)
R=[]; cup=[]   # two joined cup wells
for i in range(17): a=pi*i/16; cup.append((-.016+.0395*math.cos(a),-.118+.0395*math.sin(a)))
cup+=[(-.053,-.140),(-.0475,-.158),(-.0475,-.178),(-.056,-.205)]
for i in range(17): a=pi+pi*i/16; cup.append((-.030+.0315*math.cos(a),-.232+.0300*math.sin(a)))
cup+=[(-.001,-.205),(-.002,-.178),(.006,-.158),(.0175,-.140)]
rim_=[(max(-.0655,min(.029,-.018+(x+.018)*3.2)),max(-.2900,min(-.052,-.172+(y+.172)*3.0))) for x,y in cup]
skin("Interior",[[(x,y,.5775) for x,y in rim_],[(x,y,.5775) for x,y in cup]],lambda c:Vector((0,0,1)),40,True)
skin("InteriorTrim",[[(x+(x+.02)*.05,y+(y+.17)*.03,.5779) for x,y in cup],[(x,y,.5800) for x,y in cup],[(x-(x+.02)*.05,y-(y+.17)*.03,.5779) for x,y in cup]],lambda c:Vector((0,0,1)),60,True)
CC_=Vector((-.02,-.172,.53)); skin("Trim",[[(x,y,.5775) for x,y in cup],[(x*.97-.0006,y*.98-.0034,.480) for x,y in cup]],lambda c:CC_-c,50,True)
bm=BM(); f=bm.faces.new([bm.verts.new((x*.97-.0006,y*.98-.0034,.480)) for x,y in cup]); f.normal_update(); f.normal.z<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Trim",bm,False,40)
# charging tray, usb ports
plate3("Trim",[(rcorner([(-.074,-.640),(.076,-.640),(.076,-.535),(-.074,-.535)],.008,3),0),(rcorner([(-.072,-.638),(.074,-.638),(.074,-.537),(-.072,-.537)],.008,3),.0022)],lambda x,y,d:(x,y,.5490+d),30)
for k in range(4): rbox((.001,-.610+k*.020,.5520),(.090,.0040,.0015),0,"Interior")
for x in (-.040,.030): rbox((x,-.6385,.602),(.020,.010,.012),.002,"InteriorTrim"); rbox((x,-.6330,.602),(.013,.002,.005),0,"Shadow")
rbox((0,-.6500,.602),(.150,.012,.090),.003,"Trim")
tag('shifter')
# shifter: surround, leather gaiter with folds, stalk, ball knob with a red cap
gy=-.378; gz=cz_(gy)
plate3("Trim",[(rcorner([(-.058,gy-.066),(.062,gy-.066),(.062,gy+.066),(-.058,gy+.066)],.016,4),0),(rcorner([(-.055,gy-.063),(.059,gy-.063),(.059,gy+.063),(-.055,gy+.063)],.015,4),.0035)],lambda x,y,d:(x,y,gz+d),35)
R=[]
for t,(h,w,l_) in enumerate(((.003,.047,.052),(.012,.044,.047),(.019,.039,.040),(.024,.035,.036),(.034,.028,.028),(.040,.0255,.025),(.052,.017,.017),(.064,.0125,.0125),(.074,.0100,.0100))):
    R.append([(.004+w*math.copysign(abs(math.cos(a))**(.55+.05*t),math.cos(a))*(1+.05*(t%2)*math.cos(4*a)),gy+.004+.05*h+l_*math.copysign(abs(math.sin(a))**(.55+.05*t),math.sin(a)),gz+h) for a in np.linspace(0,2*pi,20,False)])
add_bm("Interior",loft(R,False,False),False,45)
sd=Vector((0,.08,1)).normalized(); sb=Vector((.004,gy+.008,gz+.070))
add_bm("InteriorTrim",lathe(tuple(sb),tuple(sd),[(.0125,0),(.0125,.006),(.0085,.009),(.0085,.020),(.0125,.022),(.0130,.026)],16,False,False),False,35)
add_bm("Trim",lathe(tuple(sb),tuple(sd),[(.0130,.026),(.0185,.030),(.0235,.038),(.0255,.048),(.0245,.058),(.0205,.066),(.0135,.0705)],20,False,False),False,60)
add_bm("Accents",lathe(tuple(sb),tuple(sd),[(.0135,.0705),(.0120,.0718),(0,.0725)],20,False,False),False,30)
tag('handbrake')
# handbrake in its slot
plate3("Shadow",[(rcorner([(.044,-.292),(.080,-.292),(.080,-.066),(.044,-.066)],.010,3),0),(rcorner([(.045,-.291),(.079,-.291),(.079,-.067),(.045,-.067)],.010,3),.0008)],lambda x,y,d:(x,y,.5780+.0040+d),35)
HB=[(.0625,-.078,.592),(.0625,-.110,.600),(.0635,-.160,.617),(.0645,-.215,.634),(.0645,-.262,.646),(.0645,-.288,.651),(.0645,-.296,.652)]; tube_("Trim",HB,[.0095,.0110,.0125,.0135,.0135,.0125,.0085],12)
tube_("InteriorTrim",[(.0645,-.294,.6518),(.0645,-.300,.6530),(.0645,-.306,.6540)],[.0070,.0070,.0050],10)
tag('console')
# window and seat heat switches by the lever
for k in range(3): rbox((.0385 if k<0 else -.044+.0,-.452+.0*k,gz+.004),(.001,.001,.001),0,"Trim") if False else None
for x in (-.030,.034): rbox((x,-.466,.5785),(.030,.012,.006),.002,"InteriorTrim"); skin("Ambient",[[(x-.006,-.468,.5818),(x+.006,-.468,.5818)],[(x-.006,-.4655,.5818),(x+.006,-.4655,.5818)]],lambda c:Vector((0,0,1)),60)
# armrest: rounded padded lid with a stitched edge, rear air outlet
R=[]
for y,z,w in ((-.0535,.642,.072),(-.050,.654,.0795),(-.040,.6605,.0835),(-.015,.6655,.0855),(.05,.6700,.0850),(.12,.6715,.0825),(.19,.6700,.0790),(.232,.6640,.0750),(.245,.6560,.0715),(.2485,.644,.0670)):
    R.append([(-w,y,.636),(-w-.0010,y,z-.016),(-w+.0040,y,z-.0065),(-w+.0150,y,z-.0015),(-w*.45,y,z+.0008),(0,y,z+.0014),(w*.45,y,z+.0008),(w-.0150,y,z-.0015),(w-.0040,y,z-.0065),(w+.0010,y,z-.016),(w,y,.636)])
add_bm("Seats",loft(R),False,48)
R=[]
for y,w,z in ((-.0520,.0835,.630),(.05,.080,.630),(.20,.074,.630),(.262,.072,.628),(.330,.090,.350),(.336,.092,.250)): R.append([(-w,y,.250),(-w,y,z-.004),(-w+.004,y,z),(w-.004,y,z),(w,y,z-.004),(w,y,.250)])
add_bm("Interior",loft(R),False,35)
for s in (1,-1): skin("InteriorTrim",[[(s*(ip(y,[(-.04,.0852),(.05,.0860),(.19,.0800),(.24,.0730)])+.0006),y,.6440),(s*(ip(y,[(-.04,.0852),(.05,.0860),(.19,.0800),(.24,.0730)])+.0006),y,.6460)] for y in (-.040,.01,.06,.12,.19,.236)],lambda c:Vector((s,0,0)),60)
for x in (-.036,.036): rbox((x,.2885,.540),(.060,.030,.044),.004,"Trim",32,-.23)
for x in (-.036,.036):
    for k in range(4): rbox((x,.3055+.0021*(1.5-k)*1.1,.5275+k*.0095),(.050,.004,.0022),0,"InteriorTrim",32,-.23)
rbox((0,.3180,.440),(.060,.012,.030),.003,"Trim",32,-.23)
for x in (-.014,.014): rbox((x,.3245,.4415),(.012,.003,.005),0,"InteriorTrim",32,-.23)
tag('wheel')
#================================================================ STEERING WHEEL, flat towards the bottom, thumb grips, V spoke, two N buttons, red nitro button
wx=XS; C=Vector((wx,-.432,.893)); N_=Vector((0,1,.47)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
WN=44; R=[];cols=[]
for i in range(WN):
    a=2*pi*i/WN; ca,sa=math.cos(a),math.sin(a); rr=.1690; bot=max(0,-sa); rr*=1-.030*max(0,(bot-.80)/.20)
    th=math.exp(-((math.degrees(math.asin(max(-1,min(1,sa))))-24)/9)**2); lo=math.exp(-((math.degrees(math.asin(max(-1,min(1,sa))))+14)/9)**2)
    gi=.0150+.0065*th+.0030*lo; go=.0155; gn=.0145+.0025*th; e=ux*ca+uy*sa; ro=[]
    for b in np.linspace(0,2*pi,12,False): q=math.cos(b); ro.append(tuple(C+e*(rr+(go if q>0 else gi)*q)+N_*gn*math.sin(b)))
    R.append(ro)
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
for a0 in (62,118,-62,-118):   # seams where the leather changes
    a=math.radians(a0); d=.006; Q=[]
    for q in (a-d,a+d):
        e=ux*math.cos(q)+uy*math.sin(q); rr=.1690*(1-.030*max(0,(max(0,-math.sin(q))-.80)/.20)); Q.append([tuple(C+e*(rr+.0163*math.cos(b))+N_*.0153*math.sin(b)) for b in np.linspace(0,2*pi,12,False)])
    skin("InteriorTrim",Q,lambda c,m=C+(ux*math.cos(a)+uy*math.sin(a))*.169:c-m,70,True)
a=math.radians(90); skin("Accents",[[tuple(C+(ux*math.cos(q)+uy*math.sin(q))*(.1690+.0163*math.cos(b))+N_*.0153*math.sin(b)) for b in np.linspace(0,2*pi,12,False)] for q in (a-.022,a+.022)],lambda c:c-(C+uy*.169),70,True)   # red centre mark
hub=[(-.062,.050),(-.030,.056),(0,.0575),(.030,.056),(.062,.050),(.073,.030),(.072,.0),(.062,-.034),(.036,-.062),(0,-.068),(-.036,-.062),(-.062,-.034),(-.072,.0),(-.073,.030)]; hp=spl(hub+[hub[0]],36)[:-1]
add_bm("Interior",loft([[P_(x*k,y*k,n) for x,y in hp] for k,n in ((.86,-.045),(.98,-.030),(1,-.006),(.985,.006),(.93,.0125),(.80,.0165),(.55,.0190),(.22,.0200))]),False,55)
el=lambda a_,b_,n,m=28:[P_(a_*math.cos(q),.006+b_*math.sin(q),n) for q in np.linspace(0,2*pi,m,False)]
add_bm("Chrome",loft([el(.0325,.0180,.0170),el(.0325,.0180,.0222),el(.0305,.0162,.0232),el(.0290,.0148,.0222)],False,False),False,35); add_bm("Screens",loft([el(.0292,.0150,.0190),el(.0292,.0150,.0218)],False,True),False,30)
for y0,x0,x1 in ((.0125,-.010,.018),(.0050,-.015,.015),(-.0025,-.018,.010)): add_bm("Chrome",loft([[P_(a_+q*.0016,y0+q*.0016,n) for a_ in (x0+.0015,x1+.0015) ] + [P_(x1-.0015,y0-.0016+0*q,n),P_(x0-.0015,y0-.0016+0*q,n)] for q,n in ((1,.0217),(1,.0228))]),False,25)
for s in (1,-1):
    pod=[(.066,.038),(.090,.034),(.116,.020),(.1300,.0060),(.1310,-.004),(.120,-.014),(.098,-.025),(.074,-.031),(.066,-.020)]; pd_=spl(pod+[pod[0]],26)[:-1]; cc_=(.095,.003); sh=lambda k,n:[P_(s*(cc_[0]+(x-cc_[0])*k),cc_[1]+(y-cc_[1])*k,n) for x,y in pd_]
    add_bm("Trim",loft([sh(1,-.024),sh(1,-.004),sh(.95,.0),sh(.90,.0008)]),False,40)
    # arm behind the pod to the rim
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.022),(h1,-.022),(h1,-.006),(h0,-.006))] for x,h0,h1 in ((.100,-.020,.030),(.125,-.022,.028),(.1420,-.028,.036),(.1580,-.046,.056))]),False,35)
    def key_(part,Q,h=.0024): Q=rcorner(Q,.003,3); add_bm(part,loft([[P_(s*x,y,.0002) for x,y in Q],[P_(s*x,y,h) for x,y in Q]]),False,30)
    key_("Interior",[(.0745,.0165),(.0925,.0165),(.0925,.0290),(.0745,.0305)]); key_("Interior",[(.0940,.0165),(.1120,.0140),(.1060,.0225),(.0940,.0285)])
    key_("Interior",[(.0745,-.0120),(.0925,-.0100),(.0925,-.0200),(.0745,-.0240)]); key_("Interior",[(.0940,-.0098),(.1140,-.0065),(.1080,-.0120),(.0940,-.0190)])
    key_("Screens",[(.0770,-.0065),(.1110,-.0030),(.1110,.0110),(.0770,.0125)],.0012)
    add_bm("InteriorTrim",loft([[P_(s*x,.0035+.0042*math.cos(b),.0010+.0042*max(0,math.sin(b))) for b in np.linspace(0,pi,7)] for x in (.0800,.0935)]),False,40); add_bm("InteriorTrim",loft([[P_(s*x,.0035+.0042*math.cos(b),.0010+.0042*max(0,math.sin(b))) for b in np.linspace(0,pi,7)] for x in (.0945,.1080)]),False,40)
    for (x,y) in ((.083,.0235),(.100,.0205),(.083,-.0165),(.101,-.0125)): Q=[(x-.003,y-.0008),(x+.003,y-.0008),(x+.003,y+.0008),(x-.003,y+.0008)]; skin("InteriorTrim",[[P_(s*a_,b_,.0028) for a_,b_ in Q[:2]],[P_(s*a_,b_,.0028) for a_,b_ in (Q[3],Q[2])]],lambda c:N_,60)
    # N button tab under each pod
    Q=rcorner([(.0600,-.036),(.1130,-.030),(.1090,-.044),(.0940,-.062),(.0760,-.062)],.005,3); add_bm("InteriorTrim",loft([[P_(s*x,y,-.012) for x,y in Q],[P_(s*x,y,-.0045) for x,y in Q],[P_(s*(.088+(x-.088)*.94),-.046+(y+.046)*.94,-.0030) for x,y in Q]]),False,30)
    tq=lambda a,b,w:[(a[0]-w,a[1]),(a[0]+w,a[1]),(b[0]+w,b[1]),(b[0]-w,b[1])]
    for a_,b_ in (((.082,-.054),(.082,-.040)),((.082,-.040),(.092,-.054)),((.092,-.054),(.092,-.040))): q=tq(a_,b_,.0011); skin("Accents",[[P_(s*(x if s<0 else .174-x),y,-.0024) for x,y in q[:2]],[P_(s*(x if s<0 else .174-x),y,-.0024) for x,y in (q[3],q[2])]],lambda c:N_,60)
    # V spoke
    add_bm("Interior",loft([[P_(s*x,y,n) for x,n in ((a_,-.026),(b_,-.026),(b_,-.0065),(b_-.003,-.0035),(a_+.003,-.0035),(a_,-.0065))] for y,a_,b_ in ((-.050,.0220,.0520),(-.085,.0215,.0410),(-.120,.0170,.0310),(-.150,.0130,.0265))]),False,35)
add_bm("InteriorTrim",loft([[P_(x,y,n) for x,n in ((-w,-.022),(w,-.022),(w,-.0050),(-w,-.0050))] for y,w in ((-.128,.0165),(-.150,.0135),(-.1535,.0130))]),False,35)
nb=(-.0880,-.0790); add_bm("InteriorTrim",loft([[P_(x,y,n) for y,n in ((a0,-.022),(a1,-.022),(a1,-.012),(a0,-.012))] for x,a0,a1 in ((-.040,-.078,-.060),(-.080,-.088,-.070))]),False,35)
add_bm("InteriorTrim",lathe(P_(nb[0],nb[1],-.020),tuple(N_),[(.0165,0),(.0165,.0150),(.0150,.0175),(.0128,.0175)],22,False,False),False,35); add_bm("Accents",lathe(P_(nb[0],nb[1],-.020),tuple(N_),[(.0128,.0150),(.0124,.0190),(.0105,.0205),(0,.0208)],22,False,False),False,35)   # nitro button
tag('column')
# column, shroud, stalks, paddles
add_bm("Interior",loft([[tuple(C-N_*d+ux*w*math.copysign(abs(math.cos(a))**.7,math.cos(a))+uy*(h*math.copysign(abs(math.sin(a))**.7,math.sin(a))-.012)) for a in np.linspace(0,2*pi,18,False)] for d,w,h in ((.034,.046,.040),(.040,.058,.050),(.085,.064,.056),(.150,.070,.060),(.215,.070,.055))]),False,45)
for s in (1,-1):
    o=C-N_*.082+uy*.006; tube_("Trim",[tuple(o+ux*s*x-N_*(.0+.10*max(0,x-.08))+uy*z) for x,z in ((.055,0),(.080,.002),(.120,.008),(.150,.013),(.176,.017),(.180,.0175))],[.0070,.0065,.0060,.0085,.0090,.0060],10); 
    skin("InteriorTrim",[[tuple(o+ux*s*x+uy*(.011+ .0004*x)+N_*n) for n in (-.0055,-.0005)] for x in (.146,.166)],lambda c:uy,60)
tag('seats')
#================================================================ BUCKET SEATS (measured outline of front and back, open belt slot under the headrest)
SEAT=[ # z, front half: (dx,y) centre..edge , back half
 (.455,[(0,.128),(.142,.122),(.156,.118),(.182,.070),(.206,.030),(.236,.036),(.2485,.060)],[(0,.200),(.100,.202),(.160,.196),(.205,.178),(.236,.140),(.2475,.098)]),
 (.500,[(0,.138),(.142,.132),(.156,.112),(.184,.074),(.205,.038),(.238,.044),(.2495,.068)],[(0,.222),(.100,.226),(.160,.222),(.205,.206),(.238,.164),(.2490,.110)]),
 (.560,[(0,.155),(.142,.149),(.156,.114),(.186,.078),(.203,.046),(.240,.053),(.2500,.076)],[(0,.236),(.110,.240),(.162,.238),(.208,.220),(.241,.180),(.2505,.124)]),
 (.620,[(0,.174),(.141,.167),(.160,.120),(.184,.084),(.205,.045),(.241,.053),(.2505,.078)],[(0,.250),(.112,.252),(.164,.248),(.210,.228),(.243,.190),(.2515,.132)]),
 (.700,[(0,.200),(.128,.190),(.143,.192),(.182,.126),(.204,.080),(.241,.090),(.2510,.114)],[(0,.270),(.114,.268),(.166,.262),(.210,.240),(.243,.206),(.2520,.156)]),
 (.780,[(0,.227),(.134,.214),(.146,.217),(.178,.166),(.203,.131),(.240,.140),(.2505,.164)],[(0,.289),(.114,.285),(.166,.274),(.210,.250),(.242,.224),(.2515,.190)]),
 (.860,[(0,.256),(.152,.232),(.164,.235),(.182,.204),(.203,.180),(.238,.196),(.2490,.216)],[(0,.317),(.090,.312),(.155,.297),(.205,.275),(.240,.250),(.2500,.232)]),
 (.905,[(0,.271),(.170,.240),(.177,.238),(.190,.212),(.211,.190),(.238,.203),(.2510,.222)],[(0,.337),(.080,.331),(.150,.308),(.205,.286),(.243,.262),(.2520,.241)]),
 (.932,[(0,.279),(.1160,.262),(.150,.249),(.190,.216),(.220,.197),(.240,.205),(.2520,.225)],[(0,.348),(.1160,.331),(.150,.315),(.205,.292),(.243,.266),(.2530,.245)]),
 (.974,[(0,.283),(.1100,.282),(.150,.268),(.185,.232),(.212,.212),(.234,.219),(.2450,.236)],[(0,.361),(.1100,.346),(.148,.330),(.196,.304),(.235,.274),(.2460,.254)]),
 (1.000,[(0,.281),(.097,.286),(.140,.268),(.170,.248),(.190,.238),(.206,.240),(.2180,.254)],[(0,.366),(.090,.360),(.140,.344),(.178,.320),(.208,.290),(.2190,.272)]),
 (1.040,[(0,.273),(.080,.275),(.118,.274),(.135,.273),(.150,.274),(.160,.279),(.1680,.290)],[(0,.369),(.080,.366),(.120,.354),(.145,.336),(.162,.314),(.1688,.302)]),
 (1.080,[(0,.274),(.050,.275),(.072,.279),(.100,.286),(.115,.290),(.126,.296),(.1330,.306)],[(0,.369),(.064,.366),(.095,.356),(.117,.342),(.128,.326),(.1337,.316)]),
 (1.120,[(0,.279),(.050,.280),(.069,.284),(.088,.291),(.098,.296),(.108,.304),(.1140,.316)],[(0,.368),(.058,.365),(.082,.356),(.100,.345),(.110,.334),(.1147,.325)]),
 (1.160,[(0,.288),(.044,.288),(.060,.290),(.077,.297),(.086,.303),(.093,.313),(.0965,.326)],[(0,.364),(.050,.362),(.070,.354),(.084,.346),(.093,.339),(.0970,.333)]),
 (1.200,[(0,.294),(.038,.294),(.053,.297),(.066,.304),(.073,.311),(.078,.319),(.0805,.329)],[(0,.359),(.042,.358),(.058,.352),(.070,.346),(.077,.341),(.0808,.335)]),
 (1.232,[(0,.307),(.034,.307),(.046,.311),(.056,.317),(.062,.323),(.066,.329),(.0680,.335)],[(0,.355),(.036,.354),(.048,.350),(.058,.346),(.065,.342),(.0683,.339)]),
 (1.248,[(0,.320),(.028,.320),(.037,.323),(.044,.327),(.048,.330),(.051,.334),(.0525,.338)],[(0,.350),(.028,.349),(.037,.347),(.045,.345),(.050,.342),(.0528,.340)])]
_ST=[(q[0],q[1]+q[2]) for q in SEAT]
def srow(z):   # softened along the height, so no kinks between the measured stations
    lo,hi=SEAT[0][0],SEAT[-1][0]; g=min(.016,(z-lo)*.5,(hi-z)*.5); K=[(-1.5,.06),(-1,.12),(-.5,.2),(0,.24),(.5,.2),(1,.12),(1.5,.06)]; T=[(table(z+g*k,_ST),w) for k,w in K]
    return [(sum(t[i][0]*w for t,w in T),sum(t[i][1]*w for t,w in T)) for i in range(13)]
def sface(cx,dx,z,l=0.):   # point on the front of the backrest
    P=srow(z)[:7]; y=float(np.interp(abs(dx),[p[0] for p in P],[p[1] for p in P])); return (cx+dx,y-l*.95,z+l*.3)
def bucket(cx):
    Z=[.455,.478,.500,.530,.560,.590,.620,.660,.700,.740,.780,.820,.860,.905,.932,.974,1.0,1.02,1.04,1.06,1.08,1.10,1.12,1.14,1.16,1.18,1.20,1.216,1.232,1.248]; bm=BM(); G=[]
    for z in Z:
        P=srow(z); f,b=P[:7],P[7:]; ring=[(-x,y) for x,y in f[:0:-1]]+f+b[::-1]+[(-x,y) for x,y in b[1:]]   # front -6..6, back 5..-5
        G.append([bm.verts.new((cx+x,y,z)) for x,y in ring])
    n=len(G[0]); iz=Z.index(.932)
    nf=13   # front points; the slot spans front columns 5..7 (|dx|<=.116) and the matching back ones
    slotf=(5,6); bx=[17,18]
    for r,(a,b) in enumerate(zip(G,G[1:])):
        for i in range(n):
            j=(i+1)%n
            if r==iz and (i in slotf or i in bx): continue
            bm.faces.new((a[i],a[j],b[j],b[i]))
    fr=[(G[iz][5],G[iz][6],G[iz][7]),(G[iz+1][5],G[iz+1][6],G[iz+1][7])]; bi=[bx[0],bx[0]+1,bx[0]+2]; bk=[(G[iz][bi[2]],G[iz][bi[1]],G[iz][bi[0]]),(G[iz+1][bi[2]],G[iz+1][bi[1]],G[iz+1][bi[0]])]
    for k in (0,1):
        for i in (0,1): bm.faces.new((fr[k][i],fr[k][i+1],bk[k][i+1],bk[k][i]))
    for i in (0,2): bm.faces.new((fr[0][i],fr[1][i],bk[1][i],bk[0][i]))
    bm.faces.new(G[0]); bm.faces.new(G[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Seats",bm,False,58)
    # slot frame, stitched seams, slanted stripes, tag
    zz=[.500,.530,.560,.590,.620,.660,.700,.740,.780,.820,.860,.905]
    e_=.0035; A_=[(cx+x,srow(.932)[0][1]+(srow(.932)[1][1]-srow(.932)[0][1])*abs(x)/.116-e_,.934) for x in (-.112,-.06,0,.06,.112)]; B_=[(cx+x,srow(.974)[0][1]+(srow(.974)[1][1]-srow(.974)[0][1])*abs(x)/.110-e_,.973) for x in (.108,.06,0,-.06,-.108)]; tube_("InteriorTrim",A_+[(cx+.1165,A_[-1][1]+.001,.953)]+B_+[(cx-.1165,A_[0][1]+.001,.953),A_[0]],.0052,6,70,False)
    for s in (1,-1):
        for dxs in (.1435,.2045): skin("InteriorTrim",[[sface(cx,s*(ip(z,[(.5,dxs),(.70,dxs-(.0 if dxs>.2 else .013)),(.80,dxs),(.90,dxs+(.006 if dxs>.2 else .022))])+e),z,.0016) for e in (-.0014,.0014)] for z in zz],lambda c:Vector((0,-1,.3)),60)
        skin("InteriorTrim",[[sface(cx,s*(ip(z,[(1.0,.120),(1.04,.098),(1.08,.0725),(1.16,.057),(1.21,.044)])+e),z,.0014) for e in (-.0010,.0010)] for z in (1.0,1.02,1.04,1.06,1.08,1.12,1.16,1.21)],lambda c:Vector((0,-1,.3)),60)
    for k in range(3): skin("Accents" if k==1 else "Screens",[[sface(cx,x,.845-.060*k-(x+.10)*.75+w,.0020) for w in (0,.030)] for x in np.linspace(-.122,.122,9)],lambda c:Vector((0,-1,.3)),60)
    skin("InteriorTrim",[[sface(cx,x,z,.0018) for x in (-.020,0,.020)] for z in (1.120,1.138)],lambda c:Vector((0,-1,.3)),60)
    skin("InteriorTrim",[[(cx+x,.281+.0012*0-.0012,z) for x in (-.112,.112)] for z in (.9715,.9735)],lambda c:Vector((0,-1,0)),60) if False else None
    # shell on the back of the seat with a map pocket
    Rb=[]
    for z in (.500,.530,.560,.590,.620,.660,.700,.740,.780,.820,.860,.905): q=srow(z)[7:12]; Rb.append([(cx+e*x,y+.0030,z) for e,W_ in ((-1,q[:0:-1]),(1,q)) for x,y in W_])
    skin("Trim",Rb,lambda c:Vector((0,1,0)),50)
    # cushion
    CU=[(-.390,.476,.474,.468,.462,.466,.468,.455),(-.380,.500,.498,.490,.484,.490,.492,.470),(-.366,.513,.510,.502,.496,.502,.505,.480),(-.345,.522,.518,.510,.504,.514,.519,.490),(-.315,.516,.511,.502,.497,.524,.531,.500),(-.280,.505,.501,.490,.492,.528,.538,.505),(-.240,.489,.487,.478,.500,.535,.542,.508),(-.200,.474,.473,.464,.507,.538,.545,.510),(-.150,.452,.451,.444,.500,.536,.545,.510),(-.100,.434,.433,.425,.480,.524,.534,.500),(-.050,.417,.417,.410,.455,.498,.505,.480),(0,.403,.403,.396,.430,.466,.468,.450),(.050,.400,.400,.393,.415,.442,.440,.430),(.100,.399,.398,.392,.404,.424,.420,.410),(.150,.398,.397,.392,.396,.405,.400,.392)]
    XC=(0,.150,.166,.182,.202,.236,.2510); R=[]
    for q in CU:
        y,h=q[0],q[1:]; kw=ip(y,[(-.39,.44),(-.30,.60),(-.20,.80),(-.09,1)]); wx_=lambda x:x if x<.15 else .15+(x-.15)*kw; f=[(wx_(x),z) for x,z in zip(XC,h)]; lo=.345 if y>-.37 else .372; b=[(wx_(.2505),lo+.020),(wx_(.236),lo),(.12,lo-.004)]
        R.append([(cx-x,y,z) for x,z in f[:0:-1]]+[(cx+x,y,z) for x,z in f]+[(cx+x,y,z) for x,z in b]+[(cx-x,y,z) for x,z in b[::-1]])
    add_bm("Seats",loft(R),False,56)
    def cz2(x,y): return float(np.interp(abs(x),XC,[float(np.interp(y,[q[0] for q in CU],[q[k+1] for q in CU])) for k in range(7)]))
    for s in (1,-1): skin("InteriorTrim",[[(cx+s*(.1520+e),y,cz2(.1500,y)+.0008) for e in (-.0014,.0014)] for y in (-.36,-.33,-.28,-.22,-.16,-.10,-.04,.02,.08)],lambda c:Vector((0,0,1)),60)
    for y in (-.250,-.130): skin("InteriorTrim",[[(cx+x,y+e,cz2(x,y+e)+.0009) for x in (-.142,-.07,0,.07,.142)] for e in (-.0012,.0012)],lambda c:Vector((0,0,1)),60)
for s in (1,-1):
    bucket(s*XS)
    for q in (-.175,.175): rbox((s*XS+q,-.110,.2835),(.036,.520,.026),.004,"InteriorTrim"); rbox((s*XS+q,-.110,.3080),(.022,.470,.028),0,"Trim"); [rbox((s*XS+q,y,.2745),(.050,.034,.016),.003,"Trim") for y in (-.360,.140)]
    add_bm("Trim",loft([[(s*XS+x,y,z) for x,z in ((-.196,.322),(.196,.322),(.202,.3385),(-.202,.3385))] for y in (-.300,.150)]),False,30)
    # side cover with height lever, recline knob, power switch
    add_bm("Trim",loft([[(s*(XS+.2515),y,z0),(s*(XS+.2655),y,z0+.004),(s*(XS+.2685),y,(z0+z1)/2),(s*(XS+.2640),y,z1-.004),(s*(XS+.2515),y,z1)] for y,z0,z1 in ((-.120,.375,.425),(-.095,.352,.452),(-.02,.346,.455),(.08,.352,.450),(.150,.372,.432))]),False,38)
    rbox((s*(XS+.2735),-.035,.412),(.010,.100,.016),.004,"Interior",32,.10); button("InteriorTrim",(s*(XS+.2680),.060,.402),(s,0,0),.0200,.0100,16)
    tube_("InteriorTrim",[(s*XS-.150,-.330,.345),(s*XS-.150,-.385,.338),(s*XS-.120,-.402,.336),(s*XS+.120,-.402,.336),(s*XS+.150,-.385,.338),(s*XS+.150,-.330,.345)],.0055,8)   # slide bar
    # belt buckle on the inner side
    xb_=s*(XS-.268); add_bm("Trim",loft([[(xb_+a,y,z) for a,y in ((-.006,yy-.012),(.006,yy-.012),(.006,yy+.012),(-.006,yy+.012))] for z,yy in ((.340,.110),(.440,.100),(.462,.098))]),False,30); rbox((xb_,.0965,.4835),(.018,.034,.044),.003,"Trim"); rbox((xb_,.0965,.5062),(.012,.024,.0030),0,"Accents")
tag('bench')
#================================================================ REAR BENCH
RB=[(.500,[(0,.965),(.095,.965),(.104,.972),(.165,.985),(.232,.990),(.446,.990),(.492,.985),(.552,.968),(.562,.970),(.598,.958)]),(.550,[(0,.984),(.095,.984),(.104,.990),(.187,1.007),(.234,1.011),(.446,1.011),(.494,1.006),(.556,.987),(.566,.996),(.608,.978)]),(.650,[(0,1.020),(.095,1.020),(.104,1.028),(.187,1.049),(.235,1.058),(.450,1.058),(.493,1.048),(.556,1.019),(.568,1.027),(.612,1.000)]),(.750,[(0,1.058),(.097,1.058),(.107,1.064),(.187,1.082),(.235,1.107),(.455,1.106),(.493,1.091),(.556,1.053),(.570,1.063),(.622,1.045)]),
 (.850,[(0,1.111),(.105,1.111),(.116,1.116),(.200,1.136),(.225,1.150),(.399,1.156),(.476,1.148),(.558,1.105),(.572,1.115),(.622,1.101)]),(.950,[(0,1.171),(.095,1.171),(.106,1.175),(.200,1.188),(.275,1.199),(.406,1.199),(.512,1.186),(.558,1.173),(.572,1.179),(.624,1.168)]),(1.005,[(0,1.200),(.090,1.200),(.100,1.205),(.200,1.216),(.266,1.222),(.406,1.222),(.512,1.218),(.558,1.215),(.572,1.222),(.624,1.214)]),(1.028,[(0,1.212),(.090,1.212),(.100,1.216),(.200,1.226),(.266,1.232),(.406,1.232),(.512,1.230),(.558,1.228),(.572,1.236),(.620,1.230)]),(1.040,[(0,1.232),(.090,1.232),(.100,1.236),(.200,1.244),(.266,1.250),(.406,1.250),(.512,1.248),(.558,1.246),(.572,1.250),(.612,1.248)])]
def rrow(z): return [(min(x,.5735-.0004*(9-i)),y) for i,(x,y) in enumerate(table(z,RB))]
R=[[(-x,1.000,z) for x,y in rrow(.5)[:0:-1]]+[(x,1.000,z) for x,y in rrow(.5)]+[(.5735,1.262,z),(-.5735,1.262,z)] for z in (.400,.4895)]
for z in (.4905,.550,.60,.650,.70,.750,.80,.850,.90,.950,1.005,1.028,1.040): P=rrow(z); R.append([(-x,y,z) for x,y in P[:0:-1]]+[(x,y,z) for x,y in P]+[(.5735,1.262,z-.004),(-.5735,1.262,z-.004)])
add_bm("Seats",loft(R),False,38)
def rface(x,z,l): P=rrow(z); return (x,float(np.interp(abs(x),[p[0] for p in P],[p[1] for p in P]))-l,z+l*.4)
for s in (1,-1):
    skin("InteriorTrim",[[rface(s*(ip(z,[(.55,.187),(.75,.187),(.85,.200),(.93,.235)])+e),z,.0014) for e in (-.0012,.0012)] for z in (.55,.60,.65,.70,.75,.80,.85,.89,.93)],lambda c:Vector((0,-1,.3)),60); skin("InteriorTrim",[[rface(s*(ip(z,[(.55,.494),(.75,.494),(.85,.476),(.93,.440)])+e),z,.0014) for e in (-.0012,.0012)] for z in (.55,.60,.65,.70,.75,.80,.85,.89,.93)],lambda c:Vector((0,-1,.3)),60)
    skin("InteriorTrim",[[rface(s*x,.930+e,.0014) for x in np.linspace(.235,.440,6)] for e in (-.0012,.0012)],lambda c:Vector((0,-1,.3)),60)
    Q=rcorner([(.285,.905),(.390,.905),(.402,.985),(.273,.985)],.012,3); skin("Interior",[[rface(s*x,z,.0022) for x,z in (( .290+.095*t,.905),)] for t in ()],lambda c:Vector((0,-1,0))) if False else None
    skin("Trim",[[rface(s*x,z,.0020) for x in np.linspace(ip(z,[(.90,.290),(.985,.275)]),ip(z,[(.90,.385),(.985,.400)]),5)] for z in (.900,.93,.96,.985)],lambda c:Vector((0,-1,.3)),50)   # headrest pocket panel
RC=[(.592,.470,.468,.470,.470,.470,.468),(.600,.515,.514,.512,.512,.512,.508),(.615,.532,.531,.522,.521,.522,.520),(.645,.539,.538,.526,.525,.526,.530),(.700,.530,.529,.512,.510,.512,.524),(.750,.518,.514,.496,.493,.495,.512),(.820,.501,.498,.476,.473,.474,.500),(.900,.488,.480,.462,.452,.453,.488),(.955,.481,.474,.450,.438,.440,.476),(.980,.482,.476,.455,.445,.447,.474),(.995,.480,.474,.452,.442,.444,.470)]; XR=(0,.100,.165,.185,.505,.585)
XE=lambda y:.585 if y<.94 else .5735
R=[[(-min(x,XE(q[0])),q[0],z) for x,z in list(zip(XR,q[1:]))[:0:-1]]+[(min(x,XE(q[0])),q[0],z) for x,z in zip(XR,q[1:])]+[(XE(q[0]),q[0],.345),(-XE(q[0]),q[0],.345)] for q in RC]; add_bm("Seats",loft(R),False,38)
def rcz(x,y): return float(np.interp(abs(x),XR,[float(np.interp(y,[q[0] for q in RC],[q[k+1] for q in RC])) for k in range(6)]))
for s in (1,-1):
    skin("InteriorTrim",[[(s*(.172+e),y,rcz(.172+e,y)+.0010) for e in (-.0013,.0013)] for y in (.62,.66,.70,.76,.82,.88,.94)],lambda c:Vector((0,0,1)),60)
    rbox((s*.150,.968,.4885),(.020,.012,.060),.003,"Trim",32,-.35); rbox((s*.150,.9565,.5200),(.013,.0060,.0060),0,"Accents",32,-.35)
    Q=[(s*.0,0)]
rbox((-.055,.968,.4965),(.020,.012,.050),.003,"Trim",32,-.35); rbox((-.055,.9585,.5230),(.013,.0060,.0050),0,"Accents",32,-.35)
skin("Trim",[[rface(-.150+e,z,.0045) for e in (-.022,.022)] for z in (1.034,.95,.85,.75,.65,.56)],lambda c:Vector((0,-1,.3)),50); rbox(rface(-.150,.660,.0100),(.058,.0060,.024),.002,"InteriorTrim",32,-.35)
def head_(x,z0,z1,w,yc,d):
    R=[]; m=14
    for t in (-1,-.965,-.88,-.70,-.35,0,.35,.70,.88,.965,1):
        e=(1-abs(t)**6)**.5; e=max(.34,e); R.append([(x+w*t,yc+d*(.55+.45*e)*math.copysign(abs(math.cos(a))**.7,math.cos(a))+.030*math.sin(a),(z0+z1)/2-(z1-z0)/2*(1-e)*.55+(z1-z0)/2*e*math.copysign(abs(math.sin(a))**.65,math.sin(a))) for a in np.linspace(0,2*pi,m,False)])
    add_bm("Seats",loft(R),False,58)
    for q in (-.038,.038): tube_("Chrome",[(x+q,yc,z0+.012),(x+q,yc,z0-.018)],.0045,8,60,False); add_bm("Trim",lathe((x+q,yc,z0-.0180),(0,0,1),[(.0095,0),(.0095,.004)],10,False,True),False,40)
for x in (-.342,.342): head_(x,1.0610,1.172,.108,1.2560,.044)
head_(0,1.0610,1.150,.088,1.2540,.040)
tag('floor')
#================================================================ FLOOR, SHELF, PEDALS
SHELF=[(1.2620,1.0405,.600),(1.310,1.0420,.590),(1.50,1.038,.565),(1.74,1.018,.520),(1.795,1.026,.505)]; add_bm("Interior",loft([[(-w,y,z-.015),(w,y,z-.015),(w,y,z),(-w,y,z)] for y,z,w in SHELF]),False,30)
skin("Interior",[[(x,1.796,z) for z in (1.020,(outz(x,1.800) or 1.045)-.004)] for x in np.linspace(-.52,.52,11)],lambda c:Vector((0,-1,0)),60)
def shz(y): return ip(y,[(q[0],q[1]) for q in SHELF])
for s in (1,-1):   # rear shelf speakers with a pierced grille
    add_bm("Trim",lathe((s*.340,1.420,shz(1.42)-.001),(0,.02,1),[(.078,0),(.078,.004),(.072,.0065),(.066,.0045)],26,False,True),False,35)
    for r,m in ((.018,6),(.034,12),(.050,18)):
        for i in range(m): a=2*pi*i/m; c=Vector((s*.340+r*math.cos(a),1.420+r*math.sin(a),shz(1.42)+.0040)); skin("InteriorTrim",[[tuple(c+Vector((-.0024,-.0024,0))),tuple(c+Vector((.0024,-.0024,0)))],[tuple(c+Vector((-.0024,.0024,.0))),tuple(c+Vector((.0024,.0024,0)))]],lambda c:Vector((0,0,1)),60)
R=[(q,) for q in ()]
rbox((0,.02,.245),(1.330,1.92,.020),0,"Trim")
for s in (1,-1): add_bm("Interior",loft([[(s*.655,y,.212),(s*.815,y,.212),(s*.800,y,.330),(s*.705,y,.334),(s*.690,y,.326),(s*.682,y,.262)] for y in (-.950,.960)]),False,28)
for s in (1,-1):   # door sills: brushed plate with a light bar
    rbox((s*.7450,-.300,.3335),(.060,.600,.0040),.0015,"InteriorTrim"); rbox((s*.7450,-.450,.3363),(.012,.300,.0022),0,"Ambient"); rbox((s*.7400,.560,.3335),(.050,.400,.0040),.0015,"InteriorTrim")
    # carpets with a bound edge and a heel pad
    for (y0,y1,x0,x1) in ((-.800,-.420,.165 if s>0 else .180,.640),(.380,.560,.120,.620)):
        Q=rcorner([(s*x0,y0),(s*x1,y0),(s*x1,y1),(s*x0,y1)],.040,5); z=.2552; plate3("Interior",[(Q,0),(Q,.0090),([(s*(x0+x1)/2+(x-s*(x0+x1)/2)*.985,(y0+y1)/2+(y-(y0+y1)/2)*.975) for x,y in Q],.0120)],lambda x,y,d:(x,y,z+d),35)
        Q2=[(s*(x0+x1)/2+(x-s*(x0+x1)/2)*.965,(y0+y1)/2+(y-(y0+y1)/2)*.945) for x,y in Q]; Q3=[(s*(x0+x1)/2+(x-s*(x0+x1)/2)*.952,(y0+y1)/2+(y-(y0+y1)/2)*.925) for x,y in Q]; skin("InteriorTrim",[[(x,y,z+.0126) for x,y in Q2],[(x,y,z+.0126) for x,y in Q3]],lambda c:Vector((0,0,1)),60,True)
rbox((.330,-.560,.2690),(.180,.130,.0040),.0015,"Trim")
for k in range(5): rbox((.330,-.605+k*.0225,.2715),(.150,.0060,.0022),0,"InteriorTrim")
add_bm("Trim",loft([[(x,-.795,.254),(x,-.800,.262),(x,-.960,.415),(x,-.985,.520),(x,-.990,.520),(x,-.965,.410)] for x in (-.660,.660)]),False,20)
rbox((0,-.990,.560),(1.30,.012,.120),0,"Trim")
def pedal(x,w,h,z,part="InteriorTrim"):
    c=Vector((x,-.850+(z-.44)*-.25,z)); rx=.32; M=Matrix.Rotation(rx,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b))))
    Q=rcorner([(-w/2,-h/2),(w/2,-h/2),(w/2*.92,h/2),(-w/2*.92,h/2)],.007,3); add_bm(part,loft([[f(a,b,-.006) for a,b in Q],[f(a,b,.003) for a,b in Q],[f(a*.94,b*.96,.005) for a,b in Q]]),False,35)
    n=max(2,int(h/.020))
    for i in range(n): b=-h/2+h*(i+.5)/n; Q=rcorner([(-w*.34,b-.0035),(w*.34,b-.0035),(w*.34,b+.0035),(-w*.34,b+.0035)],.003,2); add_bm("Trim",loft([[f(a,q,.004) for a,q in Q],[f(a,q,.0072) for a,q in Q]]),False,35)
    tube_("Trim",[f(0,h*.2,-.006),f(0,h*.45,-.022),f(.0,h/2+.045,-.045),f(.0,h/2+.130,-.055)],.0070,8)
tag('pedalC'); pedal(.420,.060,.062,.435); tag('pedalB'); pedal(.300,.066,.062,.435); tag('pedalT'); pedal(.190,.048,.120,.425); tag('floor')
c=Vector((.572,-.905,.385)); M=Matrix.Rotation(.56,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b)))); Q=rcorner([(-.040,-.130),(.040,-.130),(.040,.110),(-.040,.110)],.012,3); add_bm("InteriorTrim",loft([[f(a,b,-.010) for a,b in Q],[f(a,b,.004) for a,b in Q],[f(a*.95,b*.98,.006) for a,b in Q]]),False,35)   # foot rest
for i in range(6): b=-.105+i*.038; Q=rcorner([(-.028,b-.005),(.028,b-.005),(.028,b+.005),(-.028,b+.005)],.004,2); add_bm("Trim",loft([[f(a,q,.005) for a,q in Q],[f(a,q,.0085) for a,q in Q]]),False,35)
tag('dash')
# glove box lid lines and handle, driver's fuse lid, light switch, obd
def onlow(x,k,l): d=dash(x); a=np.array(d[int(k)]); b=np.array(d[int(k)+1]); y,z=a+(b-a)*(k-int(k)); t=(b-a)/np.linalg.norm(b-a); return (x,y-t[1]*l,z+t[0]*l)
def lowline(P,w=.0011):
    Q=[P[0]]
    for (x0,k0),(x1,k1) in zip(P,P[1:]): Q+=[(x0+(x1-x0)*(k-k0)/(k1-k0),k) for k in range(int(k0)+1,int(k1)+1) if k0<k<k1]+[(x1,k1)]
    P=Q
    for (x0,k0),(x1,k1) in zip(P,P[1:]):
        m=max(2,int(abs(x1-x0)/.06)+1); T=np.linspace(0,1,m+1); hz=abs(x1-x0)>.02; skin("Shadow",[[onlow(x0+(x1-x0)*t+(0 if hz else e*w),k0+(k1-k0)*t+(e*w*28 if hz else 0),.0007) for e in (-1,1)] for t in T],lambda c:Vector((0,1,-.2)),60)
lowline([(-.200,16.35),(-.560,16.35)]); lowline([(-.200,16.35),(-.230,18.7)]); lowline([(-.560,16.35),(-.535,18.7)])
skin("Trim",[[onlow(x,k,.0030) for x in np.linspace(-.445,-.325,5)] for k in (16.62,17.05)],lambda c:Vector((0,1,-.2)),40); skin("InteriorTrim",[[onlow(x,k,.0036) for x in np.linspace(-.438,-.332,5)] for k in (16.64,16.72)],lambda c:Vector((0,1,-.2)),40)
lowline([(.430,16.4),(.600,16.4)]); lowline([(.430,16.4),(.445,18.6)]); lowline([(.600,16.4),(.585,18.6)])
skin("Trim",[[onlow(x,k,.0028) for x in (.560,.600,.640)] for k in (14.95,16.05)],lambda c:Vector((0,1,.2)),40)
for x in (.572,.600,.628): skin("InteriorTrim",[[onlow(x+e,k,.0042) for e in (-.010,.010)] for k in (15.10,15.90)],lambda c:Vector((0,1,.2)),40); skin("Ambient",[[onlow(x+e,k,.0050) for e in (-.004,.004)] for k in (15.42,15.52)],lambda c:Vector((0,1,.2)),40)
tag('card')
#================================================================ DOOR CARDS (11 measured points from sill to belt)
DF=[(-.655,[(.7150,.360),(.692,.440),(.676,.530),(.666,.612),(.672,.634),(.737,.640),(.765,.700),(.742,.800),(.714,.897),(.718,.918),(.752,.921)]),(-.440,[(.7150,.355),(.689,.446),(.672,.545),(.662,.616),(.667,.644),(.738,.650),(.763,.735),(.738,.835),(.721,.901),(.725,.922),(.755,.934)]),(-.360,[(.7150,.356),(.688,.458),(.670,.560),(.661,.628),(.666,.656),(.740,.664),(.763,.742),(.737,.843),(.7225,.899),(.728,.924),(.757,.940)]),(-.250,[(.7150,.360),(.687,.476),(.669,.590),(.661,.645),(.666,.670),(.736,.677),(.764,.741),(.734,.848),(.7255,.905),(.733,.930),(.761,.951)]),(-.120,[(.7150,.366),(.692,.463),(.679,.565),(.666,.655),(.671,.683),(.738,.698),(.762,.729),(.730,.846),(.7225,.899),(.729,.931),(.758,.960)]),(0,[(.7180,.370),(.697,.470),(.685,.575),(.673,.666),(.679,.693),(.728,.708),(.741,.721),(.7215,.810),(.7175,.898),(.725,.939),(.750,.967)]),(.120,[(.7170,.372),(.699,.470),(.691,.575),(.683,.675),(.690,.701),(.704,.714),(.712,.728),(.711,.815),(.7165,.898),(.722,.941),(.742,.975)]),(.222,[(.7170,.374),(.701,.470),(.694,.575),(.688,.680),(.692,.706),(.700,.718),(.706,.735),(.707,.820),(.7130,.905),(.717,.948),(.736,.980)])]
DR_=[(.302,[(.7150,.400),(.690,.440),(.680,.560),(.684,.655),(.681,.700),(.700,.713),(.707,.730),(.707,.820),(.716,.905),(.712,.945),(.731,.984)]),(.400,[(.7060,.374),(.684,.430),(.673,.585),(.664,.672),(.673,.709),(.718,.721),(.727,.742),(.709,.850),(.7085,.917),(.702,.940),(.722,.990)]),(.520,[(.7000,.374),(.673,.493),(.668,.590),(.657,.674),(.666,.709),(.732,.724),(.738,.765),(.716,.870),(.7160,.914),(.708,.936),(.7275,.997)]),(.650,[(.6980,.378),(.671,.500),(.664,.612),(.653,.682),(.662,.709),(.714,.708),(.745,.732),(.722,.872),(.7220,.908),(.713,.930),(.726,1.003)]),(.800,[(.6950,.390),(.672,.510),(.665,.610),(.653,.673),(.661,.706),(.728,.718),(.742,.765),(.721,.865),(.7205,.902),(.711,.926),(.720,1.010)]),(.878,[(.6900,.420),(.670,.540),(.664,.622),(.655,.665),(.662,.703),(.716,.714),(.729,.745),(.713,.870),(.7140,.899),(.705,.922),(.716,1.013)])]
def drow(y,T): return table(y,T)
def dpt(y,k,l,T,s):   # point on the card: k = position along the 11 points
    P=drow(y,T); i=min(int(k),len(P)-2); a,b=np.array(P[i]),np.array(P[i+1]); p=a+(b-a)*(k-i); d=(b-a)/np.linalg.norm(b-a); n=np.array((-d[1],d[0])); n=n if n[0]<0 or abs(n[0])<.15 and n[1]>0 else -n; return (s*(p[0]+n[0]*l),y,p[1]+n[1]*l)
for s in (1,-1):
    for T,Y in ((DF,[-.655,-.60,-.54,-.49,-.44,-.36,-.30,-.25,-.18,-.12,-.06,0,.06,.12,.17,.222]),(DR_,[.302,.35,.40,.46,.52,.58,.65,.72,.80,.878])):
        R=[]
        for y in Y:
            P=[(x,z) for x,z in drow(y,T)]; o=(outx(y,P[-1][1]-.004) or .80); xe=min(P[-1][0],o-.017); P[-1]=(xe,P[-1][1]); R.append([(s*(P[0][0]+.030),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(xe+.010),y,P[-1][1]+.0015),(s*(xe+.010),y,P[-1][1]-.030)])
        skin("DoorCards",R,lambda c:Vector((-s,0,.25)),34)
        y0,y1=Y[0],Y[-1]
        for e in (y0,y1): P=drow(e,T); bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,.90)),bm.verts.new((s*.768,e,.70)),bm.verts.new((s*(P[0][0]+.03),e,P[0][1]))]); f.normal_update(); (f.normal.y*(e-(y0+y1)/2)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
        yy=lambda a,b,m:np.linspace(a,b,m)
        skin("InteriorTrim",[[dpt(y,k,.0022,T,s) for k in (8.02,8.16)] for y in yy(y0+.02,y1-.02,10)],lambda c:Vector((-s,0,.2)),60)     # bright line under the top pad
        skin("Ambient",[[dpt(y,k,.0020,T,s) for k in (7.86,7.93)] for y in yy(y0+.05,y1-.03,10)],lambda c:Vector((-s,0,.2)),60)      # ambient strip
        F=T is DF; m0=-.300 if F else .560
        for k in range(3): q=m0+.052*k; skin("Accents" if k==1 else "Screens",[[dpt(q+e+(kk-6.3)*.055,kk,.0016,T,s) for e in (0,.030)] for kk in (6.30,6.6,7.0,7.4,7.72)],lambda c:Vector((-s,0,.2)),60)
        # pull cup, inner handle, switches on the arm rest
        ya,yb=(-.250,-.140) if F else (.640,.740)
        Q=[(ya,4.18),(yb,4.18),(yb,4.82),(ya,4.82)]; skin("Shadow",[[dpt(y,k,.0012,T,s) for k in (4.20,4.80)] for y in yy(ya,yb,4)],lambda c:Vector((0,0,1)),60)
        for k0,k1 in ((4.10,4.20),(4.80,4.90)): skin("InteriorTrim",[[dpt(y,k,.0024,T,s) for k in (k0,k1)] for y in yy(ya-.006,yb+.006,4)],lambda c:Vector((0,0,1)),60)
        S_=[(-.375,2),(-.335,2),(-.295,1)] if F and s>0 else [(-.330,1)] if F else [(.520,1)]
        for y,m in S_:
            for j in range(m):
                k0,k1=(4.16+.36*j,4.44+.36*j) if m==2 else (4.30,4.62); B_=[dpt(y+a,k,l,T,s) for a,k,l in ((-.014,k0,0),(.014,k0,0),(.014,k1,0),(-.014,k1,0))]; U=[dpt(y+a,k,l,T,s) for a,k,l in ((-.012,k0+.03,.0060),(.012,k0+.03,.0026),(.012,k1-.03,.0026),(-.012,k1-.03,.0060))]; add_bm("InteriorTrim",loft([B_,U]),False,25)
        if F and s>0: add_bm("InteriorTrim",lathe(dpt(-.420,4.5,0,T,s),(0,0,1),[(.013,0),(.013,.005),(.009,.0085)],14,False,True),False,40)
        yh=-.390 if F else .480
        R=[]   # door opener: a curved lever over a dark cup
        skin("Shadow",[[dpt(y,k,.0012,T,s) for k in (5.35,5.75,6.0)] for y in yy(yh-.050,yh+.050,5)],lambda c:Vector((-s,0,.3)),60)
        for t in np.linspace(-1,1,9): y=yh+.052*t; h_=.0125*(1-t**4)+.0020; a=Vector(dpt(y,5.62,h_,T,s)); u=Vector((0,0,1)); w=Vector((-s,0,0)); R.append([tuple(a+w*p+u*q) for p,q in ((-.0028,-.0065),(.0024,-.0060),(.0036,0),(.0024,.0060),(-.0028,.0065))])
        add_bm("Chrome",loft(R),False,45)
        # speaker with a pierced grille and a map pocket
        ys,zs=(-.545,.468) if F else (.420,.492); k=1.2; 
        c=Vector(dpt(ys,ip(zs,[(p[1],i) for i,p in enumerate(drow(ys,T)[:4])]),0,T,s)); n=(Vector((-s,0,-.20))).normalized(); r=.066 if F else .052
        add_bm("Trim",lathe(tuple(c),tuple(n),[(r,-.022),(r,.004),(r-.005,.0070),(r-.010,.0050)],26,False,True),False,35); a1=n.orthogonal().normalized(); a2=n.cross(a1)
        for rr,m in ((.012,5),(.025,10),(.038,16),(.050,20))[:4 if F else 3]:
            for i in range(m): a=2*pi*i/m; o=c+n*.0056+(a1*math.cos(a)+a2*math.sin(a))*rr; skin("InteriorTrim",[[tuple(o+a1*p+a2*q) for p in (-.0022,.0022)] for q in (-.0022,.0022)],lambda c:n,60)
        ya,yb=(-.440,.140) if F else (.500,.850); R=[]
        for t in np.linspace(0,1,8): y=ya+(yb-ya)*t; d=.034*min(1,5*t+.12,5*(1-t)+.12); P=drow(y,T); xi=float(np.interp(.44,[P[0][1],P[1][1],P[2][1]],[P[0][0],P[1][0],P[2][0]])); xo=P[0][0]; R.append([(s*(xo+.004),y,P[0][1]+.002),(s*(xi-d*.75),y,P[0][1]+.010),(s*(xi-d),y,.452),(s*(xi-d+.0035),y,.459),(s*(xi-d+.0070),y,.452),(s*(xi+.012),y,.400)])
        skin("DoorCards",R,lambda c,s=s:Vector((-s,0,.4)),40)
        # tweeter
        if F: c=Vector(dpt(-.590,7.35,0,T,s)); add_bm("InteriorTrim",lathe(tuple(c),tuple(n),[(.0270,-.010),(.0270,.0035),(.0245,.0050),(.0225,.0035)],20,False,False),False,35); add_bm("Trim",lathe(tuple(c),tuple(n),[(.0225,.0030),(.0100,.0050),(0,.0055)],20,False,False),False,50)
    # mirror corner trim plate, courtesy lamp
    rbox((s*.7240,.120,.4400),(.004,.050,.014),.001,"Accents") if False else None
    # centre pillar trim, belt, height guide, tongue
    FL=lambda x,z:max(.014,min(.062,(outx(.26,z) or .80)-.034-x))
    zz=[.340,.55,.76,.93,1.02,1.13,1.25]; X=[.690,.688,.676,.662,.648,.620,.562]
    add_bm("Interior",loft([[(s*(x+.002),.236,z),(s*(x-.003),.242,z),(s*(x-.003),.288,z),(s*(x+.002),.294,z),(s*(x+FL(x,z)),.299,z),(s*(x+FL(x,z)),.228,z)] for x,z in zip(X,zz)]),False,35)
    BL=[(.690,.225,.400),(.6780,.246,.640),(.6600,.255,.860),(.6440,.261,.985),(.6120,.2640,1.120),(.5905,.2650,1.186)]
    add_bm("Trim",loft([[(s*(x-.0075),y-.022,z),(s*(x-.0075),y+.022,z),(s*(x-.0092),y+.022,z),(s*(x-.0092),y-.022,z)] for x,y,z in BL]),False,30)
    xg=ip(1.19,list(zip(zz,X))); rbox((s*(xg-.0060),.265,1.190),(.012,.056,.090),.004,"Trim",32); rbox((s*(xg-.0160),.265,1.196),(.012,.062,.012),.003,"InteriorTrim"); button("InteriorTrim",(s*(xg-.012),.265,1.160),(-s,0,.3),.0085,.0040,12)
    xt=ip(.88,[(q[2],q[0]) for q in BL]); rbox((s*(xt-.0135),.2560,.880),(.0050,.060,.026),.002,"InteriorTrim"); rbox((s*(xt-.0165),.2560,.862),(.0030,.030,.020),.001,"Chrome")
    rbox((s*.6980,.225,.3820),(.018,.060,.044),.004,"Trim")
    # rear belts over the outer shoulders
    skin("Trim",[[rface(s*(x+e),z,.0045) for e in (-.022,.022)] for x,z in ((.5420,1.030),(.5430,.95),(.5440,.85),(.5450,.75),(.5455,.65),(.5460,.56))],lambda c:Vector((0,-1,.3)),50); rbox(rface(s*.5440,.660,.0100),(.056,.0060,.024),.002,"InteriorTrim",32,-.35)
    # kick panel, bonnet pull
    rbox((s*.690,-.790,.540),(.014,.250,.440),.003)
rbox((.6780,-.735,.470),(.012,.050,.020),.003,"InteriorTrim")
rbox((0,-.985,.600),(1.10,.012,.200),0)
def lining(n,keep,off=.013):
    d=PD[n]; v=np.array(d["v"]); nn=np.array(d["n"]); o=0; half=len(d["f"]); F_=[];acc=np.zeros_like(v); cnt=0
    for t in d["f"]:
        for i in t: acc[i]+=nn[o]; o+=1
    acc/=np.linalg.norm(acc,axis=1)[:,None]+1e-9
    surf=d["f"][:d["nsurf"]]; surf=[t for t in surf if keep(v[list(t)].mean(0))]
    gl=BVHTree.FromPolygons([Vector(p) for p in ms["Glass"].v],ms["Glass"].f); OF=np.full(len(v),off)
    for step in (.018,.023,.028,.033,.009,.006,.004,None):   # where the lining would touch glass, move it instead of leaving a hole
        sv=v-acc*OF[:,None]; tt=BVHTree.FromPolygons([Vector(p) for p in sv],surf); bad={a for a,_ in tt.overlap(gl)}; say("lining",n,"touching",len(bad),"of",len(surf),step)
        if not bad or step is None: break
        for i in bad:
            for j in surf[i]: OF[j]=step
    surf=[t for i,t in enumerate(surf) if i not in bad]
    us_=sorted({i for t in surf for i in t}); m={i:k for k,i in enumerate(us_)}
    ms["Lining"].add(v[us_]-acc[us_]*OF[us_][:,None],[tuple(-acc[i]) for t in surf for i in reversed(t)],[tuple(m[i] for i in reversed(t)) for t in surf],True)
lining("roof",lambda c:c[1]<1.03)
# lining("frame") replaced by trimin.py
m_=ms.pop("Lining"); m_.v=[(p[0]*(1-.035*min(1,(abs(p[0])-.49)/.05)),p[1],p[2]) if abs(p[0])>.49 and -.17<p[1]<.72 else tuple(p) for p in m_.v]; ms["Interior"].add(m_.v,m_.n,m_.f,False) if m_.f else None
def rf(x,y): h=SKIN.ray_cast(Vector((x,y,.9)),Vector((0,0,1)))[0]; return h.z if h else 1.38
tag('roofin')
#================================================================ ROOF: console with lamps and switches, sun visors, grab handles, rear lamp, mirror
_li0=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f)
def lz(x,y):   # height of the lining
    h=_li0.ray_cast(Vector((x,y,1.18)),Vector((0,0,1)),.3)[0]; return h.z if h else rf(x,y)-.018
DN=lambda c:Vector((0,0,-1))
_za,_zb=min(lz(x,-.345) for x in (0,.05,.092)),min(lz(x,-.140) for x in (0,.05,.1)); lc=lambda x,y:_za+(_zb-_za)*(y+.345)/.205
def rplate(part,Q,d0,d1,k=.94,ang=35,lz=lc): cx_=np.mean([q[0] for q in Q]); cy_=np.mean([q[1] for q in Q]); add_bm(part,loft([[(x,y,lz(x,y)-d0) for x,y in Q],[(x,y,lz(x,y)-d1+.003) for x,y in Q],[(cx_+(x-cx_)*k,cy_+(y-cy_)*k,lz(x,y)-d1) for x,y in Q]]),False,ang)
rplate("Interior",rcorner([(-.092,-.345),(.092,-.345),(.100,-.140),(-.100,-.140)],.022,5),-.006,.020)
for s in (1,-1):
    Q=rcorner([(s*.022,-.318),(s*.074,-.318),(s*.078,-.262),(s*.022,-.262)],.008,3); rplate("InteriorTrim",Q,.019,.0222,.96)
    Q=rcorner([(s*.026,-.246),(s*.062,-.246),(s*.062,-.226),(s*.026,-.226)],.004,2); rplate("InteriorTrim",Q,.019,.0235,.92)
rplate("Screens",rcorner([(-.060,-.210),(.060,-.210),(.060,-.172),(-.060,-.172)],.006,3),.019,.0212,.98); rplate("Accents",rcorner([(-.010,-.198),(.010,-.198),(.010,-.184),(-.010,-.184)],.003,2),.0205,.0232,.92)
rplate("InteriorTrim",rcorner([(-.014,-.250),(.014,-.250),(.014,-.222),(-.014,-.222)],.004,2),.019,.0245,.90)
for s in (1,-1):
    Q=rcorner([(s*.150,-.300),(s*.505,-.268),(s*.505,-.150),(s*.150,-.156)],.020,4); zz=min(lz(x,y) for x,y in Q); add_bm("Interior",loft([[(x,y,zz-.006) for x,y in Q],[(x,y,zz-.018) for x,y in Q],[(s*.33+(x-s*.33)*.985,-.22+(y+.22)*.95,zz-.021) for x,y in Q]]),False,35)
    Q=rcorner([(s*.255,-.262),(s*.400,-.250),(s*.400,-.186),(s*.255,-.190)],.006,3); add_bm("InteriorTrim",loft([[(x,y,zz-.0205) for x,y in Q],[(x,y,zz-.0222) for x,y in Q]]),False,30)
    tube_("InteriorTrim",[(s*.152,-.158,zz-.012),(s*.128,-.158,zz-.012),(s*.120,-.158,zz-.004)],.0045,8); tube_("InteriorTrim",[(s*.503,-.152,zz-.012),(s*.520,-.152,zz-.011),(s*.524,-.152,zz-.002)],.0045,8)
    for y0,y1 in ((-.085,.105),(.590,.780)):   # grab handles
        R=[]
        for t in np.linspace(0,1,11): y=y0+(y1-y0)*t; q=min(1,6*t,6*(1-t)); x=s*(.490 if y0<0 else .470); z=lz(x,y)-.004-.030*math.sin(q*pi/2); R.append((x,y,z))
        tube_("Interior",R,[.0110 if i in(0,10) else .0085 for i in range(11)],8); [rbox((R[i][0],R[i][1]+(.004 if i==0 else -.004),R[i][2]+.001),(.030,.026,.012),.003,"Trim") for i in (0,10)]
    rbox((s*.470,.640+.0,lz(s*.470,.555)-.010),(.010,.010,.016),.002,"InteriorTrim") if False else None
rplate("Interior",rcorner([(-.072,.375),(.072,.375),(.072,.475),(-.072,.475)],.012,4),-.001,.010,lz=lz); rplate("InteriorTrim",rcorner([(-.055,.390),(.055,.390),(.055,.460),(-.055,.460)],.008,3),.009,.0118,.97,lz=lz)
tag('mirrorin')
# mirror: thin frameless glass, housing, stalk, camera pod
MCc=Vector((0,-.436,1.2160)); Q=rcorner([(-.112,-.027),(.112,-.027),(.119,.027),(-.119,.027)],.014,5); mm=lambda k,d:[tuple(MCc+Vector((x*k,d,z*k-.10*d))) for x,z in Q]
add_bm("Trim",loft([mm(.55,-.030),mm(.90,-.020),mm(1.0,-.006),mm(1.0,.006),mm(.975,.0085)],True,False),False,42); add_bm("Screens",loft([mm(.975,.0085),mm(.965,.0090)],False,True),False,30)
rbox(tuple(MCc+Vector((0,.0045,-.0285))),(.040,.009,.005),.001,"InteriorTrim")
tube_("Trim",[tuple(MCc+Vector((0,-.026,.006))),tuple(MCc+Vector((0,-.046,.018))),tuple(MCc+Vector((0,-.058,.036)))],.0080,8)
add_bm("Trim",loft([[(x*w,y,z) for x,z in ((-1,z1),(1,z1),(.86,z0),(-.86,z0))] for y,w,z0,z1 in ((-.478,.030,1.228,1.252),(-.440,.048,1.244,1.274),(-.392,.056,1.262,1.290),(-.360,.058,1.274,1.298))]),False,35)
