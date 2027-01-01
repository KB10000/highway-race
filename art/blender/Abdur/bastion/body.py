from tk import *
# ---- the folded shell -------------------------------------------------------------------------
def pl(p,q,ax):  # plane through two points of a 2D profile, straight along the third axis; outward = right of p->q
    d=(q[0]-p[0],q[1]-p[1]); n=(d[1],-d[0])
    if ax=="z": return ((p[0],p[1],0),(n[0],n[1],0))     # (x,y) profile
    if ax=="x": return ((0,p[1],p[0]),(0,n[1],n[0]))     # (z,y) profile
    return ((p[0],0,p[1]),(n[0],0,n[1]))                 # (x,z) profile
def mir(ps): return ps+[((-p[0],p[1],p[2]),(-n[0],n[1],n[2])) for p,n in ps]
SIDE=mir([pl((3.50,1.7),(3.88,4.28),"z"),pl((3.88,4.28),(3.52,4.62),"z")])
UP=mir([pl((3.52,4.62),(2.86,7.02),"z")])
ROOFX=mir([((2.45,7.12,0),(.16,1,0))])
TOPS=ROOFX+[((0,7.12,0),(0,1,0)),((0,7.12,-1.0),(0,1,-.055)),((0,4.86,-3.75),(0,1.6,-2.26)),((0,4.4,9.15),(0,.25,1))]
CR=mir([((3.88,0,7.9),(1,0,.45))])
CAB=UP+TOPS+CR+[((0,4.4,9.15),(0,-.13,1)),((0,3.95,0),(0,-1,0))]                    # greenhouse
LOW=SIDE+CR+[((0,4.62,0),(0,1,0)),((0,1.62,0),(0,-1,0)),((0,0,-4.3),(0,0,-1)),((0,4.86,-3.75),(0,1.6,-2.26)),((0,4.4,9.15),(0,-.13,1)),((0,4.4,9.15),(0,.25,1))]
NOSE=SIDE+[((0,4.92,-3.6),(0,1,-.105)),((0,1.62,0),(0,-1,0)),((0,0,0),(0,0,1)),
    ((0,2.95,-9.45),(0,.30,-1)),((0,2.95,-9.45),(0,-.62,-1))]+mir([((2.5,4.7,-5),(.30,1,-.105)),((3.88,0,-7.35),(1,0,-.46)),((2.55,0,-9.45),(.55,0,-1))])
