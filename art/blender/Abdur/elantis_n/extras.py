# extras.py : the small outside parts. Runs inside asm.py after cabin.py (uses its skin/tube_/rbox/button helpers).
def _tree(*parts): 
    V=[];F=[]
    for p in parts: k=len(V); V+=[Vector(q) for q in ms[p].v]; F+=[tuple(i+k for i in f) for f in ms[p].f]
    return BVHTree.FromPolygons(V,F)
EX=_tree("Body","Trim","Chrome","GrilleMesh","Shadow")
def onx(x,z,s,l=0.):   # point and normal on the outer face, seen from behind (s=1) or from the front (s=-1)
    h=EX.ray_cast(Vector((x,4*s,z)),Vector((0,-s,0)))
    if h[0] is None: return None
    n=h[1] if h[1].y*s>0 else -h[1]; return h[0]+n*l,n
def disc_on(part,x,z,s,r,l=.0012,m=16,ring=None):
    """flat disc (or ring) that follows the surface"""
    R=[]
    for q in ([0.,1.] if ring is None else [1-ring,1.]):
        row=[]
        for i in range(m):
            a=2*pi*i/m; h=onx(x+r*q*math.cos(a),z+r*q*math.sin(a),s,l)
            if h is None: return False
            row.append(tuple(h[0]))
        R.append(row)
    if max(abs(p[1]-R[1][0][1]) for p in R[1])>r*1.6: return False
    skin(part,R,lambda c:Vector((0,s,.1)),60,True); return True
#---- bumpers: tow cover, parking sensors, plate lamps, camera
ok=[]
ok.append(disc_on("Shadow",.450,.498,1,.0300,.0011,24,.055)); ok.append(disc_on("Shadow",-.335,.415,-1,.0230,.0011,20,.06))
for x,z in ((.235,.500),(.640,.520)):
    for s in (1,-1): ok.append(disc_on("Shadow",s*x,z,1,.0125,.0009,14,.16)); ok.append(disc_on("InteriorTrim",s*x,z,1,.0100,.0009,14))
print("discs",ok)
#---- exhaust: inner pipe with a pierced plate, both sides
for s in (1,-1):
    c=(s*.610,2.222,.329); add_bm("Chrome",lathe(c,(0,1,0),[(.0270,-.02),(.0270,.020),(.0300,.0225),(.0330,.020),(.0330,-.02)],20),False,40); add_bm("Shadow",lathe(c,(0,1,0),[(.0268,-.002),(.0150,.004),(0,.006)],16,False,False),False,40)
    for r,m in ((.041,14),):
        for i in range(m): a=2*pi*i/m; q=Vector((c[0]+r*math.cos(a),2.1945,c[2]+r*math.sin(a))); skin("InteriorTrim",[[tuple(q+Vector((-.0025,0,-.0025))),tuple(q+Vector((.0025,0,-.0025)))],[tuple(q+Vector((-.0025,0,.0025))),tuple(q+Vector((.0025,0,.0025)))]],lambda c:Vector((0,1,0)),60)
#---- radiator fins behind the grille
for b in list(range(342,392,8))+list(range(652,700,8)):
    xe=560 if b<400 else 600; P=[(-1,0)]; X=np.linspace(-xe,xe,9)
    for q in ("InteriorTrim",): skin(q,[[tuple(g3(a,b+e,.0400)) for a in X] for e in (-.9,.9)],lambda c:Vector((0,-1,0)),60)
skin("Accents",[[tuple(g3(a+c*8,b,-.0008)) for a in (-905,-868,-832)] for b,c in ((414,0),(446,1))],lambda c:Vector((0,-1,0)),60)   # small red tag in the grille, left side as you face the car
tag("lampin")
#---- headlamp insides: square bezels, reflector steps, three light bars in the upper corner
_cv=lambda x,z,d:(lambda h:None if h[0] is None else Vector((x,h[0].y+d,z)))(cov.ray_cast(Vector((x,-4,z)),Vector((0,1,0))))
def lampbar(part,p,q,h,d,dep=.006,n=5):
    R=[]
    for t in np.linspace(0,1,n):
        x,z=p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t; o=_cv(x,z,d)
        if o is None: return False
        R.append([o+Vector((0,dep,-h/2)),o+Vector((0,0,-h/2)),o+Vector((0,0,h/2)),o+Vector((0,dep,h/2))])
    add_bm(part,loft([[tuple(p) for p in r] for r in R]),True,30); return True
