# cab_card.py (Mersedez C3): four door cards - bright band with opener and keys, armrest, pocket, round speaker
ZT=[.345,.375,.42,.455,.475,.572,.590,.635,.664,.682,.692,.740,.790,.835,.885,.903,.925,.945,.971]
MF=[.765,.725,.708,.705,.704,.698,.690,.680,.682,.702,.740,.742,.734,.730,.731,.725,.726,.742,.768]
PF=[.765,.725,.708,.705,.748,.752,.698,.680,.682,.702,.740,.742,.734,.730,.731,.725,.726,.742,.768]
EF=[.765,.728,.712,.707,.704,.698,.697,.697,.699,.700,.701,.699,.697,.696,.697,.692,.693,.714,.748]
BF=[.775,.735,.716,.712,.711,.710,.712,.716,.722,.732,.744,.745,.738,.734,.734,.728,.729,.744,.768]
ZR=[.345,.375,.42,.455,.475,.530,.552,.595,.624,.640,.650,.700,.760,.830,.900,.925,.950,.975,1.000]
MR=[.765,.728,.716,.714,.712,.700,.690,.682,.684,.704,.738,.734,.728,.722,.723,.717,.718,.738,.768]
ER=[.765,.732,.720,.718,.716,.714,.714,.716,.720,.726,.736,.734,.728,.722,.723,.717,.718,.738,.768]
zp=lambda x,z:list(zip(x,z))
DF=[(-.650,zp(EF,ZT)),(-.500,zp(EF,ZT)),(-.400,zp([a*.5+b*.5 for a,b in zip(EF,PF)],ZT)),(-.330,zp(PF,ZT)),(.060,zp(PF,ZT)),(.120,zp(MF,ZT)),(.200,zp(MF,ZT)),(.310,zp(BF,ZT))]
DR=[(.475,zp(ER,ZR)),(.600,zp(ER,ZR)),(.700,zp(MR,ZR)),(1.000,zp(MR,ZR)),(1.090,zp(ER,ZR)),(1.375,zp(ER,ZR))]
def cx_(T,y,z): P=rowpt(T,y); return float(np.interp(z,[p[1] for p in P],[p[0] for p in P]))
_wh=lambda y:max(.62,.317+math.sqrt(max(.0004,.425**2-(y-1.38)**2)))+.034
ZLOW=lambda y:ip(y,[(.88,.345),(.93,.372),(.98,.500)]) if y<=.98 else max(ip(y,[(.98,.500),(1.03,_wh(1.03))]) if y<1.03 else _wh(y),ip(y,[(1.1,.620),(1.2,.705),(1.3,.810),(1.375,.880)]))
_rc={}
def rowpt(T,y):
    k=(id(T),round(y,4))
    if k in _rc: return _rc[k]
    P=[tuple(p) for p in table(y,T)]; b=beltz(y); q=b-P[-1][1]; P=P[:-4]+[(P[-4][0],P[-4][1]+q*.35),(P[-3][0],P[-3][1]+q*.6),(P[-2][0],P[-2][1]+q),(P[-1][0],b)]; zl=ZLOW(y) if T is DR else .345
    if zl>.3451: zt=max(.80,zl+.055); P=[(x,zl+(z-.345)*(zt-zl)/(zt-.345) if z<zt else z) for x,z in P]
    out=[]
    for x,z in P: o=outx(y,z) or .85; out.append((min(x,o-(.026 if z<b-.02 else .020)),z))
    _rc[k]=out; return out