def solid(d): return join(hull(off(CAB,d)),hull(off(LOW,d)))   # cabin and rear body
def nosed(d): return hull(off(NOSE,d))                          # everything ahead of the doors
S0=solid(0); N0=nosed(0)
def shell(o,i): return cut(solid(o),solid(i))
def nshell(o,i): return cut(nosed(o),nosed(i))
SN=nshell(0,-.13)
SK=shell(0,-.13)           # painted plates
GL=shell(-.045,-.115)      # glass sits a little inside
LN=shell(-.17,-.21)        # lining
AP=shell(.075,-.02)        # bolted-on armour
FR=shell(.05,-.06)         # window frames
G=.028                     # half a shut line
ZF,ZR=-5.75,5.75; WR=1.85
def arch(zc,g=0): return grow([(zc-2.5,1.2),(zc-2.35,2.55),(zc-1.35,4.02),(zc+1.35,4.02),(zc+2.35,2.55),(zc+2.5,1.2)],g)
X0,X1=0.4,6
def sp(poly,a=X0,b=X1): return prism(poly,"side",a,b)
# ---- outlines ------------------------------------------------------------------------------------
HOODT=[(-2.62,-3.62),(-2.35,-12),(2.35,-12),(2.62,-3.62)]
DOOR=[(-2.92,1.95),(-3.06,2.72),(-3.28,3.25),(-3.28,4.62),(-1.98,6.72),(.62,6.72),(.62,1.95)]
DWIN=[(-2.42,4.98),(-1.72,6.32),(.22,6.32),(.22,4.98)]
SLIT=[[(z,5.12),(z+.42,6.24),(z+1.62,6.24),(z+1.62,5.12)] for z in (1.35,3.55,5.75)]
SLIT=[[(z,5.12),(z+.38,6.24),(z+1.7,6.24),(z+1.5,5.12)] for z in (1.35,3.45,5.55)]
HATCH=[(-1.9,2.05),(-1.9,5.95),(-1.55,6.62),(1.55,6.62),(1.9,5.95),(1.9,2.05)]
HWIN=[(-1.25,5.32),(-1.0,6.2),(1.0,6.2),(1.25,5.32)]
LAMP=[(1.72,3.42),(1.98,3.98),(6,4.12),(6,3.34)]
GRILL=[(-1.52,3.12),(-1.72,3.98),(1.72,3.98),(1.52,3.12)]
WS=[(.09,5.12),(.09,6.78),(2.62,6.78),(3.05,5.12)]
TAIL=[(2.28,2.75),(2.28,4.98),(2.78,4.98),(2.78,2.75)]
BUMP_Y=2.92
hoodP=prism(HOODT,"top",3.6,9); hoodPg=prism(grow(HOODT,2*G),"top",BUMP_Y,9)
GH=lambda y,d:hull([p for p in off(UP+ROOFX+CR,.6)]+[((0,9,0),(0,1,0)),((0,y,0),(0,-1,0)),((0,4.86,-3.75-d),(0,1.6,-2.26)),((0,0,14),(0,0,1))])  # everything above the shoulder
half=box((10,5,0),(19.98 if False else 20,20,60))
front=lambda poly,a,b: prism(poly,"front",a,b)
def side(poly): return both(SK,sp(poly))
# ---- painted panels -------------------------------------------------------------------------------
def body():
    A_F,A_R=sp(arch(ZF)),sp(arch(ZR))
    noseCut=box((0,1,-9),(20,2*BUMP_Y+0-2,6)) # below the fascia line, ahead of the arch
    lamp=front(LAMP,-12,-7.6)
    # front wing + its share of the nose
    wing=both(SN,box((5,4,-6.3),(10,8,6.0))); wing=cut(wing,hoodPg,A_F,sp(grow(DOOR,2*G)),box((5,0,-8.9),(10,2*(BUMP_Y+G),3.6)),lamp,front(grow(GRILL,.0),-12,-7),box((5,5,-3.0),(10,10,.6)) if False else hoodPg)
    wing=cut(wing,GH(4.63,.012)); add("Body",wing,.03,True)
    hood=cut(both(SN,hoodP,box((0,4,-6.6),(20,8,5.96))),front(GRILL,-12,-7),box((0,4,-10.2),(20,8,2.36)) if False else front(GRILL,-12,-7))
    # bonnet stops at the top of the nose
    nosec=hull([((0,4.0,-9.2),(0,-1,0)),((0,0,-8.75),(0,0,1))]); add("Body",cut(hood,front([(-6,0),(-6,4.02),(6,4.02),(6,0)],-12,-7)),.03)
    fascia=both(SN,front([(-6,BUMP_Y+G),(-6,4.02-2*G),(6,4.02-2*G),(6,BUMP_Y+G)],-12,-8.6),prism(HOODT,"top",0,9)); add("Body",cut(fascia,front(GRILL,-12,-7),lamp,mirror(lamp)),.03)
    # bonnet power bulge with dark vents
    bul=hull(mir([((1.25,5.0,-6),(1,.55,0))])+[((0,5.10,-3.6),(0,1,-.105)),((0,4.2,0),(0,-1,0)),((0,0,-4.35),(0,0,1)),((0,4.43,-8.3),(0,1,-.5))]); 
    V1=[prism([(sx*.28,z),(sx*.28,z-.3),(sx*1.0,z-.42),(sx*1.0,z-.12)],"top",4,6) for sx in(1,-1) for z in(-5.0,-5.55,-6.1)]
    add("Body",cut(bul,*V1),.03); add("Trim",hull(mir([((1.15,5.0,-6),(1,.55,0))])+[((0,5.03,-3.6),(0,1,-.105)),((0,4.6,0),(0,-1,0)),((0,0,-4.6),(0,0,1)),((0,0,-6.8),(0,0,-1))]),0)
    # doors
    door=cut(both(SK,sp(DOOR)),sp(DWIN),A_F); add("Door_%",door)
    # rear quarter, roof rail to sill
    qp=[(.62+2*G,1.0),(.62+2*G,6.72+2*G),(-1.98,6.72+2*G),(-2.6,7.6),(12,7.6),(12,1.0)]
    tail=front(TAIL,8.0,12); hatchg=front(grow(HATCH,2*G),8.0,12)
    q=cut(both(SK,sp(qp),box((5,4,5),(10,8,16))),A_R,*[sp(s) for s in SLIT],tail,hatchg,box((0,7.2,2),(5.0,1.2,30)),box((0,1.0,5),(20,1.24,30)))
    q=cut(q,front(WS,-4,-1)); add("Body",q,.03,True)
    # windscreen surround + scuttle
    ws=both(SK,GH(4.0,0),box((0,6,-3.05),(20,8,2.4))); ws=cut(ws,front(WS,-6,-.5),front([(-x,y) for x,y in WS],-6,-.5),sp(grow(DOOR,2*G)),mirror(sp(grow(DOOR,2*G))),box((0,7.2,2),(5.0,1.2,30)),sp(qp,-9,9))
    add("Body",cut(ws,nosed(.004)))
    # roof plate with the gunner's hole
    ZT=2.3; octo=[(1.52*math.cos(math.radians(22.5+45*i)),ZT+1.52*math.sin(math.radians(22.5+45*i))) for i in range(8)]
    rf=cut(both(SK,box((0,7.2,3),(5.0-4*G,1.2,30))),prism(octo,"top",5,9),hatchg); rf=cut(rf,front(WS,-6,-.5),front([(-x,y) for x,y in WS],-6,-.5)); add("Roof",rf)
    # rear door
    h=cut(both(SK,front(HATCH,8.0,12)),front(HWIN,8,12)); add("Hatch",h)
    # bumpers: thicker folded plates in front of the shell
    BF=nshell(.17,-.13); b=both(BF,box((0,2,-9.2),(20,2*(BUMP_Y-G)-4+0.0,4.2)) if False else box((0,(1.35+BUMP_Y-G)/2,-9.4),(20,BUMP_Y-G-1.35,4.6))); 
    ins=[(-1.7,1.0),(-1.5,2.62),(1.5,2.62),(1.7,1.0)]
    b=cut(b,sp(arch(ZF)),mirror(sp(arch(ZF))),front(ins,-14,-7)); add("Body",b,.04)
    fog=[(2.05,2.0),(2.2,2.42),(2.95,2.42),(2.95,2.0)]
    BR=shell(.2,-.13); br=both(BR,box((0,1.7,9.2),(20,.54,3.0))); add("Trim",cut(br,sp(arch(ZR)),mirror(sp(arch(ZR)))),.04)
