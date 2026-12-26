# dark strip on the door's front edge, so nobody looks through the shut line. Moves with the door. args: work blend out depth
import bpy,sys,bmesh,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1]); dep=float(a[3])
for s,sg in(("L",1),("R",-1)):
    D=bpy.data.objects["Door_"+s]; M=D.matrix_world; me=D.data; vs=[M@v.co for v in me.vertices]; t=BVHTree.FromPolygons(vs,[tuple(p.vertices) for p in me.polygons])
    P=[]; c0=Vector((0,.05,.66))
    seg=[(vs[e.vertices[0]],vs[e.vertices[1]]) for e in me.edges]
    seg=[q for q in seg if min(q[0].y,q[1].y)<-.3 and max(q[0].z,q[1].z)<1.06]
    for k in range(64):
        th=math.radians(150+(206-150)*0); 
        ang=math.radians(164.5+k*(204.3-164.5)/63); d=(math.cos(ang),math.sin(ang)); best=None
        for p,q in seg:      # crossing of the edge with the ray in the y-z plane
            ay,az,by,bz=p.y-c0.y,p.z-c0.z,q.y-c0.y,q.z-c0.z; ca=ay*d[1]-az*d[0]; cb=by*d[1]-bz*d[0]
            if ca*cb>0 or ca==cb: continue
            u=ca/(ca-cb); r=(ay+(by-ay)*u)*d[0]+(az+(bz-az)*u)*d[1]
            if r>0 and (best is None or r>best[0]+1e-6): best=(r,p.lerp(q,u))
        if best: P.append(best[1])
    B=bpy.data.objects["Body"]; tb=BVHTree.FromPolygons([B.matrix_world@v.co for v in B.data.vertices],[tuple(q.vertices) for q in B.data.polygons])
    def OUT(x,p,o):
        w=.024 if o.z<.35 else .017; q=p+o*w; m=abs(x)
        for k in(w,):
            r=p+o*k; h,n,_,_=tb.ray_cast(Vector((sg*1.2,r.y,r.z)),Vector((-sg,0,0)))
            if h and abs(h.x)>abs(x)-.08: m=min(m,abs(h.x))
        return Vector((sg*(m-dep),q.y,q.z))
    # outer skin at the edge: take it just inside the edge from outside
    R=[]
    for i,p in enumerate(P):
        f=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]); f.x=0; f.normalize(); o=Vector((0,f.z,-f.y))
        if o.dot(Vector((0,p.y-c0.y,p.z-c0.z)))<0: o=-o
        q=p-o*.006; h,n,_,_=t.ray_cast(Vector((sg*1.2,q.y,q.z)),Vector((-sg,0,0)))
        x=h.x if h else p.x; R.append((Vector((x-sg*dep,p.y,p.z))-o*.010,OUT(x,p,o)))
    K=bpy.data.objects["DoorDark_"+s]; W=K.matrix_world.inverted(); bm=bmesh.new(); bm.from_mesh(K.data); g=[[bm.verts.new(W@v) for v in r] for r in R]; nf=[]
    for i in range(len(g)-1): nf.append(bm.faces.new((g[i][0],g[i][1],g[i+1][1],g[i+1][0])))
    for f in nf:
        f.normal_update(); f.smooth=False
        if (K.matrix_world.to_3x3()@f.normal).x*sg<0: f.normal_flip()
    if bm.faces.layers.int.get("tag"): pass
    bm.to_mesh(K.data); bm.free(); print("GP",s,len(P),"strip",[tuple(round(c,3) for c in q) for q in R[30]],"n",len(nf),"from",[round(v,3) for v in P[0]],"to",[round(v,3) for v in P[-1]])
bpy.ops.wm.save_as_mainfile(filepath=a[0]+"/"+a[2])
