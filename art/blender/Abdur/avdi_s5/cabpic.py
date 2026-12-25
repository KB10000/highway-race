# cabpic.py D blend out w view.. : cabin pictures (Eevee). hides roof/glass/doors for the open views
import sys
A_=sys.argv[sys.argv.index("--")+1:]; D=A_[0]; src=open(D+"/pair.py").read(); src=src.split("\nVW=")[0]
sys.argv=sys.argv[:sys.argv.index("--")+1]+[A_[0],A_[1],A_[2],A_[3]]+A_[4:]; exec(compile(src,"p","exec"))
CB=dict(Interior=(.085,.085,.09),InteriorDetail=(.085,.085,.09),Seats=(.13,.13,.14),DoorCards=(.10,.10,.105),InteriorTrim=(.42,.43,.45),Trim=(.035,.035,.038),Screens=(.012,.014,.018),Accents=(.75,.03,.03),Ambient=(.95,.25,.12),Chrome=(.62,.63,.65),Lining=(.3,.3,.31))
for o in O:
    n=o.name.split(".")[0].split("_")[0]
    if n in CB: m=o.data.materials[0].node_tree.nodes["Principled BSDF"]; m.inputs["Base Color"].default_value=(*CB[n],1); m.inputs["Roughness"].default_value=.55 if n not in("Screens","Chrome","InteriorTrim") else .3
    if n=="Glass": o.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value=.12; o.data.materials[0].surface_render_method="BLENDED"
    if n=="Ambient": m.inputs["Emission Color"].default_value=(*CB[n],1); m.inputs["Emission Strength"].default_value=1.5
VW=dict(drv=((.364,.22,1.14),(.25,-.80,.84),19),mid=((0,.62,1.16),(0,-.80,.74),19),pas=((-.364,.20,1.13),(.12,-.75,.78),20),bck=((.0,-.30,1.13),(0,1.0,.80),18),roof=((0,.30,.80),(0,.95,1.30),15),cpl=((-.30,.75,1.08),(.70,1.35,1.02),18),dt=((.20,.25,1.12),(.75,-.25,.92),30),dt2=((.20,.55,1.12),(.75,.65,.92),30),ft=((.10,-.25,.62),(.70,-.85,.42),18),stt=((.75,.75,1.35),(.36,.40,1.05),45),dash=((.02,.10,1.10),(.02,-.60,.84),26),clu=((.364,.10,1.10),(.364,-.60,.90),34),con=((.02,.30,1.15),(.02,-.30,.58),26),dr=((-.10,.02,1.02),(.80,-.15,.74),20),drr=((-.10,.62,1.02),(.80,.62,.74),20),seat=((-.05,-.72,1.05),(-.40,.20,.72),24),up=((0,.95,.95),(0,-.10,1.32),16),lid=((0,.98,1.15),(0,.25,.52),24),opn=((2.2,-1.9,2.6),(0,-.05,.65),40))
light((0,-.1,1.25),(0,-.2,.5),4,.5); light((0,.75,1.25),(0,.8,.5),3,.5)
OPN=("Roof",)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; W=int(W); s.render.resolution_x=W; s.render.resolution_y=int(W*.60); s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=90
for v in VS: p,t,f=VW[v]; c.location=p; c.rotation_euler=(Vector(t)-Vector(p)).to_track_quat("-Z","Y").to_euler(); c.data.lens=f; s.render.filepath=f"{D}/{OUT}_{v}.jpg"; bpy.ops.render.render(write_still=True)
