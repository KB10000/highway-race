# front.py (RS3): grille, plate, slats, lip, side intakes, headlamp insides, own mark. Runs inside asm.py. Pixel positions = front chart (x*2.5 mm, (379-y)*2.5 mm + .10)
from mathutils.geometry import tessellate_polygon as _tess
I_=lambda x,a,b: float(np.interp(x,a,b))
def full(h): return np.vstack([h,(h[1:-1]*[-1,1,1])[::-1]])
def rnd(P,n=2,mn=.010,k=.24,closed=True):   # cut the corners of a loop n times
    P=np.asarray(P,float)
    for _ in range(n):
        Q=[] if closed else [P[0]]; m=len(P); R=range(m) if closed else range(m-1)
        for i in R:
            a,b=P[i],P[(i+1)%m]; Q+= [a*(1-k)+b*k,a*k+b*(1-k)] if np.linalg.norm(a-b)>mn else [(a+b)/2]
        P=np.array(Q if closed else Q+[P[-1]])
    return P
def inset(P,d):   # towards the inside of a loop that runs anticlockwise seen from the front
    a=np.roll(P,1,0)-P; b=np.roll(P,-1,0)-P; a=a[:,[0,2]]; b=b[:,[0,2]]; a/=np.linalg.norm(a,axis=1)[:,None]+1e-9; b/=np.linalg.norm(b,axis=1)[:,None]+1e-9
    n1=np.stack([a[:,1],-a[:,0]],1); n2=np.stack([-b[:,1],b[:,0]],1); m=n1+n2; m/=np.maximum((m*n2).sum(1),.55)[:,None]; Q=P.copy(); Q[:,0]+=m[:,0]*d; Q[:,2]+=m[:,1]*d; return Q
def ccw(P): return P if sum(p[0]*q[2]-q[0]*p[2] for p,q in zip(P,np.roll(P,-1,0)))>0 else P[::-1]
def bucket(part,P,prof,back="Shadow",ang=38,yb=None,mirror=False):
    R=[inset(P,d)+[0,y,0] for d,y in prof]
    if yb: R[-1][:,1]=[yb(p[0],p[2]) for p in R[-1]]
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]; n=len(P)
    for a,b in zip(v,v[1:]):
        for i in range(n): bm.faces.new([a[i],a[(i+1)%n],b[(i+1)%n],b[i]])
    add_bm(part,bm,mirror,ang); bm=BM(); q=R[-1]; w=[bm.verts.new(p) for p in q]
    for t in _tess([[Vector((p[0],p[2],0)) for p in q]]):
        A_,B_,C_=(Vector(q[i]) for i in t); bm.faces.new([w[i] for i in (t if (B_-A_).cross(C_-A_).y<0 else t[::-1])])
    add_bm(back,bm,mirror,20); return R[-2]
def inside(p,P):
    x,z=p; c=False
    for a,b in zip(P,np.roll(P,-1,0)):
        if (a[2]>z)!=(b[2]>z) and x<(b[0]-a[0])*(z-a[2])/(b[2]-a[2])+a[0]: c=not c
    return c
def clampin(p,P):
    if inside(p,P): return p
    q=np.array(p); A_=P[:,[0,2]]; B_=np.roll(A_,-1,0); d=B_-A_; t=np.clip(((q-A_)*d).sum(1)/((d*d).sum(1)+1e-12),0,1); c=A_+d*t[:,None]; return tuple(c[np.linalg.norm(c-q,axis=1).argmin()])
def hs(z,P):   # half width of an opening at height z
    r=[a[0]+(b[0]-a[0])*(z-a[2])/(b[2]-a[2]) for a,b in zip(P,np.roll(P,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; r=[x for x in r if x>0]; return min(r) if r else 0
def ringsweep(part,path,sec,Y,clip=None,mirror=False,ang=34):   # closed ring: path [(x,z)] anticlockwise, section [(outwards, depth)]
    P=np.array([(x,0,z) for x,z in path],float); L=[inset(P,-o) for o,_ in sec]; bm=BM(); V_=[]
    for i in range(len(P)):
        r=[]
        for (o,h),l in zip(sec,L):
            x,z=l[i][0],l[i][2]; x,z=clampin((x,z),clip) if clip is not None else (x,z); r.append(bm.verts.new((x,Y(x,z)+h,z)))
        V_.append(r)
    k=len(sec)
    for a,b in zip(V_,V_[1:]+V_[:1]):
        for j in range(k-1): bm.faces.new([a[j],b[j],b[j+1],a[j+1]])
    bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]); bm.normal_update()
    t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.6); t>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,mirror,ang)
