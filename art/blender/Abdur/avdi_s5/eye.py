# eye.py D blend out names w=.. hide=.. : perspective cameras inside the cabin (views.py look, real lens)
import sys
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; src=open(D+"/views.py").read()
EY=dict(drv=((.36,.13,1.13),(.27,-.80,.88),20),mid=((0,.42,1.16),(0,-.80,.78),19),pas=((-.36,.12,1.13),(.10,-.75,.80),20),bck=((.0,-.55,1.20),(0,1.0,.80),18),mir=((1.75,-1.35,1.25),(.92,-.62,.99),62),mib=((1.35,.35,1.12),(.92,-.62,.99),62),mii=((.36,.13,1.13),(.86,-.62,1.0),60),win=((1.6,-.75,1.45),(.25,.05,.72),32))
exec(compile(src.split("\nfor n in V")[0],"v","exec")); 
import mathutils
for n in A[3].split(","):
    p,t,l=EY[n]; cam.data.type="PERSP"; cam.data.lens=l; cam.data.clip_start=.02; cam.location=p; cam.rotation_euler=(mathutils.Vector(t)-mathutils.Vector(p)).to_track_quat("-Z","Y").to_euler(); sc_=bpy.context.scene; sc_.render.resolution_x=W; sc_.render.resolution_y=int(W*.62); sc_.render.image_settings.file_format="JPEG"; sc_.render.filepath=f"{D}/{A[2]}_{n}.jpg"; bpy.ops.render.render(write_still=True)
