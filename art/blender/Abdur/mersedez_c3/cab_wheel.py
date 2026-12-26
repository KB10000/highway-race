#================================================================ STEERING WHEEL: flat bottom, thumb grips, round pad, twin lower spokes
tag('wheel')
C=Vector((XS,-.290,.893)); N_=Vector((0,1,.50)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
RR=.1665
def rimr(a):   # centre line of the rim, softened towards the flat
    s=-math.sin(a); r=RR
    if s>.1: f=.1440/s; r=-(1/90)*math.log(math.exp(-90*RR)+math.exp(-90*f)) if f<RR*1.8 else RR
    return r
WN=48; R=[]
for i in range(WN):
    a=2*pi*i/WN; ca,sa=math.cos(a),math.sin(a); rr=rimr(a); e=ux*ca+uy*sa
    q0=math.degrees(math.asin(max(-1,min(1,sa)))); th=math.exp(-((q0-27)/9)**2); lo=math.exp(-((q0+16)/9)**2); gi=.0148+.0070*th+.0025*lo; go=.0155; gn=.0148+.0022*th
    R.append([tuple(C+e*(rr+(go if math.cos(b)>0 else gi)*math.cos(b))+N_*gn*math.sin(b)) for b in np.linspace(0,2*pi,12,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
def rring(part,a,w,l):
    Q=[]
    for q in (a-w,a+w): e=ux*math.cos(q)+uy*math.sin(q); Q.append([tuple(C+e*(rimr(q)+(.0155+l)*math.cos(b))+N_*(.0150+l)*math.sin(b)) for b in np.linspace(0,2*pi,14,False)])
    skin(part,Q,lambda c,m=C+(ux*math.cos(a)+uy*math.sin(a))*rimr(a):c-m,70,True)
for a0 in (58,122,-52,-128): rring("InteriorTrim",math.radians(a0),.006,.0010)
skin("InteriorTrim",[[P_(math.cos(a)*(rimr(a)-.0125),math.sin(a)*(rimr(a)-.0125),.0120+k) for k in (-.0007,.0007)] for a in np.linspace(math.radians(64),math.radians(116),9)],lambda c:N_,60)
cr=lambda r,n,m=32,cy=-.004:[P_(r*math.cos(q),cy+r*math.sin(q),n) for q in np.linspace(0,2*pi,m,False)]
add_bm("Interior",loft([cr(.0545,-.0335),cr(.0590,-.027),cr(.0600,-.004)],True,False),False,50); add_bm("Trim",loft([cr(.0600,-.004),cr(.0588,.0030),cr(.0565,.0030)],False,False),False,30)
add_bm("Interior",loft([cr(.0565,.0010),cr(.0560,.0062),cr(.0520,.0108),cr(.0420,.0150),cr(.0280,.0176),cr(.0120,.0186)],False,True),False,60)
# own mark on the wheel: ring with three long and three short points, in a bright collar
add_bm("InteriorTrim",loft([cr(.0660,-.010),cr(.0668,.0020),cr(.0650,.0050),cr(.0608,.0056),cr(.0600,.0030)],False,False),False,40)
skin("Chrome",[cr(.0268,.0166,28),cr(.0262,.0192,28),cr(.0240,.0192,28),cr(.0236,.0170,28)],lambda c:N_,30,True)
star("Chrome",tuple(C+uy*-.004+N_*.0178),tuple(N_),.0236,.0030)
for s in (1,-1):
    pod=[(.0600,.0200),(.082,.0215),(.110,.0195),(.1290,.0150),(.1370,.0040),(.1340,-.0120),(.1200,-.0230),(.0960,-.0270),(.0740,-.0290),(.0585,-.0240)]; pd_=spl(pod+[pod[0]],30)[:-1]; cc_=(.098,-.004); sh=lambda k,n:[P_(s*(cc_[0]+(x-cc_[0])*k),cc_[1]+(y-cc_[1])*k,n) for x,y in pd_]
    add_bm("InteriorTrim",loft([sh(1,-.022),sh(1,-.0030),sh(.965,.0006),sh(.925,.0006)]),False,40)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.020),(h1,-.020),(h1,-.006),(h0,-.006))] for x,h0,h1 in ((.110,-.021,.014),(.1300,-.022,.015),(.1440,-.030,.026),(.1560,-.046,.044))]),False,35)
    def key_(part,Q,h=.0024,b=0): Q=rcorner(Q,.003,3); add_bm(part,loft([[P_(s*x,y,b) for x,y in Q],[P_(s*x,y,h) for x,y in Q]]),False,30)
    key_("Trim",[(.0660,-.0220),(.1180,-.0180),(.1260,-.0040),(.1240,.0080),(.1080,.0135),(.0660,.0150)],.0016)
    key_("Interior",[(.0690,.0020),(.0840,.0020),(.0840,.0125),(.0690,.0130)],.0034,.001); key_("Interior",[(.0690,-.0185),(.0840,-.0175),(.0840,-.0010),(.0690,-.0010)],.0034,.001)
    key_("Interior",[(.1010,.0015),(.1200,.0010),(.1190,.0060),(.1070,.0105),(.1010,.0110)],.0034,.001); key_("Interior",[(.1010,-.0160),(.1150,-.0145),(.1215,-.0030),(.1010,-.0025)],.0034,.001)
    add_bm("Chrome",loft([[P_(s*x,-.0025+.0105*math.cos(b),.0016+.0050*max(0,math.sin(b))) for b in np.linspace(0,pi,9)] for x in (.0875,.0975)]),False,40)
    for k in range(5): b=pi*(k+1)/6; add_bm("Trim",loft([[P_(s*x,-.0025+(.0108+q)*math.cos(b+w),.0016+(.0053+q)*math.sin(b+w)) for q,w in ((-.0010,-.05),(.0002,-.05),(.0002,.05),(-.0010,.05))] for x in (.0885,.0965)]),False,30)
    for x,y in ((.0765,.0075),(.0765,-.0060),(.0765,-.0135),(.1100,.0050),(.1090,-.0090)): skin("InteriorTrim",[[P_(s*(x+a),y+b,.0038) for a in (-.0032,.0032)] for b in (-.0008,.0008)],lambda c:N_,60)
    # lower spokes
    if s>0:      # one broad lower spoke with a bright edge
        add_bm("Trim",loft([[P_(x*q,y,n) for q,n in ((-1,-.022),(-1,-.0060),(-.86,-.0025),(.86,-.0025),(1,-.0060),(1,-.022))] for y,x in ((-.042,.0480),(-.060,.0430),(-.085,.0370),(-.110,.0350),(-.126,.0390),(-.142,.0480))]),False,35)
        for q in (-1,1): skin("InteriorTrim",[[P_(q*(x-.0065+e),y,-.0016) for e in (-.0014,.0014)] for y,x in ((-.060,.0430),(-.085,.0370),(-.110,.0350),(-.126,.0390))],lambda c:N_,60)
    # shift paddles behind the spokes
    pa=rcorner([(.082,.010),(.1240,.018),(.1330,.046),(.1220,.054),(.090,.036)],.006,3); add_bm("Trim",loft([[P_(s*x,y,n) for x,y in pa] for n in (-.0400,-.0350)]),False,30); skin("InteriorTrim",[[P_(s*(.1200+a),.034+b,-.0346) for a in (-.0045,.0045)] for b in (-.0010,.0010)],lambda c:N_,60)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((.000,-.042),(.016,-.042),(.016,-.034),(.000,-.034))] for x in (.050,.095)]),False,30)
