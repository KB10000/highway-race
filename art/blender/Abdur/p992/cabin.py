# A91 cabin: two one-piece sport seats with red piping, dash, screen, console, door cards, cargo deck. Sized from the measured reference.
XS=.345; OFF=Vector((0,0,0)); _ab=add_bm
def add_bm(part,bm,mirror=False,angle=32):
    if OFF.length: bmesh.ops.translate(bm,vec=OFF,verts=bm.verts[:])
    _ab(part,bm,mirror,angle)
fl=max(PD["pillar"]["loops"],key=lambda l:np.ptp(l[:,1]))
def belt(y):
    z=[]
    for a,b in zip(fl,np.roll(fl,-1,0)):
        if (a[1]-y)*(b[1]-y)<=0 and abs(a[1]-b[1])>1e-6: z.append(a[2]+(b[2]-a[2])*(y-a[1])/(b[1]-a[1]))
    return min(z) if z else .88
def beltz(y): return belt(min(max(y,-.45),1.10))
def inner(y,z=None): y=min(max(y,-.55),.60); return (outx(y,beltz(y)-.03 if z is None else z) or .80)-.012
def rbox(c,s,r=.008,part="Interior",ang=32,rot=None):
    """Box with rounded edges along its long faces."""
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); 
    for v in bm.verts: v.co=Vector((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))
    if r: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=min(r,min(s)*.45),segments=1,affect="EDGES",profile=.5)
    if rot: bmesh.ops.transform(bm,matrix=Matrix.Rotation(rot,4,"X"),verts=bm.verts[:])
    bmesh.ops.translate(bm,vec=Vector(c),verts=bm.verts[:]); add_bm(part,bm,False,ang)
UF=(-1,-.95,-.80,-.62,-.565,-.51,0,.51,.565,.62,.80,.95,1); UB=(.94,0,-.94)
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
        add_bm("Accent",bm,False,60)
def lerp(t,xs,ys_): return float(np.interp(t,xs,ys_))
def soft(t,xs,ys_): return float(np.mean([np.interp(np.clip(t+q,0,1),xs,ys_) for q in (-.16,-.12,-.08,-.04,0,.04,.08,.12,.16)]))
SX,SY=zip(*spl([(0,.90),(.15,.975),(.45,1.),(.70,.945),(.86,.855),(.95,.74),(1.,.60)],60))
def backrest(cx,hw,p0,p1,bol,deep=1.,pleats=3):
    T=Vector((0,p1[0]-p0[0],p1[1]-p0[1])); L_=T.length; T/=L_; ny,nz=-T.z,T.y; S=[0,.03,.10]+[.10+.62*(i+1)/(2*pleats) for i in range(2*pleats)]+[.80,.88,.94,.98,1.]; rows=[]
    for i,s in enumerate(S):
        wk=float(np.interp(s,SX,SY)); cap=lerp(s,[0,.03,.10,.86,.94,.98,1],[.45,.80,1,1,.82,.55,.20]); pl=(-.009 if 3<=i<3+2*pleats and (i-3)%2==0 else .002) if .08<s<.75 else 0
        rows.append((p0[0]+T.y*L_*s,p0[1]+T.z*L_*s,ny,nz,wk,(.062+.012*math.exp(-((s-.30)/.16)**2))*cap*deep,.050*cap*deep,soft(s,[0,.1,.5,.95,1],[.8,1,.95,.15,0]),pl))
    pillow(cx,hw,rows,bol)
def cushion(cx,hw,y0,y1,z0,z1,bol,top=.072,bot=.080,pleats=2):
    S=[0,.02,.07,.14]+[.14+.70*(i+1)/(2*pleats) for i in range(2*pleats)]+[.93,1.]; rows=[]
    for i,s in enumerate(S):
        cap=lerp(s,[0,.02,.07,.14,.93,1],[.25,.62,.90,1,.95,.5]); pl=(-.009 if 4<=i<4+2*pleats and (i-4)%2==0 else .002) if .12<s<.88 else 0
        rows.append((y0+(y1-y0)*s,z0+(z1-z0)*s,0,1,lerp(s,[0,.07,.3,1],[.90,.97,1,.97]),top*cap,bot*cap,lerp(s,[0,.2,.8,1],[.3,1,1,.6]),pl))
    pillow(cx,hw,rows,bol)
def headrest(cx,y,z,w=.125,h=.080,d=.046):
    R=[]
    for t in (-1,-.92,-.6,0,.6,.92,1):
        e=max(.40,(1-abs(t)**5)**.45); R.append([(cx+w*t,y+d*e*math.copysign(abs(math.cos(a))**.75,math.cos(a))+.12*h*math.sin(a),z+h*(.55+.45*e)*math.copysign(abs(math.sin(a))**.75,math.sin(a))) for a in np.linspace(0,2*pi,12,False)])
    add_bm("Interior",loft(R),False,62)
