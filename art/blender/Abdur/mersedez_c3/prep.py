# prep.py D : reference/ref.blend (raw) -> reference/ref_n.blend : the chosen version only (AMG bumpers, xenon lamps, sport seats), published size, nose -Y, ground z=0
import bpy,sys,re,numpy as np
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); bpy.context.view_layer.update()
exec(open(D+"/../C3_W204_work/norm.py").read())
KEEP="body_sedan door_FL door_FR door_RL_sedan door_RR_sedan bumper_F_amg headlight_L headlight_R headlightglass_halogen_L headlightglass_halogen_R bumper_RAMG trunk_sedan hood avant hoodbadgee roof_sedan fender_L fender_R taillight_euro_L taillight_euro_R lajsnaFL lajsnaFR lajsnaRL lajsnaRR windshield rearglass_sedan doorglass_FL doorglass_FR doorglass_RL_sedan doorglass_RR_sedan mirror_L mirror_R seat_FL_sport seat_FR_sport seats_R steerAMG dash gaspedal brakepedal radiobasic dash4 exhaust_L exhaust_R".split()
K={"w204_"+k for k in KEEP}|{"w2042_radiobasic","etk800_exhausttip_R_oval","etk800_exhausttip_L_oval","w204_shifter_knob_A","w204_shifter_A"}
C=dict(paint=(.55,.58,.62),chrome=(.7,.71,.73),glass=(.08,.12,.16),black=(.05,.05,.055),leder=(.12,.12,.13),seat=(.14,.14,.15),dash=(.13,.13,.14),signal=(.9,.45,.1),taillight=(.6,.03,.03),mirror=(.4,.45,.5),headlight=(.8,.82,.85),lightst=(.7,.1,.1))
for o in list(bpy.data.objects):
    if o.type!="MESH" or o.name not in K: bpy.data.objects.remove(o,do_unlink=True); continue
    M=o.matrix_world.copy(); me=o.data=o.data.copy(); 
    for v in me.vertices: v.co=NORM(M@v.co)
    if M.determinant()<0: me.flip_normals()
    o.parent=None; o.matrix_world=__import__("mathutils").Matrix(); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons))
    me.update()
    print("PART",o.name,[m.name for m in me.materials])
for m in bpy.data.materials: m.use_nodes=False; m.diffuse_color=(*next((c for k,c in C.items() if k in m.name),(.2,.2,.21)),1)
for m in bpy.data.materials: m.metallic=.3 if "paint" in m.name else 0; m.roughness=.28 if "paint" in m.name else .45
bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref_n.blend",compress=True)
