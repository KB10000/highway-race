# extras.py : small outside parts and the underside of the S5. Runs in asm.py after cabin.py (uses skin, tube_, rbox, button, rcorner).
def _tree(*parts):
    V=[];F=[]
    for p in parts: k=len(V); V+=[Vector(q) for q in ms[p].v]; F+=[tuple(i+k for i in f) for f in ms[p].f]
    return BVHTree.FromPolygons(V,F)
_bt=_tree("Body")
def surf(o,d,l): h=_bt.ray_cast(Vector(o),Vector(d)); n=h[1] if h[1].dot(Vector(d))<0 else -h[1]; return h[0]+n*l
def ringline(part,O,f,w=.0013,l=.0010):
    """fine shut line that follows the paint. O = outline in chart units, f(a,b,l) = point on the skin"""
    P=[np.array(p) for p in O]; n=len(P); c=sum(P)/n; R=[]
    for i in range(n):
        t=P[(i+1)%n]-P[i-1]; t=t/np.linalg.norm(t); m=np.array([-t[1],t[0]]); m=m if m@(P[i]-c)>0 else -m; R.append((P[i]-m*w,P[i]+m*w))
    A_=[[f(*r[k],l) for r in R] for k in (0,1)]; out=A_[0][0]-surf((0,0,.6),A_[0][0]-Vector((0,0,.6)),0) if False else None
    skin(part,[[tuple(p) for p in A_[0]],[tuple(p) for p in A_[1]]],lambda q:q-Vector((0,q.y*.55,.5)),60,True)
def dense(P,m=.02):
    out=[]
    for a,b in zip(P,P[1:]+P[:1]):
        a,b=np.array(a),np.array(b); k=max(1,int(np.linalg.norm(b-a)/m)); out+=[tuple(a+(b-a)*i/k) for i in range(k)]
    return out
tag("p_frame")
# fuel flap on the right rear wing
ringline("Shadow",dense(rcorner([(1.345,.862),(1.560,.862),(1.578,.966),(1.352,.966)],.022,5)),lambda y,z,l:surf((-3,y,z),(1,0,0),l+.0012))
tag("p_bumperF")
for s in (1,-1): ringline("Shadow",dense(rcorner([(s*.650,.5235),(s*.713,.5195),(s*.722,.5775),(s*.668,.5805)],.013,4),.015),lambda x,z,l:surf((x,-4,z),(0,1,0),l))
tag("skirt")
#---- black blade under the sills
XO=[(-.955,.852),(-.92,.856),(-.85,.863),(-.60,.877),(0,.891),(.50,.8895),(.80,.874),(.90,.866),(.985,.858)]; ZO=[(-.955,.160),(-.85,.163),(-.60,.170),(0,.180),(.50,.184),(.85,.190),(.985,.194)]
foot={}
for y in np.linspace(-.945,.975,25):
    q=[(outx(y,z),z) for z in np.arange(.150,.30,.0025)]; q=[p for p in q if p[0] and p[0]>.80]; foot[y]=q[0]
R=[]
for y,(xb,zb) in foot.items():
    e=min(1,(y+.955)/.05,(.985-y)/.05); xo=xb+(ip(y,XO)-xb)*e; xo=max(xo,xb-.004); zo=ip(y,ZO); zo=min(zo,zb-.006); R.append([(xb-.030,y,zb+.010),(xb-.0025,y,zb+.0030),(xo-.0025,y,zo+.0045),(xo,y,zo+.0010),(xo-.0025,y,zo-.0040),(xb-.040,y,zo-.0060)])
for s in (1,-1): add_bm("Trim",loft([[(s*x,y,z) for x,y,z in r] for r in R]),False,35)
#================================================================ UNDERSIDE
tag("under")
wells((.397,.397),None,(.470,.600))
floor([(-2.09,-1.822,.62,.175),(-1.822,-1.003,.462,.192),(-1.003,1.003,.806,.192),(1.003,1.822,.592,.212),(1.822,2.17,.60,.262)])
add_bm("Shadow",loft([[(-.60,1.86,z),(.60,1.86,z),(.60,1.875,z),(-.60,1.875,z)] for z in (.2830,.485)])); add_bm("Shadow",loft([[(-.60,-1.875,z),(.60,-1.875,z),(.60,-1.86,z),(-.60,-1.86,z)] for z in (.1960,.52)]))
tube_("Shadow",[(.12,-.96,.1650),(.07,-.62,.1620),(.04,.20,.1620),(.04,.86,.1640),(.05,1.05,.1665)],.024,10)
add_bm("Trim",loft([[(x,1.64+.13*math.cos(a)*k,.1960+.0220*math.sin(a)*k) for a in np.linspace(0,2*pi,16,False)] for x,k in ((-.46,.80),(-.43,1),(.43,1),(.46,.80))]),False,50)   # silencer
for x in (-.56,-.29,.29,.56): rbox((x,0,.1800),(.030,1.78,.010),.002,"Trim")
for y in (-.60,.05,.70):
    for s in (1,-1): button("InteriorTrim",(s*.43,y,.1900),(0,0,-1),.012,.0035,10)
tag("heating")
#---- rear window heating lines on the inside
_gb=BVHTree.FromPolygons([Vector(q) for q in ms["Glass"].v],ms["Glass"].f)
for t in np.linspace(.08,.92,10):
    row=[]
    for x in np.linspace(-.43,.43,9):
        y=1.50+.40*t; h=_gb.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)),.6)
        if h[0]: row.append(h[0])
    if len(row)==9: skin("InteriorTrim",[[tuple(p+Vector((0,e*.8,-.0030-e*.3))) for p in row] for e in (-.0010,.0010)],lambda c:Vector((0,0,-1)),60)
