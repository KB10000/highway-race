# detail.py (BMV M44): last fine layer: lamp fins, tail light optics, tyre letters, stitching. Runs after everything else
def stroke(part,P,S,w,lift,mirror=False,closed=False,base=-.0004):      # flat raised line, P in the face's own (a,b), S(a,b) -> point, normal
    P=[np.array(p,float) for p in P]; R=[]; n_=len(P)
    for i,p in enumerate(P):
        a=P[i]-P[i-1] if (i or closed) else P[1]-P[0]; b=P[(i+1)%n_]-P[i] if (i<n_-1 or closed) else a; a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); m=np.array([-a[1]-b[1],a[0]+b[0]]); m=m/max(np.dot(m,(-a[1],a[0])),.6); r=[]
        for o,l in ((-1,base),(-1,lift),(1,lift),(1,base)): pt,nn=S(*(p+m*o*w)); r.append(tuple(Vector(pt)+Vector(nn).normalized()*l))
        R.append(r)
    if closed: R.append(R[0])
    add_bm(part,loft(R,False,False,False),mirror,30)
arc=lambda x,y,r,a,b,n=14:[(x+r*math.cos(math.radians(t)),y+r*math.sin(math.radians(t))) for t in np.linspace(a,b,n)]
box_=lambda x0,y0,x1,y1,r=.003:[(x,y) for x,y in rcorner([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],r,2)]
# headlamp: fins on the back wall between the lens pairs and at both ends
tag("d_headlamp")
for xa,xb,za,zb_,k in ((.6300,.6950,.6480,.7060,6),(.4920,.5320,.6480,.6780,4),(.7800,.8060,.6640,.6960,4)):
    for z in np.linspace(za,zb_,k):
        R=[]
        for x in np.linspace(xa,xb,6): y=YH(x); f=max(y-.0110,FL(x,z)+.0100); R.append([(x,y+.0006,z-.0012),(x,f,z-.0008),(x,f,z+.0008),(x,y+.0006,z+.0012)])
        add_bm("InteriorTrim",loft(R),True,30)
# tail lamps: moulded lines in the red lens and the cells of the light band
tag("d_tail"); LB_=[(.7760,.8430),(.7205,.8400),(.6800,.8560),(.6310,.8800),(.6060,.8825)]
for d in (-.0170,-.0200): lampline("TailLens",[(x,z+d) for x,z in LB_],[.0007]*5,.0011,26)
for z0,z1 in ((.8695,.8690),(.8515,.8530)): lampline("TailLens",[(.5880,z0),(.4500,z1)],[.0007]*2,.0011,12)
LQ_=resample(np.array([(x,0,z) for x,z in [(.7790,.9150),(.7780,.8800),(.7760,.8430),(.7205,.8400),(.6800,.8560),(.6310,.8800),(.6020,.8825),(.5040,.8805),(.3900,.8770)]]),26,False); LT_=np.gradient(LQ_,axis=0)
for p,t in list(zip(LQ_,LT_))[1:-1]:
    t=t/np.linalg.norm(t); w=float(np.interp(p[0],[.39,.504,.602,.631,.68,.7205],[.0036,.0060,.0068,.0090,.0105,.0120])); lampline("Trim",[(p[0]-t[2]*w,p[2]+t[0]*w),(p[0]+t[2]*w,p[2]-t[0]*w)],[.0005]*2,.0031,3)
# rear bumper: frame round the reflector, ledge over the fins, slats in the tips
tag("d_rear"); RY=lambda x,z:((x,rear_y(x,z) or 2.40,z),(0,1,0))
fr_=lambda t,o:(.7450-.2050*t,.4800-.0140*t+o)
stroke("Trim",[(fr_(t,.0185)) for t in np.linspace(-.03,1.03,9)],RY,.0018,.0040,True); stroke("Trim",[(fr_(t,-.0185)) for t in np.linspace(-.03,1.03,9)],RY,.0018,.0040,True)
finline("Trim",[(.0002,.4010),(.3000,.4010),(.5900,.4010),(.6500,.3800)],.0042,.0075)
for x in (.4970,.5990): add_bm("Trim",loft([[(x+a,y,z) for a in (-.0016,.0016)][::e] for y,z,e in ((2.345,.2920,1),(2.405,.2920,-1),(2.405,.3600,1),(2.345,.3600,-1))] if False else [[(x-.0016,y,z),(x+.0016,y,z),(x+.0016,y,z+.066),(x-.0016,y,z+.066)] for y,z in ((2.345,.2930),(2.405,.2930))]),True,30)
# tyres: raised maker's letters and size on the side wall
tag("d_wheels"); xs_=lambda r:float(np.interp(r,[.2717,.2955,.3146,.3280],[.1308*.96,.1262*.96,.1224*.96,.1160*.96]))
for wy,cz in WHL:
    for s in (1,-1):
        for a0,tx in ((90,"STRADA"),(270,"STRADA")):
            def S(a,b,s=s,a0=a0): r=.2925+b; q=math.radians(a0)-a/.2925*s; return (s*(.777+xs_(r)),wy+r*math.cos(q),cz+r*math.sin(q)),(s,0,0)
            text3("Wheels",tx,S,.0130,.0160,.0062,.0034,.0018)
# the two screens stay plain: the game draws live displays on them
tag("dash")
for x in np.arange(-.54,.16,.024):      # stitching along the pad
    skin("InteriorTrim",[[(x+e,-.640+o,pz(x+e,-.640+o)+.0008) for o in (-.0011,.0011)] for e in (0,.012)],lambda c:Vector((0,0,1)),30)
tag()