def hexpath(cx,cz,w,h,fl=.60,e=.30): return [(p[0],p[2]) for p in rnd([(cx+a*w,0,cz+b*h) for a,b in ((-fl,-1),(fl,-1),(1,-e),(1,e),(fl,1),(-fl,1),(-1,e),(-1,-e))],1,.006,.2)]
SECT=[(.0036,.042),(.0036,.0020),(.0020,0),(-.0016,0),(-.0032,.0018),(-.0036,.0120),(-.0062,.042)]
def block(part,cx,cz,hx,hz,Y,d0,d1,clip=None,bev=.0016,mirror=False,sl=0.):   # small bevelled block, front at depth d0
    R=[]
    for d,i in ((d1,0),(d0+bev,0),(d0,bev)):
        r=[]
        for a,b in ((-1,-1),(1,-1),(1,1),(-1,1)):
            x,z=cx+a*(hx-i)+sl*b,cz+b*(hz-i); x,z=clampin((x,z),clip) if clip is not None else (x,z); r.append((x,Y(x,z)+d,z))
        R.append(r)
    bm=loft(R,False,True); bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]); bm.normal_update(); t=[f for f in bm.faces if abs(f.normal.y)>.9]; t and max(t,key=lambda f:f.calc_area()).normal.y>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,mirror,20)
def spx(x,y,lab=None):   # measured point at a chart pixel (nearest measured one with that label)
    j=379-y; i=x
    if lab is None: return np.array(SF.pos(np.array(x*.0025),np.array(.10+j*.0025),np.array(float(np.nan_to_num(SF.r[int(round(j)),int(round(i))])))))
    M=SF.mask(lab); jj,ii=np.where(M); k=np.argsort((jj-j)**2+(ii-i)**2)[:9]; r=float(np.median(SF.r[jj[k],ii[k]])); return np.array(SF.pos(np.array(x*.0025),np.array(.10+j*.0025),np.array(r)))
tag("d_front")
GO=[(0,314.6),(100,314.6),(138,313.4),(153,309),(162,300),(170,282.5),(180,259),(190,235),(200,213),(204.5,200),(202.5,194.5),(196,190),(180,180.6),(161,170.2),(150,167.6),(100,166.4),(0,166.4)]
GH=np.array([spx(x,y,"Coloured.0115") for x,y in GO]); GH[[0,-1],0]=0; GF=full(GH)
fy=lambda x:I_(abs(x),[0,.1,.195,.3,.375,.42,.47,.52],[0,.0008,.003,.0095,.0170,.0250,.0370,.052])
yc=lambda z:I_(z,[.285,.32,.353,.422,.498,.525,.562,.58,.622],[-2.198,-2.205,-2.212,-2.214,-2.208,-2.203,-2.193,-2.185,-2.165])
GY=lambda x,z:fy(x)+yc(z)
CL=bucket("Trim",GF,[(-.0035,.0050),(.0022,.0040),(.0040,.0052),(.0052,.0085),(.0056,.085)],yb=lambda x,z:-2.112+fy(x)); CL=inset(GF,.0060)
PX=.122; ZA,ZB,ZC=.6010,.5425,.3000; HW,HH=.0520,.0205; MZ=.5895
RZ=[ZA]+[ZB-k*(ZB-ZC)/4 for k in range(5)]      # six rows of cells, every second row shifted by half a cell; the bar with the radar interrupts the lowest one
for r_,cz in enumerate(RZ):
    od=(r_+1)%2     # rows 0,2,4 sit on half places
    for k in range(5):
        c=(k+.5)*PX if od else k*PX
        if r_==0 and k==0: continue      # the mark sits here
        if r_==5 and k==0: continue      # radar
        for s in ((1,-1) if c else (1,)):
            if inside((s*c-s*.030,cz),CL): ringsweep("GrilleMesh",hexpath(s*c,cz,HW,HH),SECT,GY,CL)
    for k in range(5):      # joints between the cells
        c=k*PX if od else (k+.5)*PX
        if r_==0 and k==0: continue
        for s in ((1,-1) if c else (1,)):
            if inside((s*c,cz),CL): block("Trim",s*c,cz,.0082,.0088,GY,-.0022,.040,CL)
    if r_<5:
        zn=RZ[r_+1]
        for k in range(5):      # upright webs from a joint up or down to the cell of the next row
            for c,a_,b_ in ((k*PX if od else (k+.5)*PX,cz-.0088,zn+HH+.0036),((k+.5)*PX if od else k*PX,zn+.0088,cz-HH-.0036)):
                if a_-b_<.004 and b_-a_<.004: continue
                if r_==0 and c==0: continue
                if r_==4 and c<.05 and min(a_,b_)<.330: continue
                for s in ((1,-1) if c else (1,)):
                    if inside((s*c,(a_+b_)/2),CL): block("GrilleMesh",s*c,(a_+b_)/2,.0030,abs(a_-b_)/2,GY,.0050,.044,CL,.0010)
