# cab_card.py (Mersedez C63): door cards with slanting bright ribs, sweeping line, armrest bridge, two speakers
tag('card')
FRO=[(.772,.350),(.735,.385),(.690,.420),(.662,.455),(.652,.500),(.652,.540),(.658,.585),(.668,.620),(.671,.655),(.672,.690),(.671,.740),(.670,.790),(.670,.840),(.676,.880),(.675,.915),(.678,.940),(.700,.958),(.735,.985)]
MID=[(.765,.350),(.730,.385),(.690,.420),(.655,.455),(.648,.500),(.690,.540),(.720,.585),(.668,.606),(.643,.632),(.643,.668),(.686,.688),(.690,.740),(.695,.790),(.697,.840),(.689,.880),(.681,.915),(.681,.940),(.702,.958),(.735,.985)]
MID=MID[:9]+[(.644,.664)]+MID[10:]; FRO=FRO+[] if len(FRO)==len(MID) else FRO[:9]+[(.6715,.670)]+FRO[9:]
END=[(.785,.480),(.768,.492),(.750,.505),(.728,.520),(.712,.536),(.702,.556),(.698,.585),(.694,.610),(.685,.635),(.676,.664),(.672,.690),(.669,.740),(.669,.790),(.670,.840),(.671,.880),(.671,.915),(.674,.940),(.698,.958),(.728,.985)]
assert len(FRO)==len(MID)==len(END),(len(FRO),len(MID),len(END))
FR2=[(a[0]*.5+b[0]*.5,a[1]*.5+b[1]*.5) for a,b in zip(FRO,MID)]; EN2=[(a[0]*.5+b[0]*.5,a[1]*.5+b[1]*.5) for a,b in zip(END,MID)]
DF=[(-.655,FRO),(-.480,FRO),(-.420,FR2),(-.360,MID),(.330,MID),(.420,EN2),(.500,END),(.560,END)]
def cx_(T,y,z): P=table(y,T); return float(np.interp(z,[p[1] for p in P],[p[0] for p in P]))
def rowpt(T,y):
    P=[tuple(p) for p in table(y,T)]; q=beltz(y)-.985; P=P[:-3]+[(P[-3][0],P[-3][1]+q*.4),(P[-2][0],P[-2][1]+q),(P[-1][0],beltz(y))]; o=(outx(y,P[-1][1]-.012) or .78); return P[:-1]+[(min(P[-1][0],o-.018),P[-1][1])]
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.25)); T=DF; Y=[-.655,-.60,-.54,-.48,-.45,-.42,-.39,-.36,-.29,-.21,-.13,-.05,.03,.11,.19,.26,.330,.375,.420,.460,.500,.560]; R=[]; y0,y1=Y[0],Y[-1]
    for y in Y: P=rowpt(T,y); R.append([(s*(P[0][0]+.028),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(P[-1][0]+.013),y,P[-1][1]+.0010),(s*(P[-1][0]+.013),y,P[-1][1]-.030)])
    skin("DoorCards",R,INW,34)
    for e in (y0,y1):
        P=rowpt(T,e); bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,.92)),bm.verts.new((s*.775,e,.70)),bm.verts.new((s*(P[0][0]+.03),e,P[0][1]))]); f.normal_update(); (f.normal.y*(e-(y0+y1)/2)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
    def on(y,z,d,s=s): return (s*(cx_(T,y,z)-d),y,z)
    def zl(part,ya,yb,za,zb,w,d,m=10): skin(part,[[on(y,za+(zb-za)*t+q,d) for q in (-w,w)] for t,y in zip(np.linspace(0,1,m),np.linspace(ya,yb,m))],INW,60)
    def pl(part,P,w,d,m=5):      # line through points
        Q=np.array(spl(P,m*len(P))); skin(part,[[on(y,z+q,d) for q in (-w,w)] for y,z in Q],INW,60)
    def sheet(part,P,d,zz):
        z=[p[1] for p in P]; flat_=sorted({min(z)+1e-5,max(z)-1e-5}|{q for q in list(zz)+z if min(z)+.001<q<max(z)-.001}); R=[]
        for q in flat_:
            x=[a+(c_-a)*(q-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-q)*(e-q)<=0 and abs(b-e)>1e-9]
            if x: R.append([on(y,q,d) for y in np.linspace(min(x),max(x),7)])
        skin(part,R,INW,50)
    def border(part,P,w,d):
        Q=off(P,w); A_=[];B_=[]
        for i in range(len(P)):
            a,b=P[i],P[(i+1)%len(P)]; c,e=Q[i],Q[(i+1)%len(P)]; m=max(1,int(math.hypot(b[0]-a[0],b[1]-a[1])/.040))
            for k in range(m): t=k/m; A_.append(on(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,d)); B_.append(on(c[0]+(e[0]-c[0])*t,c[1]+(e[1]-c[1])*t,d))
        skin(part,[A_,B_],INW,60,True)
    SW=[(.545,.884),(.35,.892),(.10,.904),(-.15,.912),(-.40,.918),(-.640,.920)]; pl("Shadow",[(y,z-.0045) for y,z in SW],.0028,.0011); pl("InteriorTrim",SW,.0026,.0020); pl("Ambient",[(y,z-.0100) for y,z in SW],.0009,.0013)
    IN=rcorner([(.4000,.8700),(-.0850,.8800),(-.1300,.8300),(-.1300,.7050),(.3600,.7050)],.012,3); border("Shadow",IN,.0016,.0012); border("InteriorTrim",off(IN,.0055),.0010,.0011)
    for k in range(5):      # slanting ribs
        ya=.3100-.0850*k; R=[]
        for t in np.linspace(0,1,8): y,z=ya-.0750*t,.7140+.1480*t; R.append([on(y-.0052,z,-.001),on(y-.0040,z,.0032),on(y+.0040,z,.0032),on(y+.0052,z,-.001)])
        add_bm("InteriorTrim",loft(R),False,34)
    # opener in its dish, seat keys above
    OP=rcorner([(-.2350,.7850),(-.2350,.7350),(-.3950,.7350),(-.4150,.7600),(-.3950,.7850)],.010,3); sheet("Shadow",OP,.0012,(.740,.76)); border("InteriorTrim",OP,.0024,.0024); R=[]
    for y,h,z in ((-.2480,.0030,.7600),(-.2560,.0150,.7605),(-.3000,.0190,.7610),(-.3500,.0160,.7610),(-.3850,.0050,.7600)): X=cx_(T,y,z); R.append([(s*(X-h),y,z-.0085),(s*(X-h-.0030),y,z),(s*(X-h),y,z+.0080),(s*(X-h+.0050),y,z+.0070),(s*(X-h+.0050),y,z-.0075)])
    add_bm("Chrome",loft(R),False,45)
    def key(part,Q,h):
        q=rcorner(Q,.0035,3); add_bm(part,loft([[on(y,z,d) for y,z in g] for g,d in ((q,-.001),(q,h-.001),(rcorner(off(Q,.0012),.0035,3),h))],False,True),False,34)
    KP=[(-.1500,.8750),(-.1500,.8080),(-.2800,.8080),(-.3000,.8450),(-.2800,.8750)]; sheet("Trim",rcorner(KP,.010,3),.0014,(.82,.84,.86)); border("InteriorTrim",rcorner(KP,.010,3),.0018,.0022)
    for Q in ([(-.1800,.8280),(-.2300,.8280),(-.2300,.8200),(-.1800,.8200)],[(-.2380,.8580),(-.2480,.8580),(-.2480,.8240),(-.2380,.8240)],[(-.2380,.8700),(-.2480,.8700),(-.2480,.8620),(-.2380,.8620)]): key("InteriorTrim",Q,.0065)
    for k in range(3): key("Interior",[(-.1630-.0150*k,.8620),(-.1740-.0150*k,.8620),(-.1740-.0150*k,.8500),(-.1630-.0150*k,.8500)],.0045)
    # armrest: bright edge, window keys on top, grab bridge
    zl("InteriorTrim",-.345,.325,.6380,.6380,.0018,.0016,14); zl("Shadow",-.345,.325,.6060,.6060,.0024,.0012,14)
    top=lambda y,t,d:(s*(.6470+.036*t),y,.6680+.0190*t+d)
    for yc,m in ([(-.300,2),(-.255,2),(-.205,1)] if s>0 else [(-.280,1)]):
        for j in range(m): t0=.12+.42*j; t1=t0+.34; add_bm("InteriorTrim",loft([[top(yc+a,t,0) for a,t in ((-.016,t0),(.016,t0),(.016,t1),(-.016,t1))],[top(yc+a,t,.0062-.0036*(t-t0)/(t1-t0)) for a,t in ((-.014,t0+.03),(.014,t0+.03),(.014,t1-.03),(-.014,t1-.03))]]),False,25)
    R=[]
    for y,z,d in ((-.330,.6700,.002),(-.350,.6900,.012),(-.385,.7300,.020),(-.420,.7800,.022),(-.450,.8300,.018),(-.468,.8700,.003)): X=cx_(T,y,z); R.append([(s*(X+.003),y-.013,z),(s*(X-d*.7),y-.012,z),(s*(X-d),y-.006,z),(s*(X-d),y+.006,z),(s*(X-d*.7),y+.012,z),(s*(X+.003),y+.013,z)])
    add_bm("DoorCards",loft(R),False,40)
    # tweeter plate, woofer cover, pocket mouth, lamp
    c=Vector(on(-.3550,.8520,0)); n2=Vector((-s,.10,.06)).normalized(); add_bm("InteriorTrim",lathe(tuple(c),tuple(n2),[(.0360,-.012),(.0360,.0040),(.0345,.0058),(.0325,.0050)],32),False,38); add_bm("Trim",lathe(tuple(c),tuple(n2),[(.0325,.0050),(.0200,.0076),(0,.0084)],32),False,50); xa,ya,za=basis(tuple(n2))
    for r,m in ((.0110,7),(.0190,12),(.0270,17)): [add_bm("Shadow",lathe(tuple(c+(xa*math.cos(2*pi*k/m)+ya*math.sin(2*pi*k/m))*r+n2*(ip(r,[(0,.0084),(.02,.0076),(.0355,.0050)])+.0004)),tuple(n2),[(.0020,0)],6,False,True),False,40) for k in range(m)]
    SP=rcorner([(-.4700,.6050),(-.6200,.5850),(-.6300,.4650),(-.4500,.4650)],.018,4); border("Shadow",SP,.0018,.0012); border("InteriorTrim",off(SP,.0070),.0016,.0018); sq=off(SP,.0150); z0_,z1_=min(p[1] for p in sq),max(p[1] for p in sq); k=0
    for z in np.arange(z0_+.004,z1_-.003,.0125):
        x=[a+(c_-a)*(z-b)/(e-b) for (a,b),(c_,e) in zip(sq,sq[1:]+sq[:1]) if (b-z)*(e-z)<=0 and abs(b-e)>1e-9]; k+=1
        if len(x)<2: continue
        for y in np.arange(min(x)+.004+(k%2)*.0068,max(x)-.003,.0136): skin("Shadow",[[on(y-.0030,z,.0012),on(y,z-.0034,.0012)],[on(y,z+.0034,.0012),on(y+.0030,z,.0012)]],INW,60)
    zl("Ambient",-.30,.28,.5180,.5180,.0010,.0016); zl("Shadow",-.33,.30,.4950,.4950,.0050,.0011)