# ---- glass, frames, bolted armour ----------------------------------------------------------------
def bolts(part,pts,r=.055,h=.05):  # (z,y) on the side, both sides
    for z,y in pts:
        x=ray(y,z); add(part,lathe([(-.05,0),(-.05,r),(h*.6,r),(h,r*.6),(h,0)],(x+.075,y,z),seg=6,closed=False),0,True)
def ray(y,z,d=0):
    from mathutils.bvhtree import BVHTree
    global _T
    if "_T" not in globals(): bm=bmesh.new(); bm.from_mesh(S0); T1=BVHTree.FromBMesh(bm); bm=bmesh.new(); bm.from_mesh(N0); _T=(T1,BVHTree.FromBMesh(bm))
    h=_T[z<-3.3].ray_cast(V((20,y,z)),V((-1,0,0))); return h[0].x+d
def ring(poly,w,a=X0,b=X1): return cut(sp(grow(poly,w),a,b),sp(grow(poly,-.02),a-1,b+1))
def outside():
    add("GlassDoor_%",both(GL,sp(grow(DWIN,.09))),0)
    for s in SLIT: add("GlassRear",both(GL,sp(grow(s,.09))),0,True); add("Trim",both(FR,ring(s,.11)),.02,True)
    add("DoorDark_%",both(FR,ring(DWIN,.11)),.02)
    w=front(WS,-6,-.5); add("Glass",both(GL,front(grow(WS,.08),-6,-.5)),0,True)
    f=cut(front(grow(WS,.1),-6,-.5),front(grow(WS,-.02),-7,0)); add("Trim",both(FR,f),.02,True)
    add("RearGlass",both(GL,front(grow(HWIN,.08),8,12)),0); add("HatchDark",both(FR,cut(front(grow(HWIN,.1),8,12),front(grow(HWIN,-.02),7,13))),.02)
    # bolted plates: door and quarter
    dp=[(-2.95,2.35),(-2.95,3.55),(-2.6,3.95),(.32,3.95),(.32,2.35)]; dp=[(-2.45,2.3),(-2.72,2.8),(-2.95,3.35),(-2.95,3.65),(-2.6,3.95),(.36,3.95),(.36,2.3)]
    add("Door_%",both(AP,sp(dp)),.035)
    qp=[(.92,2.3),(.92,3.95),(3.95,3.95),(3.12,2.72),(3.05,2.3)]; add("Body",both(AP,sp(qp)),.035,True)
    bolts("Trim",[(1.12,2.5),(1.12,3.75),(2.9,2.5),(3.45,3.75)]); 
    for z,y in [(-2.3,2.5),(-2.72,3.6),(.16,3.75),(.16,2.5)]: add("DoorDark_%",lathe([(-.05,0),(-.05,.055),(.03,.055),(.05,.03),(.05,0)],(ray(y,z)+.075,y,z),seg=6,closed=False),0)
    # arch flares: folded band around the opening
    for zc in (ZF,ZR):
        fl=(nshell if zc<0 else shell)(.30,-.04); a=cut(sp(arch(zc,.24)),sp(arch(zc,-.05),0,9)); add("Trim",cut(both(fl,a),box((0,.8,zc),(20,1.7,12))),.04,True)
    # handles, hinges
    x=ray(4.1,.2); hx=lambda y,z:ray(y,z)
    add("DoorDark_%",tube([(hx(4.12,-.02)-.02,4.12,-.02),(hx(4.12,-.02)+.13,4.12,.03),(hx(4.12,-.02)+.13,4.12,.42),(hx(4.12,-.02)-.02,4.12,.47)],.045,8),0)
    for y in (3.42,4.05): add("Trim",box((ray(y,-3.46)+.05,y,-3.47),(.18,.34,.2)),.03,True)
    # grab rail and gutter along the upper side
    add("Trim",tube([(ray(6.62,1.0)-.02,6.62,1.0),(ray(6.62,1.0)+.13,6.60,1.12),(ray(6.62,1.0)+.13,6.60,7.0),(ray(6.62,1.0)-.02,6.62,7.12)],.05,8),0,True)
