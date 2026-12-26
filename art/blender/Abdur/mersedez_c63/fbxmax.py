import bpy,sys
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=D+"/export/MercK63Coupe_RIG_split.fbx"); L=sorted(((sum(len(p.vertices)-2 for p in o.data.polygons),o.name) for o in bpy.data.objects if o.type=="MESH"),reverse=True); print("FBX",len(L),"total",sum(a for a,_ in L),L[:12])
