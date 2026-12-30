import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; R=[]
for f in("p992_no","p992_test"):
    bpy.ops.wm.open_mainfile(filepath=f"{D}/{f}.blend"); T=list(bpy.context.scene["tags"]); d={}
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        t=o.data.attributes["tag"].data
        for p in o.data.polygons: d.setdefault((o.name,T[t[p.index].value],tuple(round(c,4) for c in p.center)),(p.normal.copy(),p.area))
    R.append(d)
C=collections.defaultdict(lambda:[0,0.])
for k,(n,a) in R[0].items():
    m=R[1].get(k)
    if m and m[0].dot(n)<-.5: C[k[:2]][0]+=1; C[k[:2]][1]+=a
for k,v in sorted(C.items(),key=lambda q:-q[1][1]): print("OC",k,v[0],round(v[1]*1e4),"cm2")
