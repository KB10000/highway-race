# under.py (MercK63Coupe): wheel wells, floor, silencer, pipes, bulkheads, fuel flap line
tag("under")
wells((.400,.400),None,(.500,.600))
floor([(-1.900,-1.810,.780,.200),(-1.810,-1.030,.499,.186),(-1.030,1.030,.826,.190),(1.030,1.810,.599,.196),(1.810,2.060,.838,.360),(2.060,2.285,.690,.368)])
for y0,y1,z0,z1,w in ((1.796,1.812,.196,.351,.55),(-1.902,-1.890,.200,.226,.48)): add_bm("Shadow",loft([[(-w,y0,z),(w,y0,z),(w,y1,z),(-w,y1,z)] for z in (z0,z1)]))
# front belly tray with a raised middle and jacking strips
add_bm("Trim",loft([[(x*w,y,z) for x,z in ((-1,.1865),(-.88,.1760),(.88,.1760),(1,.1865))] for y,w in ((-1.84,.40),(-1.78,.42),(-1.16,.42),(-1.10,.44))]),False,30)
for s in (1,-1): add_bm("Trim",loft([[(s*.70+a*.018,y,.1850+b*.0045) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for y in (-.90,.90)]),False,30)
# rear silencer: rounded box with pressed ends
def sq(x,k,y0=1.965,z0=.3020,h=.088,v=.044): return [(x,y0+math.copysign(abs(math.cos(a))**.55,math.cos(a))*h*k,z0+math.copysign(abs(math.sin(a))**.55,math.sin(a))*v*k) for a in np.linspace(0,2*pi,24,False)]
add_bm("Brakes",loft([sq(x,k) for x,k in ((-.375,.70),(-.372,.93),(-.360,1),(-.330,1),(-.326,.975),(.326,.975),(.330,1),(.360,1),(.372,.93),(.375,.70))]),False,40)
for xa,ye_ in ((.460,2.352),(.583,2.318)): add_bm("Brakes",tube([(xa-.13 if xa<.5 else .366,1.965 if xa<.5 else 1.940,.304),(xa-.06,2.02,.306),(xa-.012,2.09,.318),(xa,2.16,.332),(xa,ye_,.3370)],.0235,12),True,40)
add_bm("Brakes",tube([(.205,1.915,.300),(.205,1.885,.268),(.204,1.862,.205),(.202,1.828,.171),(.198,1.780,.170),(.172,1.650,.170),(.115,1.480,.1700),(.165,1.300,.1700),(.115,1.100,.1680),(.070,.920,.1640),(.060,.30,.1640),(.060,-.70,.1640),(.060,-.900,.1640)],.0225,10),True,40)
add_bm("Trim",loft([[(x,1.05+.11*math.cos(a)*k,.1780+.0250*math.sin(a)*k) for a in np.linspace(0,2*pi,16,False)] for x,k in ((-.052,.8),(-.040,1),(.040,1),(.052,.8))]),False,50)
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
flap([(p[1],p[2]) for p in rnd(np.array([(0,y,z) for y,z in ((1.330,.800),(1.500,.800),(1.508,.925),(1.337,.925))],float),3,.004,.22)])
tag()
