import bpy,sys,math,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_rig.blend")
for n in ("Brakes","Rims","Wheels"):
    o=bpy.data.objects[n]
    for nm,y0,z0 in(("F",-1.225,.3445),("R",1.225,.363)):
        A=collections.defaultdict(lambda:[9,0])
        for v in o.data.vertices:
            c=v.co
            if c.x<0 or (c.y<0)!=(nm=="F"): continue
            a=int(math.degrees(math.atan2(c.z-z0,c.y-y0))//30)*30; r=math.hypot(c.y-y0,c.z-z0); A[a][1]=max(A[a][1],r); A[a][0]=min(A[a][0],r)
        print("DS",n,nm,{k:(round(v[0],3),round(v[1],3)) for k,v in sorted(A.items())})
