# cab_dash.py (BMV M44): long top pad with instrument hood, leaning screen, centre stack, vents, bright bar, glove box
tag('dash'); FD=lambda c:Vector((0,1,.25))
PAD=[(-.725,[(-.850,.925),(-.790,.943),(-.700,.960),(-.655,.968),(-.628,.966),(-.622,.952)]),(-.680,[(-.890,.932),(-.820,.946),(-.720,.963),(-.655,.973),(-.622,.973),(-.616,.960)]),(-.580,[(-.904,.952),(-.800,.975),(-.698,.988),(-.610,.980),(-.535,.960),(-.524,.947)]),(-.550,[(-.906,.956),(-.800,.979),(-.696,.991),(-.600,.978),(-.524,.955),(-.513,.943)]),(-.400,[(-.910,.970),(-.800,.989),(-.706,.996),(-.610,.980),(-.522,.958),(-.510,.946)]),(-.200,[(-.918,.982),(-.820,.995),(-.731,1.001),(-.600,.979),(-.502,.954),(-.490,.943)]),(0,[(-.924,.983),(-.830,.996),(-.733,1.002),(-.600,.979),(-.502,.954),(-.490,.943)]),(.170,[(-.918,.982),(-.830,.996),(-.733,1.002),(-.600,.980),(-.502,.955),(-.490,.943)]),
 (.222,[(-.912,.981),(-.800,.996),(-.709,1.004),(-.600,1.004),(-.478,.990),(-.468,.976)]),(.290,[(-.910,.978),(-.800,.995),(-.709,1.004),(-.600,1.016),(-.425,1.021),(-.408,1.007)]),(.380,[(-.905,.974),(-.800,.993),(-.709,1.004),(-.600,1.020),(-.412,1.035),(-.395,1.022)]),(.480,[(-.900,.967),(-.800,.987),(-.690,1.001),(-.600,1.014),(-.428,1.020),(-.410,1.006)]),(.550,[(-.896,.958),(-.800,.980),(-.665,.995),(-.580,.994),(-.474,.988),(-.464,.973)]),(.590,[(-.892,.950),(-.800,.972),(-.690,.987),(-.610,.980),(-.535,.964),(-.524,.950)]),(.680,[(-.885,.932),(-.820,.946),(-.720,.963),(-.655,.973),(-.622,.973),(-.616,.960)]),(.725,[(-.850,.925),(-.790,.943),(-.700,.960),(-.655,.968),(-.628,.966),(-.622,.952)])]
xs_=np.r_[np.linspace(-.725,.17,17),np.linspace(.19,.59,17),.63,.68,.725]; Pd=dense(PAD,xs_,1)
def wz_(x,y,z):      # stays under the windscreen and the black strip along its foot
    h=WST.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0] or WST.find_nearest(Vector((x,y,.93)))[0]; return min(z,h.z-(.036 if abs(x)>.62 and y<-.60 else .026 if y<-.70 else .014))
R=[]
for x,r in zip(xs_,Pd): R.append([(x,y,wz_(x,y,z)) for y,z in r]+[(x,r[-1][0]-.012,r[-1][1]-.020),(x,-.700,.930 if abs(x)>.6 else .935),(x,r[0][0]+.004,wz_(x,r[0][0],r[0][1])-.022)])
add_bm("Interior",loft(R),False,48)
_pt=BVHTree.FromPolygons([Vector(p) for p in ms["Interior"].v],ms["Interior"].f); pz=lambda x,y:_pt.ray_cast(Vector((x,y,1.2)),Vector((0,0,-1)))[0].z
for sx in (1,-1): skin("Trim",[[(x,y,pz(x,y)+.0014) for y in (-.812,-.803,-.794)] for x in np.linspace(sx*.08,sx*.52,12)],UPV,60)      # demist slots
skin("Trim",[[(x,y,pz(x,y)+.0014) for y in (-.770,-.745,-.720,-.690)] for x in np.linspace(-.150,.150,7)],UPV,60)      # speaker mat in the middle
# face under the pad: one closed body per stretch (passenger, outer end by the driver's door, behind the wheel)
def body(T,x0,x1,n,part="Interior",m=1):
    xs=np.linspace(x0,x1,n); Q=dense(T,xs,m); add_bm(part,loft([[(x,y,z) for y,z in r]+[(x,-.740,r[-1][1]),(x,-.655,r[0][1]-.004)] for x,r in zip(xs,Q)]),False,42); return Q