def nose():
    # grille: dark recess with four folded slats and a slim frame
    add("Shadow",box((0,3.55,-8.72),(3.6,1.0,.06)),0)
    add("Trim",both(nshell(.05,-.3),cut(front(grow(GRILL,.09),-12,-8.4),front(grow(GRILL,-.05),-13,-7))),.02)
    for i in range(4):
        y=3.26+i*.2; add("GrilleMesh",cut(both(hull([((0,y+.045,-9.25),(0,1,-.35)),((0,y-.045,-9.25),(0,-1,.35)),((0,0,-9.24),(0,0,-1)),((0,0,-8.8),(0,0,1))]),front(grow(GRILL,-.04),-12,-7))),.012)
    # own shield badge, thin accent
    add("Chrome",hull(mir([((.23,3.55,0),(1,-.25,0))])+[((0,3.78,0),(0,1,0)),((0,3.33,0),(0,-1,0)),((0,0,-9.36),(0,0,-1)),((0,0,-9.1),(0,0,1))]+mir([((.12,3.34,0),(.8,-1,0))])),.02)
    # lamps: dark housing, slim blade on top, two square projectors
    inn=front(LAMP,-12,-7.6); C=both(nshell(-.30,-.36),front(grow(LAMP,.06),-12,-7.4)); add("Trim",C,0,True)
    wall=both(nshell(-.02,-.34),cut(front(grow(LAMP,.03),-12,-7.5),front(grow(LAMP,-.03),-13,-7))); add("Trim",wall,0,True)
    bl=[(1.98,3.86),(2.02,3.95),(6,4.09),(6,4.0)]; add("DRL",both(nshell(-.03,-.2),front(bl,-12,-7.7)),.0,True)
    bl=[(1.76,3.44),(1.92,3.80),(1.99,3.80),(1.83,3.44)]; add("DRL",both(nshell(-.03,-.2),front(bl,-12,-7.7)),.0,True)
    for i,(xc,n) in enumerate(((2.28,"LowBeam"),(2.72,"HighBeam"))):
        zz=-9.0 if i==0 else -8.86
        add("Chrome",cut(box((xc,3.63,zz),(.38,.3,.3)),box((xc,3.63,zz-.12),(.3,.22,.2))),.02,True); add(n,box((xc,3.63,zz-.03),(.29,.21,.05)),0,True)
    add("Lens",both(nshell(-.0,-.025),front(grow(LAMP,-.01),-12,-7.7)),0,True)
    # side signal in the lamp corner
    # bumper insert: skid plate, winch, hooks, slim bar
    ins=[(-1.68,1.05),(-1.48,2.6),(1.48,2.6),(1.68,1.05)]; add("Trim",both(nshell(.02,-.1),front(ins,-13,-7.6),box((0,2.1,-9),(10,1.5,5))),.03)
    add("Trim",box((0,2.14,-9.32),(1.5,.5,.34)),.04); add("InteriorTrim",rod((-.52,2.14,-9.56),(.52,2.14,-9.56),.13,16),0)
    for s in(-1,1): add("Trim",box((s*.6,2.14,-9.55),(.12,.44,.3)),.03)
    add("Accents",box((0,2.02,-9.74),(.1,.24,.05)),.01); 
    add("Accents",tube([(1.12,1.75,-8.95),(1.12,1.75,-9.62),(1.12,1.98,-9.74),(1.12,2.2,-9.62),(1.12,2.2,-9.1)],.07,8),0,True)
    add("Trim",tube([(-1.35,2.86,-9.62),(-1.35,3.0,-9.85),(1.35,3.0,-9.85),(1.35,2.86,-9.62)],.07,10),0)
    # bonnet hooks
    for x,z in((2.15,-8.4),(2.3,-4.6)): add("Trim",tube([(x,4.4 if z<-6 else 4.75,z-.16),(x,4.62 if z<-6 else 5.02,z-.12),(x,4.62 if z<-6 else 5.02,z+.12),(x,4.45 if z<-6 else 4.8,z+.16)],.04,8),0,True)
    # wipers
    for s in(-1,1):
        n=V((0,1.6,-2.26)).normalized(); b=V((s*.55,4.98,-3.76))+n*.06; t=V((s*2.3,5.45,-3.42))+n*.09; add("Trim",rod(b,t,.03,6),0); add("Trim",rod(V((s*1.2,5.05,-3.70))+n*.07,V((s*2.72,5.62,-3.30))+n*.07,.035,6),0)
    # light bar over the windscreen
    add("Trim",box((0,7.24,-1.82),(3.9,.24,.34)),.04); add("Headlights",box((0,7.24,-2.0),(3.66,.12,.03)),0)
    for s in(-1,1): add("Trim",box((s*1.75,7.1,-1.8),(.16,.2,.2)),0)
