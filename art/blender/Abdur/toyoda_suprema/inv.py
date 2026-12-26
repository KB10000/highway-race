import bpy,sys,collections
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/suprema_test.blend"); T=list(bpy.context.scene["tags"]); d=collections.defaultdict(list)
for o in bpy.data.objects:
    if o.type!="MESH": continue
    a=o.data.attributes["tag"].data
    for p in o.data.polygons: d[T[a[p.index].value]].append((o.name,p.center,len(p.vertices)-2))
for t,L in sorted(d.items()):
    n=collections.Counter()
    for a,c,k in L: n[a]+=k
    print("TAG",t,dict(n),[(round(min(c[i] for _,c,_ in L),2),round(max(c[i] for _,c,_ in L),2)) for i in range(3)])
