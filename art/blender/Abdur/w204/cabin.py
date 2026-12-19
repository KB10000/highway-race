# W204 cabin, sized from the measured reference: seats, dash, dials, stack, console, door cards, lining.
XS=.404   # seat and wheel centre line
def beltz(y): return belt(min(max(y,ys[0]),ys[-1]))
def inner(y,z=None):
    y=min(max(y,-.60),1.28); return (outx(y,beltz(y)-.03 if z is None else z) or .80)
def rbox(c,s,r=.008,part="Interior",ang=32,rot=None):
    """Box with rounded edges along its long faces."""
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); 
    for v in bm.verts: v.co=Vector((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))
    if r: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=min(r,min(s)*.45),segments=1,affect="EDGES",profile=.5)
    if rot: bmesh.ops.transform(bm,matrix=Matrix.Rotation(rot,4,"X"),verts=bm.verts[:])
    bmesh.ops.translate(bm,vec=Vector(c),verts=bm.verts[:]); add_bm(part,bm,False,ang)
def seat(cx,hw,y0,prof_f,prof_b,ztop,bol,xs):
    """prof_f: front/top line from the cushion nose up the backrest; prof_b: back line down again."""
    rings=[]
    for t in xs:
        a=abs(t); edge=max(0,(a-.86)/.14); b=bol*max(0,min(1,(a-.48)/.22))*(1-.75*edge); ring=[]
        for k,(y,z,ny,nz) in enumerate(prof_f):
            w=1-.55*max(0,z-(ztop-.22))/.22*.45
            ring.append((cx+hw*t*w,y0+y+ny*(b-.020*edge),z+nz*(b-.020*edge)))
        for y,z in prof_b:
            w=1-.55*max(0,z-(ztop-.22))/.22*.45; ring.append((cx+hw*t*w,y0+y-.012*edge,z))
        rings.append(ring)
    add_bm("Interior",loft(rings),False,48)
FR=[(-.245,.36,-1,0),(-.255,.45,-1,0),(-.235,.505,-.6,.8),(-.15,.527,0,1),(.02,.520,0,1),(.17,.500,0,1),(.245,.515,-.6,.7),(.285,.60,-1,.1),(.318,.72,-1,0),(.352,.85,-1,0),(.388,.97,-1,0),(.415,1.045,-.8,0)]
BK=[(.455,1.065),(.505,1.035),(.485,.86),(.452,.66),(.415,.48),(.36,.37),(.05,.345)]
XT=(-1,-.93,-.80,-.64,-.50,-.22,.22,.50,.64,.80,.93,1)
def headrest(cx,y,z,w=.125,h=.085,d=.045):
    R=[]
    for t in (-1,-.86,-.4,.4,.86,1):
        e=1 if abs(t)<.5 else (.90 if abs(t)<.9 else .62)
        R.append([(cx+w*t,y+d*math.cos(a)*(e if e<.7 else 1)+.10*h*math.sin(a),z+h*e*math.sin(a)) for a in np.linspace(0,2*pi,12,False)])
    add_bm("Interior",loft(R),False,60)
for s in (1,-1):
    seat(s*XS,.252,0,FR,BK,1.065,.042,XT); headrest(s*XS,.470,1.150)
    for q in (-.05,.05): add_bm("InteriorTrim",lathe((s*XS+q,.462,1.04),(0,.06,1),[(.006,0),(.006,.05)],6))
    for q in (-.17,.17): rbox((s*XS+q,.06,.322),(.03,.44,.03),0,"Trim")
# rear bench: one moulded piece with three places
RF=[(.655,.36,-1,0),(.650,.46,-1,0),(.675,.500,-.6,.8),(.78,.512,0,1),(.95,.492,0,1),(1.06,.495,0,1),(1.10,.55,-.8,.4),(1.145,.70,-1,0),(1.20,.86,-1,0),(1.245,.965,-.8,.3)]
RB=[(1.30,.975),(1.335,.955),(1.28,.70),(1.24,.36)]
rings=[]
for t in np.linspace(-1,1,19):
    x=.572*t; a=abs(x); e=max(0,(a-.52)/.052); b=.026*(max(0,1-abs(a-.19)/.05)+max(0,min(1,(a-.46)/.05))*(1-e))
    rings.append([(x,y+ny*(b-.02*e),z+nz*(b-.02*e)) for y,z,ny,nz in RF]+[(x,y,z) for y,z in RB])
