import bpy,sys
D=sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=D+"/../highway-race/art/export/Abdur/V5/Porshe992/Porshe992_LOD0_split.fbx"); bpy.context.view_layer.update()
for o in bpy.data.objects:
    if o.type=="MESH":
        w=[o.matrix_world@v.co for v in o.data.vertices]; print("OLD",o.name,len(o.data.polygons),[tuple(round(f(p[k] for p in w),3) for k in range(3)) for f in (min,max)])
for o in bpy.data.objects:
    if o.type=="MESH":
        M=o.matrix_world.copy(); o.parent=None; o.data.transform(__import__("mathutils").Matrix.Scale(.25,4)@M); o.matrix_world.identity()
bpy.ops.wm.save_as_mainfile(filepath=D+"/old/old_992.blend")
