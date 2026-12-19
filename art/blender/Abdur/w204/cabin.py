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
for s in (1,-1):
    cushion(s*XS,.250,-.255,.238,.452,.436,.036); backrest(s*XS,.245,(.322,.470),(.474,1.078),.044); headrest(s*XS,.478,1.172)
    for q in (-.05,.05): add_bm("InteriorTrim",lathe((s*XS+q,.474,1.050),(0,.06,1),[(.006,0),(.006,.048)],8))
    for q in (-.17,.17): rbox((s*XS+q,.06,.325),(.03,.44,.03),0,"Trim")
    rbox((s*(XS+.262),-.010,.395),(.014,.380,.060),.004,"Trim"); rbox((s*(XS+.271),-.080,.405),(.006,.070,.018),.002,"InteriorTrim")   # side trim, seat switch
    rbox((s*(XS-.270),.215,.480),(.014,.030,.090),.003,"Trim")   # belt buckle
# rear bench: two shaped places and a narrow middle
for x,w in ((.375,.195),(-.375,.195),(0,.172)):
    cushion(x,w,.655,1.085,.440,.425,.016,.070,.070,1); backrest(x,w,(1.170,.490),(1.285,.985),.018,.85,1)
for x in (-.375,0,.375): headrest(x,1.300,1.072 if x else 1.056,.112,.058,.036)
rbox((0,.935,.330),(1.14,.480,.060),.004)   # bench base and the panel behind the seat backs
add_bm("Interior",loft([[(x,1.186,.300),(x,1.326,.944),(x,1.338,.944),(x,1.198,.300)] for x in (-.572,.572)]),False,20)
R=[]
for x in np.linspace(-.60,.60,7):
    ye=1.64-.10*(x/.6)**2; R.append([(x,1.30,.950),(x,1.30,.965),(x,ye,.965),(x,ye,.950)])
add_bm("Interior",loft(R),False,30)
# floor, firewall
rbox((0,.075,.285),(1.50,1.96,.02),0,"Trim"); 
# dash pad + lower dash, lofted across the car
def dash(x):
    a=abs(x)/.70; k=.045*a*a; zt=-.030*a*a
    D=[(-.90+k,.880+zt),(-.80+k,.962+zt),(-.66+k,.990+zt),(-.555+k,.985+zt),(-.505+k,.962+zt),(-.488+k,.915+zt),(-.492+k,.838),(-.478+k,.826),(-.478+k,.800),(-.496+k,.790),(-.470+k,.700),(-.520+k,.600),(-.66,.570),(-.90+k,.570)]
    return [(y-(.036 if .17<x<.58 and 3<=i<=6 else 0),z) for i,(y,z) in enumerate(D)]   # recess for the instruments
xd=[.70,.685,.60,.45,.30,.15,0,-.15,-.30,-.45,-.60,-.685,-.70]
add_bm("Trim",loft([[(x,y+(.012 if abs(x)>.69 else 0),z-(.010 if abs(x)>.69 else 0)) for y,z in dash(x)[:7]] for x in xd]),False,38)
add_bm("Interior",loft([[(x,y+(.012 if abs(x)>.69 else 0),z-(.010 if abs(x)>.69 else 0)) for y,z in dash(x)[6:]] for x in xd]),False,38)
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
# screen on the dash top, centre stack
rbox((0,-.530,.982),(.215,.060,.092),.010,"Trim",30,-.12); rbox((0,-.4995,.986),(.176,.006,.066),0,"Screens",30,-.12)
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
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
hubp=[(-.078,.040),(-.060,.058),(.060,.058),(.078,.040),(.070,-.025),(.032,-.070),(-.032,-.070),(-.070,-.025)]
hp=spl(hubp+[hubp[0]],25)[:-1]
add_bm("Interior",loft([[P_(x*k,y*k,n) for x,y in hp] for k,n in ((.90,-.040),(1,-.030),(1,-.010),(.96,-.001),(.86,.005))]),False,50)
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
#------------------------------------------------ second pass: footwells, belts, switches, dial marks
rbox((0,-.880,.60),(1.16,.012,.60),0)
add_bm("Trim",loft([[(x,-.640,.297),(x,-.640,.300),(x,-.868,.500),(x,-.874,.500)] for x in (-.700,.700)]),False,20)   # sloping toe board
for s in (1,-1):
    rbox((s*.712,-.760,.545),(.016,.290,.480),.004)   # kick panels close the footwell sides
    rbox((s*.752,-.611,.590),(.096,.010,.560),0)   # closes the slot between kick panel and door card
    rbox((s*XS,-.450,.2995),(.400,.330,.006),.002,"Trim"); rbox((s*XS,.500,.2995),(.400,.240,.006),.002,"Trim")   # mats
    # centre pillar cover, belt and its guide
    cx_=inner(.370)-.040; u0,u1=(outx(.370,1.02) or .75)-.048,(outx(.370,1.25) or .62)-.048; px=lambda z:float(np.interp(z,[.31,.82,.93,1.02,1.25,1.30],[cx_,cx_,(cx_+u0)/2+.004,u0,u1,u1-.02])); R=[]; zz=[.31,.55,.82,.88,.93,1.02,1.13,1.25]
    for z in zz: x=px(z); R.append([(s*x,.334,z),(s*x,.406,z),(s*(x+.012),.406,z),(s*(x+.012),.334,z)])
    add_bm("Interior",loft(R),False,30); R=[]
    for z in zz[1:-1]: x=px(z)-.004; R.append([(s*x,.347,z),(s*x,.393,z),(s*(x-.002),.393,z),(s*(x-.002),.347,z)])
    add_bm("Trim",loft(R),False,30); x=px(zz[-2])-.010; rbox((s*x,.370,zz[-2]),(.014,.062,.030),.004,"Interior")
    # window switches and lower door pockets
    for k in range(2 if s>0 else 1): y=-.30+.055*k; x=inner(y)-.094; rbox((s*x,y,.6805),(.026,.040,.005),.001,"Screens")
    for y0,y1 in ((-.36,.27),(.47,.80)):
        R=[]
        for y in np.linspace(y0,y1,5):
            x=inner(y)-.0655; k=.034*min(1,4*(y-y0)/(y1-y0)+.2,4*(y1-y)/(y1-y0)+.2); R.append([(s*x,y,.335),(s*(x-k*.8),y,.340),(s*(x-k),y,.440),(s*(x-k+.006),y,.446),(s*x,y,.446)])
        add_bm("Interior",loft(R),False,40)