def tailend():
    seg=[("RunningLights",3.62,4.92),("BrakeLights",3.18,3.56)]
    f=lambda a,b,x0=2.34,x1=2.72: front([(x0,a),(x0,b),(x1,b),(x1,a)],8,12)
    add("Trim",both(shell(-.11,-.135),front(grow(TAIL,.05),8,12)),0,True); add("Trim",cut(both(shell(.05,-.13),front(grow(TAIL,.09),8,12)),front(grow(TAIL,-.02),7,13)),.02,True)
    add("RunningLights",both(shell(-.02,-.12),f(3.98,4.92,2.34,2.46)),0,True); add("RunningLights",both(shell(-.02,-.12),f(4.8,4.92,2.5,2.72)),0,True)
    add("BrakeLights",both(shell(-.02,-.12),f(3.98,4.74,2.52,2.72)),0,True); add("RearSignal_%",both(shell(-.02,-.12),f(3.42,3.92)),0); add("ReverseLights",both(shell(-.02,-.12),f(2.82,3.36)),0,True)
    # spare wheel on the rear door, hinges on the car's right
    add("HatchDark",box((0,3.55,9.12),(1.0,1.0,.35)),.05); wheel((0,3.55,9.72),"HatchDark","HatchMetal",None,M.Rotation(-math.pi/2,3,"Y"),.88)
    for y in(2.6,4.0,5.6):
        z=9.15+(4.4-y)*(-.13) if y<4.4 else 9.15-(y-4.4)*.25
        if y!=4.0 or True: add("HatchDark",box((1.73,y,z+.14),(.54,.2,.1)),.03); add("Trim",rod((2.02,y-.16,z+.03),(2.02,y+.16,z+.03),.08,10),0)
    add("HatchDark",tube([(-1.62,3.9,9.1),(-1.62,3.95,9.3),(-1.62,4.6,9.27),(-1.62,4.65,9.05)],.045,8),0)
    add("BrakeLight3",box((0,6.42,8.68),(1.6,.08,.05),R("X",14)),0)
    # bumper: tow hitch, hooks, step pad, tips
    add("Trim",box((0,1.33,9.2),(.7,.26,.7)),.04); add("Accents",tube([(1.5,1.5,9.2),(1.5,1.5,9.7),(1.5,1.67,9.79),(1.5,1.84,9.7),(1.5,1.84,9.2)],.07,8),0,True)