LOW=[(-.402,.780),(-.428,.720),(-.500,.655),(-.600,.618),(-.700,.612)]
END=[(-.560,.950),(-.5055,.9335),(-.4730,.9010),(-.4350,.8630),(-.4115,.8395)]
FP_=[(-.725,[(-.570,.948),(-.5085,.9335),(-.4760,.9010),(-.4380,.8630),(-.4145,.8395)]+[(y-.012,z) for y,z in LOW]),(-.680,END+[(y-.004,z) for y,z in LOW]),(-.590,END+LOW),(-.550,[(-.524,.945),(-.470,.930),(-.442,.900),(-.420,.858),(-.408,.834)]+LOW),(-.400,[(-.518,.947),(-.488,.940),(-.449,.918),(-.412,.862),(-.392,.826)]+LOW),(-.206,[(-.500,.945),(-.450,.934),(-.420,.907),(-.383,.850),(-.362,.812)]+[(-.372,.770),(-.410,.715),(-.490,.655),(-.600,.618),(-.700,.612)])]
QP=body(FP_,-.725,-.206,13)
MIR_=lambda T:[(-x,p) for x,p in T[::-1]]; QD=body(MIR_(FP_[:3]),.575,.725,5,m=0)
CL=[(-.545,.958),(-.522,.950),(-.497,.866),(-.480,.852),(-.440,.846),(-.415,.822)]+LOW[0:]
body([(.206,CL),(.575,CL)],.206,.575,3)
# bright bar across the passenger side
def onface(x,t):      # point on the passenger face, t = place between the 3rd and 5th measured point
    r=table(abs(x)*-1,FP_); a,b,c=[np.array(q) for q in r[2:5]]; p=a+(b-a)*t*2 if t<.5 else b+(c-b)*(t*2-1); d=c-a; d/=np.linalg.norm(d); n=np.array((-d[1],d[0])); n=n if n[0]>0 else -n; return p,n
def bar(part,x0,x1,t0,t1,h,k=12):
    R=[]
    for x in np.linspace(x0,x1,k):
        a,n=onface(x,t0); b,_=onface(x,t1); m,_=onface(x,(t0+t1)/2); R.append([(x,*(a-n*.004)),(x,*(a+n*h*.6)),(x,*(m+n*h*1.25)),(x,*(b+n*h*.6)),(x,*(b-n*.004))])
    add_bm(part,loft(R),False,36)
bar("InteriorTrim",-.572,-.212,.16,.62,.0045); bar("Chrome",-.572,-.212,.665,.70,.0030); bar("Ambient",-.572,-.212,.08,.11,.0022)
# glove box lid
GB=lambda x,t:(lambda r:(x,float(np.interp(t,np.arange(5),[p[0] for p in r[4:9]])),float(np.interp(t,np.arange(5),[p[1] for p in r[4:9]]))))(table(x,FP_))
Q=[[tuple(np.array(GB(x,t))+np.array((0,.0035,-.0010))) for t in (.42,.7,1,1.5,2,2.5,2.9)] for x in np.linspace(-.560,-.232,8)]
skin("Interior",Q,lambda c:Vector((0,1,-.3)),40); [skin("Trim",[[GB(x,t),tuple(np.array(GB(x,t))+np.array((0,.0035,-.0010)))] for t in (.42,.7,1,1.5,2,2.5,2.9)],lambda c,x=x:Vector((1 if x>-.4 else -1,0,0)),40) for x in (-.560,-.232)]
skin("Trim",[[GB(x,.42),tuple(np.array(GB(x,.42))+np.array((0,.0035,-.0010)))] for x in np.linspace(-.560,-.232,8)],UPV,40); a=np.array(GB(-.40,.62)); rbox(tuple(a+(0,.0060,0)),(.052,.007,.012),.002,"InteriorTrim")
# vents: frame, dark mouth, slats, thumb wheel; plane through two points
def vent(xc,w,a,b,sk=0.,n=3,part="InteriorTrim"):
    a=np.array(a);b=np.array(b); d=b-a; H=np.linalg.norm(d); d/=H; nn=np.array((-d[1],d[0])); nn=nn if nn[0]>0 else -nn; f=lambda u,v,o:(xc+u+sk*v,*(a+d*(H/2+v)+nn*o)); h=H/2
    O=lambda k:rcorner([(-w-k,-h-k),(w+k,-h-k),(w+k,h+k),(-w-k,h+k)],.010,4)
    add_bm(part,loft([[f(u,v,o) for u,v in O(k)] for k,o in ((.0050,-.004),(.0050,.0035),(.0035,.0050),(0,.0050),(-.0010,.0020))],False,False),False,34); add_bm("Trim",loft([[f(u,v,o) for u,v in O(-.0012)] for o in (.0014,.0017)],False,True),False,30)
    for i in range(n): v=-h+2*h*(i+1)/(n+1); add_bm("Interior",loft([[f(u,v+e,o) for e,o in ((-.0030,.0018),(-.0030,.0040),(.0010,.0052),(.0030,.0036),(.0030,.0018))] for u in (-w+.004,w-.004)]),False,30)
    for u in np.linspace(-w,w,7)[1:-1]: add_bm("Trim",loft([[f(u+e,v,o) for e,o in ((-.0008,.0018),(-.0008,.0031),(.0008,.0031),(.0008,.0018))] for v in (-h+.003,h-.003)]),False,30)
    add_bm("Chrome",loft([[f(e,v,o) for e,o in ((-.0085,.0042),(-.0085,.0072),(.0085,.0072),(.0085,.0042))] for v in (-.0036,.0036)]),False,30)