add_bm("Interior",loft(rings),False,48)
for x in (-.36,0,.36): headrest(x,1.285,1.040 if x else 1.020,.115,.065,.040)
R=[]
for x in np.linspace(-.60,.60,7):
    ye=1.64-.10*(x/.6)**2; R.append([(x,1.30,.950),(x,1.30,.965),(x,ye,.965),(x,ye,.950)])
add_bm("Interior",loft(R),False,30)
# floor, firewall
rbox((0,.10,.285),(1.50,1.90,.02),0); 
for y0,y1,xw in ((-.985,-.80,.60),): rbox((0,(y0+y1)/2-.0,.60),(1.16,.02,.62),0)
# dash pad + lower dash, lofted across the car
def dash(x):
    a=abs(x)/.70; k=.045*a*a; zt=-.030*a*a
    return [(-.90+k,.880+zt),(-.80+k,.962+zt),(-.66+k,.990+zt),(-.555+k,.985+zt),(-.505+k,.962+zt),(-.488+k,.915+zt),(-.492+k,.838),(-.478+k,.826),(-.478+k,.800),(-.496+k,.790),(-.470+k,.700),(-.520+k,.600),(-.66,.570),(-.90+k,.570)]
xd=[.70,.685,.60,.45,.30,.15,0,-.15,-.30,-.45,-.60,-.685,-.70]
add_bm("Interior",loft([[(x,y+(.012 if abs(x)>.69 else 0),z-(.010 if abs(x)>.69 else 0)) for y,z in dash(x)] for x in xd]),False,38)
def dy(x,i): return dash(x)[i][0]
for s in (1,-1):   # metal strip and end vents
    R=[]
    for x in np.linspace(.145,.672,6): y=dy(x,7); R.append([(s*x,y-.004,.805),(s*x,y+.004,.805),(s*x,y+.004,.821),(s*x,y-.004,.821)])
    add_bm("InteriorTrim",loft(R),False,30)
def vent(x,z,w,h,y):
    rbox((x,y+.002,z),(w,.014,h),.003,"InteriorTrim"); rbox((x,y+.007,z),(w-.012,.008,h-.012),0,"Screens")
    for k in (-1,0,1): rbox((x,y+.0115,z+k*h*.22),(w-.016,.004,.003),0,"InteriorTrim")
for s in (1,-1): vent(s*.610,.872,.105,.058,dy(.61,6)+.002)
# instrument hood with three dials
wx=XS-.028
R=[]
for t in np.linspace(-1,1,11):
    x=wx+.190*t; h=.058*math.sqrt(max(0,1-(t*.97)**2)); R.append([(x,-.640,.955),(x,-.640,.968+h*.8),(x,-.500,.966+h),(x,-.482,.960+h*.93),(x,-.494,.950+h*.85),(x,-.560,.940)])
add_bm("Interior",loft(R),False,50)
bm=BM(); P=[]
for i in range(24):
    a=2*pi*i/24; P.append(bm.verts.new((wx+.172*math.cos(a),-.4805+.010*math.sin(a)*-1,.930+.066*math.sin(a))))
f=bm.faces.new(P); f.normal_update(); 
if f.normal.y<0: f.normal_flip()
add_bm("Screens",bm)
for q,r in ((-.112,.044),(0,.056),(.112,.044)):
    C=(wx+q,-.479,.931); A_=(0,1,.15); add_bm("InteriorTrim",lathe(C,A_,[(r,-.004),(r,.005),(r-.004,.006),(r-.006,-.002)],24),False,50)
    add_bm("Interior",lathe(C,A_,[(r*.30,.001),(r*.30,.004)],14,False,True),False,30)
    n_=Vector((math.sin(-.7),0,math.cos(-.7))); p=Vector(C)+Vector((0,.004,0)); add_bm("InteriorTrim",loft([[tuple(p+Vector((n_.z*w,d_,-n_.x*w))+n_*l) for w,d_ in ((-.0015,0),(.0015,0),(.0015,.002),(-.0015,.002))] for l in (.004,r*.82)]))
