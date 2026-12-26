# badge.py: this car's own mark: a shield-shaped wing pair inside an oval ring (not the real maker's three ovals)
def mark(O,ax,up,w,h,part="Chrome",t=.0040,lift=.0045,surf=None,seg=36):
    z=Vector(ax).normalized(); y=(Vector(up)-z*Vector(up).dot(z)).normalized(); x=y.cross(z); O=Vector(O)
    def put(p,q,d): P=O+x*p+y*q; P=surf(P) if surf else P; return P+z*d
    def band(pts,tk,closed=True):
        n=len(pts); R=[]
        for i in range(n):
            a=Vector(pts[i-1] if closed or i else pts[0]); b=Vector(pts[i]); c=Vector(pts[(i+1)%n] if closed or i<n-1 else pts[-1]); g=(c-a).normalized(); m=Vector((-g.y,g.x)); R.append([put(*(b+m*tk*k),d) for k,d in ((-1,-.002),(-.8,lift*.8),(0,lift),(.8,lift*.8),(1,-.002))])
        bm=loft(R+[R[0]] if closed else R,not closed,not closed,False if closed else True); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
        sum(f.normal.dot(z)*f.calc_area() for f in bm.faces if f.normal.dot(z)**2>.2)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,50)
    band([(w*math.cos(a),h*math.sin(a)) for a in np.linspace(0,2*pi,seg,False)],t)
    for s in (1,-1):      # two swept wings and a centre spear
        band([(s*p*w,q*h) for p,q in ((.10,.02),(.34,.30),(.70,.42),(.52,.06),(.26,-.30))][::s],t*.62)
    band([(0,.66*h),(.075*w,.10*h),(0,-.70*h),(-.075*w,.10*h)],t*.55)
_sl=lambda fy,z,s:(lambda d:Vector((0,s,-s*d)).normalized())((fy(0,z+.02)-fy(0,z-.02))/.04)
if "MARKF" not in globals(): MARKF=1; mark((0,front_y(0,.608),.608),_sl(front_y,.608,-1),(0,0,1),.060,.040,surf=lambda P:Vector((P.x,front_y(P.x,P.z),P.z)))
