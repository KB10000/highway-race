# Armour plate kit. Coordinates are the game's: studs, x right, y up, z back (nose at -z), ground y=0.
import bpy,bmesh,math
from mathutils import Vector as V, Matrix as M
PARTS={}
def _me(bm,own=True):
    me=bpy.data.meshes.new("t"); bm.to_mesh(me); 
    if own: bm.free()
    return me
def tidy(bm,ang=.6,fix=True):
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.0008 if ang else 2e-5)
    if ang: bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(ang),verts=bm.verts[:],edges=bm.edges[:])
    if fix: bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    return bm
def hull(planes):
    """solid = inside of all planes (point, outward normal)"""
    from itertools import combinations
    H=[(V(n).normalized(),V(n).normalized().dot(V(p))) for p,n in planes]+[(V(n),30.) for n in((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))]; pts=[]
    for (a,x),(b,y),(c,z) in combinations(H,3):
        d=a.dot(b.cross(c))
        if abs(d)<1e-7: continue
        p=(b.cross(c)*x+c.cross(a)*y+a.cross(b)*z)/d
        if all(n.dot(p)<=e+1e-5 for n,e in H) and all((p-q).length>1e-4 for q in pts): pts.append(p)
    bm=bmesh.new(); vs=[bm.verts.new(p) for p in pts]; r=bmesh.ops.convex_hull(bm,input=vs); tidy(bm,.05)
    assert all(e.is_manifold for e in bm.edges),"hull"
    return _me(bm)
def off(planes,d): return [(V(p)+V(n).normalized()*d,n) for p,n in planes]
def _ob(me): o=bpy.data.objects.new("t",me); bpy.context.scene.collection.objects.link(o); return o
def _ev(o):
    dg=bpy.context.evaluated_depsgraph_get(); dg.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); return me
def boo(a,b,op):
    """a, b meshes; b may be a list"""
    for c in (b if isinstance(b,(list,tuple)) else [b]):
        for q in (a,c):
            t=bmesh.new(); t.from_mesh(q); n=[e for e in t.edges if not e.is_manifold]
            if n: import traceback; print("WARN nonmanifold",len(n),[tuple(round(k,3) for k in v.co) for v in n[0].verts]," | ".join(traceback.format_stack()[-3:-1])[-300:].replace("\n"," ")+" line ")
            t.free()
        A,B=_ob(a),_ob(c); m=A.modifiers.new("b","BOOLEAN"); m.operation=op; m.solver="MANIFOLD"; m.object=B
        a=_ev(A); bpy.data.objects.remove(A); bpy.data.objects.remove(B)
    bm=bmesh.new(); bm.from_mesh(a); return _me(tidy(bm,None,False)) # a hollow shell keeps its inner faces turned inwards
def cut(a,*b): return boo(a,list(b),"DIFFERENCE")
def both(a,*b): return boo(a,list(b),"INTERSECT")
def join(a,*b): return boo(a,list(b),"UNION")
def grow(poly,d):
    """offset a 2D polygon outward by d"""
    n=len(poly); A=sum(poly[i][0]*poly[(i+1)%n][1]-poly[(i+1)%n][0]*poly[i][1] for i in range(n)); s=1 if A>0 else -1; out=[]
    for i in range(n):
        p,q,r=V(poly[i-1]),V(poly[i]),V(poly[(i+1)%n]); a=(q-p).normalized(); b=(r-q).normalized()
        na,nb=V((a.y,-a.x))*s,V((b.y,-b.x))*s; k=(na+nb); out.append(tuple(q+k*(d/max(.2,k.dot(na)))))
    return out
