# refcol.py D : one clear colour per part, windows split by material (reference/ref.blend)
import bpy,sys
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend")
import bmesh
w=next(o for o in bpy.data.objects if "Kit0_Window_" in o.name); names=[m.name for m in w.data.materials]
for i,n in enumerate(names):
    o=w.copy(); o.data=w.data.copy(); bpy.context.scene.collection.objects.link(o); o.name="Window_"+(n if "Toyota" not in n else "glass"); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index!=i],context="FACES"); bm.to_mesh(o.data); bm.free()
bpy.data.objects.remove(w,do_unlink=True)
COL=[("Window_Light",(.85,.88,.92)),("Window_glass_surr",(.03,.03,.03)),("Window_Orange",(.95,.42,.03)),("Window_red",(.7,.03,.03)),("Window",(.08,.12,.16)),("Paint",(.60,.62,.65)),("Carbon",(.14,.14,.16)),("Light",(.8,.82,.85)),("Coloured",(.10,.10,.11)),("Interior",(.2,.2,.21)),("Grille",(.05,.05,.06)),("Badge",(.75,.75,.78)),("Plate",(.8,.8,.8)),("Base",(.07,.07,.08)),("Engine",(.3,.3,.32)),("SeatBelt",(.6,.05,.05))]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    c=next((c for k,c in COL if k in o.name),(.25,.25,.27)); t=len(o.data.polygons)
    if t in range(1400,1500) or "polySurface3" in o.name and o.dimensions.z>.6: c=(.04,.04,.045)
    m=bpy.data.materials.new("c"); m.diffuse_color=(*c,1); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(*c,1); o.data.materials.clear(); o.data.materials.append(m); o.color=(*c,1)
bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref.blend")
