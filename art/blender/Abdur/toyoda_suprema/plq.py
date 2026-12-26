import bpy,sys
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); dg=bpy.context.evaluated_depsgraph_get()
for z in (.84,.85,.86,.87):
    for x in (.10,.17,.20,.24,.27): h=bpy.context.scene.ray_cast(dg,Vector((x,4,z)),Vector((0,-1,0))); print("PL",x,z,[round(v,4) for v in h[1]],[round(v,3) for v in h[2]],h[4].name)
