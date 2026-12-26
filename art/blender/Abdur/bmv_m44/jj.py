import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.open_mainfile(filepath=W+"/reference/ref_n.blend"); V=[];F=[]
for o in bpy.data.objects:
    if o.type=="MESH":
        b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F); C=Vector((-1.2,3.0,1.25)); R=(Vector((-.62,2.23,.93))-C).to_track_quat("-Z","Y"); f=130/36*900
for px,py in ((265,340),(255,328),(292,324),(250,348),(275,346),(300,230),(285,230),(320,110),(340,100),(500,320),(700,298),(120,331)):
    d=(R@Vector((px-450,280-py,-f))).normalized(); h=T.ray_cast(C,d); print("JJ",px,py,tuple(round(v,4) for v in h[0]))
