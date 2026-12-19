# zebra.py W view,view tag : reflection stripes on the paint show any waviness
import bpy,sys,math,traceback
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]; W,V,TAG=a[0],a[1].split(","),a[2]; log=open(f"{W}/zeb.log","w")
try:
    bpy.ops.wm.open_mainfile(filepath=W+"/c3.blend"); s=bpy.context.scene; s.render.engine="BLENDER_EEVEE"; s.eevee.taa_render_samples=16; s.view_settings.view_transform="Standard"; s.world=bpy.data.worlds.new("w")
    for n in("Paint","Paint2"):
        m=bpy.data.materials[n]; nt=m.node_tree; nt.nodes.clear(); N=nt.nodes.new; L=nt.links.new
        tc=N("ShaderNodeTexCoord"); sp=N("ShaderNodeSeparateXYZ"); L(tc.outputs["Reflection"],sp.inputs[0]); mu=N("ShaderNodeMath"); mu.operation="MULTIPLY"; mu.inputs[1].default_value=34; L(sp.outputs[2],mu.inputs[0])
        si=N("ShaderNodeMath"); si.operation="SINE"; L(mu.outputs[0],si.inputs[0]); mr=N("ShaderNodeMapRange"); mr.inputs[1].default_value=-.25; mr.inputs[2].default_value=.25; mr.inputs[3].default_value=.05; mr.inputs[4].default_value=.85; L(si.outputs[0],mr.inputs[0])
        e=N("ShaderNodeEmission"); L(mr.outputs[0],e.inputs[0]); o=N("ShaderNodeOutputMaterial"); L(e.outputs[0],o.inputs[0])
    VW=dict(tr=((0,1,.12),(0,2.2,.82),1.7,.5),tq=((.45,1,.25),(.2,2.2,.85),1.7,.55),cowl=((.7,-.8,.7),(.55,-.75,.95),.9,.6),arch=((.6,-1,.2),(.75,-1.5,.35),1.2,.6),top=((.15,-.3,1),(0,-.2,1.2),4.4,.5),side=((1,0,.06),(0,.12,.68),4.8,.34),q=((.8,1,.3),(.4,1.3,.75),2.6,.55),n=((.55,-1,.4),(.3,-1.7,.65),2.2,.6),lip=((.45,-1,.12),(.45,-2.0,.28),.9,.5),join=((.3,-1,.3),(.48,-1.95,.74),.45,.6))
    cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera=cam; cam.data.type="ORTHO"
    for n in V:
        d,c,sc,asp=VW[n]; d=Vector(d).normalized(); s.render.resolution_x=1500; s.render.resolution_y=int(1500*asp); cam.location=Vector(c)+d*12; cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.data.ortho_scale=sc; s.render.filepath=f"{W}/z_{TAG}_{n}.png"; bpy.ops.render.render(write_still=True)
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