OFF=Vector((0,-.215,-.005))
# seats: long shell back with the headrest built in, tall shoulder wings
for s in (1,-1):
    cushion(s*XS,.245,-.005,.480,.395,.372,.040); backrest(s*XS,.240,(.545,.400),(.700,1.095),.052)
    R=[]   # shell headrest block with the two belt slots
    for z,w,d in ((1.030,.150,.030),(1.060,.140,.038),(1.110,.118,.038),(1.140,.098,.026)): y=.700+(z-1.095)*.22; R.append([(s*XS+a*w,y-b*d,z) for a,b in ((-1,-.5),(-.9,.7),(-.5,1.1),(.5,1.1),(.9,.7),(1,-.5),(.8,-1),(-.8,-1))])
    add_bm("Interior",loft(R),False,50)
    for q in (-.062,.062): rbox((s*XS+q,.655,1.010),(.052,.018,.030),.004,"Screens",30,.2)
    for q in (-.17,.17): rbox((s*XS+q,.255,.265),(.03,.44,.05),0,"Trim")
    rbox((s*(XS+.250),.240,.340),(.014,.380,.060),.004,"Trim"); rbox((s*(XS-.255),.440,.440),(.014,.030,.090),.003,"Accent")
OFF=Vector((0,0,0))
rbox((0,-.05,.215),(1.46,1.46,.02),0,"Trim")   # floor
OFF=Vector((0,.075,-.062))
# dash pad + lower dash, lofted across the car
def dash(x):
    a=abs(x)/.70; k=.060*a*a; zt=-.030*a*a
    D=[(-.90+k,.880+zt),(-.80+k,.962+zt),(-.66+k,.990+zt),(-.555+k,.985+zt),(-.505+k,.962+zt),(-.488+k,.915+zt),(-.492+k,.838),(-.478+k,.826),(-.478+k,.800),(-.496+k,.790),(-.470+k,.700),(-.520+k,.600),(-.66,.570),(-.90+k,.570)]
    return [(y-(.036 if .17<x<.58 and 3<=i<=6 else 0),z) for i,(y,z) in enumerate(D)]   # recess for the instruments
xd=[.665,.650,.58,.45,.30,.15,0,-.15,-.30,-.45,-.58,-.650,-.665]
add_bm("Trim",loft([[(x,y+(.012 if abs(x)>.66 else 0),z-(.010 if abs(x)>.66 else 0)) for y,z in dash(x)[:7]] for x in xd]),False,38)
add_bm("Interior",loft([[(x,y+(.012 if abs(x)>.66 else 0),z-(.010 if abs(x)>.66 else 0)) for y,z in dash(x)[6:]] for x in xd]),False,38)
def dy(x,i): return dash(x)[i][0]
for s in (1,-1):   # metal strip and end vents
    R=[]
    for x in np.linspace(.175,.640,6): y=dy(x,7); R.append([(s*x,y-.004,.805),(s*x,y+.004,.805),(s*x,y+.004,.821),(s*x,y-.004,.821)])
    add_bm("InteriorTrim",loft(R),False,30)
def vent(x,z,w,h,y):
    rbox((x,y+.002,z),(w,.014,h),.003,"InteriorTrim"); rbox((x,y+.007,z),(w-.012,.008,h-.012),0,"Screens")
    for k in (-1,0,1): rbox((x,y+.0115,z+k*h*.22),(w-.016,.004,.003),0,"InteriorTrim")
for s in (1,-1): vent(s*.590,.872,.100,.052,dy(.59,6)+.002)
# instrument hood with three dials
wx=XS-.028
R=[]
for t in (-1,-.97,-.9,-.75,-.5,-.25,0,.25,.5,.75,.9,.97,1):
    x=wx+.190*t; h=.058*math.sqrt(max(0,1-(t*.97)**2)); e=max(.12,(1-abs(t)**5)**.5); R.append([(x,-.585+(y+.585)*e,z) for x,y,z in ((x,-.640,.955),(x,-.640,.968+h*.8),(x,-.500,.966+h),(x,-.482,.960+h*.93),(x,-.494,.950+h*.85),(x,-.560,.940))])