def card(s,T,Y,hinge,back):
    INW=lambda c,s=s:Vector((-s,0,.25)); R=[]; y0,y1=Y[0],Y[-1]
    for y in Y: P=rowpt(T,y); R.append([(s*min(P[0][0]+(.028 if P[0][1]<.36 else .20),(outx(y,P[0][1]) or .85)-.012),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(P[-1][0]+.012),y,P[-1][1]+.0010),(s*(P[-1][0]+.012),y,P[-1][1]-.030)])
    skin("DoorCards",R,INW,34)
    for e in (y0,y1):
        P=rowpt(T,e); X=lambda z:s*min(.800,(outx(e,z) or .85)-.014); zb=P[0][1]; bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,P[-1][1]-.03)),bm.verts.new((X((zb+.95)/2),e,(zb+.95)/2+.03)),bm.verts.new((X(zb+.02),e,zb+.005))]); f.normal_update(); (f.normal.y*(e-(y0+y1)/2)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
    for e,dy in ((y0,-1),(y1,1)):      # sealing lip that reaches behind the neighbouring trim
        if dy>0: continue
        zz=np.linspace(rowpt(T,e)[0][1]+.006,beltz(e)-.034,8); xf=lambda z,q:s*min((.744 if T is DF and dy<0 else .772),(outx(e,z) or .85)-.024); skin("Trim",[[(xf(z,0),e,z),(xf(z,0),e+dy*(.075 if T is DF else .055),z)] for z in zz],INW,40)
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
    def key(part,Q,h):
        q=rcorner(Q,.0035,3); add_bm(part,loft([[on(y,z,d) for y,z in g] for g,d in ((q,-.001),(q,h-.001),(rcorner(off(Q,.0012),.0035,3),h))],False,True),False,34)
    def band(part,ya,yb,lo,hi,d,m=16):      # strip between two lines, follows the surface
        skin(part,[[on(y,lo(y)+(hi(y)-lo(y))*t,d) for t in (0,.33,.66,1)] for y in np.linspace(ya,yb,m)],INW,60)
    def bowl(yc,zc,hy,hz,back_=False):      # opener: dark dish, bright frame, lever
        OP=rcorner([(yc+hy,zc+hz),(yc+hy*.80,zc-hz),(yc-hy,zc-hz),(yc-hy,zc+hz)],.007,3); sheet("Shadow",OP,.0042,(.740,.790,.835)); border("InteriorTrim",OP,.0024,.0052); R=[]
        for t,h in ((-.80,.0050),(-.72,.0120),(-.30,.0150),(.20,.0140),(.62,.0050)): y=yc+hy*t; X=cx_(T,y,zc); R.append([(s*(X-h),y,zc-hz*.42),(s*(X-h-.0030),y,zc),(s*(X-h),y,zc+hz*.42),(s*(X-h+.0050),y,zc+hz*.36),(s*(X-h+.0050),y,zc-hz*.36)])
        add_bm("Chrome",loft(R),False,45)
    def speaker(yc,zc,r):
        x=min(cx_(T,yc+a,zc+b) for a in (-r*.8,0,r*.8) for b in (-r*.8,0,r*.8)); c=Vector((s*(x-.002),yc,zc)); n2=Vector((-s,0,.02)).normalized(); add_bm("DoorCards",lathe(tuple(c),tuple(n2),[(r+.016,-.050),(r+.012,-.004),(r+.005,.0040),(r,.0050)],36),False,50); add_bm("Chrome",lathe(tuple(c),tuple(n2),[(r,.0050),(r-.0008,.0074),(r-.0036,.0074),(r-.0044,.0050)],36),False,38); add_bm("Trim",lathe(tuple(c),tuple(n2),[(r-.0044,.0050),(r*.6,.0072),(0,.0086)],36,False,True),False,50); xa,ya,za=basis(tuple(n2))
        for q in np.arange(.010,r-.008,.0098):
            m=max(6,int(2*pi*q/.0110))
            for k in range(m): a=2*pi*k/m; p=c+(xa*math.cos(a)+ya*math.sin(a))*q+n2*(ip(q,[(0,.0086),(r*.6,.0072),(r-.0044,.0050)])+.0005); u=(xa*math.cos(a)+ya*math.sin(a))*.0030; w=(ya*math.cos(a)-xa*math.sin(a))*.0030; skin("Shadow",[[tuple(p-u-w),tuple(p+u-w)],[tuple(p-u+w),tuple(p+u+w)]],lambda c,n2=n2:n2,60)
    front=T is DF
    if front:
        lo=lambda y:ip(y,[(-.640,.8120),(-.150,.8200),(.10,.8520),(.270,.8760)]); hi=lambda y:.8850+.0*(y); band("InteriorTrim",-.640,.270,lo,hi,.0032,20); band("Shadow",-.640,.270,lambda y:lo(y)-.0050,lambda y:lo(y)-.0010,.0012,14); band("Ambient",-.640,.270,lambda y:.8880,lambda y:.8896,.0014,14); bowl(-.2350,.8500,.0560,.0230)
        KP=[(-.3150,.8700),(-.3150,.8300),(-.4400,.8300),(-.4400,.8700)]; sheet("Trim",rcorner(KP,.006,3),.0042,(.835,.85)); border("InteriorTrim",rcorner(KP,.006,3),.0016,.0050)      # seat keys shaped like a seat, memory keys
        for Q in ([(-.3950,.8440),(-.4250,.8440),(-.4250,.8370),(-.3950,.8370)],[(-.3930,.8660),(-.4000,.8660),(-.4000,.8480),(-.3930,.8480)],[(-.4060,.8660),(-.4130,.8660),(-.4130,.8590),(-.4060,.8590)]): key("InteriorTrim",Q,.0090)
        for k in range(3): key("Interior",[(-.3250-.0170*k,.8600),(-.3380-.0170*k,.8600),(-.3380-.0170*k,.8420),(-.3250-.0170*k,.8420)],.0075)
        zl("InteriorTrim",-.320,.190,.6500,.6500,.0016,.0014,14); speaker(-.5350,.4850,.0760)
        top=lambda y,t,d:(s*(cx_(T,y,.6640)+(cx_(T,y,.6820)-cx_(T,y,.6640))*t-.001),y,.6640+.0180*t+d)
        for yc,m in ([(-.270,2),(-.225,2),(-.175,1)] if s>0 else [(-.250,1)]):
            for j in range(m): t0=.06+.46*j; t1=t0+.38; add_bm("InteriorTrim",loft([[top(yc+a,t,0) for a,t in ((-.016,t0),(.016,t0),(.016,t1),(-.016,t1))],[top(yc+a,t,.0062) for a,t in ((-.014,t0+.04),(.014,t0+.04),(.014,t1-.04),(-.014,t1-.04))]]),False,25)
        zl("Accents",.235,.265,.420,.420,.0060,.0014,3)
        g0,g1=-.300,.100
    else:
        lo=lambda y:ip(y,[(.500,.8350),(.80,.8500),(1.345,.8900)]); hi=lambda y:ip(y,[(.500,.9020),(1.345,.9080)]); band("InteriorTrim",.500,1.345,lo,hi,.0032,18); band("Shadow",.500,1.345,lambda y:lo(y)-.0050,lambda y:lo(y)-.0010,.0012,14); band("Ambient",.500,1.345,lambda y:hi(y)+.0030,lambda y:hi(y)+.0046,.0014,14); bowl(.6350,.8740,.0560,.0210)
        zl("InteriorTrim",.700,1.000,.6120,.6120,.0016,.0014,10); speaker(.5700,.5000,.0620); key("InteriorTrim",[(.7300,.8080),(.7000,.8080),(.7000,.7900),(.7300,.7900)],.0060); zl("Accents",.500,.530,.400,.400,.0060,.0014,3); g0,g1=.720,.960
    R=[]      # grab handle: hollow behind the front end of the armrest
    zh=.690 if front else .648
    for y,h in ((g0-.030,.002),(g0-.010,.014),(g0+.040,.020),((g0+g1)/2,.020),(g1-.030,.014),(g1,.002)): X=cx_(T,y,zh+.075); R.append([(s*(X+.002),y,zh+.060),(s*(X-h),y,zh+.064),(s*(X-h-.001),y,zh+.074),(s*(X-h),y,zh+.084),(s*(X+.002),y,zh+.088)])
    add_bm("DoorCards",loft(R),False,45)
YF=[-.650,-.60,-.55,-.50,-.45,-.40,-.365,-.33,-.26,-.18,-.10,-.02,.060,.090,.120,.160,.200,.240,.275,.310]; YR=[.475,.54,.60,.65,.70,.76,.82,.88,.93,.98,1.03,1.06,1.10,1.15,1.20,1.25,1.30,1.34,1.375]
for s in (1,-1): tag('cardF'); card(s,DF,YF,0,0); tag('cardR'); card(s,DR,YR,0,0)
