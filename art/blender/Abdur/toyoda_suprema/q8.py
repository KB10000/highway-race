import bpy,sys
from mathutils import Vector
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/suprema_test.blend"); dg=bpy.context.evaluated_depsgraph_get(); sc=bpy.context.scene; T=list(sc["tags"])
for x in (-.36,-.25):
    for y in (-.4,-.2,0,.05,.1):
        p=Vector((x,y,.50)); o=[]
        for _ in range(3):
            h=sc.ray_cast(dg,p,Vector((0,0,-1)))
            if not h[0]: break
            o.append((h[4].name,T[h[4].data.attributes["tag"].data[h[3]].value],round(h[1].z,3))); p=h[1]-Vector((0,0,.002))
        print("DN",x,y,o)