rbox((wx+.145,-.735,.395),(.055,.016,.150),.003,"Trim",30,-.70)   # foot rest
rbox((0,.4425,.440),(.120,.005,.060),.001,"Screens")   # rear air outlet
for k in (-1,0,1): rbox((0,.4460,.440+k*.015),(.112,.002,.003),0,"InteriorTrim")
for z in (.700,): 
    for q in np.linspace(-.092,.092,7): rbox((q,stackz(z)+.002,z),(.019,.006,.011),0,"Screens",30,.29)
for q,r,n in ((-.112,.044,9),(0,.056,13),(.112,.044,9)):   # dial marks
    bm=BM(); A_=Vector((0,1,.15)).normalized(); X_=Vector((1,0,0)); Y_=A_.cross(X_).normalized(); Y_=Y_ if Y_.z>0 else -Y_; C_=Vector((wx+q,-.479,.931))+A_*.0035
    for i in range(n):
        a=math.radians(225-270*i/(n-1)); e=-X_*math.cos(a)+Y_*math.sin(a); g=A_.cross(e).normalized(); w=.0013 if i%2 else .0020; f=bm.faces.new([bm.verts.new(C_+e*rr+g*ww) for rr,ww in ((r*.72,-w),(r*.72,w),(r*.84,w),(r*.84,-w))]); f.normal_update()
        if f.normal.dot(A_)<0: f.normal_flip()
    add_bm("InteriorTrim",bm,False,5)
for s in (1,-1):   # wheel buttons
    for k in (0,1): add_bm("Screens",loft([[P_(s*x,y+.016*k-.004,n) for y,n in ((.001,-.0035),(.013,-.0035),(.013,-.0005),(.001,-.0005))] for x in (.088,.122)]),False,20)
# headlining and inner pillars: the roof and upper side seen from inside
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
lining("roof",lambda c:True); lining("quarter",lambda c:c[2]>.95 and -.95<c[1]<1.75)
# mirror and visors under the header
h=SKIN.ray_cast(Vector((0,-.20,.9)),Vector((0,0,1)))[0]; zr=(h.z if h else 1.38)
rbox((0,-.190,zr-.085),(.230,.028,.062),.008); rbox((0,-.1745,zr-.085),(.212,.004,.048),0,"Screens"); rbox((0,-.190,zr-.042),(.018,.018,.036),0)
for s in (1,-1): 
    zz=min((SKIN.ray_cast(Vector((s*x,y,.9)),Vector((0,0,1)))[0] or Vector((0,0,1.4))).z for x in (.20,.54) for y in (-.19,-.05)); rbox((s*.37,-.12,zz-.032),(.34,.145,.012),.004)

import json; json.dump(RINGS,open(W+"/rings.json","w"))   # final.py rebuilds these per detail level
