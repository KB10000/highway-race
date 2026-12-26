import bpy,sys
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene.get("tags",[]))
for q in A[2:]:
    x,y,z,r=map(float,q.split(","))
    print("AT",q)
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        a=o.data.attributes.get("tag"); 
        for p in o.data.polygons:
            c=p.center
            if (c.x-x)**2+(c.y-y)**2+(c.z-z)**2<r*r: print(" ",o.name,T[a.data[p.index].value] if a else "",[tuple(round(k,3) for k in o.data.vertices[i].co) for i in p.vertices][:4])