add_bm("Trim",loft(R),False,50)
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
# wide touch screen set into the dash, chrono clock on top
rbox((0,-.4835,.868),(.300,.016,.112),.005,"Trim",30,.10); rbox((0,-.4735,.868),(.280,.005,.096),0,"Screens",30,.10)
for k_,(a_,b_,w_) in enumerate(((-.085,.020,.085),(-.085,-.018,.085),(.045,.004,.130))): rbox((a_,-.4702+.10*b_*-1,.868+b_),(w_,.002,.0022),0,"InteriorTrim",30,.10)
CK=(0,-.600,1.004); add_bm("Trim",lathe(CK,(0,1,.35),[(.020,-.050),(.036,-.028),(.040,-.004),(.038,.006),(.033,.004)],20,True,False),False,50); add_bm("Screens",lathe(CK,(0,1,.35),[(.0335,.002),(.010,.003)],20,False,True),False,30)
for q in range(12):
    a_=2*pi*q/12; A_=Vector((0,1,.35)).normalized(); X_=Vector((1,0,0)); Y_=A_.cross(X_); e_=X_*math.cos(a_)+Y_*math.sin(a_); g_=A_.cross(e_); C_=Vector(CK)+A_*.0042; bm=BM(); f=bm.faces.new([bm.verts.new(C_+e_*r+g_*w) for r,w in ((.023,-.0012),(.023,.0012),(.029,.0012),(.029,-.0012))]); f.normal_update()
    if f.normal.dot(A_)<0: f.normal_flip()
    add_bm("InteriorTrim",bm,False)
def stackz(z): return -.474+(.840-z)*.30
R=[]
for z in (.806,.760,.680,.600,.545):
    y=stackz(z); w=.132 if z>.62 else .118; R.append([(-w,y-.07,z),(-w,y-.006,z),(-w+.008,y,z),(w-.008,y,z),(w,y-.006,z),(w,y-.07,z)])
