# spot.py D blend out w name:px,py,pz:tx,ty,tz:lens ... : free cameras, matcap-free studio look with material colours
import sys,bpy,mathutils
A=sys.argv[sys.argv.index("--")+1:]; D,B,OUT,W=A[:4]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); s=bpy.context.scene; s.render.engine="BLENDER_WORKBENCH"; h=s.display.shading; h.light="STUDIO"; h.color_type="MATERIAL"; h.show_cavity=True; h.show_shadows=False; h.show_backface_culling="cull" in OUT; s.view_settings.view_transform="Standard"; s.display.render_aa="8"
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; s.render.resolution_x=int(W); s.render.resolution_y=int(int(W)*.6); s.render.image_settings.file_format="JPEG"
for a in A[4:]:
    n,p,t,l=a.split(":"); p=mathutils.Vector([float(x) for x in p.split(",")]); t=mathutils.Vector([float(x) for x in t.split(",")]); c.location=p; c.rotation_euler=(t-p).to_track_quat("-Z","Y").to_euler(); c.data.lens=float(l); s.render.filepath=f"{D}/{OUT}_{n}.jpg"; bpy.ops.render.render(write_still=True)
