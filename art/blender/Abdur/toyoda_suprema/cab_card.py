# cab_card.py (Suprema): door cards with a floating armrest, red insert, pull, speaker
tag('card')
MID=[(.690,.275),(.688,.360),(.682,.440),(.690,.500),(.690,.540),(.664,.556),(.655,.572),(.655,.592),(.662,.603),(.712,.612),(.716,.660),(.712,.715),(.700,.755),(.693,.775),(.693,.812),(.700,.838),(.716,.858)]
FRO=[(.692,.275),(.688,.360),(.688,.440),(.688,.500),(.689,.540),(.690,.556),(.692,.572),(.693,.592),(.695,.603),(.700,.612),(.700,.660),(.697,.715),(.692,.755),(.690,.775),(.690,.812),(.697,.838),(.714,.862)]
END=[(.690,.275),(.690,.360),(.688,.440),(.690,.500),(.692,.540),(.694,.556),(.696,.572),(.698,.592),(.700,.603),(.702,.612),(.702,.660),(.700,.715),(.697,.755),(.694,.775),(.694,.812),(.700,.838),(.716,.868)]
mix=lambda a,b,t:[(p[0]*(1-t)+q[0]*t,p[1]*(1-t)+q[1]*t) for p,q in zip(a,b)]
DF=[(-.420,FRO),(-.300,FRO),(-.230,mix(FRO,MID,.45)),(-.160,MID),(.330,MID),(.440,mix(MID,END,.5)),(.540,END),(.705,END)]; Y=[-.420,-.36,-.30,-.265,-.230,-.195,-.160,-.09,0,.09,.18,.26,.330,.385,.440,.49,.540,.60,.65,.705]; y0,y1=Y[0],Y[-1]
def cx_(y,z): P=pro(y); return float(np.interp(z,[p[1] for p in P],[p[0] for p in P]))
ZLB=lambda y: float(np.interp(y,[.10,.38,.49,.546,.615,.668,.705],[.285,.325,.345,.362,.398,.445,.487]))
def pro(y): P=table(y,DF); b=ZLB(y); return [(x,z if z>=.4999 else b+(z-.275)*(.50-b)/.225) for x,z in P]
def rowpt(y): P=pro(y); b=beltz(y)-.012; P=[(x,min(z,b-.0004*(len(P)-i))) for i,(x,z) in enumerate(P)]; o=(outx(y,P[-1][1]) or .80); P[-1]=(min(P[-1][0],o-.015),P[-1][1]); return P
for s in (1,-1):
    INW=lambda c,s=s:Vector((-s,0,.25)); R=[]
    for y in Y: P=rowpt(y); R.append([(s*(P[0][0]+.028),y,P[0][1]-.004)]+[(s*x,y,z) for x,z in P]+[(s*(P[-1][0]+.008),y,P[-1][1]+.0015),(s*(P[-1][0]+.008),y,P[-1][1]-.030)])
    skin("DoorCards",R,INW,36)
    for e in (y0,y1):
        P=rowpt(e); bm=BM(); f=bm.faces.new([bm.verts.new((s*x,e,z)) for x,z in P]+[bm.verts.new((s*(P[-1][0]+.006),e,.82)),bm.verts.new((s*.745,e,.66)),bm.verts.new((s*(P[0][0]+.03),e,P[0][1]))]); f.normal_update(); (f.normal.y*(e-.17)<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("DoorCards",bm,False,30)
    on=lambda y,z,d,s=s:(s*(cx_(y,z)-d),y,z)
    def zl(part,ya,yb,za,zb,w,d,m=10): skin(part,[[on(y,za+(zb-za)*t+q,d) for q in (-w,w)] for t,y in zip(np.linspace(0,1,m),np.linspace(ya,yb,m))],INW,60)
    def sheet(part,P,d,zz=()):
        Q=[(z,y) for y,z in P]; z=[p[0] for p in Q]; R=[]
        for q in sorted({min(z)+1e-5,max(z)-1e-5}|{q for q in list(zz)+z if min(z)+.001<q<max(z)-.001}):
            x=[a+(c_-a)*(q-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-q)*(e-q)<=0 and abs(b-e)>1e-9]
            if x: R.append([on(y,q,d) for y in np.linspace(min(x),max(x),12)])
        skin(part,R,INW,50)
    def border(part,P,w,d):
        Q=off(P,w); A_=[];B_=[]
        for i in range(len(P)):
            a,b=P[i],P[(i+1)%len(P)]; c,e=Q[i],Q[(i+1)%len(P)]; m=max(1,int(math.hypot(b[0]-a[0],b[1]-a[1])/.045))
            for k in range(m): t=k/m; A_.append(on(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,d)); B_.append(on(c[0]+(e[0]-c[0])*t,c[1]+(e[1]-c[1])*t,d))
        skin(part,[A_,B_],INW,60,True)
    # soft insert above the armrest, red, with a seam
    IN=rcorner([(.4600,.7300),(-.1000,.7300),(-.1700,.6900),(-.1000,.6300),(.4300,.6300)],.016,3); sheet("Accents",IN,.0014,(.66,.70,.715)); border("Shadow",IN,.0018,.0022); border("InteriorTrim",off(IN,.0070),.0010,.0022)
    zl("InteriorTrim",-.400,.690,.7650,.7650,.0050,.0012,16); zl("Ambient",-.380,.680,.7540,.7540,.0012,.0016,14); zl("Accents",y0+.03,y1-.03,.8300,.8330,.0009,.0012,14)
    # opener in a shallow dish
    OP=rcorner([(-.0300,.8110),(-.1900,.8110),(-.2150,.7900),(-.1900,.7700),(-.0300,.7700)],.010,3); sheet("Shadow",OP,.0012,(.775,.79)); border("InteriorTrim",OP,.0020,.0024); R=[]
    for y,h in ((-.0420,.004),(-.0520,.0150),(-.1000,.0190),(-.1450,.0170),(-.1640,.006)): z=.7920; X=cx_(y,z); R.append([(s*(X-h),y,z-.0075),(s*(X-h-.0030),y,z),(s*(X-h),y,z+.0070),(s*(X-h+.0050),y,z+.0060),(s*(X-h+.0050),y,z-.0065)])
    add_bm("Chrome",loft(R),False,45)
    # pull: upright bar from the armrest to the rail
    G=[]
    for t in np.linspace(0,1,9): y=-.1950+.0650*t; z=.6020+.1500*t; x=.6920-.0330*math.sin(pi*t)**.6-(.0310*(1-t)**2 if t<.3 else 0); w=.0120; G.append([(s*(x+.006),y-w,z),(s*x,y-w*.8,z),(s*(x-.004),y,z),(s*x,y+w*.8,z),(s*(x+.006),y+w,z)])
    add_bm("InteriorTrim",loft(G),False,40)
    top=lambda y,t,d:(s*(.6640+.040*t),y,.6040+.0070*t+d)
    for yc,m in ([(-.095,2),(-.050,2),(0,1)] if s>0 else [(-.050,1)]):
        for j in range(m): t0=.12+.42*j; t1=t0+.34; add_bm("Trim",loft([[top(yc+a,t,0) for a,t in ((-.016,t0),(.016,t0),(.016,t1),(-.016,t1))],[top(yc+a,t,.0062-.0036*(t-t0)/(t1-t0)) for a,t in ((-.014,t0+.03),(.014,t0+.03),(.014,t1-.03),(-.014,t1-.03))]]),False,25)
    # speaker: round pierced cover, map pocket
    yc,zc,rs=-.2950,.4200,.0800; ci=lambda r,n=30:[(yc+r*math.cos(a),zc+r*math.sin(a)) for a in np.linspace(0,2*pi,n,False)]; border("InteriorTrim",ci(rs)[::-1],.0040,.0030); sheet("Interior",ci(rs-.004),.0016,(.38,.40,.42,.44,.46)); k=0
    for z in np.arange(zc-rs+.012,zc+rs-.010,.0130):
        h=math.sqrt(max(0,(rs-.011)**2-(z-zc)**2)); k+=1
        for y in np.arange(yc-h+(k%2)*.0068,yc+h,.0136): skin("Shadow",[[on(y-.0032,z,.0026),on(y,z-.0036,.0026)],[on(y,z+.0036,.0026),on(y+.0032,z,.0026)]],INW,60)
    R=[]
    for y in np.linspace(-.130,.380,8): u=min(1,(y+.130)/.05,(.380-y)/.05); h=.006+.020*max(0,u); X=cx_(y,.36); R.append([(s*(X+.004),y,.2950),(s*(X-h),y,.3100),(s*(X-h-.002),y,.3900),(s*(X-h),y,.3960),(s*(X-h+.007),y,.3940),(s*(X+.004),y,.3700)])
    add_bm("DoorCards",loft(R),False,40); zl("Ambient",-.120,.430,.5480,.5480,.0010,.0016,9)
    c=Vector(on(-.3700,.8300,0)); n2=Vector((-s,.1,.2)).normalized(); add_bm("InteriorTrim",lathe(tuple(c),tuple(n2),[(.0190,-.010),(.0190,.0030),(.0170,.0044),(.0155,.0030)],20,False,False),False,35); add_bm("Trim",lathe(tuple(c),tuple(n2),[(.0155,.0028),(.0070,.0046),(0,.0050)],20,False,False),False,50)