for c,z0,z1 in [(k*PX,ZA+.0088,.640) for k in (1,2,3)]+[(k*PX,.262,ZC-HH-.0036) for k in (1,2)]+[((k+.5)*PX,.262,ZC-.0088) for k in (1,2)]:
    for s in (1,-1):
        if inside((s*c,(z0+z1)/2),CL): block("GrilleMesh",s*c,(z0+z1)/2,.0030,abs(z1-z0)/2,GY,.0050,.044,CL,.0010)
# radiator core and two stiffening bars far behind
_z=np.arange(.290,.632,.0056); bm=BM(); _r=[]
for k,z in enumerate(_z): e=hs(z,CL)-.004; _r.append([bm.verts.new((x,-2.128+fy(x)+(.0050 if k%2 else 0),z)) for x in np.linspace(-e,e,9)])
for a,b in zip(_r,_r[1:]):
    for k in range(8): bm.faces.new([a[k],a[k+1],b[k+1],b[k]])
add_bm("Trim",bm,False,20)
# radar plate in the lower middle
bp=[(p[0],p[2]) for p in rnd([(-.0395,0,.2830),(.0395,0,.2830),(.0395,0,.3110),(.0270,0,.3260),(-.0270,0,.3260),(-.0395,0,.3110)],1,.012,.25)]
bucket("GrilleMesh",np.array([(x,GY(x,z)+.0030,z) for x,z in bp]),[(0,.036),(0,.0014),(.0014,0),(.0040,0),(.0046,.0016),(.0050,.0016)],back="Screens")
# own mark: five linked rings
MR=.0262; MP=1.34*MR; YM=min(GY(0,z) for z in (MZ-MR,MZ+MR))-.0050; mb=lambda x:fy(x)
def link(cx,cz,r,w,y,part="Chrome",n=30):
    rc=r-w/2; pr=[(w/2,.0065),(w/2,.0028),(w*.40,.0010),(w*.20,.0002),(-w*.20,.0002),(-w*.40,.0010),(-w/2,.0028),(-w/2,.0065)]; bm=BM(); v=[]
    for i in range(n): a=2*pi*i/n; v.append([bm.verts.new((cx+(rc+o)*math.cos(a),y+h+mb(cx),cz+(rc+o)*math.sin(a))) for o,h in pr])
    for a,b in zip(v,v[1:]+v[:1]):
        for i in range(7): bm.faces.new([a[i],a[i+1],b[i+1],b[i]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.7); t>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,60)
for i in range(5): link((i-2)*MP,MZ,MR,.0056,YM+(.0014 if i%2 else 0))
q=MR*.93; c_=math.acos(MP/2/q); T_=[]
for i in range(5): a0=pi if i==0 else pi-c_; a1=0 if i==4 else c_; T_+=[((i-2)*MP+q*math.cos(a),q*math.sin(a)) for a in np.linspace(a0,a1,9)[(0 if i==0 else 1):]]
O_=np.array([(x,YM+.0052+mb(x),MZ+z) for x,z in T_+[(x,-z) for x,z in T_[::-1][1:-1]]]); O_=ccw(O_)
bucket("GrilleMesh",O_[::-1]*[1,1,1] if False else O_,[(0,.055),(0,.0002),(.0001,0)],back="GrilleMesh",ang=30)
# camera under the mark
add_bm("Trim",lathe((0,GY(0,ZB)-.0010,ZB),(0,-1,0),[(.0135,-.036),(.0135,.0010),(.0115,.0036),(.0085,.0036),(.0078,.0020)],18),False,35); add_bm("Screens",lathe((0,GY(0,ZB)-.0010,ZB),(0,-1,0),[(.0078,.0020),(.0044,.0036),(0,.0040)],14),False,50)
for s in (1,-1): block("Trim",s*.030,ZB,.0165,.0030,GY,.0080,.040)
# red tag, blank, inside a cell on the right-hand side of the car
def tagbox(cx,cz,y,part,g=0.):
    q=[(-.026-g,-.0078-g),(.019+g*.5,-.0078-g),(.026+g,.0078+g),(-.019-g*.5,.0078+g)]; P=np.array([(cx+a,y,cz+b) for a,b in q]); bucket(part,P,[(0,.0120),(0,.0004),(.0004,0)],back=part,ang=20)
