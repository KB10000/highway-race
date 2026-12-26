# cockpit view as in the game (back faces hidden): args work blend out
import bpy,sys,math
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1]); s=bpy.context.scene
for o in list(bpy.data.objects):
    if o.type!="MESH": bpy.data.objects.remove(o); continue
    if "Glass" in o.name or o.name=="Lens" or o.name.startswith("SteeringWheel") : o.hide_render=True; continue
    if o.name=="Shadow": o.color=(1,.8,0,1)
    elif "Interior" in o.name: o.color=(.35,.3,.3,1)
    elif o.name in("Trim","TrimFront"): o.color=(.1,.1,.45,1)
    elif "Door" in o.name: o.color=(.5,.1,.1,1)
    else: o.color=(.2,.6,.3,1)
s.render.engine="BLENDER_WORKBENCH"; h=s.display.shading; h.light="STUDIO"; h.color_type="OBJECT"; h.show_backface_culling=True; s.render.resolution_x,s.render.resolution_y=760,560; s.render.image_settings.file_format="JPEG"
w=bpy.data.worlds.new("w"); s.world=w; h.background_type="VIEWPORT"; h.background_color=(.7,.85,1)
for k,(e,t,l) in enumerate((((.345,.265,1.145),(.65,-.32,1.15),20),((.345,.265,1.145),(.3,.9,1.35),16),((.345,.265,1.145),(-.7,.2,1.2),16))):
    c=bpy.data.cameras.new("c"); c.lens=l; c.clip_start=.02; o=bpy.data.objects.new("c",c); s.collection.objects.link(o); o.location=e; o.rotation_euler=(Vector(t)-Vector(e)).to_track_quat("-Z","Y").to_euler(); s.camera=o; s.render.filepath=f"{a[0]}/{a[2]}_{k}.jpg"; bpy.ops.render.render(write_still=True)
