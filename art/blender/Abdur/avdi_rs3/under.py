# under.py (RS3): wheel wells, floor, bulkheads, exhaust, fuel flap line. Before the cabin.
tag("under")
wells((.372,.372),None,(.500,.560))
floor([(-2.02,-1.700,.60,.190),(-1.700,-.935,.462,.190),(-.935,.935,.800,.190),(.935,1.700,.552,.2035),(1.700,2.030,.60,.262)])
add_bm("Shadow",loft([[(-.60,1.72,z),(.60,1.72,z),(.60,1.735,z),(-.60,1.735,z)] for z in (.2830,.470)])); add_bm("Shadow",loft([[(-.60,-1.80,z),(.60,-1.80,z),(.60,-1.776,z),(-.60,-1.776,z)] for z in (.2108,.52)]))
add_bm("Shadow",tube([(.12,-.90,.1720),(.07,-.58,.1690),(.04,.20,.1690),(.04,.80,.1690),(.05,.98,.1690)],.024,10),False,40)
add_bm("Trim",loft([[(x,1.53+.12*math.cos(a)*k,.1795+.0220*math.sin(a)*k) for a in np.linspace(0,2*pi,16,False)] for x,k in ((-.46,.80),(-.43,1),(.43,1),(.46,.80))]),False,50)
for s in (1,-1): add_bm("Trim",loft([[(s*.56+a*.015,y,.1840+b*.005) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))] for y in (-.84,.84)]),False,30)
tag("p_frame"); _bt=SKIN     # fuel flap: fine line on the right rear wing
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
flap([(p[1],p[2]) for p in rnd(np.array([(0,y,z) for y,z in ((1.215,.795),(1.400,.795),(1.412,.905),(1.222,.905))],float),3,.004,.22)])
tag()
