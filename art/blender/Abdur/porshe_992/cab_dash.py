# cab_dash.py (Porshe 992): flat-topped dash, flowing hood over one round dial, long shelf, wide display, open slot, toggles, vents
tag('dash')
_sd=[(-.640,.862),(-.550,.861),(-.480,.858),(-.437,.862),(-.416,.863),(-.407,.861),(-.399,.848),(-.420,.829),(-.441,.816)]
def _st(x,mid,rest): return (x,[(-float(np.interp(abs(x),[0,.205,.36,.48,.59,.652],[.880,.851,.810,.762,.704,.661]))+.024,.894),mid]+rest)
PAD=[(-.662,_sd),
 _st(-.55,(-.600,.874),[(-.500,.865),(-.440,.868),(-.415,.868),(-.403,.866),(-.394,.853),(-.410,.812),(-.440,.795)]),
 _st(-.40,(-.620,.880),[(-.485,.868),(-.440,.875),(-.409,.875),(-.399,.871),(-.389,.858),(-.413,.802),(-.436,.775)]),
 _st(-.25,(-.620,.884),[(-.480,.871),(-.439,.880),(-.407,.880),(-.397,.877),(-.387,.861),(-.413,.802),(-.436,.775)]),
 _st(-.12,(-.620,.887),[(-.482,.874),(-.438,.884),(-.407,.883),(-.396,.880),(-.386,.865),(-.420,.838),(-.440,.828)]),
 _st(0,(-.620,.888),[(-.480,.876),(-.442,.887),(-.406,.887),(-.395,.884),(-.386,.868),(-.420,.842),(-.440,.832)]),
 _st(.12,(-.620,.888),[(-.500,.886),(-.450,.903),(-.412,.904),(-.400,.899),(-.389,.873),(-.425,.848),(-.442,.838)]),
 _st(.22,(-.620,.891),[(-.500,.920),(-.448,.928),(-.424,.928),(-.414,.923),(-.409,.911),(-.450,.892),(-.475,.881)]),
 _st(.30,(-.636,.893),[(-.504,.928),(-.450,.936),(-.428,.936),(-.418,.931),(-.415,.920),(-.462,.900),(-.488,.889)]),
 _st(.38,(-.636,.892),[(-.504,.928),(-.450,.936),(-.428,.936),(-.418,.931),(-.415,.920),(-.462,.900),(-.488,.889)]),
 _st(.46,(-.607,.886),[(-.493,.919),(-.446,.926),(-.426,.925),(-.417,.920),(-.414,.908),(-.445,.891),(-.470,.878)]),
 _st(.55,(-.580,.874),[(-.475,.894),(-.440,.901),(-.419,.900),(-.408,.893),(-.402,.876),(-.425,.858),(-.440,.846)]),
 (.662,_sd)]
xs_=np.r_[-.662,-.650,np.linspace(-.62,.10,15),np.linspace(.13,.60,17),.63,.650,.662]; Pd=dense(PAD,xs_,1)
def wz_(x,y,z):      # stays under the windscreen and its black border
    h=WST.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0] or WST.find_nearest(Vector((x,y,.93)))[0]; return min(z,h.z-.014)
PU=lambda x:[float(np.interp(x,xs_,Pd[:,8,k])) for k in (0,1)]      # inner end of the underside
R=[]
for x,r in zip(xs_,Pd):
    e=1-.5*max(0,(abs(x)-.640)/.022); r=[(y,z if i in(7,8) else (z-.846)*e+.846) for i,(y,z) in enumerate(r)]; u=r[-1]
    R.append([(x,y,wz_(x,y,z)) for y,z in r]+[(x,min(-.540,u[0]-.04),u[1]+.001),(x,r[0][0]+.004,wz_(x,*r[0])-.030)])
