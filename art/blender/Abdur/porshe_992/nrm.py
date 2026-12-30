import bpy,sys
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_rig.blend")
for n in ("DoorDark_L","DoorInner_L","Trim"):
    k=0
    for p in bpy.data.objects[n].data.polygons:
        c=p.center
        if c.x>.76 and c.y>.50 and c.y<.60 and .45<c.z<.80 and p.area>2e-3 and abs(p.normal.x)<.3:
            k+=1
            if k<7: print("NR",n,[round(q,3) for q in c],[round(q,2) for q in p.normal],"cn",[round(q,2) for q in bpy.data.objects[n].data.corner_normals[p.loop_start].vector],round(p.area*1e4,1))
