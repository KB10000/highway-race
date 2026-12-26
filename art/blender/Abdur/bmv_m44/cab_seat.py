# cab_seat.py (BMV M44): sports seat drawn from measured stations: long cushion, deep side bolsters, shoulder yoke, separate headrest
tag('seats'); FO=lambda c:Vector((0,-1,.35)); SO=dict()
# stations z: centre y, inner edge x, bolster crest x,y, outer x, outer y, back y centre
BK=[(.430,.268,.140,.200,.226,.236,.262,.372),(.500,.282,.140,.205,.215,.243,.250,.392),(.580,.303,.140,.212,.220,.247,.250,.420),(.680,.352,.150,.215,.250,.249,.285,.452),(.800,.413,.162,.222,.350,.250,.392,.532),(.900,.447,.140,.205,.402,.222,.440,.590),(.960,.468,.125,.182,.448,.202,.474,.610),(1.000,.490,.115,.160,.488,.186,.508,.615),(1.020,.512,.100,.140,.514,.165,.532,.606)]
def brow(z):
    b=[float(np.interp(z,[q[0] for q in BK],[q[k] for q in BK])) for k in range(8)]; _,yc,xi,xc,yo,xo,ye,yb=b
    return [(0,yc),(xi*.55,yc+.0010),(xi*.96,yc-.0010),(xi+.010,yc-.004-(yc-yo)*.12),((xi+xc)/2+.004,yc-(yc-yo)*.66),(xc,yo),((xc+xo)/2+.004,yo+(ye-yo)*.30),(xo,ye),(xo-.004,(ye+yb)/2+.010),(xo-.030,yb-.022),(xi*.8,yb-.004),(0,yb)]