add_bm("Interior",loft(R),False,42)
_pt=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f); pz=lambda x,y:_pt.ray_cast(Vector((x,y,1.2)),Vector((0,0,-1)))[0].z
foot=lambda x:-float(np.interp(abs(x),[0,.205,.36,.48,.59,.652],[.880,.851,.810,.762,.704,.661]))
for sx in (1,-1): skin("Trim",[[(x,y,pz(x,y)+.0014) for y in (foot(x)+a for a in (.045,.055,.065))] for x in np.linspace(sx*.05,sx*.57,14)],UPV,60)      # demist slots
for sx in (1,-1):      # speaker mats beside the clock
    Q=lambda y:(sx*(.052 if y<-.60 else .050),sx*float(np.interp(y,[-.735,-.690,-.610],[.110,.135,.128])))
    skin("Trim",[[(x,y,pz(x,y)+.0012) for x in np.linspace(*Q(y),4)] for y in np.linspace(-.735,-.610,6)],UPV,60)
    for y in np.linspace(-.728,-.617,9): a,b=Q(y); strips("Interior",[(x,y,pz(x,y)) for x in np.linspace(a+sx*.004,b-sx*.004,4)],(0,0,1),.0030,.0012,.0016)
_al=np.array(((-.200,-.500),(-.200,-.690),(-.215,-.708),(-.240,-.715),(-.440,-.690),(-.462,-.680),(-.470,-.660),(-.470,-.500))); _al=np.concatenate([np.linspace(p,q,max(2,int(np.hypot(*(q-p))/.020)),endpoint=False) for p,q in zip(_al,_al[1:])]+[_al[-1:]]); strips("Trim",[(x,y,pz(x,y)+.0014) for x,y in _al],(0,0,1),.0010,.0002,.0003)      # airbag line
# clock in its round pod
kc=Vector((0,-.655,pz(0,-.655)+.030)); ka=Vector((0,.955,.30)).normalized()
add_bm("Interior",lathe(tuple(kc),tuple(ka),[(.0120,-.046),(.0260,-.036),(.0345,-.016),(.0365,.004),(.0365,.012),(.0345,.0145),(.0315,.0145),(.0300,.0085)],32,True,False),False,40); add_bm("Screens",lathe(tuple(kc),tuple(ka),[(.0302,.0080),(.0001,.0086)],32,False,False),False,60)
rbox((0,-.682,pz(0,-.682)+.006),(.044,.030,.026),.006,"Interior")
kx=Vector((1,0,0)); ky=ka.cross(kx); ky=ky if ky.z>0 else -ky
def tick(part,c,ax,ux_,uy_,a,r0,r1,w,l): d=ux_*math.cos(a)+uy_*math.sin(a); t=ux_*-math.sin(a)+uy_*math.cos(a); skin(part,[[tuple(c+ax*l+d*r+t*q) for q in (-w,w)] for r in (r0,r1)],lambda c:ax,60)
for i in range(12): tick("InteriorTrim",kc,ka,kx,ky,i*pi/6,.0225,.0275,.0006,.0096)
for a,r in ((pi*.72,.014),(pi*.22,.020)): tick("InteriorTrim",kc,ka,kx,ky,a,0,r,.0007,.0100)
# shelf with the long strip and the lower body
SEC=[(-.560,.7440),(-.440,.7460),(-.392,.7425),(-.380,.7395),(-.3745,.7335),(-.3785,.7250),(-.3710,.7185),(-.3695,.7010),(-.3860,.6870),(-.4250,.6450),(-.5000,.5850),(-.5600,.5470),(-.6000,.5370),(-.6300,.5600)]
sx_=lambda x:1-.35*max(0,(abs(x)-.625)/.037)**2
R=[[(x,-.56+(y+.56)*(sx_(x) if y>-.50 else 1),z) for y,z in SEC] for x in np.r_[-.662,-.655,-.640,np.linspace(-.615,.615,9),.640,.655,.662]]
add_bm("Interior",loft(R),False,34)
for x0,x1 in ((-.612,-.106),(.106,.232),(.448,.612)):      # carbon-look strip let into the shelf front, bright line above it
    skin("Trim",[[(x,y,z) for y,z in ((-.4330,.7470),(-.4100,.7452),(-.3930,.7436))] for x in np.linspace(x0,x1,5)],UPV,60)
    add_bm("InteriorTrim",loft([[(x,y,z) for y,z in ((-.3795,.7225),(-.3690,.7215),(-.3682,.7185),(-.3790,.7170))] for x in (x0,x1)]),False,30)
