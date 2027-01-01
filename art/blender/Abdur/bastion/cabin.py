from tk import *
from body import *
IN=solid(-.2)
inside=lambda m:both(m,IN)
def seat(c,face=0,part="Seats",tall=2.75,w=1.5):
    """folded bucket seat; c = middle of the cushion's top, face = turn about y (0 = looks forward)"""
    T=M.Translation(V(c))@M.Rotation(math.radians(face),4,"Y"); A=lambda p,m,b=.04:add(p,move(m,T),b); h=w/2
    X=lambda x,s=.0:[((x,0,0),(1,s,0)),((-x,0,0),(-1,s,0))]
    A(part,hull(X(h-.24)+[((0,0,0),(0,1,.06)),((0,-.34,0),(0,-1,0)),((0,0,-.86),(0,.35,-1)),((0,0,.62),(0,0,1))]),.06)               # cushion
    for s in(1,-1): A("Interior",hull([((s*(h-.2),0,0),(-s,.35,0)),((s*h,0,0),(s,.12,0)),((0,.13,0),(0,1,.08)),((0,-.34,0),(0,-1,0)),((0,0,-.8),(0,.5,-1)),((0,0,.62),(0,0,1))]),.05)
    B=M.Translation((0,0,.5))@M.Rotation(math.radians(9),4,"X"); K=lambda p,m,b=.05:A(p,move(m,B),b)
    K(part,hull(X(h-.26,.06)+[((0,-.1,0),(0,-1,0)),((0,tall-.75,0),(0,1,0)),((0,0,-.02),(0,0,-1)),((0,0,.3),(0,0,1))]),.06)
    for s in(1,-1): K("Interior",hull([((s*(h-.22),0,0),(-s,0,-.45)),((s*h,.4,0),(s,.10,0)),((0,tall-.55,0),(s*.5,1,0)),((0,-.2,0),(0,-1,0)),((0,0,-.2),(0,0,-1)),((0,0,.34),(0,0,1))]))
    K("Interior",box((0,(tall-.8)/2,.33),(w-.4,tall-.7,.08)))
    K(part,hull(X(.36,.12)+[((0,tall-.62,0),(0,-1,0)),((0,tall-.05,0),(0,1,.0)),((0,tall-.3,-.04),(0,-.12,-1)),((0,0,.24),(0,0,1))]),.07)      # headrest
    for s in(1,-1): K("InteriorTrim",rod((s*.18,tall-.85,.12),(s*.18,tall-.5,.12),.035,8),0)
    for s in(1,-1): K("Accents",box((s*.27,(tall-.8)/2+.1,-.035),(.13,tall-1.0,.03)),0)                                            # harness
    K("InteriorTrim",box((0,.3,-.05),(.26,.2,.05)),.02)