tag("extras")
#---- small fills: slit under the lamp joint, red bed behind the bumper reflectors
_tl=_tree("TailLens"); yb_=lambda t,x,z:(lambda h:h[0].y if h[0] else None)(t.ray_cast(Vector((x,4,z)),Vector((0,-1,0))))
for s in (1,-1):
    R=[]
    for x in np.linspace(.532,.572,6):
        a=yb_(_bt,s*x,.7680); b=yb_(_tl,s*x,.7825) or yb_(_tl,s*x,.785)
        if a and b: R.append([(s*x,a-.0012,.7680),(s*x,b-.0030,.7815)])
    if len(R)>1: tag("p_bumperR"); skin("Trim",R,lambda c:Vector((0,1,0)),60); tag("extras")
d=PD["reflR"]; acc=np.zeros((len(d["v"]),3)); o=0; F=[]
for i,t in enumerate(d["f"]):
    for j in t: acc[j]+=np.array(d["n"][o]); o+=1
    if i<2*d["nsurf"]: F.append(t)
acc/=np.linalg.norm(acc,axis=1)[:,None]+1e-9; tag("p_reflR"); v=np.array(d["v"])
ms["Accents"].add([tuple(p) for p in v-acc*.0025],[tuple(acc[j]) for t in F for j in t],[tuple(t) for t in F],False); tag("extras")
#---- slim rubber line along the foot of the outer tail lamp: hides the stepped edge between lens and bumper
tag("p_bumperR"); T2=_tree("Body","TailLens")
def foot(x):      # lowest height where the lens is what you see from behind
    for z in np.arange(.735,.860,.001):
        a=yb_(_bt,x,z); b=yb_(_tl,x,z)
        if b and (a is None or b>a): return z
Q_=[(x,foot(x)) for x in np.linspace(.555,.775,23)]; Q_=[q for q in Q_ if q[1]]
c_=np.polyfit(*zip(*Q_),2)
for _ in range(3):      # drop stray points, keep a calm curve
    r_=[abs(z-np.polyval(c_,x)) for x,z in Q_]; k_=[q for q,e in zip(Q_,r_) if e<max(.0025,2*np.median(r_))]; c_=np.polyfit(*zip(*k_),2)
say("foot kept",len(k_),"of",len(Q_),"worst",round(float(max(abs(z-np.polyval(c_,x)) for x,z in k_)),4),"x",round(float(min(q[0] for q in Q_)),3),round(float(max(q[0] for q in Q_)),3))
_xs=np.linspace(min(q[0] for q in Q_),max(q[0] for q in Q_),18); _ym=[]
for x in _xs:      # one height over the whole width, so neither lens nor paint shows through the rubber
    z=np.polyval(c_,x); r=[y for x_ in (x-.004,x,x+.004) for e in (-.0052,-.0035,-.0018,0,.0018,.0035,.0052) if (y:=yb_(T2,x_,z+e))]; _ym.append(max(r) if r else np.nan)
_ym=np.array(_ym); _k=np.isfinite(_ym); _p=np.polyfit(_xs[_k],_ym[_k],5); _yy=np.polyval(_p,_xs); _yy=_yy+max(0,float(np.max(_ym[_k]-_yy[_k]))); say("foot line spread mm",round(float(np.max(_yy[_k]-_ym[_k])*1000),2))
for s in (1,-1): add_bm("Trim",loft([[(s*x,y+l,np.polyval(c_,x)+e*w_) for e,l in ((-.0052,-.0060),(-.0042,.0006),(-.0028,.0013),(.0028,.0013),(.0042,.0006),(.0052,-.0060))] for x,y,w_ in zip(_xs,_yy,np.interp(_xs,[_xs[0],_xs[0]+.02,_xs[-1]-.03,_xs[-1]],[.45,.80,.80,.25]))][::s]),False,40)
tag("extras")
tag("d_headlamp")
# dark shelf under the lamp: from above one could look past the lens down to the road
_bA,_bB=lens_rim(PD["lampF"]); _pt=np.concatenate([_bA,_bB]); _bp=BVHTree.FromPolygons([Vector(p) for p in PD["bumperF"]["v"]],PD["bumperF"]["f"])
for s in (1,-1):
    R=[]
    for x in np.linspace(.500,.826,18):
        q=_pt[np.abs(_pt[:,0]*s-x)<.014]; zb_=float(np.interp(x,[.46,.53,.60,.70,.80,.83],[.640,.606,.600,.602,.610,.613])) if len(q)==0 else float(q[:,2].min())
        h=None; z=zb_-.0085
        while h is None and z>zb_-.030: g_=_bp.ray_cast(Vector((s*x,-4,z)),Vector((0,1,0)))[0]; h=g_.y if g_ else None; z-=.002
        if h is None: continue
        y1=headY(x,zb_)+.030; y0=min(h+.0045,y1-.004); R.append([(s*x,y0,z-.001),(s*x,(y0+y1)/2,z-.0005),(s*x,y1,z)])
    skin("Shadow",R,lambda c:Vector((0,0,1)),60); say("lamp shelf",len(R),[tuple(np.round(R[k][0],3))+tuple(np.round(R[k][2],3)) for k in (0,8,-1)] if R else None)
tag("extras")
