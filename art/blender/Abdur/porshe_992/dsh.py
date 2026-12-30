import bpy,sys
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); me=bpy.data.objects["Interior"].data; t=me.attributes["tag"].data
P=[me.vertices[i].co for p in me.polygons if T[t[p.index].value]=="cardF" for i in p.vertices if me.vertices[i].co.x>.79 or me.vertices[i].co.z<.40]
for z0 in (.33,.36,.4,.45,.5,.6,.7,.8,.9):
    q=[v for v in P if v.x>0 and abs(v.z-z0)<.04]
    if q: print(z0,"y",round(min(v.y for v in q),3),round(max(v.y for v in q),3),"x",round(min(v.x for v in q),3),round(max(v.x for v in q),3),"z",round(min(v.z for v in q),3))
