import bpy,sys
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/p992_rig.blend"); print("TAGS",list(bpy.context.scene["tags"]))
