# cab_wheel.py (BMV M44): round thick rim, shield pad with own mark, two key pods, split lower spoke
tag('wheel'); C=Vector((.390,-.272,.837)); N_=Vector((0,.933,.36)).normalized(); ux=Vector((1,0,0)); uy=N_.cross(ux).normalized(); uy=uy if uy.z>0 else -uy
def P_(x,y,n): return tuple(C+ux*x+uy*y+N_*n)
RR=.1720; WN=52; R=[]
for i in range(WN):
    a=2*pi*i/WN; e=ux*math.cos(a)+uy*math.sin(a); q0=math.degrees(math.asin(max(-1,min(1,math.sin(a))))); th=math.exp(-((q0-24)/10)**2); gi=.0152+.0060*th; gn=.0150+.0020*th
    R.append([tuple(C+e*(RR+(.0155 if math.cos(b)>0 else gi)*math.cos(b))+N_*gn*math.sin(b)) for b in np.linspace(0,2*pi,12,False)])
bm=loft(R+[R[0]],False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,70)
for a0 in (52,128,-48,-132):      # seams between the smooth and the holed leather
    Q=[]
    for q in (math.radians(a0)-.005,math.radians(a0)+.005): e=ux*math.cos(q)+uy*math.sin(q); Q.append([tuple(C+e*(RR+.0166*math.cos(b))+N_*.0163*math.sin(b)) for b in np.linspace(0,2*pi,14,False)])
    e=ux*math.cos(math.radians(a0))+uy*math.sin(math.radians(a0)); skin("InteriorTrim",Q,lambda c,m=C+e*RR:c-m,70,True)
def sh_(k,n,m=36):      # shield outline of the pad: broad top, narrower foot
    r=[]
    for q in np.linspace(0,2*pi,m,False): c,s=math.cos(q),math.sin(q); x=.0640*math.copysign(abs(c)**.72,c); y=.0560*math.copysign(abs(s)**.72,s); x*=1+.10*y/.056; r.append(P_(x*k,y*k-.003,n))
    return r
add_bm("Interior",loft([sh_(.90,-.036),sh_(1.0,-.026),sh_(1.0,.000),sh_(.985,.0030)],True,False),False,50); add_bm("Interior",loft([sh_(.965,.0010),sh_(.955,.0085),sh_(.90,.0130),sh_(.72,.0165),sh_(.45,.0186),sh_(.20,.0190)],False,True),False,60)
roundel(C+N_*.0186-uy*.002,N_,.0215,.0030)
for s in (1,-1):
    pod=[(.0600,.0170),(.085,.0230),(.115,.0220),(.1360,.0170),(.1420,.0050),(.1380,-.0110),(.1220,-.0250),(.0960,-.0290),(.0740,-.0300),(.0585,-.0250)]; pd_=spl(pod+[pod[0]],30)[:-1]; cc_=(.100,-.004); sh=lambda k,n:[P_(s*(cc_[0]+(x-cc_[0])*k),cc_[1]+(y-cc_[1])*k,n) for x,y in pd_]
    add_bm("InteriorTrim",loft([sh(1,-.022),sh(1,-.0030),sh(.965,.0006),sh(.925,.0006)]),False,40)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((h0,-.020),(h1,-.020),(h1,-.006),(h0,-.006))] for x,h0,h1 in ((.118,-.020,.016),(.1380,-.020,.018),(.1500,-.028,.028),(.1610,-.040,.042))]),False,35)
    def key_(part,Q,h,b=0): Q=rcorner(Q,.003,3); add_bm(part,loft([[P_(s*x,y,b) for x,y in Q],[P_(s*x,y,h) for x,y in Q]]),False,30)
    key_("Trim",[(.0700,-.0230),(.1180,-.0195),(.1290,-.0060),(.1290,.0100),(.1130,.0165),(.0700,.0165)],.0018)
    for q in ([(.0730,.0030),(.0880,.0030),(.0880,.0140),(.0730,.0140)],[(.0730,-.0195),(.0880,-.0185),(.0880,.0005),(.0730,.0005)],[(.1080,.0025),(.1255,.0025),(.1250,.0085),(.1125,.0140),(.1080,.0140)],[(.1080,-.0165),(.1170,-.0160),(.1255,-.0055),(.1255,0),(.1080,0)]): key_("Interior",q,.0036,.0012)
    key_("Chrome",[(.0912,-.0110),(.1045,-.0110),(.1045,.0100),(.0912,.0100)],.0052,.0012); [key_("Trim",[(.0935,y),(.1022,y),(.1022,y+.0014),(.0935,y+.0014)],.0060,.0045) for y in (-.007,-.003,.001,.005)]
    # split lower spoke: one bright leg each side of a slot
    add_bm("InteriorTrim",loft([[P_(s*x,y,n) for x,n in ((a,-.020),(a,-.0050),(a+.003,-.0022),(b-.003,-.0022),(b,-.0050),(b,-.020))] for y,a,b in ((-.046,.0180,.0440),(-.070,.0130,.0340),(-.100,.0110,.0290),(-.130,.0120,.0330),(-.1590,.0140,.0460))]),False,35)
    pa=rcorner([(.082,.006),(.1260,.014),(.1360,.050),(.1240,.060),(.090,.036)],.006,3); add_bm("Trim",loft([[P_(s*x,y,n) for x,y in pa] for n in (-.0400,-.0350)]),False,30); skin("InteriorTrim",[[P_(s*(.1220+a),.036+b,-.0346) for a in (-.0045,.0045)] for b in (-.0010,.0010)],lambda c:N_,60)
    add_bm("Trim",loft([[P_(s*x,y,n) for y,n in ((.000,-.042),(.016,-.042),(.016,-.0345),(.000,-.0345))] for x in (.045,.095)]),False,30)
add_bm("Trim",loft([[P_(x,y,n) for x,n in ((-w,-.021),(-w,-.0110),(w,-.0110),(w,-.021))] for y,w in ((-.0575,.0157),(-.100,.0100),(-.157,.0130))]),False,35)
# round red button on a short arm under the left key pod (nitro in the game)
add_bm("Trim",loft([[P_(x,y,n) for y,n in ((-.0430,-.020),(-.0320,-.020),(-.0320,-.0065),(-.0430,-.0065))] for x in (-.0930,-.0480)]),False,35)
nb_=lambda r,n:[P_(-.0960+r*math.cos(q),-.0440+r*math.sin(q),n) for q in np.linspace(0,2*pi,24,False)]
add_bm("InteriorTrim",loft([nb_(.0150,-.020),nb_(.0150,-.0010),nb_(.0138,.0004),nb_(.0118,.0004)],True,False),False,40); add_bm("Accents",loft([nb_(.0114,0),nb_(.0114,.0030),nb_(.0100,.0042)],False,True),False,40)
tag('column')
add_bm("Interior",loft([[tuple(C-N_*d+ux*w*math.copysign(abs(math.cos(a))**.7,math.cos(a))+uy*(h*math.copysign(abs(math.sin(a))**.7,math.sin(a))-.012)) for a in np.linspace(0,2*pi,18,False)] for d,w,h in ((.0445,.046,.038),(.052,.058,.045),(.090,.064,.050),(.128,.066,.050),(.139,.064,.046))]),False,45)
for s in (1,-1):
    o=C-N_*.084+uy*.004; tube_("Trim",[tuple(o+ux*s*x-N_*(.10*max(0,x-.08))+uy*z) for x,z in ((.055,0),(.080,.003),(.115,.012),(.145,.018),(.172,.0225))],[.0070,.0064,.0060,.0085,.0070],10)