strips("Trim",[(x,-.4260+.0,.6440) for x in (-.560,-.150)],(0,.75,-.66),.0010,.0012,.0004); strips("Trim",[(-.150,y,z) for y,z in ((-.4260,.6440),(-.5000,.5850))],(0,.6,-.8),.0010,.0006,.0004); strips("Trim",[(-.560,y,z) for y,z in ((-.4260,.6440),(-.5000,.5850))],(0,.6,-.8),.0010,.0006,.0004); rbox((-.355,-.4220,.6450),(.070,.008,.012),.002,"InteriorTrim",30,.75)      # glove box
# end blocks with the outer vents
def vent(xc,w,a,b,sk=0.,n=3,part="InteriorTrim",knob=True):
    a=np.array(a);b=np.array(b); d=b-a; H=np.linalg.norm(d); d/=H; nn=np.array((-d[1],d[0])); nn=nn if nn[0]>0 else -nn; f=lambda u,v,o:(xc+u+sk*v,*(a+d*(H/2+v)+nn*o)); h=H/2
    O=lambda k:rcorner([(-w-k,-h-k),(w+k,-h-k),(w+k,h+k),(-w-k,h+k)],.007,4)
    add_bm(part,loft([[f(u,v,o) for u,v in O(k)] for k,o in ((.0040,-.004),(.0040,.0035),(.0026,.0048),(0,.0048),(-.0010,.0020))],False,False),False,34); add_bm("Trim",loft([[f(u,v,o) for u,v in O(-.0012)] for o in (.0014,.0017)],False,True),False,30)
    for i in range(n): v=-h+2*h*(i+1)/(n+1); add_bm("Interior",loft([[f(u+sk*e,v+e,o) for e,o in ((-.0030,.0018),(-.0030,.0040),(.0010,.0062),(.0030,.0040),(.0030,.0018))] for u in (-w+.003,w-.003)]),False,30)
    for u in np.linspace(-w,w,6)[1:-1]: add_bm("Trim",loft([[f(u+e,v,o) for e,o in ((-.0008,.0018),(-.0008,.0031),(.0008,.0031),(.0008,.0018))] for v in (-h+.003,h-.003)]),False,30)
    if knob: add_bm("Chrome",loft([[f(e,v,o) for e,o in ((-.0085,.0042),(-.0085,.0078),(.0085,.0078),(.0085,.0042))] for v in (-.0036,.0036)]),False,30)
for q in (1,-1):
    xa,xb=.556,.660; add_bm("Interior",loft([[(q*xa,y,z),(q*xb,y,z),(q*xb,y1,z),(q*(xa+.006),y1,z)] for z,y,y1 in ((.742,-.545,-.4120),(.782,-.545,-.4165),(.846,-.545,-.4300))]),False,30); vent(q*.609,.037,(-.4235,.8270),(-.4130,.7620),0,3)
# open slot on the passenger side
skin("Trim",[[(x,-.4950,z) for z in (.742,.800)] for x in (-.558,-.145)],BKV,40); strips("InteriorTrim",[(x,-.4945,.7600) for x in (-.550,-.160)],(0,1,0),.0008,.0006,.0006)
# wide display in the middle
tag('display'); DQ=rcorner([(-.149,.7490),(.110,.7490),(.110,.8420),(-.149,.8290)],.016,5); dq=lambda k:off(DQ,k)
add_bm("Trim",loft([[(x,-.4980+(z-.75)*-.05,z) for x,z in dq(0)],[(x,-.4400+(z-.75)*-.05,z) for x,z in dq(0)],[(x,-.4385+(z-.75)*-.05,z) for x,z in dq(.0015)]]),False,34)
add_bm("Screens",loft([[(x,-.4384+(z-.75)*-.05,z) for x,z in dq(.0070)],[(x,-.4380+(z-.75)*-.05,z) for x,z in dq(.0076)]],False,True),False,30)
# curved instrument panel behind the wheel, one round dial in its middle
CP=[(.102,-.4440),(.118,-.4700),(.134,-.4965),(.165,-.5010),(.205,-.5025),(.250,-.5030),(.300,-.5030),(.3395,-.5030),(.379,-.5030),(.429,-.5030),(.474,-.5025),(.514,-.5010),(.540,-.4965),(.553,-.4680),(.562,-.4380)]      # flat across the three displays: the live display of the game is one flat plate
cy_=lambda x:float(np.interp(x,[p[0] for p in CP],[p[1] for p in CP])); cpy=lambda x,z:cy_(x)-(z-.757)*.10
ZT=lambda x:PU(x)[1]+.010
skin("Interior",[[(x,cpy(x,z),z) for z in np.linspace(.744,ZT(x),4)] for x,_ in CP],BKV,60)
skin("Interior",[[(x,cy_(x)+.002,.7570),(x,cy_(x)*.6-.4390*.4,.7535),(x,-.4380,.7465)] for x,_ in CP],UPV,50)
SPA,SPB=[x for x in np.linspace(.140,.268,7)],[x for x in np.linspace(.411,.532,7)]
for S,q in ((SPA,1),(SPB,-1)):
    zt=lambda x:min(ZT(x)-.024,.866); skin("Screens",[[(x,cpy(x,z)+.0016,z) for z in np.linspace(.776,zt(x),3)] for x in S],BKV,60)
    for z in (.800,.822,.844): strips("Ambient",[(x,cpy(x,z)+.0016,z) for x in np.linspace(S[1],S[-2]-(.03 if z!=.822 else 0),4)],(0,1,0),.0009,.0004,.0004)