Zs=np.r_[np.linspace(.430,.98,17),1.000,1.012,1.020]; S_=np.array([brow(z) for z in Zs])
for _ in range(2): t_=S_.copy(); t_[1:-1]=.25*S_[:-2]+.5*S_[1:-1]+.25*S_[2:]; S_=t_
CUZ=[(-.228,.470,.470,.462,.440,.455,.236),(-.222,.505,.505,.500,.508,.500,.240),(-.205,.538,.538,.530,.538,.530,.243),(-.157,.538,.537,.524,.546,.542,.244),(-.100,.519,.519,.514,.546,.543,.244),(-.020,.493,.493,.490,.528,.528,.244),(.050,.471,.471,.470,.511,.510,.243),(.120,.448,.448,.449,.480,.478,.240),(.200,.424,.424,.426,.445,.442,.236),(.262,.410,.410,.410,.418,.415,.232)]
def seat_(cx):
    R=[]
    for z,r in zip(Zs,S_): R.append([(cx+x,y,z) for x,y in r[:-1]]+[(cx-x,y,z) for x,y in r[:0:-1]])
    add_bm("Seats",loft(R),False,60)
    R=[]
    for y,zc,zi,ze,zb,zo,w in CUZ:
        h=[(0,zc),(.080,zc),(.146,zi),(.168,ze+.003),(.186,zb-.004),(.208,zb+.002),(w-.008,zo-.004),(w,zo-.022),(w-.002,.405)]; R.append([(cx+x,y,z) for x,z in h]+[(cx-x,y,z) for x,z in h[:0:-1]])
    add_bm("Seats",loft(R),False,60)
    # seams: thin light piping laid on the skin
    def yat(dx,z): i=[np.interp(z,Zs,S_[:,k,1]) for k in range(8)]; x=[np.interp(z,Zs,S_[:,k,0]) for k in range(8)]; return float(np.interp(abs(dx),x,i))
    def zat(dx,y): r=[np.interp(y,[q[0] for q in CUZ],[q[k] for q in CUZ]) for k in range(1,6)]; return float(np.interp(abs(dx),[0,.146,.168,.186,.208],[r[0],r[1],r[2]+.003,r[3]-.004,r[3]+.002]))
    SO["y"]=yat; SO["z"]=zat
    def pipe(P,n,part="InteriorTrim",w=.0011):
        P=[np.array(p) for p in P]; Q=[]
        for i,p in enumerate(P):
            d=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; d/=np.linalg.norm(d); s=np.cross(d,n); s/=np.linalg.norm(s); Q.append([tuple(p-s*w+n*.0004),tuple(p+n*.0016),tuple(p+s*w+n*.0004)])
        skin(part,Q,lambda c:Vector(n),70)
    nb=np.array((0,-.93,.36)); nc=np.array((0,.28,.96))
    for s in (1,-1):
        pipe([(cx+s*x,yat(x,z)-.0005,z) for z,x in zip(np.linspace(.470,.800,13),np.interp(np.linspace(.470,.800,13),[.43,.58,.68,.8],[.143,.143,.152,.163]))],nb)
        pipe([(cx+s*x,yat(x,z)-.0005,z) for x,z in ((.163,.800),(.135,.785),(.100,.765),(.070,.750))],nb); pipe([(cx+s*x,y,zat(x,y)+.0004) for x,y in [(.150,y) for y in np.linspace(-.195,.190,11)]],nc)
    pipe([(cx+x,yat(x,.750)-.0005,.750) for x in np.linspace(-.070,.070,5)],nb); pipe([(cx+x,yat(x,.620)-.0005,.620) for x in np.linspace(-.138,.138,7)],nb); pipe([(cx+x,-.120,zat(x,-.120)+.0004) for x in np.linspace(-.146,.146,7)],nc)
    for k in range(5): z=.515+.0*k; pipe([(cx+x,y_,zat(x,y_)+.0002) for y_ in (-.085+.050*k,) for x in np.linspace(-.120,.120,5)],nc,"Interior",.0016)
    for z in (.660,.700): pipe([(cx+x,yat(x,z)-.0002,z) for x in np.linspace(-.115,.115,5)],nb,"Interior",.0016)
    # headrest
    HR=[(1.034,.462,.600,.072),(1.042,.450,.610,.086),(1.070,.446,.604,.094),(1.120,.443,.580,.098),(1.165,.446,.558,.093),(1.195,.453,.540,.082),(1.215,.465,.524,.066),(1.224,.482,.508,.044)]
    add_bm("Seats",loft([[(cx+w*math.copysign(abs(math.cos(a))**.62,math.cos(a)),(a0+b0)/2+(b0-a0)/2*math.copysign(abs(math.sin(a))**.62,math.sin(a)),z+.006*math.sin(a)) for a in np.linspace(0,2*pi,24,False)] for z,a0,b0,w in HR]),False,60)
    for q in (-.045,.045): tube_("Chrome",[(cx+q,.545,1.012),(cx+q,.545,1.036)],.0050,8,60,False)
    # shell of the back, pocket, side switches, rails
    for s in (1,-1): rbox((cx+s*.150,.020,.2920),(.034,.470,.024),.004,"Trim"); rbox((cx+s*.150,.020,.3060),(.016,.440,.006),.001,"InteriorTrim")
    add_bm("Trim",loft([[(cx+x,y,z) for x,z in ((-w,z0),(w,z0),(w,z1),(-w,z1))] for y,w,z0,z1 in ((-.200,.205,.350,.4040),(-.150,.222,.330,.4040),(.150,.224,.320,.4040),(.250,.218,.320,.4040))]),False,30)
    for s in (1,-1): rbox((cx+s*.165,.02,.3200),(.020,.300,.030),.002,"Trim")
    so=1 if cx>0 else -1; x=cx+so*.2235
    rbox((x+so*.0035,-.010,.3700),(.008,.150,.034),.003,"Interior"); rbox((x+so*.0095,-.040,.3740),(.006,.062,.012),.002,"InteriorTrim"); rbox((x+so*.0095,.030,.3760),(.006,.012,.026),.002,"InteriorTrim")
    pw=lambda z,o:float(np.interp(z,Zs,S_[:,11,1]))+o; add_bm("Interior",loft([[(cx+q*w,pw(z,-.010),z) for q in (-1,1)]+[(cx+q*w*.97,pw(z,d),z) for q in (1,-1)] for z,w,d in ((.500,.150,.004),(.520,.160,.010),(.700,.165,.012),(.740,.160,.010),(.745,.158,.004))]),False,35)
for s in (1,-1): seat_(s*XS)
