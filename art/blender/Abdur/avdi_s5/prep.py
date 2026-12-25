# reference -> metres, nose -Y, ground 0, origin between the axles; split into loose pieces; piece list; grey + id renders
import bpy,sys,math,colorsys,collections
import numpy as np
from mathutils import Vector,Matrix
D=sys.argv[sys.argv.index("--")+1]; W=D+"/reference"
bpy.ops.wm.open_mainfile(filepath=W+"/raw.blend"); bpy.context.view_layer.update()
P=[]; mc=collections.Counter()
for o in bpy.data.objects:
    if o.type!="MESH" or not len(o.data.polygons): continue
    M=np.array(o.matrix_world); n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)@M[:3,:3].T+M[:3,3]
    me=o.data; cn=np.empty(len(me.loops)*3); me.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3)@np.linalg.inv(M[:3,:3]); cn/=np.linalg.norm(cn,axis=1)[:,None]+1e-20
    by={}
    for p in me.polygons: by.setdefault(p.material_index,[]).append((tuple(p.vertices),p.loop_start))
    for mi,f in by.items():
        m=me.materials[mi].name if mi<len(me.materials) and me.materials[mi] else "-"; P.append((o.name,m,v,f,cn)); mc[("H" if o.name[:2]=="h:" else o.name[:12] if "poly" not in o.name else "poly",m)]+=sum(len(t)-2 for t,_ in f)

A=np.vstack([p[2] for p in P]); print("raw ext",A.min(0),A.max(0))
np.save(W+"/ext.npy",A[::50])
import pickle; pickle.dump(P,open(W+"/pieces_raw.pkl","wb"))
