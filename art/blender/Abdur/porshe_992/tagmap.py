import bpy,sys,json
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); TG=list(bpy.context.scene["tags"]); R={}
for n in("Interior","Trim"):
    m=bpy.data.objects[n].data; R[n]=[[*[round(c,5) for c in p.center],TG[a.value]] for p,a in zip(m.polygons,m.attributes["tag"].data)]
json.dump(R,open(D+"/cache/tagmap.json","w"))
