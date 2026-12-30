# wheels.py (Porshe 992): five pairs of slim spokes joined by a U at the hub, centre lock, drilled discs with a bolted ring,
# yellow callipers. All radii and heights measured with wmeas.py. Wheels stand upright so they can roll. Runs inside asm.py
BEVEL_RIM=True; X=(1,0,0); D5=2*pi/5
for wi,(wy,cz) in enumerate(WHL):
    F=wi==0; RT=cz; c0=(0,wy,cz); W0,W1=(.651,.9155) if F else (.621,.9465); G=.267 if F else .282      # tyre inner and outer face, rim edge radius
    MX=(W0+W1)/2; HW=(W1-W0)/2
    P_=lambda r,a,x:Vector((x,wy+r*math.cos(a),cz+r*math.sin(a)))
    def ring(part,prof,seg,cap0=False,cap1=False,ang=38): add_bm(part,lathe(c0,X,prof,seg,cap0,cap1),True,ang)
    #---- tyre: side wall, shoulder, four grooves
    s=RT-G; q=lambda u,x:(G+s*u,x)      # u 0 at the rim, 1 on the road
    side=[(-.02,-.012),(.03,-.004),(.10,0),(.22,0),(.40,-.003),(.62,-.009),(.78,-.017),(.89,-.028),(.96,-.042),(.992,-.058),(1,-.074)]
    tr=[]; xs_=[HW*k for k in (.36,.02,-.32)]
    for x in xs_: tr+=[(1,x+.0055),(.925,x+.0042),(.925,x-.0042),(1,x-.0055)]
    tp=[q(u,MX+HW+h) for u,h in side]+[q(u,MX+x) for u,x in tr]+[q(u,MX-HW-h) for u,h in side[::-1]]; ring("Wheels",tp,44,ang=50)
    sx=lambda r:MX+HW+float(np.interp((r-G)/s,[u for u,_ in side],[h for _,h in side]))
    for u in (.16,.52): r0=G+s*u; ring("Wheels",[(r0-.0008,sx(r0)-.0004),(r0,sx(r0)+.0011),(r0+.0024,sx(r0+.0024)+.0011),(r0+.0032,sx(r0+.0032)-.0004)],56)
    for k in range(36):   # cuts over the shoulder
        a=2*pi*(k+.5)/36; R=[]
        for u in (.80,.90,.965,.995):
            r=G+s*u; x=sx(r); nx,nr=(.95,.3) if u<.85 else (.8,.6) if u<.93 else (.5,.86) if u<.98 else (.15,1); R.append([P_(r+nr*l,a+t,x+nx*l) for t,l in ((-.026,-.0008),(-.021,.0012 if u<.95 else .0003),(.021,.0012 if u<.95 else .0003),(.026,-.0008))])
        add_bm("Wheels",loft(R),True,30)
    #---- rim lip and barrel
    xl=.9130 if F else .9400
    ring("Rims",[(G+.004,xl-.012),(G+.0045,xl-.001),(G+.003,xl+.0008),(G-.0005,xl+.0008),(G-.0025,xl-.0008),(G-.007,xl-.0035),(G-.015,xl-.0060),(G-.0215,xl-.0075),(G-.0245,xl-.0110),(G-.0262,xl-.020),(G-.0285,xl-.060),(G-.0300,MX),(G-.024,W0+.055),(G-.018,W0+.022),(G+.002,W0+.012)],52)
    #---- spokes: one swept bar per pair, down one side, round the hub and up the other
    dr=G-.267
    TB=[(.0745,.0165,.0,.0068),(.086,.0202,.0045,.0060),(.100,.0222,.0085,.0056),(.120,.0264,.0128,.0054),(.145,.0325,.0180,.0054),(.170,.0362,.0225,.0054),(.200,.0402,.0265,.0054),(.230,.0432,.0278,.0056),(.248+dr,.0446,.0288,.0062),(.2585+dr,.0452,.0280,.0072)]      # radius, distance from the middle line, height over the hub face, half width of the flat face
    x0=.8845 if F else .9155; kx=1. if F else 1.0
    if not F: TB=[(r,t,h*1.15,w) for r,t,h,w in TB]
    path=[(-t,r,x0+h,w) for r,t,h,w in TB[::-1]]+[(-.0135,.0700,x0,.0068),(-.0075,.0678,x0,.0066),(0,.0672,x0,.0066),(.0075,.0678,x0,.0066),(.0135,.0700,x0,.0068)]+[(t,r,x0+h,w) for r,t,h,w in TB]
    for k in range(5):
        b=-pi/2+D5*k; er=Vector((0,math.cos(b),math.sin(b))); et=Vector((0,-math.sin(b),math.cos(b))); O=Vector(c0); C_=[O+et*t+er*r for t,r,_,_ in path]; R=[]
        for i,(t,r,x,w) in enumerate(path):
            T_=(C_[min(i+1,len(path)-1)]-C_[max(i-1,0)]).normalized(); n_=T_.cross(Vector(X)); dp=.030 if r>.09 else .022; g=.0032 if r>.08 else .0022
            R.append([C_[i]+n_*q_+Vector((x+z,0,0)) for q_,z in ((-w-g-.0016,-dp),(-w-g,-.0095),(-w-.0010,-.0012),(-w+.0004,0),(w-.0004,0),(w+.0010,-.0012),(w+g,-.0095),(w+g+.0016,-dp))])
        add_bm("Rims",loft(R,True,True),True,28)
    #---- hub dish and centre lock
    d=0 if F else .0305
    ring("Rims",[(.0890,.812+d),(.0885,.846+d),(.0862,.8610+d),(.0800,.8705+d),(.0720,.8748+d),(.0560,.8762+d),(.0545,.8790+d),(.0540,.8830+d),(.0525,.8846+d),(.0470,.8856+d),(.0450,.8850+d),(.0445,.8800+d)],40)
    ring("Wheels",[(.0446,.8790+d),(.0444,.8862+d),(.0430,.8876+d),(.0370,.8876+d),(.0355,.8860+d),(.0250,.8860+d),(.0245,.8965+d),(.0235,.8978+d),(.0205,.8978+d),(.0200,.8962+d)],32,False,True)
    for k in range(14):
        a=2*pi*k/14; add_bm("Wheels",loft([[P_(.0302+u*e,a+v*e/.0302,x+d) for u,v in ((-.0052,-.0040),(.0050,-.0046),(.0050,.0046),(-.0052,.0040))] for e,x in ((1,.8850),(1,.8955),(.78,.8972))]),True,30)
    #---- disc, bolted ring, holes
    rd=.206 if F else .195; xd=.8000 if F else .8110; b0=.116; ring("Brakes",[(.090,xd-.004),(b0+.010,xd-.002),(b0+.012,xd),(rd-.0015,xd),(rd,xd-.0015),(rd,xd-.0120),(rd-.006,xd-.0125),(rd-.006,xd-.0215),(rd,xd-.022),(rd,xd-.0325),(rd-.0015,xd-.034),(.090,xd-.034)],56)
    ring("Chrome",[(.080,xd+.004),(.094,xd+.0065),(b0+.0035,xd+.0065),(b0+.0055,xd+.0050),(b0+.0060,xd-.001)],40)
    for k in range(10):
        a=2*pi*(k+.5)/10; o=P_(.1075,a,xd+.0060); add_bm("Brakes",lathe(tuple(o),X,[(.0068,-.001),(.0068,.0022),(.0058,.0032)],8,False,True),True,35); add_bm("Chrome",lathe(tuple(o),X,[(.0036,.0028),(.0036,.0060),(.0026,.0072)],6,False,True),True,35)
        a=2*pi*k/10; add_bm("Wheels",loft([[P_(r_,a+t_,x) for r_,t_ in ((b0+.004,-.040),(b0+.0105,-.036),(b0+.0105,.036),(b0+.004,.040))] for x in (xd-.004,xd+.0004)]),True,30)      # slots between ring and disc
    n=30
    for k in range(n):
        for j in range(3): a=2*pi*(k+j/3)/n; r=b0+.022+(rd-b0-.036)*(j/2)*.96+(.004 if k%2 else 0); add_bm("Wheels",lathe(tuple(P_(r,a,xd+.0004)),X,[(.0030,0)],6,False,True),True,60)
    #---- calliper: six-piston block over the disc, behind the front axle and ahead of the rear one
    ca,sp,r0,r1=(math.radians(8),math.radians(47),.126,.2290) if F else (math.radians(199),math.radians(42),.122,.2170); O=Vector(c0); xo_=.8600 if F else .8800; RR=[]
    ST=[(-1,.92,-.022),(-.95,.99,-.014),(-.80,1,-.006),(-.70,.98,-.0015),(-.56,.96,0),(-.42,1,0),(-.34,.955,-.002),(-.24,.955,-.002),(-.16,1,0),(.02,1,0),(.10,.955,-.002),(.20,.955,-.002),(.28,1,0),(.48,1,0),(.58,.96,0),(.72,.98,-.002),(.84,1,-.007),(.95,.99,-.015),(1,.92,-.023)]
    for t,e,h in ST:
        a=ca+t*sp; er=Vector((0,math.cos(a),math.sin(a))); top=r0+(r1-r0)*e; rb=r0+max(0,abs(t)-.30)**1.7*(.105 if F else .092); xo=xo_+h
        RR.append([O+er*q_+Vector((x,0,0)) for q_,x in ((rb,xd+.008),(rb,xo-.020),(rb+.007,xo-.004),(rb+.012,xo),(top-.026,xo),(top-.014,xo-.007),(top-.003,xo-.024),(top,xo-.034),(top,xd-.046),(top-.012,xd-.060),(rb,xd-.060),(rb,xd-.041),(rd+.0030,xd-.041),(rd+.0030,xd+.008))])
    add_bm("Calipers",loft(RR),True,28)
    for t in (-.60,-.18,.24):      # piston bulges at the inner edge
        a=ca+(t+.13)*sp; add_bm("Calipers",lathe(tuple(P_(r0+.020,a,xo_-.012)),X,[(.0175,-.010),(.0175,.0085),(.0160,.0115),(.0130,.0128)],16,False,True),True,35)
    tz=lambda t,q_,x:P_(q_,ca+t*sp,x); L=[(-.36,.0068),(.40,.0068)]      # dark strip along the block
    rm=(r0+r1)/2+.004; R=[]
    for t in np.linspace(-.40,.42,7): R.append([tz(t,rm-.0062,xo_-.002),tz(t,rm-.0056,xo_+.0012),tz(t,rm+.0056,xo_+.0012),tz(t,rm+.0062,xo_-.002)])
    add_bm("CaliperMetal",loft(R),True,30)
    for t in (-.80,.80):      # mounting bolts with a washer, bleed nipple at the top end
        o=tuple(tz(t,r1-.024,xo_-.014)); add_bm("CaliperMetal",lathe(o,X,[(.0088,-.004),(.0088,.0100),(.0078,.0112),(.0056,.0112),(.0056,.0160),(.0046,.0172)],10,False,True),True,35)
    for t in ((.60,.665) if F else (-.665,-.60)): add_bm("CaliperMetal",lathe(tuple(tz(t,r1-.018,xo_-.008)),X,[(.0040,0),(.0040,.012),(.0026,.0135),(.0026,.019)],8,False,True),True,40)
    a=-pi/2; o=P_(G-.030,a,xl-.040); add_bm("Brakes",lathe(tuple(o),(1,0,.35),[(.0048,-.006),(.0048,.010),(.0036,.011),(.0036,.024),(.0024,.0255)],8,False,True),True,40)      # valve
