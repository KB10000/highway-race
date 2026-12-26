import bpy,sys
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=A[1]); B=0
for o in bpy.data.objects:
    if o.type!="MESH": continue
    z=d=e=0
    for c in o.data.corner_normals:
        l=c.vector.length
        if not(.9<l<1.1): z+=1
    o.data.calc_loop_triangles()
    for t in o.data.loop_triangles:
        if t.area<1e-10: d+=1
        n=t.normal
        if t.area>1e-7 and all(o.data.corner_normals[l].vector.dot(n)<-.2 for l in t.loops): e+=1
    if z or d or e: print("ZN",o.name,"bad normals",z,"zero-area",d,"shaded backwards",e,"of",len(o.data.loop_triangles)); B+=1
print("ZN done",B)
