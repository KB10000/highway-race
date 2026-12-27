# cab_card.py (BMV M44): front and rear door cards from measured sections: pocket, armrest shelf, pull, switch block, bright strip
def rowf(P): return [(x/1000,z/1000) for x,z in P]
# points: foot, pocket low, pocket lip, lip top | pocket back low, pocket back high, armrest under, armrest nose low, nose, nose top | shelf back, shelf wall, upper swell low, swell, belt low, belt top
CF=[(-.625,rowf([(752,440),(744,470),(738,540),(742,606),(745,612),(745,618),(746,632),(747,655),(748,676),(750,684),(752,690),(752,735),(748,790),(742,850),(732,925),(742,948)])),
(-.560,rowf([(742,430),(728,456),(714,535),(718,612),(728,616),(730,622),(732,632),(730,655),(728,680),(730,688),(738,692),(738,735),(730,790),(724,850),(712,926),(730,948)])),
(-.500,rowf([(734,414),(718,441),(703,530),(707,604),(728,608),(735,622),(733,634),(728,654),(722,680),(724,694),(735,698),(735,740),(724,790),(720,850),(703,930),(726,950)])),
(-.400,rowf([(731,418),(714,442),(688,510),(690,578),(752,590),(752,612),(740,630),(724,654),(718,676),(720,688),(745,694),(741,750),(722,790),(722,838),(706,930),(726,951)])),
(-.300,rowf([(731,417),(712,441),(681,530),(686,541),(768,530),(768,602),(742,620),(716,650),(702,672),(704,690),(755,706),(750,760),(724,798),(716,845),(710,930),(728,952)])),
(-.150,rowf([(731,419),(709,454),(698,552),(704,561),(764,545),(762,600),(742,616),(705,652),(673,685),(675,718),(758,726),(756,782),(728,816),(718,845),(712,932),(734,953)])),
(.000,rowf([(731,432),(712,462),(698,645),(703,655),(716,656),(712,660),(702,664),(690,672),(684,692),(698,713),(758,724),(753,788),(727,826),(716,852),(713,933),(735,955)])),
(.120,rowf([(735,450),(714,500),(708,655),(710,664),(712,666),(710,668),(706,671),(700,678),(697,698),(708,712),(746,721),(744,790),(717,840),(710,880),(710,934),(734,957)])),
(.220,rowf([(742,452),(724,510),(716,660),(716,670),(716,674),(715,677),(713,681),(711,688),(711,702),(716,714),(738,726),(738,775),(714,812),(708,870),(707,934),(731,958)])),
(.300,rowf([(752,456),(740,515),(734,660),(733,672),(733,676),(733,680),(732,684),(731,692),(730,704),(732,716),(738,728),(737,775),(726,815),(722,870),(720,935),(734,958)]))]
CR_=[(.480,rowf([(744,438),(730,470),(724,540),(727,606),(730,612),(731,618),(731,630),(730,650),(729,676),(731,688),(738,694),(737,740),(724,800),(718,860),(714,945),(732,974)])),
(.550,rowf([(736,416),(712,460),(679,524),(684,554),(742,536),(738,590),(725,634),(700,664),(684,688),(688,716),(724,724),(718,760),(704,826),(704,880),(704,945),(722,976)])),
(.650,rowf([(737,417),(718,450),(680,528),(685,557),(744,538),(740,590),(728,634),(694,664),(669,694),(673,718),(736,726),(730,790),(708,846),(708,884),(706,950),(724,980)])),
(.800,rowf([(733,440),(718,468),(686,570),(692,589),(732,580),(728,612),(716,642),(694,668),(668,692),(669,720),(752,735),(740,780),(712,850),(712,890),(706,955),(722,984)])),
(.900,rowf([(733,480),(722,520),(702,610),(702,622),(708,626),(706,632),(702,642),(692,664),(676,690),(679,718),(735,734),(728,780),(706,850),(708,900),(703,958),(718,988)])),
(1.000,rowf([(728,560),(720,590),(704,640),(700,650),(698,656),(696,662),(694,670),(690,684),(686,702),(688,722),(712,734),(711,780),(700,850),(702,900),(699,962),(714,991)])),
(1.090,rowf([(722,640),(716,655),(706,676),(702,684),(700,690),(699,696),(698,702),(696,710),(695,720),(697,732),(704,740),(703,785),(694,850),(696,900),(697,964),(711,993)]))]
def card(T,y0,y1,n,tg):
    tag(tg); ys=np.linspace(y0,y1,n); Q=dense(T,ys,1); BZ=lambda y:beltz(y)-.016
    for i,y in enumerate(ys):
        k=BZ(y)-Q[i,-1,1]; Q[i,-1,1]+=k; Q[i,-2,1]+=k
        if tg=='cardF': Q[i,4:,0]=np.maximum(Q[i,4:,0],.744-max(0,(y+.385)/.05*.06))      # room for the end of the dash
        for j in range(16): Q[i,j,0]=min(Q[i,j,0],(outx(y,max(Q[i,j,1],.36)) or .87)-.034)
    at=lambda y,j:(lambda q:(float(np.interp(y,ys,Q[:,j,0])),float(np.interp(y,ys,Q[:,j,1]))))(0)
    for s in (1,-1):
        O=lambda c,s=s:Vector((-s,0,.12)); f=lambda j0,j1:[[(s*Q[i,j,0],y,Q[i,j,1]) for j in range(j0,j1+1)] for i,y in enumerate(ys)]
        skin("DoorCards",f(0,3),O,44); skin("Trim",f(3,5),lambda c,s=s:Vector((-s,0,.6)),44); skin("Interior",f(5,10),lambda c,s=s:Vector((-s,0,-.05 if c.z<np.interp(c.y,ys,Q[:,8,1]) else .9)),80); skin("Interior",f(10,12),O,44); skin("DoorCards",f(12,14),O,46); skin("Interior",f(14,15)+[],lambda c,s=s:Vector((-s,0,.9)),44)
        for i in (0,-1):      # closed ends, back to the door skin
            y=ys[i]; e=1 if i else -1; xo=[min((outx(y,max(z,.36)) or .87)-.026,x+.050) for x,z in Q[i]]; skin("Interior",[[(s*x,y,z),(s*max(o,x+.002),y,z)] for (x,z),o in zip(Q[i],xo)],lambda c,e=e:Vector((0,e,0)),40)
        def strip(part,j,t0,t1,ya,yb,h,m=14):      # laid on the card between row j and j+1
            R=[]
            for y in np.linspace(ya,yb,m):
                a,b=np.array(at(y,j)),np.array(at(y,j+1)); d=b-a; n=np.array((-d[1],d[0]))/np.linalg.norm(d); n=n if n[0]<0 else -n; p,q=a+d*t0,a+d*t1; R.append([(s*v[0],y,v[1]) for v in (p-n*.002,p+n*h,q+n*h,q-n*.002)])
            add_bm(part,loft(R),False,30)
        ya,yb=ys[0]+.035,ys[-1]-.035
        strip("InteriorTrim",12,.16,.52,ya,yb,.0040); strip("Ambient",12,.02,.06,ya,yb,.0022); strip("InteriorTrim",0,.40,.46,ya+.03,yb-.05,.0016)
        yh=-.330 if tg=="cardF" else .655      # release lever in its dish
        a,b=np.array(at(yh,12)),np.array(at(yh,13)); fr=lambda dy,t,h:(lambda p:(s*(p[0]-h),yh+dy,p[1]))(np.array(at(yh+dy,12))*(1-t)+np.array(at(yh+dy,13))*t)
        Qd=rcorner([(-.062,.62),(.062,.62),(.062,1.02),(-.062,1.02)],.02,1) if False else [(.066*math.cos(q),.80+.26*math.sin(q)) for q in np.linspace(0,2*pi,28,False)]
        add_bm("Trim",loft([[fr(u,v,h) for u,v in [(u*k,.80+(v-.80)*k) for u,v in Qd]] for k,h in ((1,-.001),(1,.0030),(.92,.0036),(.86,.0016))],True,True),False,36)
        add_bm("Chrome",loft([[fr(u,.80+t,h) for t,h in ((-.10,.0020),(-.10,.0075),(.0,.0110),(.10,.0075),(.10,.0020))] for u in (-.044,-.036,0,.030,.038)]),False,40)
        # pull handle on the armrest shelf, switch block
        yp0,yp1=(.000,.170) if tg=="cardF" else (.840,.960); g=lambda y,t,h:(lambda p:(s*p[0],y,p[1]+h))(np.array(at(y,9))*(1-t)+np.array(at(y,10))*t)
        if tg=="cardF" or True:
            add_bm("Trim",loft([[g(y,t,h) for t,h in ((.22,-.002),(.22,.0045),(.78,.0045),(.78,-.002))] for y in np.linspace(yp0,yp1,6)]),False,30)
            for k in range(4 if (tg=="cardF" and s>0) else 1): y=yp0+.030+.036*k; add_bm("InteriorTrim",loft([[g(y+e,t,h) for t,h in ((.34,.0040),(.34,.0085),(.62,.0100),(.62,.0040))] for e in (-.012,.012)]),False,30)
        ha,hb=(-.385,-.020) if tg=="cardF" else (.560,.815); A_,B_=np.array(at(ha,11)),np.array(at(hb,9)); R=[]      # grab handle from the wall down to the armrest
        for u in np.linspace(0,1,11):
            b=math.sin(pi*u)**.6; p=A_*(1-u)+B_*u+np.array((-.010,.030))*b; w_,h_=.0075+.0035*b,.0060+.0015*b; R.append([(s*(p[0]+w_*math.cos(q)),ha+(hb-ha)*u,p[1]+h_*math.sin(q)) for q in np.linspace(0,2*pi,10,False)])
        add_bm("Interior",loft(R),False,50); add_bm("InteriorTrim",loft([[(r[6][0]*.5+r[5][0]*.5-s*.0012,r[5][1],r[5][2]+d) for d in (-.0016,.0016)]+[(r[5][0]+s*.0030,r[5][1],r[5][2]+d) for d in (.0016,-.0016)] for r in R[2:-2]]),False,40)
        for j_,t_ in ((14,.30),(1,.75)):      # stitching along the top pad and over the pocket
            for y in np.arange(ya+.01,yb-.01,.022): skin("InteriorTrim",[[(lambda p:(s*(p[0]-.0009),y_,p[1]+(.0003 if j_==14 else 0)))(np.array(at(y_,j_))*(1-t)+np.array(at(y_,j_+1))*t) for t in (t_,t_+(.030 if j_==14 else .024))] for y_ in (y,y+.011)],O,30)
        # speaker in the lower part
        ysp,zsp,rsp=(-.500,.530,.060) if tg=="cardF" else (.985,.800,.030); j=1 if tg=="cardF" else 12
        def onc(y,z):
            r=[at(y,k) for k in range(16)]; r=r[0:4] if tg=="cardF" else r[11:15]; return float(np.interp(z,[p[1] for p in r],[p[0] for p in r]))
        for r0,r1,h0,h1,p in ((rsp,rsp*.93,.0020,.0032,"InteriorTrim"),(rsp*.93,.0005,.0026,.0030,"Trim")):
            skin(p,[[(s*(onc(ysp+r*math.cos(q),zsp+r*math.sin(q))-h),ysp+r*math.cos(q),zsp+r*math.sin(q)) for q in np.linspace(0,2*pi,29)] for r,h in ((r0,h0),((r0+r1)/2,(h0+h1)/2),(r1,h1))],O,60)
        for k in range(1,4):      # rings of the speaker cover
            r=rsp*.93*k/4; skin("InteriorTrim",[[(s*(onc(ysp+q_*math.cos(q),zsp+q_*math.sin(q))-h),ysp+q_*math.cos(q),zsp+q_*math.sin(q)) for q in np.linspace(0,2*pi,17)] for q_,h in ((r+.0014,.0030),(r,.0044),(r-.0014,.0030))],O,60)
        lk=ys[-1]-.050; x,z=at(lk,15); disc("Trim",(s*(x+.0040),lk,z),(0,0,1),.0045,.010,12)
