import bpy,sys
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1])
for o in sorted((o for o in bpy.data.objects if o.type=="MESH"),key=lambda o:o.name): o.data.calc_loop_triangles(); print("OBJ",o.name,len(o.data.loop_triangles),[m.name for m in o.data.materials])