add_bm("Interior",loft(R),False,30)
for z,h in ((.660,.046),): rbox((0,stackz(z)+.002,z),(.228,.010,h),.002,"Screens",30,.29)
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
C=Vector((wx,-.300,.850)); N_=Vector((0,1,.46)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
R=[]; RR=.178
for i in range(28):
    a=2*pi*i/28; rr=RR*(.965 if abs(a-1.5*pi)<.5 else 1); e=ux*math.cos(a)+uy*math.sin(a); g=.0165
    R.append([tuple(C+e*(rr+g*math.cos(b))+N_*g*math.sin(b)) for b in np.linspace(0,2*pi,6,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
hubp=[(-.078,.040),(-.060,.058),(.060,.058),(.078,.040),(.070,-.025),(.032,-.070),(-.032,-.070),(-.070,-.025)]
hp=spl(hubp+[hubp[0]],25)[:-1]
add_bm("Interior",loft([[P_(x*k,y*k,n) for x,y in hp] for k,n in ((.90,-.040),(1,-.030),(1,-.010),(.96,-.001),(.86,.005))]),False,50)
for s in (1,-1): add_bm("InteriorTrim",loft([[P_(s*x,y,n) for y,n in ((h0,-.018),(h1,-.018),(h1,-.004),(h0,-.004))] for x,h0,h1 in ((.070,-.018,.040),(.168,.000,.030))]),False,30)
add_bm("InteriorTrim",loft([[P_(x,y,n) for x,n in ((-w,-.018),(w,-.018),(w,-.004),(-w,-.004))] for y,w in ((-.064,.026),(-.168,.034))]),False,30)
add_bm("Interior",loft([[tuple(C-N_*d+ux*.045*math.cos(a)+uy*(.040*math.sin(a)-.01)) for a in np.linspace(0,2*pi,12,False)] for d in (.030,.215)]),False,40)
for s in (1,-1): rbox(C-N_*.075+ux*s*.105+uy*.015,(.115,.014,.014),.003)
badge(C+N_*.0065+uy*.004,N_,uy,.021,t=.0016,lift=.002,full=False)
# pedals
for q,w in ((.085,.045),(-.030,.075)): rbox((wx-q,-.745,.43),(w,.016,.090),.003,"InteriorTrim",30,-.35)
rbox((wx+.145,-.735,.395),(.055,.016,.150),.003,"Trim",30,-.70)   # foot rest
for q,r,n in ((-.112,.044,9),(0,.056,13),(.112,.044,9)):   # dial marks
    bm=BM(); A_=Vector((0,1,.15)).normalized(); X_=Vector((1,0,0)); Y_=A_.cross(X_).normalized(); Y_=Y_ if Y_.z>0 else -Y_; C_=Vector((wx+q,-.479,.931))+A_*.0035
    for i in range(n):
        a=math.radians(225-270*i/(n-1)); e=-X_*math.cos(a)+Y_*math.sin(a); g=A_.cross(e).normalized(); w=.0013 if i%2 else .0020; f=bm.faces.new([bm.verts.new(C_+e*rr+g*ww) for rr,ww in ((r*.72,-w),(r*.72,w),(r*.84,w),(r*.84,-w))]); f.normal_update()
        if f.normal.dot(A_)<0: f.normal_flip()
    add_bm("InteriorTrim",bm,False,5)
for s in (1,-1):   # wheel buttons
    for k in (0,1): add_bm("Screens",loft([[P_(s*x,y+.016*k-.004,n) for y,n in ((.001,-.0035),(.013,-.0035),(.013,-.0005),(.001,-.0005))] for x in (.088,.122)]),False,20)
rbox((0,-.880,.60),(1.24,.012,.60),0)
add_bm("Trim",loft([[(x,-.640,.270),(x,-.640,.275),(x,-.868,.500),(x,-.874,.500)] for x in (-.700,.700)]),False,20)
for s in (1,-1): rbox((s*.712,-.760,.545),(.016,.290,.560),.004)
rbox((0,-.5255,.9865),(.150,.004,.004),0,"Accent",30,-.12)
OFF=Vector((0,0,0))
# door cards
for s in (1,-1):
    y0,y1=-.430,.500; yy=np.linspace(y0,y1,8); R=[]
    for y in yy: b=beltz(y)-.018; x=inner(y)-.028; R.append([(s*(x+.004),y,.27),(s*(x-.030),y,.27),(s*(x-.036),y,.46),(s*(x-.030),y,.64),(s*(x-.012),y,b-.03),(s*(x-.006),y,b),(s*(x+.004),y,b)])
    add_bm("Interior",loft(R),False,35); ym=y0+.14; R=[]
    for y in np.linspace(ym,y1-.05,7): x=inner(y)-.064; R.append([(s*x,y,.700),(s*(x-.005),y,.702),(s*(x-.005),y,.712),(s*x,y,.714)])
    add_bm("Accent",loft(R),False,30); R=[]
    for y,w in ((ym+.04,.020),(ym+.10,.062),((ym+y1)/2,.070),(y1-.06,.060)): x=inner(y)-.056; R.append([(s*x,y,.555),(s*(x-w),y,.580),(s*(x-w),y,.608),(s*(x-w+.012),y,.618),(s*x,y,.618)])
    add_bm("Interior",loft(R),False,35)
    y=ym+.05; x=inner(y)-.058; rbox((s*(x-.010),y,.665),(.018,.085,.016),.004,"InteriorTrim")
    y=ym+.01; x=inner(y)-.062; _ab("Screens",lathe((s*x,y,.400),(-s,0,0),[(.062,-.004),(.062,.004),(.052,.006)],18,False,True),False,40)
    for k in range(2 if s>0 else 1): y=ym+.13+.055*k; x=inner(y)-.094; rbox((s*x,y,.6205),(.026,.040,.005),.001,"Screens")
    # belt from the pillar
    x0=(outx(.56,1.06) or .66)-.060; R=[]
    for z in (.30,.60,.85,.97,1.06): x=float(np.interp(z,[.30,.85,1.06],[.690,.680,x0])); R.append([(s*x,.520,z),(s*x,.566,z),(s*(x+.002),.566,z),(s*(x+.002),.520,z)])
    add_bm("Accent",loft(R),False,30)
# two small rear seats, parcel shelf
for s in (1,-1):
    rbox((s*.290,.760,.420),(.400,.330,.110),.030,"Interior",60); rbox((s*.290,.960,.660),(.400,.090,.440),.030,"Interior",60,-.28)
rbox((0,.760,.440),(.150,.380,.100),.014); rbox((0,1.075,.600),(1.10,.020,.62),.004)
rbox((0,.620,.330),(1.12,.020,.220),0)
for s in (1,-1): rbox((s*.545,.840,.560),(.040,.480,.560),.012)
R=[]
for y,w,z in ((.985,.50,.900),(1.10,.49,.915),(1.30,.46,.925),(1.50,.44,.925),(1.62,.43,.925)): R.append([(-w,y,z-.012),(w,y,z-.012),(w,y,z),(-w,y,z)])
add_bm("Interior",loft(R),False,30)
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
lining("roof",lambda c:True); lining("quarter",lambda c:c[2]>1.02 and c[1]<1.40 and c[1]>-.30)
h=SKIN.ray_cast(Vector((0,-.300,.9)),Vector((0,0,1)))[0]; zr=(h.z if h else 1.2)
rbox((0,-.235,zr-.062),(.220,.026,.058),.008); rbox((0,-.2205,zr-.062),(.202,.004,.044),0,"Screens"); rbox((0,-.262,zr-.030),(.018,.018,.040),0)