card(CF,-.620,.300,24,'cardF'); card(CR_,.490,1.085,18,'cardR'); tag()

# inner shell of each door, just behind the painted skin, so the door is not see-through from inside
def dshell(n,tg):
    tag(tg); L=np.array(max(PD[n]["loops"],key=len),float); L=L[L[:,0]>0] if (L[:,0]>0).all() is False else L; Lz=np.abs(L[:,0]); z1=L[:,2].max()-.012; R=[]
    def yr(z): y=[a[1]+(b[1]-a[1])*(z-a[2])/(b[2]-a[2]) for a,b in zip(L,np.roll(L,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; return max(y)-min(y) if y else 0
    zz=np.linspace(L[:,2].min()+.004,.55,60); z0=float(next(z for z in zz if yr(z)>.95*yr(.45)))+.004; say("door shell from",n,round(z0,3))
    for z in np.linspace(z0,z1,9):
        y=[a[1]+(b[1]-a[1])*(z-a[2])/(b[2]-a[2]) for a,b in zip(L,np.roll(L,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; a,b=min(y)+.010,max(y)-.010; R.append([((outx(v,z) or outx(v,z+.01) or .85)-.030,v,z) for v in np.linspace(a,b,9)])
    for s in (1,-1): skin("Interior",[[(s*x,y,z) for x,y,z in r] for r in R],lambda c,s=s:Vector((-s,0,0)),50)
dshell("doorF","cardF"); dshell("doorR","cardR"); tag()