def wheel(c,tyre,rim,brake,rot=None,k=1,steerside=1):
    """axis +x = outside; all in wheel coordinates, then placed"""
    rot=rot or M.Identity(3); T=M.Translation(V(c))@rot.to_4x4()@M.Scale(k,4); P=lambda n,me,w=0: add(n,move(me,T),w)
    w=.62; r=WR
    P(tyre,lathe([(-w+.06,1.12),(-w,1.24),(-w-.03,1.5),(-w+.05,1.70),(-w+.14,1.755),(w-.14,1.755),(w-.05,1.70),(w+.03,1.5),(w,1.24),(w-.06,1.12)],(0,0,0),seg=48,closed=True))
    # tread: two staggered rows of angled centre blocks and shoulder lugs that run down the sidewall
    N=22
    for i in range(N):
        t=360/N*i; Rt=R("X",t)
        for s in(-1,1):
            q=R("X",t+(360/N/2 if s>0 else 0)); m=q.to_4x4()
            a=bmesh.new(); pts=[(s*.03,.19),(s*.30,.10),(s*.30,-.16),(s*.03,-.07)]
            P(tyre,move(prism(pts,"top",1.70,WR),m)); 
            sh=hull([((s*.35,0,0),(-s,0,0)),((s*(w+.05),0,0),(s,0,0)),((0,WR,0),(0,1,0)),((s*w,1.62,0),(0,-1,0)) ,((s*(w-.02),WR,0),(s*1,1,0)),((0,1.6,.16),(0,.05,1)),((0,1.6,-.16),(0,.05,-1))]); P(tyre,move(sh,m))
    # rim: deep dish, eight folded spokes, bolted ring
    P(rim,lathe([(w-.08,1.14),(w+.02,1.14),(w+.02,1.02),(w-.10,.98),(-w+.1,.98),(-w+.1,1.14)],(0,0,0),seg=48,closed=True))
    P(rim,lathe([(.30,0),(.30,.42),(.18,.50),(.06,.50),(.06,0)],(0,0,0),seg=32,closed=False))
    for i in range(8):
        m=R("X",45*i).to_4x4(); sp_=hull([((.40,.45,0),(1,.12,0)),((.10,0,0),(-1,0,0)),((0,.35,0),(0,-1,0)),((0,1.02,0),(0,1,0)),((0,.4,.17),(.25,-.07,1)),((0,.4,-.17),(.25,-.07,-1))]); P(rim,move(sp_,m),.018)
        P(rim,move(rod((w-.02,1.08,0),(w+.06,1.08,0),.04,6),R("X",45*i+11).to_4x4())); P(rim,move(rod((w-.02,1.08,0),(w+.06,1.08,0),.04,6),R("X",45*i+33).to_4x4()))
        P(rim,move(rod((.28,.3,0),(.38,.3,0),.045,6),R("X",45*i+22).to_4x4()))
    P(rim,lathe([(.28,0),(.28,.2),(.44,.17),(.47,.1),(.47,0)],(0,0,0),seg=16,closed=False))
    if brake:
        P(brake,lathe([(-.1,.3),(-.1,.88),(-.02,.88),(-.02,.3)],(0,0,0),seg=40))
