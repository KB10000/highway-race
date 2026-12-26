# prep.py D : reference/raw.blend -> reference/ref.blend in metres, nose -Y, ground z=0, axles at y = -+wheelbase/2, x centred
import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/raw.blend"); P={}
for o in list(bpy.data.objects):
    if o.type!="MESH" or not len(o.data.vertices): continue
    M=np.array(o.matrix_world); v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get("co",v); P[o.name]=(o,v.reshape(-1,3)@M[:3,:3].T+M[:3,3])
wh={n:P[n][1] for n in("polySurface541","polySurface407","polySurface204","polySurface1")}
c={n:(v.min(0)+v.max(0))/2 for n,v in wh.items()}; f=(c["polySurface204"]+c["polySurface1"])/2; r=(c["polySurface541"]+c["polySurface407"])/2
s=2.631/abs(r[1]-f[1]); z0=min(v[:,2].min() for v in wh.values()); O=np.array([(f[0]+r[0])/2,(f[1]+r[1])/2,z0]); A=np.concatenate([v for _,v in P.values()]); print("SCALE",s)
sg=1 if f[1]<r[1] else -1; print("front at -Y",sg)
for n,(o,v) in P.items():
    w=(v-O)*s*[sg,sg,1]; m=o.data.copy() if o.data.users>1 else o.data; o.data=m; o.parent=None
    for md in list(o.modifiers): o.modifiers.remove(md)
    o.matrix_world=np.eye(4).tolist(); m.vertices.foreach_set("co",w.ravel()); m.update()
    print("PART",n[:34],o.data and len(m.polygons),w.min(0).round(3).tolist(),w.max(0).round(3).tolist())
A=(A-O)*s*[sg,sg,1]; print("SIZE",(A.max(0)-A.min(0)).round(3).tolist(),A.min(0).round(3).tolist(),A.max(0).round(3).tolist())
COL={"Paint":(.55,.58,.62),"Window_":(.08,.12,.16),"WindowInside":(.06,.08,.1),"Light":(.8,.82,.85),"Coloured":(.12,.12,.13),"Interior":(.2,.2,.21),"Grille":(.05,.05,.06),"Badge":(.7,.7,.72),"Carbon":(.1,.1,.11),"Base":(.09,.09,.1),"poly":(.3,.3,.32)}
for n,(o,_) in P.items():
    o["mat"]=n; k=next((v for q,v in COL.items() if q in n),(.25,.25,.26)); mt=bpy.data.materials.new("c"); mt.diffuse_color=(*k,1); o.data.materials.clear(); o.data.materials.append(mt)
for o in list(bpy.data.objects):
    if o.type!="MESH" or o.name not in P: bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref.blend")
