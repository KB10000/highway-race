# nancheck.py : every point, corner normal, uv and face of each mesh must be a finite number. ./bl.sh nancheck.py file.blend|file.fbx
import bpy,sys,math
p=[a for a in sys.argv if a.endswith((".blend",".fbx"))][-1]
if p.endswith(".fbx"): bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=p)
else: bpy.ops.wm.open_mainfile(filepath=p)
bad=0
for o in bpy.data.objects:
    if o.type!="MESH": continue
    m=o.data; v=[i for i,x in enumerate(m.vertices) if not all(map(math.isfinite,x.co))]
    n=[i for i,c in enumerate(m.corner_normals) if not all(map(math.isfinite,c.vector)) or abs(c.vector.length-1)>.05]
    u=sum(1 for l in m.uv_layers for d in l.data if not all(map(math.isfinite,d.uv))); z=sum(1 for f in m.polygons if f.area<1e-12)
    big=max((abs(k) for x in m.vertices for k in x.co if math.isfinite(k)),default=0); mt=all(math.isfinite(k) for r in o.matrix_world for k in r)
    if v or n or u or z or big>1000 or not mt: bad+=1; print("NAN",o.name,"pts",len(v),"normals",len(n),"uv",u,"zero faces",z,"max",round(big,2),"eg",[tuple(round(k,3) for k in m.vertices[m.loops[i].vertex_index].co) for i in n[:3]])
print("NAN bad meshes",bad)
