# Roof gun. Local studs: ring centre on the roof = origin. "Ring" stays, YAW parts turn, PITCH parts turn and tilt about PIV.
from tk import *
import tk
PIV=(0,1.15,-1.0)
YAW=("Shield","ShieldGlass","Cradle","Ammo"); PITCH=("Receiver","Barrels","Grips","Sight","SightGlass","GunAccent")
def ng(ap,n=8): r=ap/math.cos(math.pi/n); return [(r*math.cos(math.radians(22.5+45*i)),r*math.sin(math.radians(22.5+45*i))) for i in range(n)]
def build(at=(0,0,0),pre="G_"):
    keep=dict(tk.PARTS); tk.PARTS.clear(); T0=M.Translation(V(at)); TP=T0@M.Translation(V(PIV))
    A=lambda n,m,b=.03,sym=False: add(n,move(m,T0),b,sym); G=lambda n,m,b=.02,sym=False: add(n,move(m,TP),b,sym)
    A("Ring",cut(prism(ng(1.98),"top",-.12,.22),prism(ng(1.52),"top",-1,1)),.05); A("Ring",cut(prism(ng(1.86),"top",.2,.34),prism(ng(1.56),"top",-1,1)),.03)
    for i in range(16):
        a=math.radians(22.5*i+11.25); r=1.86/ (math.cos(math.radians(((22.5*i+11.25+22.5)%45)-22.5))); A("Ring",move(lathe([(.2,0),(.2,.055),(.255,.055),(.27,.03),(.27,0)],(0,0,0),axis="Y",seg=6,closed=False),M.Translation((r*1.0*math.cos(a),0,r*math.sin(a)))),0)
    # shield: folded octagon wall, high in front, low behind, open slot for the gun
    lean=.09
    def wall(o): return hull([((0,0,0),(0,-1,0)),((0,3,0),(0,1,0))]+[((1.86*math.cos(math.radians(45*i)),.36,1.86*math.sin(math.radians(45*i))),(math.cos(math.radians(45*i)),lean,math.sin(math.radians(45*i)))) for i in range(8)]) if o==0 else hull([((0,-1,0),(0,-1,0)),((0,4,0),(0,1,0))]+[(((1.86+o)*math.cos(math.radians(45*i)),.36,(1.86+o)*math.sin(math.radians(45*i))),(math.cos(math.radians(45*i)),lean,math.sin(math.radians(45*i)))) for i in range(8)])
    S=lambda o,i: cut(wall(o),wall(i)); prof=[(-3,.36),(-3,2.0),(-.95,2.0),(.35,1.62),(1.0,.95),(3,.95),(3,.36)]
    slot=box((0,2,-2),(.96,2.6,2)); sh=cut(both(S(0,-.09),prism(prof,"side",-5,5)),slot)
    wins=[]
    for ang,w,y0,y1 in((45,.86,1.05,1.78),(90,.80,1.05,1.5)):   # diagonal and side panes
        for s in(1,-1):
            m=M.Rotation(math.radians(-s*ang),4,"Y"); wins.append((m,w,y0,y1))
    def pane(m,w,y0,y1,g,z0=-3,z1=-.9): return move(prism([(-w/2-g,y0-g),(-w/2+.08-g,y1+g),(w/2-.08+g,y1+g),(w/2+g,y0-g)],"front",z0,z1),m)
    sh=cut(sh,*[pane(*k,0) for k in wins]); A("Shield",sh,.025)
    for k in wins: A("ShieldGlass",both(S(-.02,-.075),pane(*k,.0)),0); A("Shield",both(S(.035,-.11),cut(pane(*k,.07),pane(*k,-.015,-4,0))),.015)
    A("Shield",cut(prism(ng(1.9),"top",.35,.47),prism(ng(1.58),"top",-1,1)),.03)
    for s in(1,-1): # thick lips either side of the slot, bolts
        A("Shield",both(S(.05,-.16),box((s*.52,1.2,-2),(.1,1.68,2))),.02)
        for y in(.62,1.05,1.85): A("Shield",lathe([(-.02,0),(-.02,.045),(.04,.045),(.055,.025),(.055,0)],(s*.66,y,-1.86-(.36-y)*lean),axis="Z",seg=6,closed=False,frm=M.Rotation(math.pi/2,3,"Y")),0)
    # cradle: two arms from the turning ring up to the trunnion
    for s in(1,-1):
        A("Cradle",hull([((s*.42,0,0),(-s,0,0)),((s*.54,0,0),(s,0,0)),((0,.40,0),(0,-1,0)),((0,1.32,0),(0,1,0)),((0,.45,-1.62),(0,.42,-1)),((0,.45,-.5),(0,.42,1))]),.03)
        A("Cradle",rod((s*.40,PIV[1],PIV[2]),(s*.64,PIV[1],PIV[2]),.13,16),.0)
        A("Cradle",box((s*.62,.52,-1.1),(.5,.16,.9)),.03)
        A("Ammo",hull([((s*.62,0,0),(-s,0,0)),((s*1.10,0,0),(s,0,0)),((0,.60,0),(0,-1,0)),((0,1.12,0),(0,1,0)),((0,0,-1.42),(0,0,-1)),((0,0,-.62),(0,0,1))]),.035); A("Ammo",box((s*.86,1.13,-1.02),(.3,.05,.5)),.015); A("Ammo",box((s*.86,.86,-.60),(.2,.22,.04)),.012)
        for i in range(6): A("Cradle",box((s*(.60-.045*i),1.17+.012*i-(.0),-1.3),(.035,.11,.24)),.008)
    # gun
    G("Receiver",hull([((.29,0,0),(1,0,0)),((-.29,0,0),(-1,0,0)),((0,.20,0),(0,1,0)),((0,-.26,0),(0,-1,0)),((.29,.10,0),(1,1.1,0)),((-.29,.10,0),(-1,1.1,0)),((0,-.26,-.55),(0,-.8,-1)),((0,0,-.95),(0,0,-1)),((0,0,.72),(0,0,1)),((0,.2,.55),(0,1,.9))]),.03)
    G("Receiver",box((0,.215,.05),(.3,.05,.86)),.015); G("Receiver",box((0,-.02,-.98),(.6,.34,.16)),.03)
    for s in(1,-1):
        G("Receiver",box((s*.295,-.02,.18),(.04,.16,.42)),.012); G("Receiver",rod((s*.29,-.12,.35),(s*.42,-.12,.35),.035,8),0)
        x=s*.165; G("Barrels",rod((x,0,-.95),(x,0,-3.55),.062,14),0)
        J=prism([(x+.125*math.cos(math.radians(22.5+45*i)),.125*math.sin(math.radians(22.5+45*i))) for i in range(8)],"front",-2.5,-1.02)
        J=cut(J,prism([(x+.085*math.cos(math.radians(30*i)),.085*math.sin(math.radians(30*i))) for i in range(12)],"front",-3,-.5),*[box((x,0,-1.22-.24*i),(.4,.09,.13)) for i in range(5)],*[box((x,0,-1.22-.24*i),(.09,.4,.13)) for i in range(5)]); G("Barrels",J,.008)
        br=cut(prism([(x+.115*math.cos(math.radians(22.5+45*i)),.115*math.sin(math.radians(22.5+45*i))) for i in range(8)],"front",-3.98,-3.5),prism([(x+.05*math.cos(math.radians(45*i)),.05*math.sin(math.radians(45*i))) for i in range(8)],"front",-5,-3.62),box((x,0,-3.72),(.5,.1,.08)),box((x,0,-3.86),(.5,.1,.08))); G("Barrels",br,.012)
    G("Barrels",box((0,0,-2.56),(.62,.3,.09)),.025); G("GunAccent",box((0,.156,-2.56),(.3,.012,.05)),0)
    for s in(1,-1): G("Grips",tube([(s*.14,-.1,.7),(s*.26,-.1,.86),(s*.26,-.1,.94)],.035,8),0); G("Grips",hull([((s*.26+.055,0,0),(1,0,0)),((s*.26-.055,0,0),(-1,0,0)),((0,.13,0),(0,1,0)),((0,-.28,0),(0,-1,0)),((0,0,.88),(0,.12,-1)),((0,0,1.01),(0,-.12,1))]),.035)
    G("Grips",box((0,-.02,.9),(.42,.05,.06)),.015); G("GunAccent",box((0,.0,.935),(.12,.09,.03)),.01)
    # sight: rail, folded hood, glass
    G("Sight",box((0,.29,.02),(.26,.12,.5)),.02); W=lambda g,a,b: prism([(-.25-g,.36-g),(-.25-g,.74),(-.17-g*.5,.84+g),(.17+g*.5,.84+g),(.25+g,.74),(.25+g,.36-g)],"front",a,b)
    G("Sight",cut(W(.045,-.2,.12),W(0,-1,1)),.012); G("SightGlass",W(.01,-.1,-.085),0); G("Sight",rod((.29,.5,-.04),(.36,.5,-.04),.05,10),0)
    out={k:v for k,v in tk.PARTS.items()}; tk.PARTS.clear(); tk.PARTS.update(keep)
    for k,v in out.items(): tk.PARTS[pre+k]=v
