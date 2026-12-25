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

# front bucket seats, headrest in one piece with the back like the N seats
def bucket(cx):
    global SX,SY
    cushion(cx,.255,-.375,.170,.462,.436,.050,.075,.085); keep=SX,SY
    SX,SY=zip(*spl([(0,.90),(.10,.95),(.28,.93),(.42,.94),(.56,1.),(.65,.95),(.73,.74),(.81,.57),(.92,.465),(.97,.41),(1.,.32)],80))
    T=[0,.03,.10]+[.10+.50*(i+1)/6 for i in range(6)]+[.66,.71,.76,.80,.85,.90,.94,.97,.99,1.]; p0,p1=(.205,.475),(.430,1.250); q=Vector((0,p1[0]-p0[0],p1[1]-p0[1])); L_=q.length; q/=L_; ny,nz=-q.z,q.y; rows=[]
    for i,s_ in enumerate(T):
        cap=lerp(s_,[0,.03,.10,.90,.95,.98,1],[.45,.80,1,1,.88,.62,.25]); pl=.002 if .08<s_<.70 else 0
        d_=.060+.012*math.exp(-((s_-.28)/.15)**2)-.016*lerp(s_,[.60,.80,1],[0,1,1]); rows.append((p0[0]+q.y*L_*s_,p0[1]+q.z*L_*s_,ny,nz,float(np.interp(s_,SX,SY)),d_*cap,.046*cap,soft(s_,[0,.1,.45,.70,.80,1],[.8,1,.95,.35,0,0])*.060,pl))
    pillow(cx,.250,rows,1.0); SX,SY=keep
    def face(x,s_,l):   # point on the seat face, l above it
        i=float(np.interp(s_,T,range(len(T)))); a=int(min(i,len(T)-2)); t=i-a; r=[rows[a][k]*(1-t)+rows[a+1][k]*t for k in range(9)]; u=abs(x)/(.250*r[4]); d=r[5]*max(0,1-u**7)**.5+r[8]*(u<.52)
        if .60<u<.99: d+=r[7]*math.sin(pi*(u-.60)/.40)**.8
        return (cx+x,r[0]+ny*(d+l),r[1]+nz*(d+l))
    def strip(part,P): add_bm(part,loft([[face(x0,a,-.002),face(x1,b,-.002),face(x1,b,l),face(x0,a,l)] for x0,x1,a,b,l in P],True,True),False,40)
    strip("Screens",[(x,x,.745+.012*(abs(x)/.115)**2,.785-.010*(abs(x)/.115)**2,.0030) for x in (-.118,-.09,-.045,0,.045,.09,.118)])   # belt slot across the shoulders
    for k in range(3): strip("Screens",[(x,x,.66-.075*k-(x+.10)*.62,.695-.075*k-(x+.10)*.62,.0030) for x in (-.095,-.05,0,.05,.095)])   # slanted stripes
for s in (1,-1):
    bucket(s*XS)
    for q in (-.17,.17): rbox((s*XS+q,-.10,.330),(.03,.44,.03),0,"Trim")
    rbox((s*(XS+.264),-.110,.395),(.012,.380,.060),.004,"Trim"); rbox((s*(XS+.272),-.180,.405),(.006,.070,.018),.002,"InteriorTrim")
    rbox((s*(XS-.268),.135,.490),(.012,.030,.090),.003,"Trim")
# rear bench
for x,w in ((.365,.195),(-.365,.195),(0,.165)):
    cushion(x,w,.560,1.010,.470,.440,.016,.070,.070,1); backrest(x,w,(1.110,.520),(1.262,1.020),.018,.85,1)
