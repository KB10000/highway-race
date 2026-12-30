# cab_wheel.py (Porshe 992): round rim, round hub with own shield, two spokes with keys, forked lower spoke, mode knob, paddles
tag('wheel'); C=Vector((.3395,-.2285,.7895)); N_=Vector((0,.965,.2623)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
RR=.1650; WN=52; R=[]
for i in range(WN):
    a=2*pi*i/WN; e=ux*math.cos(a)+uy*math.sin(a); q0=math.degrees(math.asin(max(-1,min(1,math.sin(a))))); th=math.exp(-((q0-26)/11)**2); gi=.0150+.0055*th; gn=.0150+.0018*th
    R.append([tuple(C+e*(RR+(.0152 if math.cos(b)>0 else gi)*math.cos(b))+N_*gn*math.sin(b)) for b in np.linspace(0,2*pi,12,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
for a0,w_ in ((90,.012),(47,.005),(133,.005),(-36,.005),(-144,.005)):      # seams, and the marker at twelve o'clock
    for a1 in ((a0-1.3,a0+1.3) if a0==90 else (a0,)):
        Q=[]
        for q in (math.radians(a1)-.0045,math.radians(a1)+.0045): e=ux*math.cos(q)+uy*math.sin(q); Q.append([tuple(C+e*(RR+.0162*math.cos(b))+N_*.0163*math.sin(b)) for b in np.linspace(0,2*pi,14,False)])
        e=ux*math.cos(math.radians(a1))+uy*math.sin(math.radians(a1)); skin("InteriorTrim",Q,lambda c,m=C+e*RR:c-m,70,True)
ci=lambda r,n,m=40:[P_(r*math.cos(q),r*math.sin(q),n) for q in np.linspace(0,2*pi,m,False)]
add_bm("Interior",loft([ci(.040,-.040),ci(.0540,-.030),ci(.0560,-.006),ci(.0545,-.001)],True,False),False,40); add_bm("InteriorTrim",loft([ci(.0545,-.001),ci(.0535,.0012),ci(.0510,.0012)],False,False),False,40)
add_bm("Interior",loft([ci(.0510,-.001),ci(.0500,.0080),ci(.0470,.0115),ci(.0380,.0145),ci(.0200,.0162),ci(.0050,.0165)],False,True),False,60)
def shd(k,n):      # own mark: plain shield with a wing bar
    H=[(0,.0205),(.0105,.0185),(.0165,.0200),(.0165,.0020),(.0135,-.0100),(.0070,-.0175),(0,-.0215)]; H=H+[(-x,y) for x,y in H[-2:0:-1]]; return [P_(x*k,y*k,n) for x,y in H]
add_bm("InteriorTrim",loft([shd(1,.0140),shd(1,.0178),shd(.93,.0186),shd(.84,.0186),shd(.80,.0176)],False,False),False,34); add_bm("Trim",loft([shd(.82,.0172),shd(.81,.0177)],False,True),False,40)
for s in (1,-1): skin("InteriorTrim",[[P_(s*x,y+.0035*t,.0180) for y in (-.0030+.0020*t,.0020)] for x,t in ((.0012,0),(.0060,.6),(.0108,1.4))],lambda c:N_,60)
for s in (1,-1):
    pod=[(.0500,.0210),(.080,.0290),(.110,.0290),(.1330,.0240),(.1440,.0100),(.1440,-.0060),(.1330,-.0150),(.1000,-.0190),(.0700,-.0250),(.0480,-.0280)]; pd_=spl(pod+[pod[0]],30)[:-1]; cc_=(.095,.002); sh=lambda k,n:[P_(s*(cc_[0]+(x-cc_[0])*k),cc_[1]+(y-cc_[1])*k,n) for x,y in pd_]
    add_bm("Interior",loft([sh(.96,-.020),sh(1,-.0060),sh(.965,-.0016),sh(.925,-.0016)]),False,40)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.018),(h1,-.018),(h1,-.006),(h0,-.006))] for x,h0,h1 in ((.120,-.016,.024),(.1380,-.012,.022),(.1500,-.016,.026),(.1560,-.026,.036))]),False,35)
    def key_(part,Q,h,b=-.002): Q=rcorner(Q,.003,3); add_bm(part,loft([[P_(s*x,y,b) for x,y in Q],[P_(s*x,y,h) for x,y in Q]]),False,30)
    key_("Trim",[(.0660,-.0180),(.1080,-.0130),(.1300,-.0090),(.1330,.0080),(.1240,.0200),(.0660,.0200)],.0006)
    for Q in ([(.0690,.0040),(.0860,.0050),(.0860,.0170),(.0690,.0170)],[(.0690,-.0150),(.0860,-.0130),(.0860,.0015),(.0690,.0010)],[(.1090,.0050),(.1290,.0050),(.1220,.0170),(.1090,.0170)],[(.1090,-.0100),(.1270,-.0065),(.1300,.0015),(.1090,.0015)]): key_("Interior",Q,.0022,0)
    key_("Chrome",[(.0905,-.0100),(.1045,-.0090),(.1045,.0150),(.0905,.0150)],.0040,0); [key_("Trim",[(.0930,y),(.1020,y),(.1020,y+.0014),(.0930,y+.0014)],.0048,.0034) for y in (-.005,-.001,.003,.007)]
    # forked lower spoke
    add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,n in ((a,-.018),(a,-.0070),(a+.003,-.0042),(b-.003,-.0042),(b,-.0070),(b,-.018))] for y,a,b in ((-.045,.0150,.0350),(-.070,.0110,.0260),(-.100,.0085,.0210),(-.130,.0085,.0220),(-.1530,.0090,.0330))]),False,35)
    pa=rcorner([(.074,.016),(.1200,.024),(.1290,.060),(.1160,.068),(.086,.046)],.006,3); add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,y in pa] for n in (-.0400,-.0350)]),False,30)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((.010,-.042),(.026,-.042),(.026,-.0345),(.010,-.0345))] for x in (.036,.095)]),False,30)
