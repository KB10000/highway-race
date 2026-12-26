# rims, tyres, brakes, calipers. Wheels stand upright (no camber) so they can roll. Runs inside asm.py after details.py
BEVEL_RIM=True; WXC=.780; WX=WHL; RT=.322
K_=.322/.352      # radii scaled from the S5 tyre to this one
_lt=lathe
def lathe(c,ax,prof,seg=24,cap0=False,cap1=False):      # profiles centred on the axle are given for the bigger S5 wheel
    big=tuple(ax)==(1,0,0) and abs(c[1]-WHY[0])<1e-6 and abs(c[2]-WHY[1])<1e-6
    return _lt(c,ax,[(r*K_,h) for r,h in prof] if big else prof,seg,cap0,cap1)
WHY=[0,0]
for wi,(wy,cz) in enumerate(WX):
    WHY[:]=[wy,cz]
    WXC=(.7760,.7840)[wi]   # front tyres sit clear of the arch lip
    c=(WXC,wy,cz); X=(1,0,0)
    tp=[(.2640,.119),(.2660,.1215),(.2715,.1285),(.2760,.1315),(.2840,.1320),(.2850,.1308),(.3100,.1262),(.3300,.1224),(.3440,.1160),(.3500,.1050),(.3518,.090),(.3520,.0480),(.3460,.0455),(.3460,.0415),(.3520,.0390),(.3520,.0050),(.3460,.0025),(.3460,-.0025),(.3520,-.0050),(.3520,-.0390),(.3460,-.0415),(.3460,-.0455),(.3520,-.0480),(.3518,-.090),(.3490,-.108),(.3400,-.122),(.3100,-.1300),(.2820,-.1310),(.2640,-.121)]
    add_bm("Wheels",lathe(c,X,tp,52),True,50)
    for r0_,r1_,h_ in ((.3205,.3230,.0010),(.2905,.2925,.0010)): xs=lambda r:float(np.interp(r,[.2850,.3100,.3300,.3440],[.1308,.1262,.1224,.1160])); add_bm("Wheels",lathe(c,X,[(r0_-.0008,xs(r0_)-.0004),(r0_,xs(r0_)+h_),(r1_,xs(r1_)+h_),(r1_+.0008,xs(r1_)-.0004)],52),True,40)     # raised rings on the side wall
    for k in range(52):   # tread blocks run over the shoulder
        a=2*pi*(k+.5)/52; R=[]
        for r_,x_ in ((.3300,.1224),(.3440,.1160),(.3500,.1050),(.3517,.0920)):
            nx,nr=(1,.25) if r_<.335 else (.85,.55) if r_<.345 else (.5,.86) if r_<.351 else (.1,1); hh=.0012; R.append([(c[0]+x_+nx*l,wy+math.cos(a+t)*(r_*K_+nr*l),cz+math.sin(a+t)*(r_*K_+nr*l)) for t,l in ((-.028,-.0008),(-.024,hh),(.024,hh),(.028,-.0008))])
        add_bm("Wheels",loft(R),True,30)
    pol=lambda r,a:(r*math.cos(a),r*math.sin(a)); D5=2*pi/5
    def ridge(a,r0,r1,w0,w1,h0,h1):     # slim spoke with a knife edge along its middle
        t=np.array([math.cos(a),math.sin(a)]); q=np.array([-t[1],t[0]]); R=[]
        for f in (0,.10,.35,.65,.90,1):
            r=(r0+(r1-r0)*f)*K_; w=(w0+(w1-w0)*f)*(1.45-1.5*f if f<.3 else 1); h=h0+(h1-h0)*f-.006*math.sin(pi*f); p=t*r
            R.append([(c[0]+x_,wy+p[0]+q[0]*o_,cz+p[1]+q[1]*o_) for o_,x_ in ((-w*1.35,h-.036),(-w*1.15,h-.0125),(-w*.80,h-.0085),(-w*.14,h),(w*.14,h),(w*.80,h-.0085),(w*1.15,h-.0125),(w*1.35,h-.036))])
        add_bm("Rims",loft(R),True,28)
    for k in range(10):
        a=-pi/2+k*pi/5; ridge(a,.079 if k%2==0 else .034,.2580,.0125,.0066,.0905 if k%2==0 else .0950,.1240)
    for k in range(5):
        b_=-pi/2+D5*k; pc=(c[0],wy+.0560*math.cos(b_),cz+.0560*math.sin(b_)); add_bm("Rims",lathe(pc,X,[(.0205,.060),(.0205,.0880),(.0192,.0905),(.0165,.0905),(.0152,.0885),(.0150,.0720)],18),True,35)     # raised pocket round each nut
        add_bm("Wheels",lathe(pc,X,[(.0150,.0720),(.0060,.0720)],14),True,30); add_bm("Chrome",lathe(pc,X,[(.0085,.0715),(.0085,.0850),(.0062,.0875)],6,False,True),True,30)
    add_bm("Rims",lathe(c,X,[(.0300,.088),(.0300,.0985),(.0285,.1000),(.0235,.1000),(.0228,.0990)],20,False,True),True,35)   # plain cap
    add_bm("Rims",lathe(c,X,[(.2720,.1180),(.2720,.1330),(.2705,.1345),(.2648,.1345),(.2622,.1240),(.2520,.1170),(.2445,.1060),(.2370,.0940),(.2285,.0760),(.2285,.0660),(.2370,.0450),(.2430,-.02),(.2470,-.10),(.2720,-.118)],52),True,40)   # lip and barrel
    add_bm("Rims",lathe(c,X,[(.0800,.034),(.0800,.0640),(.0770,.0690),(.0560,.0715),(.0360,.0760),(.0300,.0900)],30,False,True),True,35)   # hub behind the arms
    rd=.176 if wi==0 else .164; add_bm("Brakes",lathe(c,X,[(.088,.030),(rd,.030),(rd+.001,.028),(rd+.001,.006),(rd,.004),(.088,.004)],44),True,35)
    for i in range(30):   # drilled disc
        a=2*pi*i/30; q=.112+.0180*(i%3) if wi==0 else .108+.017*(i%3); q*=K_; o=Vector((c[0]+.0304,wy+q*math.cos(a),cz+q*math.sin(a))); add_bm('Wheels',lathe(tuple(o),X,[(.0036,0)],6,False,True),True,60)
    a=math.radians(198); add_bm('InteriorTrim' if False else 'Brakes',lathe((c[0]+.080,wy+.2100*math.cos(a),cz+.2100*math.sin(a)),(1,-.35*math.cos(a),-.35*math.sin(a)),[(.0042,-.004),(.0042,.018),(.0050,.0185),(.0050,.0260),(.0030,.0275)],8,False,True),True,40)   # valve
    # caliper: a shaped block that straddles the disc, behind the front axle and ahead of the rear one
    ca,sp,r0,r1=(math.radians(0),math.radians(38),.112,.2000) if wi==0 else (math.radians(180),math.radians(30),.108,.1860); RR=[]
    for t,e,xo in ((-1,.55,.046),(-.93,.80,.053),(-.70,.97,.059),(-.40,1,.0605),(-.34,.93,.054),(-.10,.93,.054),(-.04,1,.0605),(.45,1,.0605),(.72,.95,.059),(.93,.78,.053),(1,.55,.046)):
        a=ca+t*sp; er=Vector((0,math.cos(a),math.sin(a))); O=Vector(c); top=max(rd*K_+.006,r0+(r1-r0)*e); rb=r0+(1-e)*.018
        RR.append([O+er*q+Vector((x,0,0)) for q,x in ((rb,.036),(rb,max(xo-.012,.0365)),(rb+.010,xo),(top-.024,xo),(top-.006,xo-.014),(top,xo-.028),(top,-.012),(top-.010,-.022),(rb,-.022),(rb,.0015),(rd*K_+.0035,.0015),(rd*K_+.0035,.036))])
    add_bm("Calipers",loft(RR),True,30)
    for t in (-.62,.62):   # caliper bolts and bleed nipple
        a=ca+t*sp*.55; rr=(r0+r1)/2-.006; add_bm("Calipers",lathe((c[0]+.0575,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0085,0),(.0085,.0036),(.0060,.0046)],10,False,True),True,35)
    a=ca+(.80 if wi==0 else -.80)*sp; rr=r1-.020; add_bm("Calipers",lathe((c[0]+.050,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0036,0),(.0036,.009),(.0024,.012)],8,False,True),True,40)