print("lamp bars",[lampbar("Headlights",p,q,.0055,.020) for p,q in (((.752,.676),(.812,.712)),((.768,.664),(.818,.692)),((.784,.652),(.822,.673)))],[lampbar("Chrome",p,q,.0035,.024) for p,q in (((.590,.577),(.640,.575)),((.650,.574),(.715,.580)),((.725,.582),(.790,.600)))])
for x,z,r in ((.612,.600,.0235),(.678,.604,.0235),(.744,.612,.0265)):
    o=_cv(x,z,.041 if x<.7 else .057); w=r*1.22
    add_bm("Shadow",loft([[tuple(o+Vector((a*k,y+a*.12*k,b*k))) for a,b in ((-w,-w*.55),(-w*.6,-w),(w*.6,-w),(w,-w*.55),(w,w*.55),(w*.6,w),(-w*.6,w),(-w,w*.55))] for k,y in ((.93,.014),(.93,.0),(1.02,.0),(1.02,.014))],False,False),True,25)
tag("extras")
#---- wipers: arm, pivot cap, blade carrier
def wz(x,y): return (outz(x,y) or .93)
for P,w in (([(.4300,-1.1500),(.3700,-1.1540),(.2500,-1.1540),(.0900,-1.1470),(.0000,-1.1430)],(.0085,.0080,.0065,.0055,.0050)),([(-.1000,-1.1600),(-.1700,-1.1600),(-.3000,-1.1430),(-.4200,-1.1200),(-.5000,-1.0820)],(.0085,.0080,.0065,.0055,.0050))):
    R=[]
    for (x,y),h in zip(P,w):
        z=max(wz(x,y),wz(x,y+h),wz(x,y-h))+ (.0045 if h>.0055 else .0118); R.append([(x,y-h,z),(x,y-h*.6,z+.0050),(x,y+h*.6,z+.0050),(x,y+h,z)])
    add_bm("Trim",loft(R),False,40); x,y=P[0]; add_bm("Trim",lathe((x,y,wz(x,y)+.001),(0,.15,1),[(.0150,0),(.0145,.010),(.0105,.0135),(0,.0140)],14),False,45)
tag("heating")
#---- rear window heating lines on the inside, third brake light on the shelf
_gb=BVHTree.FromPolygons([Vector(q) for q in ms["Glass"].v],ms["Glass"].f)
for t in np.linspace(.10,.90,9):
    row=[]
    for x in np.linspace(-.46,.46,9):
        y=1.33+.40*t; h=_gb.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6)
        if h[0]: row.append(h[0])
    if len(row)==9: skin("InteriorTrim",[[tuple(p+Vector((0,e*.8,-.0030-e*.3))) for p in row] for e in (-.0011,.0011)],lambda c:Vector((0,0,-1)),60)
tag("brake3"); zs=shz(1.62); add_bm("Trim",loft([[(x,1.585,zs+.002),(x,1.655,zs+.001),(x,1.655,zs+.034),(x,1.600,zs+.038)] for x in (-.150,.150)]),False,30); skin("Taillights",[[(x,1.6562,zs+z) for x in (-.140,.140)] for z in (.008,.028)],lambda c:Vector((0,1,0)),60)
tag("extras")
#---- under the car: exhaust run, silencer, floor ribs, tail panel
tube_("Shadow",[(.10,-.92,.170),(.06,-.60,.158),(.03,.20,.158),(.03,.90,.160),(.05,1.05,.166)],.026,10); 
add_bm("Trim",loft([[(x,1.860+.125*math.cos(a)*k,.272+.040*math.sin(a)*k) for a in np.linspace(0,2*pi,14,False)] for x,k in ((-.40,.82),(-.37,1),(.37,1),(.40,.82))]),False,50) if False else None
for x in (-.55,-.28,.28,.55): rbox((x,0,.1775),(.030,1.70,.010),.002,"Trim")
for y in (-.55,.05,.65):
    for s in (1,-1): button("InteriorTrim",(s*.42,y,.1795),(0,0,-1),.012,.0035,10)
