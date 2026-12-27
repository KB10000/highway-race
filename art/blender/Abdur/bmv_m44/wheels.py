# wheels.py (BMV M44): five broad spokes with a raised middle and a groove;
# rims, tyres, brakes, calipers. Wheels stand upright (no camber) so they can roll. Runs inside asm.py after details.py
BEVEL_RIM=True; _ab=add_bm; KX,KR=.960,.3356/.349
def add_bm(part,bm,mirror=False,angle=32):      # everything below is drawn at the size of a bigger wheel and brought to this car's 19 inch set
    for v in bm.verts: v.co.x=WXC+(v.co.x-WXC)*KX; v.co.y=WHY[0]+(v.co.y-WHY[0])*KR; v.co.z=WHY[1]+(v.co.z-WHY[1])*KR
    _ab(part,bm,mirror,angle)
WXC=.777; WX=WHL; RT=.349
K_=.349/.352      # radii scaled from the S5 tyre to this one
_lt=lathe
def lathe(c,ax,prof,seg=24,cap0=False,cap1=False):      # profiles centred on the axle are given for the bigger S5 wheel
    big=tuple(ax)==(1,0,0) and abs(c[1]-WHY[0])<1e-6 and abs(c[2]-WHY[1])<1e-6
    return _lt(c,ax,[(r*K_,h) for r,h in prof] if big else prof,seg,cap0,cap1)
