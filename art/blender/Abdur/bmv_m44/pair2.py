# pair.py D blend out view... : ONE matte material scheme for old and new cars, same cameras (for before/after pictures). BLEND "old" is turned to our axes
import bpy,sys,math,numpy as np
from mathutils import Vector,Matrix
D,B,OUT,W,*VS=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); s=bpy.context.scene; bpy.context.view_layer.update()
O=[o for o in s.objects if o.type=="MESH"]; P=np.array([tuple(o.matrix_world@v.co) for o in O for v in o.data.vertices]); a,b=P.min(0),P.max(0); print("ext",a,b)
if "old_" in B:
    k=.25 if b[1]-a[1]>10 else 1; Y=next(((o.matrix_world@Vector(o.bound_box[0])).y for o in O if o.name.startswith("Headl")),-1); head=np.mean([tuple(o.matrix_world@v.co) for o in O if o.name.startswith("Headl") for v in o.data.vertices],0); f=-1 if head[1]>(a[1]+b[1])/2 else 1
    M=Matrix.Diagonal((f*k,f*k,k,1))@Matrix.Translation((-(a[0]+b[0])/2,-(a[1]+b[1])/2+0,-a[2]))
    for o in O: o.matrix_world=M@o.matrix_world
C=dict(Body=(.16,.30,.52),Roof=(.16,.30,.52),Mirrors=(.16,.30,.52),Spoiler=(.16,.30,.52),Glass=(.03,.045,.06),RearGlass=(.03,.045,.06),Trim=(.03,.03,.033),PanelGaps=(.01,.01,.01),Diffuser=(.03,.03,.033),Shadow=(.008,.008,.01),MirrorGlass=(.5,.56,.62),Amber=(.95,.4,.03),Chrome=(.6,.61,.63),Emblem=(.6,.61,.63),GrilleMesh=(.06,.06,.065),Headlights=(.95,.96,1),Lens=(.10,.12,.15),LampCover=(.18,.21,.25),Taillights=(.9,.04,.03),TailLens=(.45,.01,.015),RearLens=(.45,.01,.015),Wheels=(.02,.02,.022),Rims=(.28,.29,.31),Brakes=(.3,.3,.32),Calipers=(.7,.03,.03),Accents=(.7,.03,.03),Indicators=(.95,.4,.03),Interior=(.05,.05,.055),InteriorTrim=(.3,.3,.32),Seats=(.05,.05,.055),Screens=(.02,.03,.05))
for o in O:
    n=o.name.split(".")[0].split("_")[0]; c=next((v for k_,v in C.items() if n==k_),(.05,.05,.055)); m=bpy.data.materials.new(n); m.use_nodes=True; q=m.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value=(*c,1); g=n in("Glass","RearGlass","LampCover","TailLens","RearLens","Lens"); q.inputs["Roughness"].default_value=.08 if g else .28 if n in("Body","Roof","Mirrors","Spoiler") else .5; q.inputs["Metallic"].default_value=.35 if n in("Body","Roof","Mirrors","Chrome","Rims","Emblem") else 0
    if n in("Headlights","Taillights"): q.inputs["Emission Color"].default_value=(*c,1); q.inputs["Emission Strength"].default_value=.8
    al={"LampCover":.16,"TailLens":.45,"RearLens":.45,"Lens":.2}.get(n)
    if al: q.inputs["Alpha"].default_value=al; m.surface_render_method="BLENDED"
    o.data.materials.clear(); o.data.materials.append(m); o.hide_render=False
s.render.engine="BLENDER_EEVEE"; s.eevee.taa_render_samples=24; s.view_settings.view_transform="Standard"
w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.62,.68,.76,1); w.node_tree.nodes["Background"].inputs[1].default_value=.55
def light(p,t,e,z): l=bpy.data.lights.new("l","AREA"); l.energy=e; l.size=z; o=bpy.data.objects.new("l",l); o.location=p; o.rotation_euler=(Vector(t)-Vector(p)).to_track_quat("-Z","Y").to_euler(); s.collection.objects.link(o)
light((0,0,5.5),(0,0,0),260,5); light((5,-5,3),(0,0,.6),220,3); light((5,5,3),(0,0,.6),220,3); light((-5,-4,3),(0,0,.6),120,3)
bpy.ops.mesh.primitive_plane_add(size=40); g=bpy.context.object; m=bpy.data.materials.new("g"); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.25,.26,.28,1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value=.8; g.data.materials.append(m)
VW=dict(sho=((2.6,-2.0,1.5),(.85,-.35,.85),90),shr=((2.6,2.6,1.5),(.85,.9,.85),80),f34=((3.6,-5.2,1.75),(0,-.1,.62),42),r34=((3.6,5.3,1.75),(0,.15,.66),42),side=((8.5,0,1.1),(0,0,.66),55),front=((0,-7.5,1.0),(0,0,.66),70),rear=((0,7.6,1.2),(0,0,.70),70),nose=((1.9,-4.0,1.0),(.25,-1.9,.55),50),tail=((1.9,4.2,1.3),(.3,2.0,.72),50),lampf=((1.6,-3.5,.95),(.6,-1.95,.60),70),wheel=((3.6,-2.2,.55),(.85,-1.41,.36),70),top=((.01,-3.2,6.5),(0,-.1,.5),45),lampr=((1.9,3.6,1.15),(.55,2.1,.82),70),cab=((.37,.10,1.16),(.1,-.75,.92),20),cabw=((0,.55,1.22),(0,-.5,.85),16))
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; W=int(W); s.render.resolution_x=W; s.render.resolution_y=int(W*.56); s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=90
import os
LB=os.environ.get("LB","")
if LB:
    tc=bpy.data.curves.new("t","FONT"); tc.body=LB; tc.size=.032; to=bpy.data.objects.new("t",tc); s.collection.objects.link(to); to.parent=c; mt=bpy.data.materials.new("t"); mt.use_nodes=True; q=mt.node_tree.nodes["Principled BSDF"]; q.inputs["Emission Color"].default_value=(1,1,1,1); q.inputs["Emission Strength"].default_value=2; tc.materials.append(mt)
for v in VS:
  p,t,f=VW[v]
  if LB: to.location=(-.47*36/f,.235*36/f,-1); to.scale=(36/f,)*3
  c.location=p; c.location=p; c.rotation_euler=(Vector(t)-Vector(p)).to_track_quat("-Z","Y").to_euler(); c.data.lens=f; s.render.filepath=f"{D}/{OUT}_{v}.jpg"; bpy.ops.render.render(write_still=True)