_t=GY(.366,ZB); tagbox(-.366,ZB,_t-.0012,"Accents"); tagbox(-.366,ZB,_t+.0002,"Chrome",.0015); block("Trim",-.366,ZB,.0455,.0030,GY,.0130,.040)
# air slot under the black mask, five webs, and the painted lip below it
SO=[(0,336.8),(100,336.8),(170,336.6),(219,336.2),(208,331.5),(197,325.5),(186,322.4),(100,322.2),(0,322.2)]
_ys=lambda x:I_(abs(x),[0,.1,.24,.35,.44,.52],[-2.212,-2.210,-2.200,-2.183,-2.164,-2.142])
SH=np.array([(spx(x,min(y,322),"Coloured.0115")[0],0,.10+(379-y)*.0025) for x,y in SO]); SH[:,1]=[_ys(x) for x in SH[:,0]]; SH[[0,-1],0]=0
SL=bucket("Trim",full(SH),[(-.0010,.0040),(.0010,.0040),(.0016,.060)],yb=lambda x,z:_ys(x)+.062)
for x in (0,.085,.17,.255,.34,.42):
    for s in ((1,-1) if x else (1,)): block("GrilleMesh",s*x,.2235,.0024,.0165,lambda a,b:_ys(a),.0100,.060,full(SH),.0010)
X_=np.linspace(-.44,.44,17); add_bm("GrilleMesh",loft([[(x,_ys(x)+a,.2235+b) for a,b in ((.060,.0022),(.0200,.0016),(.0180,0),(.0200,-.0016),(.060,-.0022))] for x in X_]),False,30)
_rw=[337.2,339.5,342.5,345,347,348.6,350.5,353,356]; _M=SF.mask("Coloured.0115","Paint.1017"); _co=[]
for y in _rw:
    j=int(round(379-y)); xs=np.arange(0,215); r=SF.r[j,xs]; ok=_M[j,xs]&np.isfinite(r)&(np.abs(r-np.nanmedian(r[_M[j,xs]]))<.05); _co.append(np.polyfit((xs[ok]*.0025)**2,r[ok],2))
rows=[]
for xp in np.linspace(0,195.8,15): rows.append([tuple(np.array(SF.pos(np.array(xp*.0025),np.array(.10+(379-y)*.0025),np.array(np.polyval(c,(xp*.0025)**2))))) for y,c in zip(_rw,_co)])
rows=[[(p[0] if i else 0,p[1],p[2]) for p in r] for i,r in enumerate(rows)]; rows=[[(-p[0],p[1],p[2]) for p in r] for r in rows[:0:-1]]+rows
_bt=BVHTree.FromPolygons([Vector(q) for q in PD["bumperF"]["v"]],[tuple(f) for f in PD["bumperF"]["f"][:PD["bumperF"]["nsurf"]]])
def _by(x,z):
    q=[h.y for h in (_bt.ray_cast(Vector((x,-3,z+e)),Vector((0,1,0)),1.4)[0] for e in (0,-.0025,.0025)) if h]; return min(q) if q else None
def _bl(p,last=False):      # the lip lies a hair in front of the bumper where they meet and runs out on its skin: no step, no slit
    x=abs(p[0]); XR=.503
    if x<.385: return p
    pr=min(range(len(rows[0])),key=lambda j:abs(rows[-1][j][2]-p[2])); q=_LQ[pr]; b_=_by(XR,q[2]) if x<XR else _by(x,p[2])
    if b_ is None: return p
    b_=min(b_,q[1]+.0165)
    if x>=XR: return (p[0],b_+(.0050 if last else -.0032),p[2])
    dl=b_-.0032-q[1]; t=max(0,min(1,(x-.385)/(XR-.385))); t=t*t*(3-2*t); 
    if abs(dl)>.05: return p
    y=p[1]+dl*t; h=_by(x,p[2]) if x>.455 else None; return (p[0],min(y,h-.0032) if h is not None and h-y>-.02 else y,p[2])