for x in (-.365,0,.365): headrest(x,1.292,1.118 if x else 1.104,.112,.056,.036)
rbox((0,.860,.350),(1.12,.480,.060),.004)
add_bm("Interior",loft([[(x,1.150,.340),(x,1.312,.985),(x,1.324,.985),(x,1.162,.340)] for x in (-.560,.560)]),False,20)
SHELF=[(1.310,1.012,.575),(1.50,1.018,.560),(1.74,1.012,.520)]; add_bm("Interior",loft([[(-w,y,z-.015),(w,y,z-.015),(w,y,z),(-w,y,z)] for y,z,w in SHELF]),False,30)
rbox((0,.02,.285),(1.300,1.86,.02),0,"Trim")
for s in (1,-1): add_bm("Trim",loft([[(s*.652,y,.212),(s*.815,y,.212),(s*.800,y,.322),(s*.665,y,.322)] for y in (-.950,.960)]),False,20)   # sills close the floor edge
# dash: one low pad across the car, a thin dark band under it, soft lower half
def dash(x):
    a=abs(x)/.70; k=.055*a*a
    D=[(-1.010+k*1.6,.944),(-.90+k,.940),(-.76+k,.930),(-.665+k*.4,.905),(-.640+k*.3,.885),(-.632+k*.3,.862),(-.640+k*.3,.842),(-.622+k*.3,.835),(-.606+k*.2,.800),(-.600+k*.2,.750),(-.630+k*.2,.690),(-.690+k*.2,.610),(-.78,.575),(-.95+k,.575)]
    return D
xd=[.70,.685,.60,.45,.30,.15,0,-.15,-.30,-.45,-.60,-.685,-.70]; en=lambda x,q:q if abs(x)>.69 else 0
add_bm("Trim",loft([[(x,y-en(x,.010),z-en(x,.008)) for y,z in dash(x)[:7]] for x in xd]),False,38)
add_bm("Interior",loft([[(x,y-en(x,.010),z-en(x,.008)) for y,z in dash(x)[6:]] for x in xd]),False,38)
def fy(x,z): d=dash(x)[3:11]; return float(np.interp(-z,[-q[1] for q in d],[q[0] for q in d]))
# slim vent band: full width on the passenger side, outer vent for the driver
def vent(x,z,w,h):
    y=fy(x,z)+.004; rbox((x,y,z),(w,.012,h),.003,"InteriorTrim"); rbox((x,y+.005,z),(w-.010,.008,h-.010),0,"Screens")
    for k in (-1,1): rbox((x,y+.0095,z+k*h*.16),(w-.016,.004,.0025),0,"InteriorTrim")
R=[];xb=[.672,.60,.45,.30,.15,0,-.15,-.30,-.45,-.60,-.672]
def band(z0,z1,l0,l1,part): add_bm(part,loft([[(x,fy(x,z0)+l0,z0),(x,fy(x,z0)+l1,z0),(x,fy(x,z1)+l1,z1),(x,fy(x,z1)+l0,z1)] for x in xb]),False,30)
band(.793,.832,-.002,.0012,"Screens")
for z in (.791,.832): band(z,z+.0035,-.001,.008,"InteriorTrim" if z<.8 else "Trim")
for z in (.804,.818): band(z,z+.003,0,.006,"Trim")
for x in (.60,.20,-.02,-.60): rbox((x,fy(x,.812)+.006,.812),(.018,.012,.030),.002,"Trim")   # vent handles
# twin display panel: one long dark slab, driver part and centre part, on a low hood
wx=XS
def slab_(x0,x1,z0,z1,y0,y1,part,lean=.22,e=0):   # y0/y1 = face y at each end
    R=[]
    for x,y in ((x0,y0),(x1,y1)): R.append([(x,y-.022+e-(z-z0)*lean,z) if k in(0,3) else (x,y+e-(z-z0)*lean,z) for k,z in ((0,z0),(1,z0),(2,z1),(3,z1))])
    add_bm(part,loft(R),False,30)
slab_(.207,.535,.900,1.022,-.576,-.576,"Trim"); slab_(-.105,.207,.900,1.022,-.556,-.576,"Trim")
slab_(.200,.527,.908,1.015,-.5745,-.5745,"Screens",e=.0006); slab_(-.097,.200,.908,1.015,-.5550,-.5745,"Screens",e=.0006)
R=[]   # hood behind the driver display, falling away into the pad
for t in (-1,-.93,-.8,-.6,-.35,0,.35,.6,.8,.93,1):
    x=wx+.225*t-.02*(1-t*t); u=(1-abs(t)**3.2); h=.916+.112*u; b=.930; R.append([(x,-.900,.932),(x,-.800,b+.030*u),(x,-.715,b+.078*u),(x,-.650,h+.004),(x,-.636,h),(x,-.636,h-.010),(x,-.655,.895),(x,-.800,.895)])
