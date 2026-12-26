# cab_console.py (Mersedez C3): upright stack with screen, two flat outlets, radio keys, climate knobs; console with tray, selector, armrest
tag('console')
PT=[(-.500,.950,.137),(-.470,.908,.139),(-.432,.866,.140),(-.400,.823,.139),(-.376,.780,.136),(-.361,.735,.132),(-.355,.690,.129),(-.351,.650,.127),(-.343,.610,.125),(-.325,.575,.123),(-.285,.557,.119),(-.220,.556,.112),(-.12,.565,.104),(0,.590,.098),(.130,.610,.096)]
PS=np.array(spl(PT,60)); _T=np.gradient(PS[:,:2],axis=0); _T/=np.linalg.norm(_T,axis=1)[:,None]; NS=np.stack([-_T[:,1],_T[:,0]],1); NM=int(np.argmin(PS[:,1])); DS=[ip(k,[(0,.05),(NM*.45,.07),(NM*.75,.10),(NM*.95,.22),(NM+1,.265),(59,.315)]) for k in range(60)]
def on_(i,x,d):
    y,z,w=[float(np.interp(i,range(60),PS[:,k])) for k in range(3)]; n=[float(np.interp(i,range(60),NS[:,k])) for k in range(2)]; return (x,y+n[0]*d,z+n[1]*d)
_m=int(np.argmin(PS[:,1])); iz=lambda z:float(np.interp(-z,-PS[:_m,1],range(_m))); iy=lambda y:float(np.interp(y,np.maximum.accumulate(PS[:,0])+np.arange(60)*1e-7,range(60))); cf=lambda x,z,d:on_(iz(z),x,d); pf=lambda x,y,d:on_(iy(y),x,d); wd=lambda i:float(np.interp(i,range(60),PS[:,2]))
nv=lambda i:(0,float(np.interp(i,range(60),NS[:,0])),float(np.interp(i,range(60),NS[:,1]))); FW=lambda c:Vector((0,.9,.4))
R=[]
for i in list(range(0,60,2))+[59]:
    w=PS[i,2]; dp=DS[i]; r=[(w-.004,-dp),(w-.002,-dp*.5),(w,-.010),(w-.002,-.0030),(w-.0080,0)]; R.append([on_(i,-x,d) for x,d in r]+[on_(i,x,d) for x,d in r[::-1]])
add_bm("Interior",loft(R,False,False,False),False,34)
for s in (1,-1): skin("InteriorTrim",[[on_(i,s*(wd(i)-.0105+e),.0012) for e in (-.0012,.0012)] for i in np.linspace(2,58,30)],lambda c:Vector((0,.7,.7)),60)
def bar_(part,xa,xb,za,zb,d0,d1,r=.0030,f=cf,cap=True): P=[(xa,za),(xb,za),(xb,zb),(xa,zb)]; Q=rcorner(P,r,3); add_bm(part,loft([[f(x,z,d) for x,z in q] for q,d in ((Q,d0),(Q,d1-.0010),(rcorner(off(P,.0012),r,3),d1))],False,cap),False,34)
def frame_(part,P,w,d,f=cf,h=.0025):      # raised frame round an opening
    Q=rcorner(P,.006,4); I=rcorner(off(P,w),.005,4); add_bm(part,loft([[f(x,z,q) for x,z in o] for o,q in ((Q,0),(Q,d),(I,d),(I,d-h))],False,False),False,34)