add_bm("Trim",loft([[P_(x,y,n) for x,n in ((-w,-.021),(-w,-.0110),(w,-.0110),(w,-.021))] for y,w in ((-.0500,.0130),(-.100,.0088),(-.152,.0092))]),False,35)
# drive-mode knob on a short arm, red button in it (nitro in the game)
kx_,ky_=.0600,-.0590
add_bm("Trim",loft([[P_(.0360+(kx_-.0360)*t+a*.7,-.0350+(ky_+.0350)*t+a*.7,n) for a,n in ((-.0070,-.020),(.0070,-.020),(.0070,-.0065),(-.0070,-.0065))] for t in (0,1)]),False,35)
nb_=lambda r,n:[P_(kx_+r*math.cos(q),ky_+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)]
add_bm("InteriorTrim",loft([nb_(.0150,-.022),nb_(.0150,.0010),nb_(.0138,.0024),nb_(.0112,.0024)],True,False),False,40); add_bm("Accents",loft([nb_(.0108,.001),nb_(.0108,.0036),nb_(.0095,.0046)],False,True),False,40)
tag('column')
add_bm("Interior",loft([[tuple(C-N_*d+ux*w*math.copysign(abs(math.cos(a))**.7,math.cos(a))+uy*(h*math.copysign(abs(math.sin(a))**.7,math.sin(a))-.012)) for a in np.linspace(0,2*pi,18,False)] for d,w,h in ((.0460,.040,.034),(.052,.050,.040),(.090,.058,.046),(.150,.062,.050),(.230,.062,.050))]),False,45)
for s in (1,-1):
    o=C-N_*.074+uy*.004; tube_("Trim",[tuple(o+ux*s*x-N_*(.06*max(0,x-.08))+uy*z) for x,z in ((.045,0),(.075,.001),(.108,.004),(.135,.006),(.155,.007))],[.0065,.0060,.0056,.0080,.0065],10)
