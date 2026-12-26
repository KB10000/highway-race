# under.py (Suprema): wheel wells, floor, silencer, pipes, bulkheads, fuel flap line
tag("under")
wells((.381,.384),None,(.500,.560))
floor([(-1.700,-.860,.499,.186),(-.860,.862,.806,.176),(.862,1.610,.559,.192),(1.610,1.800,.800,.374),(1.800,1.980,.640,.374),(1.980,2.070,.440,.400)])
for y0,y1,z0,z1,w in ((1.592,1.609,.213,.373,.55),(-1.80,-1.776,.206,.52,.60)): add_bm("Shadow",loft([[(-w,y0,z),(w,y0,z),(w,y1,z),(-w,y1,z)] for z in (z0,z1)]))
# front belly tray with a raised middle and jacking strips
add_bm("Trim",loft([[(x*w,y,z) for x,z in ((-1,.1865),(-.88,.1760),(.88,.1760),(1,.1865))] for y,w in ((-1.50,.27),(-1.44,.30),(-.98,.33),(-.92,.36))]),False,30)
for s in (1,-1): add_bm("Trim",loft([[(s*.70+a*.018,y,.1730+b*.0045) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for y in (-.78,.78)]),False,30)
# rear silencer: rounded box with pressed ends
def sq(x,k,y0=1.760,z0=.2560,h=.088,v=.052): return [(x,y0+math.copysign(abs(math.cos(a))**.55,math.cos(a))*h*k,z0+math.copysign(abs(math.sin(a))**.55,math.sin(a))*v*k) for a in np.linspace(0,2*pi,24,False)]
add_bm("Brakes",loft([sq(x,k) for x,k in ((-.375,.70),(-.372,.93),(-.360,1),(-.330,1),(-.326,.975),(.326,.975),(.330,1),(.360,1),(.372,.93),(.375,.70))]),False,40)
ye_=ye-.070; yy=np.linspace(0,1,5)
add_bm("Brakes",tube([(.366,1.760,.262),(.430,1.765,.268),(.482,1.785,.280),(.514,1.830,.297),(.5225,1.885,.307),(.5225,ye_,.309)],.0285,12),True,40)
add_bm("Brakes",lathe((.415,1.763,.2665),(1,.05,.08),[(.0315,-.008),(.0325,-.006),(.0325,.006),(.0315,.008)],12),True,40)
add_bm("Brakes",tube([(.205,1.690,.246),(.203,1.662,.205),(.200,1.632,.166),(.172,1.560,.157),(.115,1.440,.1500),(.165,1.260,.1500),(.115,1.090,.1500),(.070,.900,.1480),(.060,.30,.1480),(.060,-.70,.1480),(.062,-.800,.160),(.066,-.850,.205)],.0225,10),True,40)
add_bm("Trim",loft([[(x,1.05+.11*math.cos(a)*k,.1660+.0250*math.sin(a)*k) for a in np.linspace(0,2*pi,16,False)] for x,k in ((-.052,.8),(-.040,1),(.040,1),(.052,.8))]),False,50)
for y in (1.10,1.40): add_bm("Trim",loft([[(x,y+a*.022,.176+b*.010) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for x in (.20,.50)]),True,30)
tag("p_quarter")
def flap(O,w=.0011):
    P=[]
    for y,z in O:
        h=SKIN.ray_cast(Vector((-3,y,z)),Vector((1,0,0))); n=h[1] if h[1].x<0 else -h[1]; P.append((np.array(h[0]),np.array(n)))
    n=len(P); R=[]
    for i in range(n):
        t=P[(i+1)%n][0]-P[i-1][0]; t/=np.linalg.norm(t); q=np.cross(t,P[i][1]); R.append([P[i][0]-q*w+P[i][1]*.0009,P[i][0]+q*w+P[i][1]*.0009])
    v=[];f=[];nn=[]
    for i in range(n):
        a,b=R[i],R[(i+1)%n]; g=[a[0],b[0],b[1],a[1]]; k=np.cross(g[1]-g[0],g[2]-g[0]); g=g if k@P[i][1]>0 else g[::-1]; j=len(v); v+=[tuple(x) for x in g]; f.append((j,j+1,j+2,j+3)); nn+=[tuple(P[i][1])]*4
    ms["Shadow"].add(v,nn,f,False)
flap([(p[1],p[2]) for p in rnd(np.array([(0,y,z) for y,z in ((1.215,.795),(1.385,.795),(1.397,.905),(1.222,.905))],float),3,.004,.22)])
tag()