# round red button on a short arm under the left thumb pad (nitro in the game)
add_bm("Trim",loft([[P_(x,y,n) for y,n in ((-.0400,-.020),(-.0300,-.020),(-.0300,-.0065),(-.0400,-.0065))] for x in (-.0900,-.0560)]),False,35)
_nb=[(k,n) for k,n in ((.0150,-.020),(.0150,-.0010),(.0138,.0004),(.0118,.0004))]; add_bm("InteriorTrim",loft([[P_(-.0930+r*math.cos(q),-.0400+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)] for r,n in _nb],True,False),False,40)
add_bm("Accents",loft([[P_(-.0930+r*math.cos(q),-.0400+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)] for r,n in ((.0114,.0000),(.0114,.0030),(.0100,.0042))],False,True),False,40)
tag('column')
add_bm("Interior",loft([[tuple(C-N_*d+ux*w*math.copysign(abs(math.cos(a))**.7,math.cos(a))+uy*(h*math.copysign(abs(math.sin(a))**.7,math.sin(a))-.014)) for a in np.linspace(0,2*pi,18,False)] for d,w,h in ((.0445,.046,.040),(.052,.056,.046),(.090,.062,.052),(.150,.068,.056),(.205,.070,.052))]),False,45)
for s in (1,-1):
    o=C-N_*.086+uy*.002; tube_("Trim",[tuple(o+ux*s*x-N_*(.10*max(0,x-.08))+uy*z) for x,z in ((.055,0),(.080,.003),(.115,.010),(.145,.015),(.168,.019),(.172,.0195))],[.0068,.0062,.0058,.0080,.0088,.0060],10)
    skin("InteriorTrim",[[tuple(o+ux*s*x+uy*.0268+N_*n) for n in (-.012,-.007)] for x in (.140,.158)],lambda c:uy,60)
