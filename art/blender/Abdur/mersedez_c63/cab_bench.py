#================================================================ REAR BENCH (outer places sit lower, centre place narrower)
tag('bench')
RXY=[(0,0),(.098,0),(.107,.006),(.180,.004),(.196,-.010),(.222,.016),(.440,.016),(.468,-.012),(.545,-.018),(.558,-.004),(.600,-.030)]
def rc_(z): return ip(z,[(.46,.985),(.50,1.004),(.65,1.067),(.75,1.110),(.85,1.152),(.95,1.195),(1.005,1.219),(1.028,1.230),(1.040,1.250)])
def rrow(z): f=ip(z,[(.95,1),(1.02,.35),(1.04,.1)]); return [(min(x,.572-.0004*(10-i)),rc_(z)+d*f) for i,(x,d) in enumerate(RXY)]
R=[[(-x,1.045,z) for x,y in rrow(.5)[:0:-1]]+[(x,1.045,z) for x,y in rrow(.5)]+[(.572,1.318,z),(-.572,1.318,z)] for z in (.380,.4640)]
for z in (.4650,.50,.55,.60,.65,.70,.75,.80,.85,.90,.950,1.005,1.028,1.040): P=rrow(z); R.append([(-x,y,z) for x,y in P[:0:-1]]+[(x,y,z) for x,y in P]+[(.572,1.318,z-.004),(-.572,1.318,z-.004)])
add_bm("Seats",loft(R),False,38)
def rface(x,z,l): P=rrow(z); return (x,float(np.interp(abs(x),[p[0] for p in P],[p[1] for p in P]))-l*.92,z+l*.4)
RC=[(.570,.462,.460,.455,.455,.455,.450),(.577,.520,.518,.500,.500,.500,.492),(.592,.552,.550,.536,.534,.535,.530),(.620,.562,.560,.544,.540,.542,.548),(.670,.552,.550,.526,.520,.523,.544),(.740,.530,.528,.502,.494,.498,.534),(.820,.503,.501,.474,.465,.470,.520),(.900,.478,.476,.450,.440,.446,.506),(.960,.462,.460,.438,.428,.434,.496),(1.000,.460,.458,.440,.430,.436,.490),(1.040,.456,.454,.440,.432,.436,.480)]; XR=(0,.108,.168,.190,.500,.585)
XE=lambda y:.585 if y<.94 else .572
R=[[(-min(x,XE(q[0])),q[0],z) for x,z in list(zip(XR,q[1:]))[:0:-1]]+[(min(x,XE(q[0])),q[0],z) for x,z in zip(XR,q[1:])]+[(XE(q[0]),q[0],.335),(-XE(q[0]),q[0],.335)] for q in RC]; add_bm("Seats",loft(R),False,38)
def rcz(x,y): return float(np.interp(abs(x),XR,[float(np.interp(y,[q[0] for q in RC],[q[k+1] for q in RC])) for k in range(6)]))
def diamonds(put,out,cx,lim,u0,u1,st=.088,sl=1.45,m=7):
    for sg in (1,-1):
        for k in range(-7,8):
            T=[(sg*((t-u0)/sl)+k*st,t) for t in np.linspace(u0,u1,49)]; T=[q for q in T if abs(q[0])<=lim]
            if len(T)<6: continue
            T=[T[i] for i in sorted({int(round(q)) for q in np.linspace(0,len(T)-1,m)})]; skin("InteriorTrim",[[put(cx+x+e,t) for e in (-.0009,.0009)] for x,t in T],out,60)