add_bm("Trim",loft(R),False,50)
add_bm("Trim",loft([[(x,y-(.0 if x>.2 else (x-.2)*-.055),z) for y,z in ((-.634,.874),(-.592,.884),(-.580,.892),(-.584,.9005),(-.634,.9005))] for x in (.522,.36,.21,.05,-.107)]),False,30)   # ledge that carries the display
bm=BM()   # dial marks and bars drawn on the driver display
def onsc(x,z,y0=-.5745,e=.0012): return Vector((x,y0+e-(z-.912)*.22,z))
def tri(ps,part=bm):
    f=part.faces.new([part.verts.new(p) for p in ps]); f.normal_update(); f.normal.y<0 and f.normal_flip()
for cx_,r,n in ((wx-.085,.040,9),(wx+.085,.040,9)):
    for i in range(n):
        a=math.radians(220-260*i/(n-1)); c_,s_=math.cos(a),math.sin(a); w=.0012 if i%2 else .0020; tri([onsc(cx_+c_*q-s_*v,.962+s_*q+c_*v) for q,v in ((r*.76,-w),(r*.76,w),(r,w),(r,-w))])
    a=math.radians(200); c_,s_=math.cos(a),math.sin(a); tri([onsc(cx_+c_*q-s_*v,.962+s_*q+c_*v) for q,v in ((0,-.0022),(0,.0022),(r*.9,.0008),(r*.9,-.0008))])
for k in range(4): tri([onsc(wx+a_,z_) for a_,z_ in ((-.026,.932+k*.018),(.026-.010*(k%2),.932+k*.018),(.026-.010*(k%2),.937+k*.018),(-.026,.937+k*.018))])
def onc(x,z): return onsc(x,z,-.5550-.0195*(x+.097)/.297,.0014)
for z in (.984,.968,.952,.936): tri([onc(x,z+q) for x,q in ((-.080,0),(-.080+(.040 if z>.95 else .055),0),(-.080+(.040 if z>.95 else .055),.004),(-.080,.004))])
for a_,b_ in (((.000,.925),(.050,.950)),((.050,.950),(.085,.985)),((.050,.950),(.150,.935)),((.110,.941),(.130,1.000))):   # small road map
    e_=Vector((b_[0]-a_[0],0,b_[1]-a_[1])).normalized()*.0012; tri([onc(a_[0]-e_.z,a_[1]+e_.x),onc(b_[0]-e_.z,b_[1]+e_.x),onc(b_[0]+e_.z,b_[1]-e_.x),onc(a_[0]+e_.z,a_[1]-e_.x)])