def prism(poly,axis,a,b):
    """2D polygon swept along an axis. side: (z,y) along x; top: (x,z) along y; front: (x,y) along z"""
    f={"side":lambda p,t:(t,p[1],p[0]),"top":lambda p,t:(p[0],t,p[1]),"front":lambda p,t:(p[0],p[1],t)}[axis]
    bm=bmesh.new(); A=[bm.verts.new(f(p,a)) for p in poly]; B=[bm.verts.new(f(p,b)) for p in poly]; n=len(poly)
    bm.faces.new(A); bm.faces.new(B[::-1])
    for i in range(n): bm.faces.new((A[i],B[i],B[(i+1)%n],A[(i+1)%n]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return _me(bm)
def box(c,s,rot=None):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); m=M.Translation(V(c))@(rot.to_4x4() if rot else M())@M.Diagonal((*s,1)); bm.transform(m); return _me(bm)
def R(ax,deg): return M.Rotation(math.radians(deg),3,ax)
def move(me,m): me=me.copy(); me.transform(m); return me
def lathe(prof,c,axis="X",seg=48,closed=True,frm=None):
    """prof: (along axis, radius) loop, turned about an axis through c"""
    bm=bmesh.new(); R3={"X":M.Identity(3),"Y":M.Rotation(math.pi/2,3,"Z"),"Z":M.Rotation(-math.pi/2,3,"Y")}[axis] if frm is None else frm
    rings=[]
    for i in range(seg):
        t=2*math.pi*i/seg; rings.append([bm.verts.new(V(c)+R3@V((a,r*math.cos(t),r*math.sin(t)))) for a,r in prof])
    n=len(prof)
    for i in range(seg):
        p,q=rings[i],rings[(i+1)%seg]
        for j in range(n if closed else n-1):
            k=(j+1)%n
            if prof[j][1]<1e-6 and prof[k][1]<1e-6: continue
            bm.faces.new((p[j],p[k],q[k],q[j]))
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-5); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); me=_me(bm); me["round"]=1; return me
def rod(a,b,r,seg=12,r2=None):
    a,b=V(a),V(b); d=b-a; q=V((1,0,0)).rotation_difference(d.normalized()).to_matrix(); L=d.length; r2=r if r2 is None else r2
    return lathe([(0,0),(0,r),(L,r2),(L,0)],a,seg=seg,closed=False,frm=q)
def tube(pts,r,seg=10):
    """bent round bar with mitred corners"""
    pts=[V(p) for p in pts]; bm=bmesh.new(); rings=[]; n=len(pts); up=None
    for i,p in enumerate(pts):
        d0=(p-pts[i-1]).normalized() if i else (pts[1]-p).normalized(); d1=(pts[i+1]-p).normalized() if i<n-1 else d0
        t=(d0+d1).normalized(); c=max(.35,t.dot(d1))
        if up is None: up=V((0,1,0)) if abs(t.y)<.9 else V((1,0,0))
        s=t.cross(up).normalized(); u=s.cross(t).normalized(); up=u; bend=(d1-d0)
        ring=[]
        for k in range(seg):
            a=2*math.pi*k/seg; w=s*math.cos(a)*r+u*math.sin(a)*r
            if bend.length>1e-4: b=bend.normalized(); w+=b*(w.dot(b))*(1/c-1)
            ring.append(bm.verts.new(p+w))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for k in range(seg): bm.faces.new((a[k],a[(k+1)%seg],b[(k+1)%seg],b[k]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); me=_me(bm); me["round"]=1; return me
def bev(me,w=.03,ang=22,seg=1):
    if not w: return me
    o=_ob(me); m=o.modifiers.new("b","BEVEL"); m.width=w; m.segments=seg; m.limit_method="ANGLE"; m.angle_limit=math.radians(ang); m.use_clamp_overlap=True; m.miter_outer="MITER_SHARP"
    r=_ev(o); bpy.data.objects.remove(o); return r
def mirror(me):
    bm=bmesh.new(); bm.from_mesh(me)
    for v in bm.verts: v.co.x=-v.co.x
    bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); return _me(bm)
def sharp(me,deg):
    bm=bmesh.new(); bm.from_mesh(me)
    for e in bm.edges: e.smooth= len(e.link_faces)==2 and e.calc_face_angle(4)<math.radians(deg)
    bm.to_mesh(me); bm.free()
def add(part,me,w=.03,sym=False,ang=22,seg=1):
    """sym: also the mirrored copy. '%' in the part name becomes R (x>0) / L"""
    assert len(me.polygons),part
    rd=me.get("round"); b=bmesh.new(); b.from_mesh(me); tidy(b,.6,False)
    if any(not e.is_manifold for e in b.edges): print("WARN open edges",part,sum(not e.is_manifold for e in b.edges))
    me=bev(_me(b),w,ang,seg); sharp(me,38 if rd else 11); PARTS.setdefault(part.replace("%","R"),[]).append(me)
    if sym or "%" in part: PARTS.setdefault(part.replace("%","L"),[]).append(mirror(me))
def finish(smooth=34):
    out={}
    for n,ms in PARTS.items():
        bm=bmesh.new()
        for m in ms: bm.from_mesh(m)
        bad=[f for f in bm.faces if f.calc_area()<1e-7]; bmesh.ops.delete(bm,geom=bad,context="FACES_ONLY")
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3],ngon_method="EAR_CLIP")
        for v in bm.verts: v.co=V((v.co.x,-v.co.z,v.co.y))
        for f in bm.faces: f.smooth=True
        me=_me(bm); me.name=n; o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); out[n]=o
    return out