# screen on the dash top, centre stack
rbox((0,-.530,.982),(.215,.060,.092),.010,"Interior",30,-.12); rbox((0,-.4995,.986),(.176,.006,.066),0,"Screens",30,-.12)
def stackz(z): return -.474+(.840-z)*.30
R=[]
for z in (.895,.840,.760,.680,.600,.545):
    y=stackz(z); w=.132 if z>.62 else .118; R.append([(-w,y-.07,z),(-w,y-.006,z),(-w+.008,y,z),(w-.008,y,z),(w,y-.006,z),(w,y-.07,z)])
add_bm("InteriorTrim",loft(R),False,30)
for s in (1,-1): vent(s*.060,.862,.104,.050,stackz(.862)+.003)
for z,h in ((.792,.052),(.655,.040)): rbox((0,stackz(z)+.002,z),(.228,.010,h),.002,"Screens",30,.29)
for q in (-.092,.092): add_bm("InteriorTrim",lathe((q,stackz(.655)+.006,.655),(0,1,.3),[(.017,0),(.016,.013),(.013,.015)],16,False,True),False,40)
add_bm("InteriorTrim",lathe((0,stackz(.735)+.001,.735),(0,1,.3),[(.013,0),(.012,.012)],14,False,True),False,40)
for q in (-.092,-.066,-.040,.040,.066,.092): rbox((q,stackz(.735)+.002,.735),(.021,.006,.015),0,"Screens",30,.29)
# console, selector, armrest
R=[]
for y,z,w in ((-.46,.590,.112),(-.36,.560,.112),(-.20,.530,.106),(.05,.515,.100),(.44,.515,.098)): R.append([(-w,y,.295),(-w,y,z-.010),(-w+.010,y,z),(w-.010,y,z),(w,y,z-.010),(w,y,.295)])
add_bm("Interior",loft(R),False,30)
rbox((0,-.215,.536),(.150,.250,.010),.002,"InteriorTrim",30,-.12)
add_bm("Interior",lathe((0,-.215,.538),(0,.05,1),[(.042,0),(.030,.022),(.012,.040),(.010,.085)],14),False,40)
add_bm("InteriorTrim",lathe((0,-.208,.620),(0,.05,1),[(.012,0),(.021,.014),(.023,.034),(.016,.050),(.004,.054)],14,False,True),False,50)
for q in (-.040,.040): add_bm("Screens",lathe((q,-.030,.5215),(0,0,1),[(.033,0),(.033,.003)],16,False,True))
rbox((0,.265,.565),(.176,.320,.090),.016)
# steering wheel
C=Vector((wx,-.283,.905)); N_=Vector((0,1,.46)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
R=[]; RR=.178
for i in range(36):
    a=2*pi*i/36; rr=RR*(.965 if abs(a-1.5*pi)<.5 else 1); e=ux*math.cos(a)+uy*math.sin(a); g=.0165
    R.append([tuple(C+e*(rr+g*math.cos(b))+N_*g*math.sin(b)) for b in np.linspace(0,2*pi,8,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Interior",bm,False,70)
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
hubp=[(-.078,.040),(-.060,.058),(.060,.058),(.078,.040),(.070,-.025),(.032,-.070),(-.032,-.070),(-.070,-.025)]
add_bm("Interior",loft([[P_(x*k,y*k,n) for x,y in hubp] for k,n in ((.90,-.040),(1,-.030),(1,-.006),(.88,.006))]),False,35)
for s in (1,-1): add_bm("InteriorTrim",loft([[P_(s*x,y,n) for y,n in ((h0,-.018),(h1,-.018),(h1,-.004),(h0,-.004))] for x,h0,h1 in ((.070,-.018,.040),(.168,.000,.030))]),False,30)
add_bm("InteriorTrim",loft([[P_(x,y,n) for x,n in ((-w,-.018),(w,-.018),(w,-.004),(-w,-.004))] for y,w in ((-.064,.026),(-.168,.034))]),False,30)
star(C+N_*.0075+uy*.004,N_,.020,.003,.003,"Chrome",(.021,.0245,.004))
add_bm("Interior",loft([[tuple(C-N_*d+ux*.045*math.cos(a)+uy*(.040*math.sin(a)-.01)) for a in np.linspace(0,2*pi,12,False)] for d in (.030,.215)]),False,40)
for s in (1,-1): rbox(C-N_*.075+ux*s*.105+uy*.015,(.115,.014,.014),.003)
# pedals
for q,w in ((.085,.045),(-.030,.075)): rbox((wx-q,-.745,.43),(w,.016,.090),.003,"InteriorTrim",30,-.35)
# door cards: follow the inside of each door
for s in (1,-1):
    for y0,y1 in ((-.60,.328),(.412,.975)):
        yy=np.linspace(y0,y1,7); R=[]
        for y in yy:
            b=beltz(y)-.016; x=inner(y)-.030; R.append([(s*(x+.004),y,.31),(s*(x-.030),y,.31),(s*(x-.034),y,.50),(s*(x-.030),y,.70),(s*(x-.012),y,b-.03),(s*(x-.006),y,b),(s*(x+.004),y,b)])
        add_bm("Interior",loft(R),False,35)
        R=[];ym=y0+.16
        for y in np.linspace(ym,y1-.03,6): x=inner(y)-.066; R.append([(s*x,y,.760),(s*(x-.005),y,.762),(s*(x-.005),y,.784),(s*x,y,.786)])
        add_bm("InteriorTrim",loft(R),False,30)
        R=[]
        for y,w in ((ym+.04,.020),(ym+.10,.062),((ym+y1)/2,.070),(y1-.05,.066)): x=inner(y)-.056; R.append([(s*x,y,.615),(s*(x-w),y,.640),(s*(x-w),y,.668),(s*(x-w+.012),y,.678),(s*x,y,.678)])
        add_bm("Interior",loft(R),False,35)
        y=ym+.02; x=inner(y)-.060; rbox((s*(x-.010),y,.735),(.018,.085,.016),.004,"InteriorTrim")
        y=ym-.02; x=inner(y)-.061; add_bm("Screens",lathe((s*x,y,.42),(-s,0,0),[(.062,-.004),(.062,.004),(.052,.006)],18,False,True),False,40)
# headlining and inner pillars: the roof and upper side seen from inside
def lining(n,keep,off=.013):
    d=PD[n]; v=np.array(d["v"]); nn=np.array(d["n"]); o=0; half=len(d["f"]); F_=[];acc=np.zeros_like(v); cnt=0
    for t in d["f"]:
        for i in t: acc[i]+=nn[o]; o+=1
    acc/=np.linalg.norm(acc,axis=1)[:,None]+1e-9
    surf=d["f"][:d["nsurf"]]; surf=[t for t in surf if keep(v[list(t)].mean(0))]
    gl=BVHTree.FromPolygons([Vector(p) for p in ms["Glass"].v],ms["Glass"].f); sv=v-acc*off
    tt=BVHTree.FromPolygons([Vector(p) for p in sv],surf); bad={a for a,_ in tt.overlap(gl)}; surf=[t for i,t in enumerate(surf) if i not in bad]
    us_=sorted({i for t in surf for i in t}); m={i:k for k,i in enumerate(us_)}
    ms["Lining"].add(v[us_]-acc[us_]*off,[tuple(-acc[i]) for t in surf for i in reversed(t)],[tuple(m[i] for i in reversed(t)) for t in surf],True)
lining("roof",lambda c:True); lining("quarter",lambda c:c[2]>.95 and -.95<c[1]<1.75)
# mirror and visors under the header
h=SKIN.ray_cast(Vector((0,-.20,.9)),Vector((0,0,1)))[0]; zr=(h.z if h else 1.38)
rbox((0,-.190,zr-.085),(.230,.028,.062),.008); rbox((0,-.1745,zr-.085),(.212,.004,.048),0,"Screens"); rbox((0,-.190,zr-.042),(.018,.018,.036),0)
for s in (1,-1): 
    zz=min((SKIN.ray_cast(Vector((s*x,y,.9)),Vector((0,0,1)))[0] or Vector((0,0,1.4))).z for x in (.20,.54) for y in (-.19,-.05)); rbox((s*.37,-.12,zz-.032),(.34,.145,.012),.004)