def _at(j,x):
    X=[abs(r[j][0]) for r in rows[len(rows)//2:]]; return (x,float(np.interp(x,X,[r[j][1] for r in rows[len(rows)//2:]])),float(np.interp(x,X,[r[j][2] for r in rows[len(rows)//2:]])))
_LQ=[_at(j,.503) for j in range(len(rows[0]))]; say("lip end x",round(rows[-1][0][0],3),"step mm",[round(1000*((_by(.503,q[2]) or q[1])-q[1]),1) for q in _LQ])
_m=len(rows)//2; _x=[abs(r[0][0]) for r in rows[_m:]]; _R=[[_at(j,x) for j in range(len(rows[0]))] for x in [x for x in _x if x<.47]+[.480,.492,.503,.509,.512]]; rows=[[(-p[0],p[1],p[2]) for p in r] for r in _R[:0:-1]]+_R
rows=[[_bl(p,i in(0,len(rows)-1)) for p in r] for i,r in enumerate(rows)]
for o_ in (1,-1): add_bm("Shadow",loft([[(x,-2.105+.16*x*x,z) for x in np.linspace(-.49,.49,13)] for z in (.176,.232)][::o_],False,False,False),False,40)      # nothing to look through under the slot
for o_ in (1,-1): add_bm("Shadow",loft([[(x,yy(x),.2036) for x in np.linspace(-.485,.485,15)] for yy in (lambda x:float(np.interp(abs(x),[abs(r[0][0]) for r in rows[len(rows)//2:]],[r[0][1] for r in rows[len(rows)//2:]]))+.0003,lambda x:-2.104+.16*x*x)][::o_],False,False,False),False,40)
bm=loft(rows,False,False,False); bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Body",bm,False,40)
# side intakes: from the openings of the fitted bumper
LP=sorted([np.array(l,float) for l in PD["bumperF"]["loops"]],key=lambda l:-np.linalg.norm(np.ptp(l,axis=0))); say("bumper openings",[(len(l),l.min(0).round(3).tolist(),l.max(0).round(3).tolist()) for l in LP])
HL=sorted(LP[1:3],key=lambda l:l[:,0].mean())
def thin(P,d=.012):
    K=[P[0]]
    for p in P[1:]:
        if np.linalg.norm(p-K[-1])>d: K.append(p)
    return np.array(K)
def plane(P): c=np.linalg.lstsq(np.c_[np.ones(len(P)),P[:,0],P[:,2]],P[:,1],rcond=None)[0]; return lambda x,z:float(c[0]+c[1]*x+c[2]*z)
if len(HL)==2:
    for k,h in enumerate(HL):
        P=ccw(thin(h)); Y=plane(P); D_=.070 if k else .055
        C=bucket("Trim",P,[(-.0035,.0050),(.0020,.0050),(.0034,.0085),(.0040,D_)],yb=lambda x,z:Y(x,z)+D_,mirror=True); C=inset(P,.0044); x0,x1,z0,z1=P[:,0].min(),P[:,0].max(),P[:,2].min(),P[:,2].max()
        if k==0:
            for z in np.linspace(z0+.030,z1-.030,4):
                a=clampin((x0-.1,z),C)[0]; b=clampin((x1+.1,z),C)[0]; add_bm("GrilleMesh",loft([[(x,Y(x,z)+h_,z+o) for h_,o in ((.054,.0022),(.0170,.0018),(.0140,-.0020),(.0170,-.0036),(.054,-.0036))] for x in (a,(a+b)/2,b)]),True,30)
            continue
        xb=x0+.86*(x1-x0); RC=lambda x,z:Y(x,z)+.0230; C2=C.copy(); C2[:,0]=np.minimum(C2[:,0],xb-.0012); w,h2,pz=.0330,.0175,.0480
        for r_,cz in enumerate(np.arange(z0+.030,z1+.02,pz)):
            for c in np.arange(x0-.02+(r_%2)*.0390,xb+.04,.0780):
                if inside((c,cz),C2) or inside((c-.02,cz),C2) or inside((c+.02,cz),C2):
                    ringsweep("GrilleMesh",hexpath(c,cz,w,h2),[(a*.85,b) for a,b in SECT],RC,C2,True)
                if inside((c+.0390,cz),C2): block("Trim",c+.0390,cz,.0062,.0076,RC,-.0018,.040,C2,.0014,True)
                for q_ in (1,-1):
                    if inside((c+.0390,cz+q_*pz*.36),C2): block("GrilleMesh",c+.0390,cz+q_*pz*.40,.0024,.0100,RC,.0050,.042,C2,.0008,True)
        ZZ=np.linspace(z0+.012,z1-.006,9); B_=[]     # tall air blade at the outer end, turned into the wheel
        for z in ZZ: b=clampin((x1+.1,z),C)[0]; a=min(xb,b-.004); m=(a+b)/2; B_.append([(a,Y(a,z)+.066,z),(a,Y(a,z)+.0190,z),(a+.0035,Y(a,z)+.0165,z),(m,Y(m,z)+.0195,z),(b,Y(b,z)+.0290,z)])
        bm=loft(B_,False,False,False); bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,32)
        c=Vector((xb-.026,RC(xb-.026,z1-.058)-.0020,z1-.058)); ax=Vector((.45,-1,0)).normalized(); add_bm("Trim",lathe(c-ax*.030,ax,[(.0120,0),(.0120,.0330),(.0104,.0350),(.0078,.0350),(.0070,.0338),(0,.0342)],16),True,35)   # parking sensor
# headlamp insides
tag("d_headlamp"); _sr=skinr(SF)
def lp(x,y,l=0.): r=_sr(x*.0025,.10+(379-y)*.0025); return np.array(SF.pos(np.array(x*.0025),np.array(.10+(379-y)*.0025),np.array(r+l)))
def ln_(x,y): a=lp(x+2,y)-lp(x-2,y); b=lp(x,y-2)-lp(x,y+2); n=np.cross(a,b); n=n if n[1]<0 else -n; return n/np.linalg.norm(n)
def onl(x,y,l): return lp(x,y)+ln_(x,y)*l
def lstrip(part,C0,C1,n,l0,l1,ang=40):
    def rs(C): C=np.array(C,float); t=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; q=np.linspace(0,t[-1],n); return np.stack([np.interp(q,t,C[:,k]) for k in (0,1)],1)
    R=[[onl(*a,l0),onl(*a,l1),onl(*b,l1),onl(*b,l0)] for a,b in zip(rs(C0),rs(C1))]; add_bm(part,loft(R),True,ang)
lstrip("Headlights",[(206,162.0),(229,172.4),(258,183.0),(284,182.2),(316,178.6)],[(209,160.0),(231,169.8),(259,180.2),(284,179.4),(317,176.0)],14,-.0108,-.0060)      # light line along the lower edge
for r_ in range(3):         # pixel lights in the lower corner, three rows of five
    for c in range(5):
        x=322+c*9.6-r_*1.8; y=184.0+r_*5.2-c*.55
        if x+7.2>411-(y-150)*.95: continue
        lstrip("Headlights",[(x,y+3.4),(x+7.0,y+3.0)],[(x+1.2,y),(x+8.2,y-.4)],2,-.0108,-.0062)
lstrip("Amber",[(300,143.2),(350,138.4),(402,133.8)],[(300,141.4),(350,136.6),(402,132.0)],8,-.0108,-.0072)
for x,y,r in ((262,166.5,.0165),(306,162.5,.0215),(356,158.5,.0215)):
    n=Vector(ln_(x,y)); c=Vector(onl(x,y,-.0112)); add_bm("Chrome",lathe(c,n,[(r,0),(r,.0042),(r-.0022,.0052),(r-.0044,.0038)],20),True,35); add_bm("Screens",lathe(c,n,[(r-.0042,.0036),(r*.62,.0062),(r*.3,.0074),(0,.0078)],16),True,50); add_bm("GrilleMesh",lathe(c,n,[(r+.0052,-.001),(r+.0046,.0020),(r+.0032,.0020),(r+.0024,.0004)],24),True,40)
for xa,xb,y in ((276,289,164.5),(322,340,160.5),(372,386,156.5)):
    for x in np.linspace(xa,xb,4): lstrip("GrilleMesh",[(x,y+7),(x+.9,y+7)],[(x+1.2,y-7),(x+2.1,y-7)],2,-.0112,-.0078,25)
