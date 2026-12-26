# extras.py (BMV M44): high brake light, roof fin
# high brake light behind the top of the rear window
tag("d_top"); HB_=np.array(max(PD["rearglass"]["loops"],key=len),float); GT=BVHTree.FromPolygons([tuple(p) for p in PD["rearglass"]["v"]],PD["rearglass"]["f"][:PD["rearglass"]["nsurf"]]); R=[]
yt=HB_[HB_[:,0]<.14][:,1].min()+.022
for x in np.linspace(-.130,.130,9): z=lambda y:GT.ray_cast(Vector((abs(x)+.001,y,3)),Vector((0,0,-1)))[0].z; R.append([(x,yt,z(yt)-.016),(x,yt,z(yt)-.0045),(x,yt+.016,z(yt+.016)-.0045),(x,yt+.016,z(yt+.016)-.016)])
add_bm("Taillights",loft(R),False,30)
tag("p_roof"); R=[]
for t,w,b,h in ((0,.006,.003,.003),(.05,.020,.007,.009),(.18,.034,.011,.020),(.40,.043,.0135,.036),(.65,.047,.0150,.051),(.84,.045,.0140,.059),(.95,.038,.0110,.060),(1,.030,.0060,.050)):      # low skirt with the fin rising out of it
    y=1.030+.225*t; zr=lambda x:(SKIN.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0] or Vector((0,0,1.37))).z; z=zr(0); k=min(1,h/.012); R.append([(-w,y,zr(w)-.0030),(-w*.93,y,zr(w)+.0045*k),(-(w*.5+b*.5),y,z+.0085*k),(-b,y+.004*t,z+h*.50+.004*k),(-b*.6,y+.008*t,z+h*.92),(0,y+.010*t,z+h),(b*.6,y+.008*t,z+h*.92),(b,y+.004*t,z+h*.50+.004*k),(w*.5+b*.5,y,z+.0085*k),(w*.93,y,zr(w)+.0045*k),(w,y,zr(w)-.0030)])
add_bm("Body",loft(R),False,50)
tag()
tag()
tag("roofin")      # inner side of the rear pillar, from the edge of the rear glass down behind the boot shelf (seen through the rear glass)
_E=np.array([[1.645,.584,1.182],[1.72,.592,1.155],[1.80,.599,1.124],[1.87,.602,1.096],[1.93,.602,1.083],[1.985,.590,1.070],[2.035,.565,1.061],[2.08,.530,1.054]]); R=[]
for y,x,z in _E:
    o_=lambda zz,m:min(m,(lambda h:h[0].x-.030 if h[0] is not None else m)(SKIN.ray_cast(Vector((1.4,y,zz)),Vector((-1,0,0)))))
    b=o_(.99,.700); c=o_(.915,.720); R.append([(x+.001,y,z-.005),(x+.35*(b-x),y,z-.022-.12*(z-.99)),(x+.78*(b-x),y,.5*(z+.99)+.006),(b,y,.990),(max(b,c) if y<2 else c,y,.915)])
def _in(p):      # stay under the painted skin
    for _ in range(12):
        h=SKIN.find_nearest(Vector(p)); d=Vector(p)-h[0]; n=h[1] if h[1].x*.6+h[1].z*.8>0 else -h[1]
        s=d.dot(n)
        if s<-.012: break
        p=tuple(Vector(p)-n*(s+.014))
    return p
R=[[r[0]]+[_in(p) for p in r[1:]] for r in R]
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50)
R=[]      # the same edge further forward, above the side trim
for y,x,z in ((1.36,.556,1.282),(1.44,.566,1.254),(1.52,.575,1.226),(1.60,.583,1.196),(1.66,.587,1.176)): R.append([(x+.001,y,z-.004),(x+.014,y,z-.018),(x+.026,y,z-.045)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50)
tag()
tag("roofin"); R=[]      # closes the slit between rear glass and pillar when looking across the car
for y,x,z in [(1.345,.553,1.287),(1.40,.561,1.268),(1.46,.568,1.247),(1.52,.575,1.226),(1.58,.581,1.203)]+[tuple(e) for e in _E]:
    zz=[h[0].z for a in (.010,.018,.026) for h in (SKIN.ray_cast(Vector((x+a,y,1.6)),Vector((0,0,-1))),) if h[0] is not None]; t_=min(zz+[z+.010])-.0045
    R.append([(x+.019,y,t_),(x+.017,y,min(t_-.008,z-.016)),(x+.012,y,z-.045)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50)
tag()
tag("roofin"); bm=loft([[(.744,y,z) for z in (.905,.950,.985)] for y in (1.36,1.45,1.55,1.66)],False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50); tag()      # side of the boot just under the shelf