# screen under its lid
SQ=[(-.1080,.8890),(.1080,.8890),(.1080,.9440),(-.1080,.9440)]; frame_("Trim",SQ,.0060,.0060); quad("Screens",-.1025,.1025,.8940,.9390,cf,.0028,FW,4)
for k in range(4): x=.075-.050*k; quad(("Ambient","InteriorTrim","Accents","InteriorTrim")[k],x-.0140,x+.0140,.9080,.9250,cf,.0034,FW); quad("Screens",x-.0126,x+.0126,.9094,.9236,cf,.0038,FW); quad("InteriorTrim",x-.0060,x+.0060,.9160,.9172,cf,.0042,FW)
quad("InteriorTrim",-.095,.095,.9330,.9338,cf,.0034,FW)
# two flat outlets with slats, warning key between them
for s in (1,-1):
    P=[(s*.0190,.8480),(s*.1180,.8480),(s*.1180,.8810),(s*.0190,.8810)]; frame_("InteriorTrim",P,.0030,.0055,cf,.0050); quad("Shadow",s*.0215,s*.1155,.8505,.8785,cf,.0008,FW,2)
    for k in range(4): z=.8545+.0066*k; add_bm("Trim",loft([[cf(x,z+a,d) for a,d in ((-.0009,.0010),(-.0012,.0038),(.0008,.0044),(.0009,.0010))] for x in (s*.0215,s*.1155)]),False,30)
    add_bm("Interior",loft([[cf(s*.068+a,z,d) for a,d in ((-.0050,.0040),(-.0040,.0062),(.0040,.0062),(.0050,.0040))] for z in (.8600,.8680)]),False,30)
bar_("Interior",-.0140,.0140,.8480,.8810,-.001,.0040); skin("Accents",[[cf(x*k,.8650+(z-.8650)*k,.0045) for x,z in ((0,.8730),(.0085,.8590),(-.0085,.8590))] for k in (1,.60)],FW,60,True)
# radio: number keys, round knob in a plate, row of keys
bar_("InteriorTrim",-.1190,.1190,.7560,.8420,-.002,.0028,.006); bar_("Interior",-.1160,.1160,.7590,.8390,.0020,.0042,.005)
for r in range(3):
    for k in range(4 if r<2 else 4):
        for s in ((1,) if 1 else ()): x=.1010-.0190*(k%3) if k<3 else None
        if k<3: c=cf(x,.8240-.0190*r,.0042); add_bm("Trim",lathe(c,nv(iz(.8240-.0190*r)),[(.0066,-.001),(.0066,.0018),(.0056,.0026)],12,False,True),False,36); quad("InteriorTrim",x-.0016,x+.0016,.8234-.0190*r,.8246-.0190*r,cf,.0072,FW)
for k in range(3): bar_("Trim",-.1100,-.0660,.8180-.0190*k,.8300-.0190*k,.0040,.0062,.002); quad("InteriorTrim",-.0950,-.0810,.8234-.0190*k,.8246-.0190*k,cf,.0066,FW)
bar_("Trim",-.0480,.0480,.7860,.8200,.0040,.0062,.008); c=cf(0,.8030,.0060); n_=nv(iz(.8030)); add_bm("Chrome",lathe(c,n_,[(.0165,-.001),(.0165,.0100),(.0150,.0118)],26),False,38); add_bm("Trim",lathe(c,n_,[(.0150,.0118),(.0138,.0128),(0,.0130)],26,False,True),False,38)
quad("Ambient",-.0300,.0300,.8290,.8300,cf,.0046,FW,2)
for k in range(5): x=-.0360+.0180*k; bar_("Trim",x-.0080,x+.0080,.7640,.7780,.0040,.0062,.002); quad("InteriorTrim",x-.0036,x+.0036,.7704,.7716,cf,.0066,FW)
# climate panel: two round knobs, small screen, keys
bar_("InteriorTrim",-.1150,.1150,.6640,.7340,-.002,.0028,.006); bar_("Interior",-.1120,.1120,.6670,.7310,.0020,.0042,.005)
for s in (1,-1):
    c=cf(s*.0830,.6990,.0040); n_=nv(iz(.6990)); add_bm("Chrome",lathe(c,n_,[(.0240,-.001),(.0240,.0030),(.0225,.0042)],28),False,38); add_bm("Trim",lathe(c,n_,[(.0225,.0042),(.0205,.0140),(.0190,.0152),(0,.0156)],28,False,True),False,38)
    skin("InteriorTrim",[[cf(s*.0830+a,.6990+b,.0200) for a in (-.0010,.0010)] for b in (.0080,.0170)],FW,60)