dc=Vector((.3395,cpy(.3395,.826)+.004,.826)); da=Vector((0,.995,.10)).normalized(); dux=Vector((1,0,0)); duy=da.cross(dux); duy=duy if duy.z>0 else -duy
add_bm("Trim",lathe(tuple(dc),tuple(da),[(.0600,-.010),(.0600,.0100),(.0585,.0125),(.0555,.0125),(.0535,.0050)],44,False,False),False,40); add_bm("InteriorTrim",lathe(tuple(dc),tuple(da),[(.0560,.0124),(.0550,.0133),(.0540,.0124)],44),False,60); add_bm("Screens",lathe(tuple(dc),tuple(da),[(.0540,.0050),(.0001,.0052)],40),False,60)
for i in range(25): a=math.radians(225-i*270/24); tick("Ambient",dc,da,-dux if False else dux,duy,a,.0440 if i%3 else .0405,.0490,.0005 if i%3 else .0009,.0060)
tick("Accents",dc,da,dux,duy,math.radians(200),.006,.0400,.0011,.0064); disc("Accents",tuple(dc+da*.0055),tuple(da),.0070,.0030,18)
tag('dash')
# five toggles over the middle vent, vent module below
add_bm("Trim",loft([[(x,y,z) for y,z in ((-.3900,.7250),(-.3685,.7215),(-.3665,.7180),(-.3665,.7010),(-.3900,.6960))] for x in (-.0960,.0960)]),False,30)
for i in range(5): x=-.0720+.036*i; add_bm("InteriorTrim",loft([[(x+u,y,z) for y,z in ((-.3700,.7170),(-.3580,.7150),(-.3545,.7110),(-.3620,.7060),(-.3700,.7055))] for u in (-.0150,.0150)]),False,30); skin("Trim",[[(x+u,-.3560,z) for z in (.7118,.7132)] for u in (-.0050,.0050)],BKV,60)
add_bm("Trim",loft([[(-w,-.470,z),(w,-.470,z),(w,y,z),(-w,y,z)] for z,y,w in ((.6000,-.3920,.1040),(.6100,-.3850,.1060),(.6900,-.3790,.1060),(.6975,-.3850,.1040))]),False,34)
for q in (1,-1): vent(q*.0500,.0440,(-.3760,.6900),(-.3790,.6560),0,2)
rbox((0,-.3790,.6300),(.196,.008,.0260),.002,"Interior"); [rbox((x,-.3735,.6300),(.030,.005,.0150),.0015,"InteriorTrim") for x in (-.076,.076)]; [rbox((x,-.3735,.6300),(.024,.005,.0110),.0015,"Trim") for x in (-.036,0,.036)]
disc("Trim",(.5850,-.3700,.7090),(0,1,0),.0145,.0100,24); rbox((.5850,-.3595,.7090),(.0030,.0030,.0220),.0008,"InteriorTrim")      # lamp switch beside the driver's door
disc("Trim",(.4900,-.3700,.7090),(0,1,0),.0115,.0060,20); rbox((.4900,-.3620,.7090),(.0050,.0060,.0170),.0015,"InteriorTrim")      # start switch, left of the wheel
