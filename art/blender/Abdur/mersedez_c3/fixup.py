# fixup.py D in.blend out.blend car : last details and light seals on the split car. Everything goes into meshes that already exist.
import bpy,sys,math,bmesh,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,OUT,CAR=sys.argv[sys.argv.index("--")+1:][:4]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); ob=bpy.data.objects
def tree(*N):
    V=[];F=[]
    for n in N:
        o=ob[n]; b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(V,F)
def put(n,Q,out,smooth=False):      # quads (world) into mesh n, facing "out"(centre)
    o=ob[n]; W=o.matrix_world.inverted(); bm=bmesh.new(); me=bpy.data.meshes.new("t")
    for q in Q:
        f=bm.faces.new([bm.verts.new(p) for p in q]); f.normal_update()
        if f.normal.dot(out(f.calc_center_median()))<0: f.normal_flip()
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); [setattr(f,"smooth",smooth) for f in bm.faces]; bm.transform(W); bm.to_mesh(me); bm.free(); me.materials.clear()
    [me.materials.append(m) for m in o.data.materials]; k=bpy.data.objects.new("t",me); k.matrix_world=o.matrix_world; bpy.context.scene.collection.objects.link(k)
    bpy.ops.object.select_all(action="DESELECT"); k.select_set(True); o.select_set(True); o.hide_set(False); bpy.context.view_layer.objects.active=o; bpy.ops.object.join(); print("FX",n,"+",len(Q))
BT=tree(*[n for n in("Body","Door_L","Door_R") if n in ob])
def on(o,d): h=BT.ray_cast(Vector(o),Vector(d)); return h
def ring(n,cy,cz,w,h,e,sg=1,ax="x",lw=.0011,m=48,lift=.0006):      # fine shut line drawn on the paint; e = squareness
    P=[]
    for k in range(m):
        a=2*math.pi*k/m; c,s=math.cos(a),math.sin(a); u,v=math.copysign(abs(c)**e,c),math.copysign(abs(s)**e,s); r=[]
        for g in(-lw,lw):
            y,z=cy+u*(w+g),cz+v*(h+g); hh=on((sg*2,y,z),(-sg,0,0)) if ax=="x" else on((y,sg*4,z),(0,-sg,0)); assert hh[0],(n,cy,cz)
            r.append(hh[0]+(hh[1] if hh[1].dot(Vector((sg,0,0) if ax=="x" else (0,sg,0)))>0 else -hh[1])*lift)
        P.append(r)
    O=Vector((sg,0,0)) if ax=="x" else Vector((0,sg,0)); put(n,[(P[i][0],P[i][1],P[(i+1)%m][1],P[(i+1)%m][0]) for i in range(m)],lambda c:O)
def disc(n,cy,cz,r,sg,ax="x",lift=.0009,m=20,sq=1):
    P=[]
    for k in range(m):
        a=2*math.pi*k/m; y,z=cy+r*math.cos(a)*sq,cz+r*math.sin(a); h=on((sg*2,y,z),(-sg,0,0)) if ax=="x" else on((y,sg*4,z),(0,-sg,0)); P.append(h[0]+(h[1] if h[1].dot(Vector((sg,0,0) if ax=="x" else (0,sg,0)))>0 else -h[1])*lift)
    O=Vector((sg,0,0)) if ax=="x" else Vector((0,sg,0)); c=sum(P,Vector())/m; put(n,[(c,P[i],P[(i+1)%m]) for i in range(m)],lambda q:O)
def seal(path,hw,dep):      # dark strip behind a shut line, both sides
    for sg in(1,-1):
        L=[]
        for i,(y,z) in enumerate(path):
            a=path[max(i-1,0)]; b=path[min(i+1,len(path)-1)]; t=Vector((b[0]-a[0],b[1]-a[1])).normalized(); q=[(y+t.y*g,z-t.x*g) for g in(-hw,hw)]; xs=[]
            for g in(-.020,-.012,.012,.020):
                h=on((sg*2,y+t.y*g,z-t.x*g),(-sg,0,0)); h[0] and abs(h[0].x)>.6 and xs.append(abs(h[0].x))
            x=min(xs)-dep; L.append([Vector((sg*x,*p)) for p in q])
        put("Shadow",[(L[i][0],L[i][1],L[i+1][1],L[i+1][0]) for i in range(len(L)-1)],lambda c:Vector((sg,0,0)))
if CAR=="S":
    # painted chip that crosses the corner slit: goes dark like the rest of the slit
    o=ob["Body"]; bm=bmesh.new(); bm.from_mesh(o.data); M=o.matrix_world; K=[]
    for f in bm.faces:
        c=M@f.calc_center_median()
        if .792<abs(c.x)<.814 and 1.773<c.y<1.793 and .496<c.z<.516: K.append(f)
    Q=[[M@v.co for v in f.verts] for f in K]; print("FX chip",len(K)); put("Shadow",Q,lambda c:Vector((c.x,.3,0)))
    bm.free(); me=o.data; ix=set(); 
    for p in me.polygons:
        c=M@p.center
        if .792<abs(c.x)<.814 and 1.773<c.y<1.793 and .496<c.z<.516: ix.add(p.index)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
    for p in me.polygons: p.select=p.index in ix
    for e in me.edges: e.select=False
    for v in me.vertices: v.select=False
    for p in me.polygons: p.select=p.index in ix
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_mode(type="FACE"); bpy.ops.mesh.delete(type="FACE"); bpy.ops.object.mode_set(mode="OBJECT")
    for sg in(1,-1):      # dark plate well behind the paint where splitter and bumper part
        L=[]
        for y in np.linspace(-1.86,-1.66,7):
            xs=[abs(h[0].x) for h in (on((sg*2,y,z),(-sg,0,0)) for z in np.arange(.24,.40,.01)) if h[0] and abs(h[0].x)>.70]; xs and L.append((min(xs)-.022,y))
        print("FX plate",[tuple(round(float(c),3) for c in q) for q in L]); put("Shadow",[(Vector((sg*p[0],p[1],.200)),Vector((sg*q[0],q[1],.200)),Vector((sg*q[0],q[1],.330)),Vector((sg*p[0],p[1],.330))) for p,q in zip(L,L[1:])],lambda c:Vector((sg,-.4,0)))
    seal([(.855,.572),(.885,.574),(.920,.575)],.014,.030)
    for sg in(1,-1):
        for y,z in((-1.715,.455),(1.815,.508)): ring("Trim",y,z,.0095,.0095,1,sg,lw=.0009,m=24)
    y,z=.694,.7452; ring("DoorDark_L",y,z,.0105,.0075,1,1,lw=.0006,m=24,lift=.0004)
else:
    seal([(.490,.335),(.506,.360),(.522,.386),(.540,.411),(.556,.440),(.568,.472),(.577,.505),(.586,.540),(.592,.570)],.016,.030)
    seal([(.560,.4385),(.580,.4390),(.602,.4400)],.013,.030)
    # dark lining on the inner side of the wing where it shows at the pillar foot
    o=ob["Body"]; M=o.matrix_world; R3=M.to_3x3(); Q=[]
    for p in o.data.polygons:
        c=M@p.center
        if .715<abs(c.x)<.80 and -.86<c.y<-.61 and .895<c.z<1.005: n=(R3@p.normal).normalized(); Q.append((n,[M@o.data.vertices[i].co-n*.0012 for i in p.vertices]))
    put("Trim",[q for _,q in Q],lambda c:Vector((-c.x,.4,.2)))
bpy.ops.wm.save_as_mainfile(filepath=D+"/"+OUT); print("FX saved")