quad("Screens",-.0460,.0460,.7080,.7250,cf,.0048,FW,3); [quad("Ambient" if k!=1 else "InteriorTrim",-.0300+.0230*k,-.0160+.0230*k,.7156,.7168,cf,.0052,FW) for k in range(3)]
for k in range(4): x=-.0345+.0230*k; bar_("Trim",x-.0100,x+.0100,.6750,.6930,.0040,.0062,.002); quad("Accents" if k==3 else "InteriorTrim",x-.0040,x+.0040,.6834,.6846,cf,.0066,FW)
quad("Shadow",-.1150,.1150,.7440,.7462,cf,.0010,FW,4)
# tray with sliding lid at the foot of the stack
def plate_(part,P,d0,d1,r=.008): plate3(part,[(rcorner(P,r,4),d0),(rcorner(P,r,4),d1-.0012),(rcorner(off(P,.0014),r,4),d1)],pf,34,True,False)
def fil_(part,x0,x1,ya,yb,d,n=5): skin(part,[[pf(x,y,d) for x in np.linspace(x0,x1,3)] for y in np.linspace(ya,yb,n)],UPV,50)
fil_("Trim",-.0960,.0960,-.3080,-.1960,.0022,9)
for y in np.linspace(-.296,-.210,6): fil_("InteriorTrim",-.0900,.0900,y-.0008,y+.0008,.0030,2)
rbox(pf(0,-.2010,.0050),(.050,.007,.006),.002,"InteriorTrim")
# selector: gate frame, boot and lever
G=[(-.0420,-.1700),(.0420,-.1700),(.0420,-.0300),(-.0420,-.0300)]; Q=rcorner(G,.012,4); I=rcorner(off(G,.005),.010,4); ff=lambda x,y,d:pf(x,y,d); add_bm("Chrome",loft([[ff(x,y,d) for x,y in o] for o,d in ((Q,-.001),(Q,.0034),(I,.0040),(I,.0008))],False,False),False,34)
fil_("Trim",-.0372,.0372,-.1650,-.0350,.0012,5); [fil_("InteriorTrim",.0230,.0290,y-.0008,y+.0008,.0020,2) for y in (-.142,-.118,-.094,-.070)]
tag('shifter'); L0=np.array(pf(0,-.105,.0)); 
def ringz(h,rx,ry,dy=0.,p=.8): return [(rx*math.copysign(abs(math.cos(a))**p,math.cos(a)),L0[1]+dy+ry*math.copysign(abs(math.sin(a))**p,math.sin(a)),L0[2]+h) for a in np.linspace(0,2*pi,18,False)]
add_bm("Trim",loft([ringz(.002,.0330,.0520),ringz(.012,.0270,.0400,.002),ringz(.022,.0240,.0300,.003),ringz(.034,.0170,.0200,.004),ringz(.046,.0110,.0120,.005)],False,True),False,60)
add_bm("Chrome",loft([ringz(.046,.0125,.0135,.005),ringz(.052,.0130,.0140,.005),ringz(.058,.0120,.0130,.005)],True,True),False,40)
add_bm("Trim",loft([ringz(.058,.0130,.0160,.005),ringz(.072,.0190,.0240,.006),ringz(.092,.0225,.0310,.007),ringz(.108,.0225,.0330,.008),ringz(.120,.0200,.0300,.009),ringz(.127,.0140,.0220,.010),ringz(.130,.0050,.0080,.010)],True,True),False,60)
skin("InteriorTrim",[[(x,L0[1]+y,L0[2]+z) for x in (-.0050,.0050)] for y,z in ((.010,.1310),(-.004,.1306))],UPV,60)
tag('console')
# round menu dial and drive keys behind the selector
c=pf(0,.0200,.0); add_bm("Chrome",lathe(c,nv(iy(.02)),[(.0260,-.001),(.0260,.0050),(.0245,.0065)],28),False,38); add_bm("Trim",lathe(c,nv(iy(.02)),[(.0245,.0065),(.0225,.0130),(.0205,.0145),(0,.0150)],28,False,True),False,38)
for s in (1,-1):
    for k in range(3): P=[(s*.0480,-.150+.036*k),(s*.0780,-.150+.036*k),(s*.0780,-.124+.036*k),(s*.0480,-.124+.036*k)]; plate_("Trim",P,-.001,.0044,.003); fil_("Accents" if (k==1 and s>0) else "InteriorTrim",min(s*.0590,s*.0670),max(s*.0590,s*.0670),-.1378+.036*k,-.1362+.036*k,.0050,2)