add_bm("InteriorTrim",bm,False,5)
# climate row and start of the console
def cl(z): return fy(0,z)+.003
R=[]
for z,o in ((.775,.004),(.768,.030),(.715,.034),(.700,.004)): R.append([(-.150,fy(0,z)-.004,z),(.150,fy(0,z)-.004,z),(.146,-.600+o,z),(-.146,-.600+o,z)])
add_bm("Interior",loft(R),False,30)
def cl(z): return float(np.interp(z,[.715,.768],[-.566,-.570]))
for q in (-.094,.094): add_bm("InteriorTrim",lathe((q*1.22,cl(.742),.742),(0,1,0),[(.017,0),(.016,.013),(.013,.015)],16,False,True),False,40)
for q in (-.054,-.018,.018,.054): rbox((q,cl(.742)+.0015,.742),(.030,.003,.016),0,"Screens")
R=[]
for y,z,w in ((-.640,.665,.118),(-.52,.632,.116),(-.42,.612,.112),(-.28,.580,.106),(-.05,.565,.092),(.10,.560,.090),(.46,.552,.090)): R.append([(-w,y,.297),(-w,y,z-.010),(-w+.010,y,z),(w-.010,y,z),(w,y,z-.010),(w,y,.297)])
add_bm("Interior",loft(R),False,30)
def cz_(y): return float(np.interp(y,[-.64,-.52,-.42,-.28,-.05,.10,.46],[.665,.632,.612,.580,.565,.560,.552]))
R=[]
for y in (-.470,-.42,-.28,-.232): z=cz_(y); R.append([(-.078,y,z+.0005),(.078,y,z+.0005),(.076,y,z+.007),(-.076,y,z+.007)])
add_bm("Screens",loft(R),False,30)
gy=-.375; gz=cz_(gy)+.007   # six-speed lever: gaiter, stalk, knob
add_bm("Interior",lathe((.004,gy,gz),(0,.10,1),[(.046,0),(.034,.020),(.014,.040),(.010,.050)],14),False,40)
add_bm("InteriorTrim",lathe((.004,gy+.005,gz+.050),(0,.10,1),[(.007,0),(.007,.018),(.018,.022),(.024,.036),(.023,.052),(.014,.064)],16,False,True),False,50)
add_bm("Accents",lathe((.004,gy+.0114,gz+.1142),(0,.10,1),[(.0125,0),(.0125,.0015)],14,False,True),False,30)
for q in (-.036,.036): add_bm("Screens",lathe((q,-.130,cz_(-.13)+.0004),(0,0,1),[(.030,0),(.030,.003)],16,False,True))
rbox((0,.265,.608),(.160,.330,.092),.016)
for q in (-.058,.058): rbox((q,-.350,cz_(-.35)+.0095),(.018,.016,.005),0,"InteriorTrim")
# grab bar on the passenger side of the console
R=[]
for y,z,t in ((-.600,.770,.030),(-.560,.760,.036),(-.470,.715,.036),(-.360,.672,.034),(-.240,.640,.032),(-.130,.610,.030),(-.090,.585,.026)): R.append([(-.1215,y,z-.095),(-.1215,y,z-.004),(-.1255,y,z),(-.1175-t,y,z),(-.1215-t,y,z-.004),(-.1215-t,y,z-.095)])
add_bm("Interior",loft(R),False,35)
# steering wheel
C=Vector((wx,-.405,.872)); N_=Vector((0,1,.42)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
R=[]; RR=.178
for i in range(36):
    a=2*pi*i/36; rr=RR*(.965 if abs(a-1.5*pi)<.5 else 1); e=ux*math.cos(a)+uy*math.sin(a); g=.0165
    R.append([tuple(C+e*(rr+g*math.cos(b))+N_*g*math.sin(b)) for b in np.linspace(0,2*pi,8,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
hubp=[(-.078,.040),(-.060,.058),(.060,.058),(.078,.040),(.070,-.025),(.028,-.056),(-.028,-.056),(-.070,-.025)]
hp=spl(hubp+[hubp[0]],25)[:-1]
add_bm("Interior",loft([[P_(x*k,y*k,n) for x,y in hp] for k,n in ((.90,-.040),(1,-.030),(1,-.010),(.96,-.001),(.86,.005))]),False,50)
for s in (1,-1): add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.018),(h1,-.018),(h1,-.004),(h0,-.004))] for x,h0,h1 in ((.0785,-.014,.036),(.120,-.004,.030),(.1615,-.010,.034))]),False,30)
for s in (1,-1): add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,n in ((a,-.018),(b,-.018),(b,-.004),(a,-.004))] for y,a,b in ((-.060,.030,.056),(-.115,.016,.034),(-.158,.004,.026))]),False,30)
for s in (1,-1):
    for k in (0,1): add_bm("Screens",loft([[P_(s*x,y+.016*k-.004,n) for y,n in ((.001,-.0035),(.013,-.0035),(.013,-.0005),(.001,-.0005))] for x in (.088,.122)]),False,20)
    add_bm("Accents",lathe(P_(s*.052,-.052,.004),tuple(N_),[(.011,0),(.011,.004)],12,False,True),False,30)   # the two N buttons
badge_=[P_(.020*math.cos(a),.004+.012*math.sin(a),.0052) for a in np.linspace(0,2*pi,20,False)]; badge2=[P_(.0165*math.cos(a),.004+.0092*math.sin(a),.0052) for a in np.linspace(0,2*pi,20,False)]
bm=BM(); o_=[bm.verts.new(p) for p in badge_]; i_=[bm.verts.new(p) for p in badge2]
for k in range(20):
    f=bm.faces.new((o_[k],o_[(k+1)%20],i_[(k+1)%20],i_[k])); f.normal_update(); f.normal.dot(N_)<0 and f.normal_flip()