for s in (1,-1):
    skin("InteriorTrim",[[rface(s*(.200+e),z,.0014) for e in (-.0012,.0012)] for z in (.52,.60,.70,.80,.90,.945)],FO,60); skin("InteriorTrim",[[rface(s*(.463+e),z,.0014) for e in (-.0012,.0012)] for z in (.52,.60,.70,.80,.90,.945)],FO,60)
    skin("InteriorTrim",[[rface(s*x,.945+e,.0014) for x in np.linspace(.200,.463,6)] for e in (-.0012,.0012)],FO,60)
    honey(lambda x,z:rface(x,z,.0012),FO,.106,.54,.925,cx=s*.331); honey(lambda x,y:(x,y,rcz(x,y)+.0010),UPV,.136,.63,.95,cx=s*.345)
    skin("InteriorTrim",[[(s*(.176+e),y,rcz(.176+e,y)+.0012) for e in (-.0013,.0013)] for y in (.60,.64,.70,.76,.82,.88,.94,.98)],UPV,60)
    rbox((s*.150,1.004,.4750),(.020,.012,.050),.003,"Trim",32,-.35); rbox((s*.150,.9935,.5020),(.013,.0060,.0060),0,"Accents",32,-.35)
    # recess for the child seat hooks
    skin("Shadow",[[rface(s*.331+x,z,.0016) for x in (-.050,-.017,.017,.050)] for z in (.480,.492)],FO,60)
# centre place: hard spine and tray with two holders
_t=lambda x,y,d:(x,y,.5720-.075*(y-.60)+d)
Q=[(-.0930,.6050),(.0930,.6050),(.0930,1.0000),(-.0930,1.0000)]; add_bm("Trim",loft([[(x,y,min(rcz(x,y)+.0006,_t(x,y,.004)[2])) for x,y in rcorner(Q,.014,4)]]+[[_t(x,y,d) for x,y in rcorner(q,.014,4)] for q,d in ((Q,.0060),(off(Q,.004),.0095))],False,True),False,34)
skin("InteriorTrim",[[_t(x,y,.0100) for x,y in rcorner(off(Q,k),.012,4)] for k in (.0090,.0104)],UPV,60,True)
for y in (.700,.800): c=_t(0,y,.0098); add_bm("Chrome",lathe(c,(0,.075,1),[(.0420,0),(.0420,.0026),(.0395,.0034),(.0382,.0012)],32),False,40); add_bm("Shadow",lathe(c,(0,.075,1),[(.0382,.0012),(0,.0008)],32),False,40)
for z0,z1 in ((.56,.94),): skin("Trim",[[rface(x,z,.0050) for x in (-.084,-.040,0,.040,.084)] for z in np.linspace(z0,z1,8)],FO,50); [skin("InteriorTrim",[[rface(s*(.0800+e),z,.0060) for e in (-.0010,.0010)] for z in np.linspace(z0+.01,z1-.01,8)],FO,60) for s in (1,-1)]
def head_(x,z0,z1,w,yc,d):
    R=[]; m=14
    for t in (-1,-.965,-.88,-.70,-.35,0,.35,.70,.88,.965,1):
        e=max(.34,(1-abs(t)**6)**.5); R.append([(x+w*t,yc+d*(.55+.45*e)*math.copysign(abs(math.cos(a))**.7,math.cos(a))+.034*math.sin(a),(z0+z1)/2-(z1-z0)/2*(1-e)*.55+(z1-z0)/2*e*math.copysign(abs(math.sin(a))**.65,math.sin(a))) for a in np.linspace(0,2*pi,m,False)])
    add_bm("Seats",loft(R),False,58)
    for q in (-.045,.045): tube_("Chrome",[(x+q,yc,z0+.014),(x+q,yc,z0-.016)],.0045,8,60,False); add_bm("Trim",lathe((x+q,yc,z0-.0165),(0,0,1),[(.0095,0),(.0095,.004)],10,False,True),False,40)
for x in (-.350,.350): head_(x,1.0590,1.142,.098,1.2700,.040)

for s in (1,-1): skin("Trim",[[rface(s*(x+e),z,.0045) for e in (-.022,.022)] for x,z in ((.5200,1.024),(.5210,.95),(.5220,.85),(.5230,.75),(.5235,.65),(.5240,.56),(.5240,.52))],FO,50); rbox(rface(s*.5230,.640,.0100),(.054,.0060,.024),.002,"InteriorTrim",32,-.35)