for s in (1,-1): c=pf(s*.0590,.0480,.0); add_bm("InteriorTrim",lathe(c,nv(iy(.048)),[(.0300,-.001),(.0300,.0028),(.0275,.0036),(.0262,.0012)],24),False,38); add_bm("Shadow",lathe(c,nv(iy(.048)),[(.0262,.0012),(0,.0012)],24),False,38)
# armrest box: two padded lids side by side, rear outlets
add_bm("Interior",loft([[(x*w,y,z) for x,z in ((-1,FLZ),(-1,zt-.012),(-.975,zt-.002),(-.93,zt),(.93,zt),(.975,zt-.002),(1,zt-.012),(1,FLZ))] for y,zt,w in ((.128,.609,.0945),(.150,.609,.0945),(.400,.612,.0945),(.424,.602,.0935),(.446,.560,.0930),(.456,.480,.0920),(.458,.300,.0900))]),False,34)
for s in (1,-1):
    R=[]
    for y,h,k in ((.133,.6120,.90),(.1345,.6300,.965),(.142,.6420,1),(.200,.6470,1),(.300,.6520,1),(.380,.6530,1),(.402,.6470,1),(.4090,.6340,.965),(.4100,.6140,.90)):
        xm=s*.0462; w=.0432*k; R.append([(xm+a*w,y,.6100+(h-.6100)*b) for a,b in ((-1,0),(-1,.62),(-.90,.90),(-.62,1),(0,1.04),(.62,1),(.90,.90),(1,.62),(1,0))])
    add_bm("Seats",loft(R),False,60); skin("InteriorTrim",[[(s*.0462+a,y,ip(y,[(.142,.6420),(.200,.6470),(.300,.6520),(.380,.6530)])+.0018) for a in (-.0305,-.0287)] for y in (.150,.21,.28,.35,.392)],UPV,60)
rbox((0,.4090,.6260),(.034,.010,.010),.003,"InteriorTrim")
bf=lambda x,z,d:(x,ip(-z,[(-.602,.424),(-.560,.446),(-.480,.456),(-.300,.458)])+d*.97,z+d*.25)
for s in (1,-1):
    P=[(s*.0100,.4920),(s*.0820,.4920),(s*.0820,.5680),(s*.0100,.5680)]; frame_("InteriorTrim",P,.0030,.0050,bf,.0044); quad("Shadow",s*.0125,s*.0795,.4945,.5655,bf,.0010,BKV,1)
    for k in range(6): z=.5010+.0115*k; add_bm("Trim",loft([[bf(x,z+a,d) for a,d in ((-.0010,.0012),(-.0014,.0038),(.0010,.0042),(.0010,.0012))] for x in (s*.0125,s*.0795)]),False,30)
bar_("Trim",-.0060,.0060,.5150,.5450,-.002,.0060,.002,bf); quad("Shadow",-.0700,.0700,.4380,.4395,bf,.0010,BKV,2); bar_("InteriorTrim",-.0200,.0200,.4460,.4540,-.002,.0040,.002,bf)
