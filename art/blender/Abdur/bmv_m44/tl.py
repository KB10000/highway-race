import bpy,sys
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/m44_rig.blend"); print("TAGS",list(bpy.context.scene["tags"]))
