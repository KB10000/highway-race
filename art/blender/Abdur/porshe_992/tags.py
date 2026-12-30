import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); R=collections.defaultdict(lambda:collections.defaultdict(list))
for o in bpy.data.objects:
    if o.type!="MESH": continue
    tg=o.data.attributes["tag"].data
    for p in o.data.polygons: R[T[tg[p.index].value]][o.name].append(p.center.copy())
for t in R: print("T",t,"; ".join(f"{o} {len(P)} x{min(abs(p.x) for p in P):.2f}/{max(abs(p.x) for p in P):.2f} y{min(p.y for p in P):.2f}/{max(p.y for p in P):.2f} z{min(p.z for p in P):.2f}/{max(p.z for p in P):.2f}" for o,P in R[t].items()))
import pickle
for n in("door","trunk"):
    L=max(pickle.load(open(D+f"/cache/{n}.pkl","rb"))["loops"],key=len); print("LOOP",n,len(L),[tuple(round(float(c),3) for c in p) for p in L])