def wheels():
    for n,x,z in(("FR",1,ZF),("RR",1,ZR)):
        c=(3.27,WR,z); wheel(c,"Tyre_"+n,"Rim_"+n,"Brake_"+n)
        cal=cut(lathe([(-.2,.62),(-.2,.95),(.06,.95),(.06,.62)],c,seg=40),box((c[0],c[1]-1,z),(3,2.4,4))); add("Caliper_"+n,cal,0)
        for p in("Tyre_","Rim_","Brake_","Caliper_"): PARTS[p+n[0]+"L"]=[mirror(m) for m in PARTS[p+n]]
def under():
    F=[(-2.0,-8.9),(-2.0,-8.4),(-1.72,-8.4),(-1.72,8.6),(1.72,8.6),(1.72,-8.4),(2.0,-8.4),(2.0,-8.9)]
    add("Shadow",box((0,1.68,.05),(3.5,.12,17.2)),0); add("Shadow",box((0,1.68,5.75),(4.9,.12,5.3)),0); add("Shadow",box((0,1.68,0),(6.9,.12,6.4)),0); add("Shadow",box((2.6,1.68,8.55),(1.8,.12,.6)),0,True)
    for zc in(ZF,ZR):  # wheel tubs, clear of a wheel at full lock
        xi=1.72 if zc<0 else 2.38; t=cut(sp(arch(zc,.06),xi,3.8),sp(arch(zc,-.02),xi+.07,9)); add("Shadow",both(t,(nosed if zc<0 else solid)(-.05)),0,True)
    add("Trim",box((1.35,1.35,0),(.3,.5,16.8)),.03,True)
    for zc in(ZF,ZR):
        add("Trim",rod((-2.3,1.5,zc),(2.3,1.5,zc),.16,12),0); add("Trim",lathe([(-.5,0),(-.4,.24),(0,.31),(.4,.24),(.5,0)],(.0,1.44,zc),axis="Z",seg=14,closed=False),0)   # portal axle: runs under the floor
        add("Trim",hull([((2.02,0,0),(-1,0,0)),((2.26 if zc<0 else 2.4,0,0),(1,0,0)),((0,1.25,0),(0,-1,0)),((0,2.2,0),(0,1,0)),((2.3,WR,zc-.3),(0,.25,-1)),((2.3,WR,zc+.3),(0,.25,1))]),.04,True)
        if zc<0: add("Trim",rod((1.55,1.5,zc+.35),(1.35,3.3,zc+.35),.14,10),0,True)
    add("Trim",rod((0,1.46,ZF+.4),(0,1.46,ZR-.4),.1,10),0)
    # side step: folded board on three brackets
    add("Trim",hull([((0,1.42,0),(0,1,0)),((0,1.2,0),(0,-1,0)),((4.18,1.4,0),(1,.0,0)),((4.18,1.3,0),(1,-1.2,0)),((3.45,0,0),(-1,0,0)),((4.0,0,-3.05),(.45,0,-1)),((4.0,0,3.05),(.45,0,1))]),.035,True)
    for i in range(9): add("InteriorTrim",box((3.86,1.43,-2.5+i*.625),(.36,.03,.32)),0,True)
    for z in(-2.2,0,2.2): add("Trim",box((3.0,1.36,z),(1.6,.16,.18)),0,True)
    add("Trim",hull(mir([((3.62,1.95,0),(1,-.1,0))])+[((0,1.9,0),(0,1,0)),((0,1.5,0),(0,-1,0)),((0,0,-3.2),(0,0,-1)),((0,0,3.2),(0,0,1))]),.03)  # sill
    for s in(0,.42): add("Chrome",lathe([(0,.13),(.7,.13),(.7,.16),(0,.16)],(-1.55-s,1.32,9.0),axis="Z",seg=16),0)
    for s in(0,.42): add("Trim",rod((-1.55-s,1.32,9.1),(-1.55-s,1.45,6),.12,10),0)
