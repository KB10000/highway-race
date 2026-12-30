# under.py (Porshe 992): wheel wells, flat floor with two keels, exhaust box and pipes, fuel flap line
tag("under")
wells((.425,.443),None,(.500,.545))
floor([(-2.130,-2.050,.420,.170),(-2.050,-1.900,.560,.170),(-1.900,-1.640,.700,.166),(-1.640,-.800,.499,.158),(-.800,.800,.818,.150),(.800,1.650,.544,.158),(1.650,1.850,.780,.215),(1.850,1.990,.725,.215),(1.990,2.060,.630,.262),(2.060,2.150,.560,.262)])
add_bm("Trim",loft([[(x*w,y,z) for x,z in ((-1,.1505),(-.90,.1430),(.90,.1430),(1,.1505))] for y,w in ((-.78,.42),(-.72,.45),(.70,.45),(.76,.42))]),False,30)
for s in (1,-1): add_bm("Trim",loft([[(s*.70+a*.016,y,.1495+b*.0040) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for y in (-.76,.74)]),False,30)
for x,y0,y1 in ((.492,-1.650,-.795),(.538,.795,1.655)): add_bm("Trim",loft([[(x,y0,z),(x+.005,y0,z),(x+.005,y1,z),(x,y1,z)] for z in (.1580,.2300)]),True,30)
for y0,y1,z0,z1,w in ((1.985,1.995,.216,.262,.63),(1.645,1.655,.159,.235,.54)): add_bm("Trim",loft([[(-w,y0,z),(w,y0,z),(w,y1,z),(-w,y1,z)] for z in (z0,z1)]))
def flap(O,w=.0015):
    P=[]
    for y,z in O:
        h=SKIN.ray_cast(Vector((-3,y,z)),Vector((1,0,0))); n=h[1] if h[1].x<0 else -h[1]; P.append((np.array(h[0]),np.array(n)))
    n=len(P); v=[];f=[];nn=[]; R=[]
    for i in range(n):
        t=P[(i+1)%n][0]-P[i-1][0]; t/=np.linalg.norm(t); q=np.cross(t,P[i][1]); R.append([P[i][0]-q*w+P[i][1]*.0012,P[i][0]+q*w+P[i][1]*.0012])
    for i in range(n):
        a,b=R[i],R[(i+1)%n]; g=[a[0],b[0],b[1],a[1]]; k=np.cross(g[1]-g[0],g[2]-g[0]); g=g if k@P[i][1]>0 else g[::-1]; j=len(v); v+=[tuple(x) for x in g]; f.append((j,j+1,j+2,j+3)); nn+=[tuple(P[i][1])]*4
    ms["Shadow"].add(v,nn,f,False)
tag("p_fender"); flap([(-.913+.106*math.cos(a),.786+.058*math.sin(a)) for a in np.linspace(0,2*math.pi,48,False)],.0011)      # oval fuel flap, right front wing
tag()
tag("under")      # dark wall behind the joint between sill and skirt
quadsheet("Shadow",[[(.8240,y,z) for y in np.linspace(-.800,.838,9)] for z in (.1560,.2120)],(1,0,0))
tag()
