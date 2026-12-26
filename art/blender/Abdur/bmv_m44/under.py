# under.py (BmvM44): wheel wells, floor, silencer, pipes, bulkheads, fuel flap line
tag("under")
wells((.425,.425),None,(.500,.560))
floor([(-2.170,-2.020,.500,.182),(-2.020,-1.870,.700,.178),(-1.870,-.990,.499,.166),(-.990,.990,.815,.166),(.990,1.870,.559,.172),(1.870,2.200,.780,.338),(2.200,2.405,.410,.276)])
for y0,y1,z0,z1,w in ((1.856,1.870,.172,.330,.55),(-1.882,-1.871,.166,.200,.49)): add_bm("Shadow",loft([[(-w,y0,z),(w,y0,z),(w,y1,z),(-w,y1,z)] for z in (z0,z1)]))
add_bm("Trim",loft([[(x*w,y,z) for x,z in ((-1,.1665),(-.88,.1580),(.88,.1580),(1,.1665))] for y,w in ((-1.86,.40),(-1.80,.42),(-1.18,.42),(-1.12,.44))]),False,30)
for s in (1,-1): add_bm("Trim",loft([[(s*.70+a*.018,y,.1650+b*.0045) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for y in (-.93,.93)]),False,30)
def sq(x,k,y0=2.100,z0=.2920,h=.090,v=.040): return [(x,y0+math.copysign(abs(math.cos(a))**.55,math.cos(a))*h*k,z0+math.copysign(abs(math.sin(a))**.55,math.sin(a))*v*k) for a in np.linspace(0,2*pi,24,False)]
add_bm("Brakes",loft([sq(x,k) for x,k in ((-.400,.70),(-.397,.93),(-.385,1),(-.350,1),(-.346,.975),(.346,.975),(.350,1),(.385,1),(.397,.93),(.400,.70))]),False,40)
add_bm("Brakes",tube([(.390,2.110,.292),(.470,2.170,.300),(.530,2.240,.318),(.548,2.300,.323),(.548,2.318,.323)],.0290,14),True,40)
add_bm("Brakes",tube([(.205,2.030,.285),(.205,1.960,.272),(.202,1.873,.262)],.0225,10),True,40)
tag("p_quarter")
def flap(O,w=.0015):
    P=[]
    for y,z in O:
        h=SKIN.ray_cast(Vector((-3,y,z)),Vector((1,0,0))); n=h[1] if h[1].x<0 else -h[1]; P.append((np.array(h[0]),np.array(n)))
    n=len(P); R=[]
    for i in range(n):
        t=P[(i+1)%n][0]-P[i-1][0]; t/=np.linalg.norm(t); q=np.cross(t,P[i][1]); R.append([P[i][0]-q*w+P[i][1]*.0018,P[i][0]+q*w+P[i][1]*.0018])
    v=[];f=[];nn=[]
    for i in range(n):
        a,b=R[i],R[(i+1)%n]; g=[a[0],b[0],b[1],a[1]]; k=np.cross(g[1]-g[0],g[2]-g[0]); g=g if k@P[i][1]>0 else g[::-1]; j=len(v); v+=[tuple(x) for x in g]; f.append((j,j+1,j+2,j+3)); nn+=[tuple(P[i][1])]*4
    ms["Shadow"].add(v,nn,f,False)
flap([(p[1],p[2]) for p in rnd(np.array([(0,y,z) for y,z in ((1.405,.838),(1.612,.852),(1.622,.992),(1.418,.982))],float),3,.004,.22)])
tag()
tag("under")      # the wheel wells reach down to the floor: no slit of daylight between them
for x,y0,y1 in ((.492,-1.862,-.996),(.5005,.996,1.850)): add_bm("Trim",loft([[(x,y0,z),(x+.005,y0,z),(x+.005,y1,z),(x,y1,z)] for z in (.1660,.2150)]),True,30)
tag()