#---- paint-coloured return edges beside the lamp and the intake become dark
def recolour(a,b,want):
    tag(TAGS[CUR[0]]); A_,B_=ms[a],ms[b]; F=[];N=[];G=[];o=0;n=0
    for t,g_ in zip(A_.f,A_.t):
        P=[Vector(A_.v[i]) for i in t]; q=(P[1]-P[0]).cross(P[2]-P[0]); nn=A_.n[o:o+len(t)]; o+=len(t)
        if q.length>0 and want(sum(P,Vector())/len(P),q.normalized()): k=len(B_.v); B_.v+=[tuple(p) for p in P]; B_.f.append(tuple(range(k,k+len(P)))); B_.n+=nn; n+=1
        else: F.append(t); G.append(g_); N+=nn
    A_.f=F; A_.n=N; A_.t=G; return n
print("return edges",recolour("Body","Trim",lambda c,n:.77<abs(c.x)<.852 and -2.03<c.y<-1.76 and .44<c.z<.67 and n.x*(1 if c.x>0 else -1)<-.08))
for s in (1,-1): add_bm("Shadow",loft([[(s*x,y,z) for y,z in ((-1.925,.158),(-1.925,.225),(-1.905,.225),(-1.905,.158))] for x in (.735,.822)]),False,30)
#---- black border along the foot of the windscreen: one even line over the stepped edge
_tb=_tree("Trim"); E_=[]
for x in np.linspace(-.60,.60,61):
    e=None
    for y in np.arange(-1.12,-.86,.002):
        g=_gb.ray_cast(Vector((x,y,2)),Vector((0,0,-1))); t=_tb.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))
        if g[0] and (t[0] is None or g[0].z>t[0].z+.0001) and e is None: e=y
        elif e is not None and not(g[0] and (t[0] is None or g[0].z>t[0].z+.0001)) and y<e+.02: e=None
    if e: E_.append((x,e))
X_=np.array([p[0] for p in E_ if abs(p[0])<.52]); Y2=np.array([p[1] for p in E_ if abs(p[0])<.52]); c_=np.polyfit(X_**2,Y2,2); fit=lambda x:np.polyval(c_,x*x); up_=max(Y2-fit(X_)); print("screen edge",len(E_),"spread",round(float(up_),4),round(float(min(Y2-fit(X_))),4))
R=[]
for x in np.linspace(-.56,.56,29):
    k=min(1,(.56-abs(x))/.06); r=[]
    for d in (0,-.006,-.012):
        y=fit(x)+up_*k+.0006+d; g=_gb.ray_cast(Vector((x,y,2)),Vector((0,0,-1))); t=_tb.ray_cast(Vector((x,y,2)),Vector((0,0,-1))); zz=[h[0].z for h in (g,t) if h[0]]; r.append((x,y,max(zz)+(.0008 if d>-.01 else .0005)))
    R.append(r)
skin("Trim",R,lambda c:Vector((0,-.5,.8)),60)
#---- close the car from below: tail pan, front corners; dark strip behind the bumper shut line
skin("Shadow",[[(-w,y,.402),(-w*.4,y,.402),(w*.4,y,.402),(w,y,.402)] for y,w in ((1.795,.800),(2.05,.765),(2.17,.660),(2.235,.500))],lambda c:Vector((0,0,-1)),60)
for s in (1,-1):
    skin("Shadow",[[(s*.615,y,.1740),(s*w,y,.1740)] for y,w in ((-1.765,.770),(-1.90,.745),(-2.015,.640))],lambda c:Vector((0,0,-1)),60)
    R=[]
    for t in np.linspace(0,1.22,12):
        y,z=1.60+.33*t,.564+.223*t+max(0,t-.80)*.05; w=1+max(0,t-.75)*2; o=[outx(y+a*w,z+b*w) for a,b in ((.012,-.018),(-.012,.018))]
        o=[q if q else R[-1][k][0]*s+.011 for k,q in enumerate(o)] if R else o
        if None in o: continue
        R.append([(s*(o[0]-.011),y+.012*w,z-.018*w),(s*(o[1]-.011),y-.012*w,z+.018*w)])
    skin("Shadow",R,lambda c:Vector((s,0,0)),60)