def extras():
    # mirrors: folded housings on two arms
    y,z=5.15,-2.72; x=ray(5.1,-2.6)
    h=hull([((x+.35,0,0),(-1,0,0)),((x+1.02,0,0),(1,.0,.0)),((0,y+.48,0),(0,1,0)),((0,y-.42,0),(0,-1,0)),((0,y,z+.16),(0,0,1)),((x+.6,y,z-.22),(.25,0,-1)),((x+.95,y+.42,0),(1,1,0)),((x+.95,y-.36,0),(1,-1,0))])
    add("Mirror_%",h,.035); add("MirrorGlass_%",box((x+.67,y+.03,z+.17),(.52,.72,.02)),0); add("MirrorSignal_%",box((x+.66,y-.3,z-.2),(.46,.06,.05),R("Y",-14)),0)
    for dy in(-.2,.24): add("DoorDark_%",rod((x-.05,y+dy,z+.02),(x+.45,y+dy,z),.05,8),0)
    # roof rails and aerials
    for a,b in((-.9,.0),): pass
    add("Trim",tube([(2.38,7.1,4.7),(2.38,7.24,4.85),(2.38,7.24,8.0),(2.38,7.05,8.15)],.07,8),0,True)
    add("Trim",tube([(2.38,7.1,-1.2),(2.38,7.24,-1.05),(2.38,7.24,-.35),(2.38,7.1,-.2)],.07,8),0,True)
    for z in(5.4,6.6,7.8): add("Trim",tube([(-2.38,7.24,z),(2.38,7.24,z)],.05,8),0)
    add("Trim",box((0,7.18,6.6),(1.9,.16,1.5)),.04)   # rear hatch lid
    for x_,z_,L in((-2.2,7.9,2.3),(2.2,7.9,1.7)): add("Trim",lathe([(0,0),(0,.1),(.3,.07),(.32,.03),(L,.015),(L,0)],(x_,7.05,z_),axis="Y",seg=8,closed=False),0)
    # snorkel up the right windscreen post
    
