# reference sections for console (top heights) and door card (inner surface). measure only
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); V=[];F=[]
for o in bpy.data.objects:
    if o.type!="MESH" or o.name.startswith(("Window","Paint")): continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F); X=[.12,.10,.08,.065,.05,.03,0,-.03,-.05,-.065,-.08,-.10,-.12]
print("SEC console z(mm), x:",X)
for y in np.arange(-.62,.42,.04):
    r=[]
    for x in X: h=T.ray_cast(Vector((x,y,.70 if y<-.42 else .80)),Vector((0,0,-1)),.7)[0]; r.append(f"{h.z*1000:.0f}" if h else "-")
    print(f"SEC C {y:+.2f}"," ".join(r))
Z=[.96,.93,.90,.88,.86,.84,.82,.80,.77,.74,.71,.68,.66,.64,.62,.60,.57,.54,.50,.45,.40,.36]
print("SEC door x(mm), z:",Z)
for y in list(np.arange(-.64,.22,.06))+[.33,.39,.45,.51,.57,.63,.69,.75,.81,.87,.93]:
    r=[]
    for z in Z: h=T.ray_cast(Vector((.625,y,z)),Vector((1,0,0)),.4)[0]; r.append(f"{h.x*1000:.0f}" if h else "-")
    print(f"SEC D {y:+.2f}"," ".join(r))
print("SEC vents y at passenger recess and pods")
for x in (.62,.58,.54,.18,.14,.10,.06,-.24,-.30,-.40,-.50,-.60,-.65):
    r=[]
    for z in (.97,.96,.95,.94,.93,.92,.91,.90,.89,.88,.87,.86,.85,.84,.83,.82,.81,.80,.79,.78): h=T.ray_cast(Vector((x,-.42,z)),Vector((0,-1,0)),.6)[0]; r.append(f"{h.y*1000:.0f}" if h else "-")
    print(f"SEC V {x:+.2f}"," ".join(r))