for q in (1,-1): vent(q*.648,.046,(-.500,.928),(-.418,.846),0,3)
# centre stack
tag('dash'); ST=[(.950,-.510,.196),(.930,-.500,.196),(.872,-.438,.194),(.868,-.418,.192),(.862,-.410,.190),(.796,-.391,.176),(.782,-.384,.172),(.772,-.362,.166),(.742,-.356,.152),(.718,-.362,.146),(.680,-.395,.144),(.630,-.430,.144)]
add_bm("Interior",loft([[(-w,-.700,z),(-w,y-.010,z),(-w+.010,y,z),(w-.010,y,z),(w,y-.010,z),(w,-.700,z)] for z,y,w in ST]),False,34)
for q in (1,-1): vent(q*.0865,.0620,(-.4105,.857),(-.3935,.806),0,2)
f_=lambda x,z,d:(x,-.3915+(z-.796)*-.29+d,z)
rbox((0,-.4000,.8315),(.016,.012,.050),.003,"Trim"); rbox((0,-.3935,.8315),(.010,.006,.016),.002,"Accents")
rbox((0,-.3680,.7770),(.286,.014,.0100),.003,"Trim",30,-.35); [rbox((x,-.3600,.7785),(.026,.006,.0062),.0015,"InteriorTrim",30,-.35) for x in np.linspace(-.120,.120,8) if abs(x)>.02]; add_bm("Chrome",lathe((0,-.3600,.7785),(0,1,.35),[(.0110,-.006),(.0110,.008),(.0095,.0100),(.0001,.0100)],20),False,40)
rbox((0,-.3545,.7450),(.240,.008,.0200),.003,"Trim"); [rbox((x,-.3495,.7450),(.030,.004,.0110),.0015,"Interior") for x in (-.090,-.045,0,.045,.090)]
for q in (1,-1): add_bm("InteriorTrim",loft([[(q*(w+.0006),y-.012+a,z+b) for a,b in ((-.004,0),(.004,0))]+[(q*(w-.004),y-.012+a,z+b) for a,b in ((.004,0),(-.004,0))] for z,y,w in ST[4:10]]),False,34)
# leaning centre screen
tag('display'); a_=np.array((-.5060,.9760)); b_=np.array((-.4035,.8740)); d_=b_-a_; LH=np.linalg.norm(d_); d_/=LH; n_=np.array((-d_[1],d_[0])); n_=n_ if n_[1]>0 else -n_
SF2=lambda x,t,o:(x,*(a_+d_*t*LH+n_*o)); xr=lambda t:(-.176-.026*t,.196)
def scr(k,o): x0,x1=xr(0)[0]+k,.196-k; y0,y1=xr(1)[0]+k,.196-k; q=k/LH; return [SF2(x,t,o) for x,t in rcorner([(x0,q),(x1,q),(y1,1-q),(y0,1-q)],.012,4)]
add_bm("Trim",loft([scr(.008,-.016),scr(0,-.012),scr(0,.001),scr(.0022,.0035),scr(.0060,.0035)],True,False),False,34); add_bm("Screens",loft([scr(.0060,.0035),scr(.0066,.0037)],False,True),False,30)
q=scr(-.0008,-.004); q2=scr(-.0008,-.001); add_bm("InteriorTrim",loft([q,q2],False,False),False,30)
# instrument screen in the hood
a2=np.array((-.5170,.9420)); b2=np.array((-.4930,.8680)); d2=b2-a2; L2=np.linalg.norm(d2); d2/=L2; n2=np.array((-d2[1],d2[0])); n2=n2 if n2[0]>0 else -n2
def cl(k,o,sx=.150): return [(.390+u,*(a2+d2*v+n2*o)) for u,v in rcorner([(-sx+.016+k,.001+k),(sx-.016-k,.001+k),(sx-k,L2*.45),(sx-.012-k,L2-k),(-sx+.012+k,L2-k),(-sx+k,L2*.45)],.012,4)]
add_bm("Trim",loft([cl(0,-.006),cl(0,.0050),cl(.0030,.0066),cl(.0060,.0066)],True,False),False,34); add_bm("Screens",loft([cl(.0060,.0066),cl(.0066,.0068)],False,True),False,30)
tag('dash')      # lamp switches by the driver's door, start of the bar there
Qx=lambda x,t:table(x,MIR_(FP_[:3])); 
for i in range(4): r=Qx(.65,0); p=np.array(r[5])*.45+np.array(r[4])*.55; rbox((.612+.022*i,p[0]+.0025,p[1]),(.018,.006,.014),.002,"Trim")
