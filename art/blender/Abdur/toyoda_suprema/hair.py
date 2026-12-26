import bpy,sys
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); dg=bpy.context.evaluated_depsgraph_get()
for z in (.95,.955,.96,.965,.97,.975,.98):
    for x in (-.02,-.001,0,.0003,.001,.02):
        h=bpy.context.scene.ray_cast(dg,Vector((x,2.6,z+.05)),Vector((0,-1,-.1)).normalized()); o=h[4]; f=o.data.polygons[h[3]] if h[0] else None
        print("H",z,x,[round(v,4) for v in h[1]],[round(v,3) for v in h[2]],o.name if o else None, [[round(c,2) for c in o.data.corner_normals[l].vector] for l in f.loop_indices][:2] if f else '')