def ngon(n,r,z=0,x=0,a0=None): a0=180/n if a0 is None else a0; return [(x+r*math.cos(math.radians(a0+360/n*i)),z+r*math.sin(math.radians(a0+360/n*i))) for i in range(n)]
def build():
    side_=sp(grow(DOOR,.0)); wins=[sp(s) for s in SLIT]+[mirror(sp(s)) for s in SLIT]
    wsc=[front(WS,-6,-.5),front([(-x,y) for x,y in WS],-6,-.5)]; ZT=2.3
    L=both(LN,box((0,5,2.8),(20,10,12.7))); L=cut(L,sp(grow(DOOR,-.1)),mirror(sp(grow(DOOR,-.1))),*wins,*wsc,front(grow(HATCH,-.1),8,12),prism(ngon(8,1.52,ZT),"top",5,9),sp(arch(ZR,.1)),mirror(sp(arch(ZR,.1))),sp(arch(ZF,.1)),mirror(sp(arch(ZF,.1)))); add("Lining",L,0)
    add("DoorTrim_%",cut(both(shell(-.135,-.18),sp(grow(DOOR,-.13))),sp(DWIN),sp(arch(ZF,.1))),0); add("HatchLining",cut(both(shell(-.135,-.18),front(grow(HATCH,-.13),8,12)),front(HWIN,8,12)),0)
    add("Shadow",cut(box((0,3.0,-6.0),(4.6,2.5,4.4)),sp(arch(ZF,.1),1.7,9),mirror(sp(arch(ZF,.1),1.7,9))),0)   # engine bay: nothing to see through the gaps
    # floor, firewall, wheel boxes
    add("Interior",inside(cut(box((0,1.88,2.6),(9,.08,12.6)),sp(arch(ZR,.07),2.3,9),mirror(sp(arch(ZR,.07),2.3,9)))),0); add("Interior",inside(box((0,3.2,-3.62),(9,3.4,.1))),0)
    for z in(-1.3,): add("Trim",box((1.5,1.94,-1.9),(1.9,.05,2.4)),.02,True)
    add("Interior",inside(cut(sp(grow(arch(ZR,.13),0),2.28,5),sp(arch(ZR,.07),2.38,9))),.03,True)
    # dash: one long folded body
    D=[(-3.56,4.78),(-2.55,4.80),(-2.12,4.60),(-2.02,4.36),(-2.30,3.72),(-2.75,3.45),(-3.05,2.95),(-3.56,2.95)]
    add("Interior",both(prism(D,"side",-5,5),solid(-.24)),.05); add("Trim",both(prism([(-3.56,4.77),(-2.6,4.79),(-2.18,4.61),(-2.2,4.66),(-2.6,4.87),(-3.56,4.85)],"side",-5,5),solid(-.24)),.02)
    add("Ambient",box((0,4.30,-2.02),(5.3,.03,.03),R("X",-23)),0)
    # driver's hood and display, centre display, switch bank, vents
    fr=lambda x,y,z,w,h,t=-14:(M.Translation((x,y,z))@M.Rotation(math.radians(t),4,"X"),w,h)
    def panel(x,y,z,w,h,t=-14,rim=.07,d=.16):
        T=M.Translation((x,y,z))@M.Rotation(math.radians(t),4,"X"); add("Trim",move(cut(box((0,0,-d/2),(w+2*rim,h+2*rim,d)),box((0,0,0),(w,h,.06))),T),.02); add("Screens",move(box((0,0,-.035),(w,h,.02)),T),0)
    panel(-1.5,4.72,-2.12,1.25,.46); panel(0,4.62,-2.03,1.15,.62)
    add("Trim",hull([((0,5.16,-2.3),(0,1,.12)),((0,5.09,-2.3),(0,-1,-.12)),((-.72,5.1,0),(1,.35,0)),((-2.28,5.1,0),(-1,.35,0)),((0,0,-1.98),(0,0,1)),((0,0,-2.75),(0,0,-1))]),.03)
    for x in(-.72-.02,-2.26): add("Trim",box((x,4.92,-2.4),(.07,.5,.66)),.02)
    for x in(-2.62,.98,2.62):
        T=M.Translation((x,4.47,-2.05))@M.Rotation(math.radians(-23),4,"X"); add("Trim",move(box((0,.0,.0),(.62,.3,.08)),T),.025)
        for i in(-1,0,1): add("InteriorTrim",move(box((0,i*.085,.05),(.54,.03,.03)),T),0)
    for i in range(6): T=M.Translation((-.5+.2*i,4.06,-2.13))@M.Rotation(math.radians(-23),4,"X"); add("InteriorTrim",move(box((0,0,.02),(.13,.15,.07)),T),.015); add("Ambient",move(box((0,.045,.058),(.07,.02,.01)),T),0)
    add("Trim",tube([(1.0,4.17,-2.12),(1.0,4.12,-1.86),(2.35,4.12,-1.86),(2.35,4.17,-2.12)],.05,8),0)                       # passenger's grab bar
    add("Interior",hull(X2(.62)+[((0,3.95,0),(0,1,0)),((0,0,-3.4),(0,0,-1)),((0,1.8,0),(0,-1,0)),((0,3.75,-2.28),(0,-.45,1)),((0,2.9,-1.95),(0,0,1))]),.04)
    # centre tunnel: console, selector, cups, radio
    add("Interior",hull(X2(.52,.08,2.3)+[((0,2.85,0),(0,1,0)),((0,1.8,0),(0,-1,0)),((0,0,-2.0),(0,0,-1)),((0,2.4,1.0),(0,.2,1))]),.05)
    add("Trim",box((0,2.87,-.95),(.72,.05,1.0)),.02); add("Seats",box((0,2.97,.42),(.86,.24,1.0)),.05)
    for x in(-.19,.19): add("Trim",lathe([(0,.15),(.05,.15),(.05,.125),(-.0,.125)],(x,2.88,-.3),axis="Y",seg=20),0); add("Shadow",lathe([(0,0),(.012,.125),(0,.125)],(x,2.89,-.3),axis="Y",seg=20,closed=False),0)
    P0=V((0,2.88,-1.15)); add("ShifterDark",hull(X2(.09,.05,2.9)+[((0,3.32,0),(0,1,.3)),((0,2.88,0),(0,-1,0)),((0,3,-1.27),(0,.3,-1)),((0,3,-1.06),(0,-.1,1))]),.02); add("ShifterMetal",box((0,3.32,-1.19),(.24,.13,.2)),.03); add("ShifterAccent",box((0,3.395,-1.19),(.1,.015,.08)),0)
    for i in range(3): add("InteriorTrim",lathe([(0,0),(0,.07),(.06,.06),(.06,0)],(-.2+.2*i,2.89,-.72),axis="Y",seg=14,closed=False),0)
    # steering wheel, column
    C=V((-1.5,4.02,-1.62)); ax=V((0,.42,.91)).normalized(); TW=M.Translation(C)@V((0,0,1)).rotation_difference(ax).to_matrix().to_4x4(); W=lambda p,m,b=.0:add(p,move(m,TW),b)
    r=.70; pts=[]
    for i in range(28):
        a=math.radians(-90+360/28*(i+.5)); x,y=r*math.cos(a),r*math.sin(a); pts.append((x,max(y,-.52)))
    ringm=cut(prism(grow(pts,.07),"front",-.065,.065),prism(grow(pts,-.07),"front",-1,1)); W("SteeringWheel",ringm,.035)
    W("SteeringWheelDark",hull([((.27,0,0),(1,.2,0)),((-.27,0,0),(-1,.2,0)),((0,.17,0),(0,1,.1)),((0,-.24,0),(0,-1,.1)),((0,0,.03),(0,0,1)),((0,0,-.12),(0,0,-1))]),.03)
    for s in(1,-1): W("SteeringWheelMetal",hull([((s*.2,0,0),(-s,0,0)),((s*.66,0,0),(s,0,0)),((0,.1,0),(-s*.05,1,0)),((0,-.1,0),(0,-1,0)),((0,0,-.0),(0,0,1)),((0,0,-.07),(0,0,-1))]),.02); W("SteeringWheelDark",box((s*.4,0,.01),(.2,.12,.03)),.012)
    W("SteeringWheelMetal",box((0,-.4,-.03),(.16,.34,.06)),.02); W("SteeringWheelAccent",box((0,.70,0),(.1,.15,.145)),.02); W("SteeringWheelAccent",hull([((.07,.0,0),(1,-.25,0)),((-.07,0,0),(-1,-.25,0)),((0,.07,0),(0,1,0)),((0,-.08,0),(0,-1,0)),((0,0,.045),(0,0,1)),((0,0,0),(0,0,-1))]),0); W("NitroButton",lathe([(.0,0),(.0,.055),(.06,.05),(.06,0)],(-.4,-.13,.0),axis="Z",seg=14,closed=False),0)
    add("Trim",rod(C-ax*.1,C-ax*.85,.13,14),0); add("Trim",box(C-ax*.36,(.4,.3,.42),R("X",-25)),.04)
    # pedals
    for n,x,w,h in(("PedalClutch",-2.25,.3,.3),("PedalBrake",-1.6,.42,.3),("PedalThrottle",-1.08,.26,.55)):
        T=M.Translation((x,2.42,-3.02))@M.Rotation(math.radians(-28),4,"X")
        if n=="PedalClutch": add("Trim",move(box((0,-.12,0),(.4,.75,.07)),T),.02); continue
        add(n,move(box((0,0,0),(w,h,.06)),T),.02); add(n+"Dark",move(rod((0,0,-.03),(0,.95,-.28),.045,8),T),0)
        for i in range(3): add(n+"Dark",move(box((0,-h*.3+i*h*.3,.035),(w*.7,.04,.02)),T),0)
    # seats
    for s in(-1,1):
        seat((s*1.5,2.72,-.55)); add("InteriorTrim",box((s*1.5,2.1,-.55),(.95,.6,.95)),.04)
    for z in(4.75,6.65):
        for s in(-1,1): seat((s*1.62,3.12,z),face=90*s,tall=2.5,w=1.6); add("InteriorTrim",box((s*1.7,2.3,z),(.7,.98,1.1)),.04)
    # gunner's stand: plate on a post, ladder rung, ring under the hole
    add("InteriorTrim",prism(ngon(8,.95,ZT),"top",3.0,3.1),.03); add("Trim",rod((0,1.8,ZT),(0,3.0,ZT),.16,12),0); add("Trim",prism(ngon(8,.5,ZT),"top",1.8,1.92),.03)
    for i in range(5): add("Trim",box((0,3.11,ZT-.5+.25*i),(1.1,.03,.09)),0)
    add("Trim",cut(prism(ngon(8,1.62,ZT),"top",6.78,7.0),prism(ngon(8,1.50,ZT),"top",6,8)),.03)
    for s in(-1,1): add("Accents",tube([(s*1.45,6.8,ZT+.5),(s*1.42,5.9,ZT+.5),(s*1.1,5.7,ZT+.5)],.045,8),0)
    # roof: two lamps, grab bars, mirror
    for z in(-.9,4.9,7.0): add("Trim",box((0,6.86,z),(1.1,.08,.34)),.02); add("Ambient" if z>0 else "InteriorTrim",box((0,6.815,z),(.9,.02,.2)),0)
    for z in(4.75,6.65): add("Trim",tube([(1.7,6.9,z-.6),(1.7,6.55,z-.5),(1.7,6.55,z+.5),(1.7,6.9,z+.6)],.045,8),0,True)
    add("Trim",rod((0,6.85,-2.0),(0,6.55,-1.95),.04,8),0); add("Trim",box((0,6.42,-1.92),(1.0,.3,.08),R("X",8)),.03)
    # behind the driver: extinguisher; doors: armrest, pull, pocket, lock lever
    add("Accents",lathe([(0,0),(0,.17),(.75,.17),(.88,.07),(.95,.07),(.95,0)],(-2.75,2.0,1.25),axis="Y",seg=20,closed=False),0); add("Trim",box((-2.75,2.98,1.2),(.12,.12,.3)),.02); add("Trim",box((-2.93,2.4,1.25),(.1,.6,.3)),.02)
    k=lambda y,z,d=0: ray(y,z)-.19-d
    dz=-1.1; bd=lambda m:both(m,both(solid(-.175),sp(grow(DOOR,-.17))))
    add("DoorCloth_%",bd(sp([(-1.85,3.45),(-1.7,4.25),(.35,4.25),(.35,3.45)],3.42)),.03)
    add("DoorDetail_%",bd(hull([((3.12,3.3,0),(-1,.3,0)),((4,0,0),(1,0,0)),((0,3.42,0),(0,1,0)),((3.3,3.16,0),(.3,-1,0)),((3.3,0,-1.8),(-.2,0,-1)),((3.3,0,.1),(-.2,0,1))])),.04)
    add("DoorDark_%",bd(hull([((3.22,0,0),(-1,0,0)),((4,0,0),(1,0,0)),((0,2.85,0),(0,1,0)),((0,2.15,0),(0,-1,0)),((3.3,0,-1.7),(-.3,0,-1)),((3.3,0,.3),(-.3,0,1))])),.03)
    add("DoorDetail_%",tube([(3.55,3.85,-1.75),(3.3,3.85,-1.7),(3.3,3.85,-1.25),(3.55,3.85,-1.2)],.045,8),0); add("DoorAccent_%",box((3.36,3.62,-.4),(.04,.05,1.0)),0)
def X2(x,s=0,y=0): return [((x,y,0),(1,s,0)),((-x,y,0),(-1,s,0))]
def speck():  # hidden in the roof lining: the game seats the driver under the middle of "Glass"
    add("Glass",box((2.0,6.93,1.3),(.02,.02,.02)),0)
