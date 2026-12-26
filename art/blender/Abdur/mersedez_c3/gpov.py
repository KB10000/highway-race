import bpy,sys
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1]); tr=lambda o:BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]); K=bpy.data.objects["DoorDark_L"]; k=tr(K); n=len(K.data.polygons)-63
for o in bpy.data.objects:
    if o.type=="MESH" and o is not K:
        ov=[j for i,j in k.overlap(tr(o)) if i>=n]
        if ov: c=[o.data.polygons[j].center for j in ov]; print("OV",o.name,len(ov),"z %.2f..%.2f"%(min(q.z for q in c),max(q.z for q in c)))
