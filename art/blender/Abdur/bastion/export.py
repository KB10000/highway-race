import bpy,os
bpy.ops.wm.open_mainfile(filepath="truck.blend"); os.makedirs("export",exist_ok=True)
n=0
for o in list(bpy.data.objects):
    if o.type!="MESH": bpy.data.objects.remove(o); continue
    o.data.materials.clear(); v=[(p.co.x,p.co.z,-p.co.y) for p in o.data.vertices]; c=[(min(q[i] for q in v)+max(q[i] for q in v))/2 for i in range(3)]; n+=len(o.data.polygons)
    if o.name in("Body","G_Ring","Glass"): print("BOX",o.name,[round(x,4) for x in c])
print("BOX tris",n,"meshes",len(bpy.data.objects),"max",max((len(o.data.polygons),o.name) for o in bpy.data.objects))
# Studio turns FBX files half round on import, so the nose is exported facing the other way
from mathutils import Matrix
for o in bpy.data.objects: o.data.transform(Matrix.Rotation(3.141592653589793,4,"Z"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=os.path.abspath("export/BASTION_RIG_split.fbx"),object_types={"MESH"},global_scale=1.0,apply_unit_scale=True,apply_scale_options="FBX_SCALE_ALL",axis_forward="-Z",axis_up="Y",bake_space_transform=True,use_mesh_modifiers=True,mesh_smooth_type="FACE",add_leaf_bones=False)
