import bpy,sys,glob
D=sys.argv[sys.argv.index("--")+1]
for f in ("Live",):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=D+f"/../highway-race/art/export/Abdur/V5/AvdiS5/AvdiS5_LOD0.fbx"); bpy.context.view_layer.update()
    P=[o.matrix_world@v.co for o in bpy.data.objects if o.type=="MESH" for v in o.data.vertices]; t=sum(len(p.vertices)-2 for o in bpy.data.objects if o.type=="MESH" for p in o.data.polygons)
    print(f,"tris",t,[round(max(p[k] for p in P)-min(p[k] for p in P),2) for k in range(3)],[round(min(p[k] for p in P),2) for k in range(3)],sorted(o.name for o in bpy.data.objects)[:50]); bpy.ops.wm.save_as_mainfile(filepath=D+f"/cache/old_{f}.blend",compress=True)