WHY=[0,0]
for wi,(wy,cz) in enumerate(WX):
    WHY[:]=[wy,cz]
    WXC=(.7770,.7770)[wi]   # front tyres sit clear of the arch lip
    c=(WXC,wy,cz); X=(1,0,0)
    tp=[(.2640,.119),(.2660,.1215),(.2715,.1285),(.2760,.1315),(.2840,.1320),(.2850,.1308),(.3100,.1262),(.3300,.1224),(.3440,.1160),(.3500,.1050),(.3518,.090),(.3520,.0480),(.3460,.0455),(.3460,.0415),(.3520,.0390),(.3520,.0050),(.3460,.0025),(.3460,-.0025),(.3520,-.0050),(.3520,-.0390),(.3460,-.0415),(.3460,-.0455),(.3520,-.0480),(.3518,-.090),(.3490,-.108),(.3400,-.122),(.3100,-.1300),(.2820,-.1310),(.2640,-.121)]
    add_bm("Wheels",lathe(c,X,tp,36),True,50)
    for r0_,r1_,h_ in ((.3205,.3230,.0010),(.2905,.2925,.0010)): xs=lambda r:float(np.interp(r,[.2850,.3100,.3300,.3440],[.1308,.1262,.1224,.1160])); add_bm("Wheels",lathe(c,X,[(r0_-.0008,xs(r0_)-.0004),(r0_,xs(r0_)+h_),(r1_,xs(r1_)+h_),(r1_+.0008,xs(r1_)-.0004)],52),True,40)     # raised rings on the side wall
    for k in range(31):   # tread blocks run over the shoulder
        a=2*pi*(k+.5)/31; R=[]
        for r_,x_ in ((.3300,.1224),(.3440,.1160),(.3500,.1050),(.3517,.0920)):
            nx,nr=(1,.25) if r_<.335 else (.85,.55) if r_<.345 else (.5,.86) if r_<.351 else (.1,1); hh=.0012; R.append([(c[0]+x_+nx*l,wy+math.cos(a+t)*(r_*K_+nr*l),cz+math.sin(a+t)*(r_*K_+nr*l)) for t,l in ((-.028,-.0008),(-.024,hh),(.024,hh),(.028,-.0008))])
        add_bm("Wheels",loft(R),True,30)
    pol=lambda r,a:(r*math.cos(a),r*math.sin(a)); D5=2*pi/5
    # one arm of a forked pair, in real millimetres measured from the wheel nut's own direction: raised face, a step down, a sloping inner flank
    ST=[(34,5,9,26,36,97,100,100,99),(50,13.5,16,28,36,96,106,104,100),(70,8.5,13,21.5,30,101,112,108,88),(80,5.5,10.5,20,28.5,101,117,112,84),(100,4.4,8.6,18.5,29.6,95,124.5,119,98),(110,4.8,8.4,17.4,30.6,95,128,121,108),(122,5,8.3,16.6,30.6,95,131,122.5,112),(136,5.1,8.2,16.3,28.8,97,132,123,113),(166,5.2,7.8,15.9,21.6,101,132.4,124.5,117),(174,6.4,8.9,15.8,20.2,103,132.5,125,119),(184,9.8,11.4,15.8,19,107,132.6,126,120),(208,10.6,11.8,15.8,18.7,109,132.8,127,121),(240,9.4,11.5,16.4,19.8,118,133.2,129,124),(250,8.8,11.4,16.6,20.4,125,132.8,130.5,127.5),(258,8.4,11.2,16.8,21,118,126,125,122)]
    q_=lambda r,a,h:(c[0]+h/1000/KX,wy+r/1000/KR*math.cos(a),cz+r/1000/KR*math.sin(a))
    def spoke(b,s):
        R=[]
        for r,a0,a1,a2,a3,h0,h1,h2,h3 in ST:
            e=.32/r*180/pi*2; f=lambda d,h:q_(r,b+s*math.radians(d),h); dp=30 if r<225 else 20
            R.append([f(a0-.4,h0-dp),f(a0,h0),f(a1-e*.5,h1-1.2),f(a1+e*.6,h1),f(a2-e*.6,h1),f(a2+e*.4,h1-.8),f(a2+e*1.6,h2),f(a3-e,h3),f(a3,h3-2.2),f(a3+.4,h3-dp)])
        add_bm("Rims",loft(R,False,False,False) if s<0 else loft([r[::-1] for r in R],False,False,False),True,26)
    for k in range(5):
        for s_ in (1,-1): spoke(pi/2+D5*k,s_)
        a0=pi/2+D5*(k+.5); R=[]      # cross piece that ties the two arms of a fork together, widening into them
        for d in np.linspace(-7.8,7.8,6): t=(d/7.8)**2; f=lambda r,h:q_(r,a0+math.radians(d),h); R.append([f(118-t*3,78),f(118-t*3,108.5),f(120.5-t*3,111.2),f(132+t*2.5,111.2),f(135+t*2.5,108.5),f(135+t*2.5,78)])
        add_bm("Rims",loft(R),True,28)
    for k in range(5):
        b_=pi/2+D5*k; pc=(c[0],wy+.0560*math.cos(b_),cz+.0560*math.sin(b_)); add_bm("Rims",lathe(pc,X,[(.0165,.060),(.0165,.0850),(.0157,.0866),(.0137,.0866),(.0126,.0850),(.0124,.0720)],12),True,35)     # raised pocket round each nut
        add_bm("Wheels",lathe(pc,X,[(.0126,.0720),(.0060,.0720)],10),True,30); add_bm("Chrome",lathe(pc,X,[(.0085,.0715),(.0085,.0850),(.0062,.0875)],6,False,True),True,30)
    add_bm("Rims",lathe(c,X,[(.0365,.080),(.0365,.0905),(.0350,.0922),(.0315,.0922),(.0308,.0912)],28,False,True),True,35); roundel((c[0]+.0908,wy,cz),X,.0300,.0020)   # plain cap
    add_bm("Rims",lathe(c,X,[(.2720,.1180),(.2720,.1330),(.2705,.1345),(.2655,.1378),(.2630,.1378),(.2535,.1330),(.2440,.1300),(.2415,.1275),(.2385,.0980),(.2370,.0450),(.2430,-.02),(.2470,-.10),(.2720,-.118)],36),True,40)   # lip and barrel
    add_bm("Rims",lathe(c,X,[(.0780,.034),(.0780,.0680),(.0740,.0730),(.0600,.0800),(.0500,.0865),(.0430,.0985),(.0410,.1005),(.0385,.1015),(.0362,.1000),(.0360,.0900)],24,False,True),True,35)   # hub behind the arms
    rd=.200 if wi==0 else .189; add_bm("Brakes",lathe(c,X,[(.088,.030),(rd,.030),(rd+.001,.028),(rd+.001,.006),(rd,.004),(.088,.004)],44),True,35)
    for i in range(30):   # drilled disc
        a=2*pi*i/30; q=.120+.0230*(i%3) if wi==0 else .115+.021*(i%3); q*=K_; o=Vector((c[0]+.0304,wy+q*math.cos(a),cz+q*math.sin(a))); add_bm('Wheels',lathe(tuple(o),X,[(.0036,0)],6,False,True),True,60)
    a=math.radians(198); add_bm('InteriorTrim' if False else 'Brakes',lathe((c[0]+.080,wy+.2100*math.cos(a),cz+.2100*math.sin(a)),(1,-.35*math.cos(a),-.35*math.sin(a)),[(.0042,-.004),(.0042,.018),(.0050,.0185),(.0050,.0260),(.0030,.0275)],8,False,True),True,40)   # valve
    # caliper: a shaped block that straddles the disc, behind the front axle and ahead of the rear one
    ca,sp,r0,r1=(math.radians(0),math.radians(36),.128,.2160) if wi==0 else (math.radians(0),math.radians(28),.122,.2060); RR=[]
    for t,e,xo in ((-1,.55,.046),(-.93,.80,.053),(-.70,.97,.059),(-.40,1,.0605),(-.34,.93,.054),(-.10,.93,.054),(-.04,1,.0605),(.45,1,.0605),(.72,.95,.059),(.93,.78,.053),(1,.55,.046)):
        a=ca+t*sp; er=Vector((0,math.cos(a),math.sin(a))); O=Vector(c); top=max(rd*K_+.006,r0+(r1-r0)*e); rb=r0+(1-e)*.018
        RR.append([O+er*q+Vector((x,0,0)) for q,x in ((rb,.036),(rb,max(xo-.012,.0365)),(rb+.010,xo),(top-.024,xo),(top-.006,xo-.014),(top,xo-.028),(top,-.012),(top-.010,-.022),(rb,-.022),(rb,.0015),(rd*K_+.0035,.0015),(rd*K_+.0035,.036))])
    add_bm("Calipers",loft(RR),True,30)
    for t in (-.62,.62):   # caliper bolts and bleed nipple
        a=ca+t*sp*.55; rr=(r0+r1)/2-.006; add_bm("Calipers",lathe((c[0]+.0575,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0085,0),(.0085,.0036),(.0060,.0046)],10,False,True),True,35)
    for t in (.05,.15,.25,.35):      # cooling ribs on the flat of the caliper
        a=ca+t*sp; O=Vector(c); er=Vector((0,math.cos(a),math.sin(a))); et=Vector((0,-math.sin(a),math.cos(a))); add_bm("Calipers",loft([[O+er*q+et*e+Vector((x,0,0)) for e,x in ((-.0024,.0600),(-.0017,.0632),(.0017,.0632),(.0024,.0600))] for q in (r0+.016,r1-.030)]),True,30)
    a=ca+(.80 if wi==0 else -.80)*sp; rr=r1-.020; add_bm("Calipers",lathe((c[0]+.050,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0036,0),(.0036,.009),(.0024,.012)],8,False,True),True,40)
add_bm=_ab; lathe=_lt