add_bm("Chrome",bm,False,5)
add_bm("Interior",loft([[tuple(C-N_*d+ux*.045*math.cos(a)+uy*(.040*math.sin(a)-.01)) for a in np.linspace(0,2*pi,12,False)] for d in (.030,.150)]),False,40)
for s in (1,-1): rbox(C-N_*.075+ux*s*.100+uy*.015,(.115,.014,.014),.003)
for q,w in ((.10,.045),(0,.055),(-.095,.045)): rbox((wx-q,-.760,.440),(w,.016,.075 if q<=0 else .075),.003,"InteriorTrim",30,-.35)
rbox((wx+.200,-.750,.400),(.055,.016,.150),.003,"Trim",30,-.70)
# door cards
for s in (1,-1):
    for y0,y1 in ((-.655,.228),(.300,.880)):
        yy=np.linspace(y0,y1,7); R=[]
        for y in yy:
            b=beltz(y)-.014; x=inner(y)-.034; xt=min(x,(outx(y,b) or 9)-.016); R.append([(s*(x+.004),y,.330),(s*(x-.034),y,.330),(s*(x-.040),y,.50),(s*(x-.036),y,.70),(s*(x-.016),y,b-.05),(s*(xt-.010),y,b),(s*(xt+.004),y,b)])
        add_bm("Interior",loft(R),False,35)
        R=[]; ym=y0+.14
        for y in np.linspace(ym,y1-.03,6): x=inner(y)-.0735; R.append([(s*(x+.004),y,.768),(s*(x-.005),y,.770),(s*(x-.005),y,.786),(s*(x+.004),y,.788)])
        add_bm("InteriorTrim",loft(R),False,30)
        R=[]
        for y,w in ((ym+.02,.020),(ym+.08,.062),((ym+y1)/2,.070),(y1-.05,.066)): x=inner(y)-.066; R.append([(s*x,y,.625),(s*(x-w),y,.650),(s*(x-w),y,.676),(s*(x-w+.012),y,.686),(s*x,y,.686)])
        add_bm("Interior",loft(R),False,35)
        y=ym+.03; x=inner(y)-.070; rbox((s*(x-.010),y,.738),(.018,.085,.016),.004,"InteriorTrim")
        y=ym+.02; x=inner(y)-.0745; add_bm("Screens",lathe((s*x,y,.45),(-s,0,0),[(.062,-.004),(.062,.004),(.052,.006)],18,False,True),False,40)
        R=[]
        for y in np.linspace(y0+.30,y1-.05,5):
            t=(y-y0-.30)/(y1-.05-y0-.30); x=inner(y)-.0745; k=.032*min(1,4*t+.2,4*(1-t)+.2); R.append([(s*x,y,.350),(s*(x-k*.8),y,.355),(s*(x-k),y,.455),(s*(x-k+.006),y,.461),(s*x,y,.461)])
        add_bm("Interior",loft(R),False,40)
    for k in range(2 if s>0 else 1): y=-.36+.055*k; x=inner(y)-.104; rbox((s*x,y,.6885),(.026,.040,.005),.001,"Screens")
    # centre pillar trim, belt and guide
    zz=[.33,.55,.82,.93,1.02,1.13,1.25]; X=[.690,.690,.679,.673,.655,.625,.565]
    add_bm("Interior",loft([[(s*x,.235,z),(s*x,.293,z),(s*(x+.012),.293,z),(s*(x+.012),.235,z)] for x,z in zip(X,zz)]),False,30)
    add_bm("Trim",loft([[(s*(x-.004),.243,z),(s*(x-.004),.285,z),(s*(x-.006),.285,z),(s*(x-.006),.243,z)] for x,z in list(zip(X,zz))[1:]]),False,30)
    rbox((s*(X[-1]-.012),.264,zz[-1]-.05),(.012,.050,.030),.004)
    rbox((s*.690,-.790,.540),(.014,.250,.440),.003)   # kick panel
rbox((0,-.952,.600),(1.10,.012,.560),0)
add_bm("Trim",loft([[(x,-.700,.297),(x,-.700,.300),(x,-.935,.500),(x,-.941,.500)] for x in (-.660,.660)]),False,20)
rbox((0,.4640,.470),(.120,.005,.060),.001,"Screens")
for k in (-1,0,1): rbox((0,.4675,.470+k*.015),(.112,.002,.003),0,"InteriorTrim")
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
rbox((-.02,-.435,1.215),(.236,.026,.062),.008); rbox((-.02,-.4205,1.215),(.218,.004,.048),0,"Screens")
for s in (1,-1): zz=min(rf(s*x,y) for x in (.18,.50) for y in (-.27,-.13)); rbox((s*.350,-.205,zz-.036),(.33,.130,.012),.004)
