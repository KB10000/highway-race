import bpy,sys,math,traceback
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]; W,V=a[0],a[1]; log=open(f"{W}/be_{V}.log","w")
try:
    bpy.ops.wm.open_mainfile(filepath=W+"/p992.blend"); s=bpy.context.scene
    s.render.engine="BLENDER_EEVEE"; s.render.resolution_x=1280; s.render.resolution_y=720; s.eevee.taa_render_samples=24
    try: s.eevee.use_raytracing=True
    except Exception: pass
    s.view_settings.view_transform="AgX"; w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes["Background"]
    g=nt.nodes.new("ShaderNodeTexGradient"); tc=nt.nodes.new("ShaderNodeTexCoord"); mp=nt.nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value=(0,math.pi/2,0); mp.inputs["Location"].default_value=(.5,0,0); mp.inputs["Scale"].default_value=(.5,.5,.5); cr=nt.nodes.new("ShaderNodeValToRGB")
    e=cr.color_ramp.elements; e[0].color=(.9,.95,1,1); e[1].color=(.10,.10,.11,1); m=cr.color_ramp.elements.new(.48); m.color=(.55,.62,.70,1); m=cr.color_ramp.elements.new(.52); m.color=(.16,.16,.17,1)
    nt.links.new(tc.outputs["Generated"],mp.inputs[0]); nt.links.new(mp.outputs[0],g.inputs[0]); nt.links.new(g.outputs[0],cr.inputs[0]); nt.links.new(cr.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.55
    COL={"w":(.80,.81,.82,1),"g":(.10,.105,.115,1)}[a[2] if len(a)>2 else "w"]
    P=lambda n:bpy.data.materials[n].node_tree.nodes["Principled BSDF"].inputs
    P("Paint")["Base Color"].default_value=COL; P("Paint")["Metallic"].default_value=.05 if COL[0]>.5 else .6; P("Paint")["Roughness"].default_value=.28; P("Paint")["Coat Weight"].default_value=.8
    for k in("Base Color","Metallic","Roughness","Coat Weight"): P("Paint2")[k].default_value=P("Paint")[k].default_value
    gm=bpy.data.materials["Glass"]; P("Glass")["Alpha"].default_value=.38; gm.surface_render_method="BLENDED"
    P("Lamp")["Emission Color"].default_value=(1,.97,.9,1); P("Lamp")["Emission Strength"].default_value=1.2; P("Tail")["Roughness"].default_value=.12
    P("LampCover")["Alpha"].default_value=.10; P("LampCover")["Roughness"].default_value=.02; bpy.data.materials["LampCover"].surface_render_method="BLENDED"
    P("Interior")["Base Color"].default_value=(.10,.10,.11,1)
    bpy.ops.mesh.primitive_plane_add(size=60); f=bpy.context.object; fm=bpy.data.materials.new("f"); fm.use_nodes=True; i=fm.node_tree.nodes["Principled BSDF"].inputs; i["Base Color"].default_value=(.13,.135,.14,1); i["Roughness"].default_value=.55; f.data.materials.append(fm)
    for loc,sz,en in (((0,0,5),(3,6),420),((6,-4,3),(2,5),300),((-6,-3,3),(2,5),160),((4,6,3),(3,4),260)):
        l=bpy.data.lights.new("a","AREA"); l.shape="RECTANGLE"; l.size,l.size_y=sz; l.energy=en; o=bpy.data.objects.new("a",l); o.location=loc; o.rotation_euler=(Vector((0,0,.6))-Vector(loc)).to_track_quat("-Z","Y").to_euler(); s.collection.objects.link(o)
    VW=dict(front=((4.3,-5.6,1.45),(0.05,-.15,.55),50),rear=((4.4,5.8,1.75),(0,.15,.56),50),side=((9.2,.02,1.0),(0,.02,.60),58),nose=((1.2,-6.0,.95),(.05,-1.2,.50),62),cabin=((.04,.98,1.16),(.16,-.6,.72),17),exh=((1.15,3.0,.60),(.35,2.05,.40),40),lowf=((1.15,-3.35,.62),(.40,-1.9,.45),38),seats=((.02,-.16,1.14),(.10,1.0,.55),15),tail=((1.5,3.6,1.35),(.25,1.95,.80),45),wheel=((2.6,-2.1,.60),(.85,-1.2,.36),50),top=((2.6,-3.4,4.2),(0,0,.6),45))
    cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera=cam; l,t,fl=VW[V]; cam.location=l; cam.rotation_euler=(Vector(t)-Vector(l)).to_track_quat("-Z","Y").to_euler(); cam.data.lens=fl; cam.data.clip_start=.02
    if V in("cabin","seats"):
        l=bpy.data.lights.new("p","POINT"); l.energy=14; l.shadow_soft_size=.3; o=bpy.data.objects.new("p",l); o.location=(0,.25,1.12); s.collection.objects.link(o)
    s.render.filepath=f"{W}/be_{V}{a[2] if len(a)>2 else ""}.png"; bpy.ops.render.render(write_still=True)
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
