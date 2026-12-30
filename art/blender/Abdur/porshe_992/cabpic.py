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
VW=dict(drv=((.340,.24,1.02),(.24,-.40,.80),19),mid=((0,.72,1.03),(0,-.40,.72),20),pas=((-.340,.36,1.03),(.10,-.40,.70),20),bck=((0,-.10,1.03),(0,1.0,.72),18),roof=((0,.50,.75),(0,.0,1.22),14),clu=((.340,.12,.98),(.340,-.50,.83),28),con=((.05,.40,1.06),(.0,-.15,.55),24),dr=((-.10,.05,.92),(.70,.0,.68),20),seat=((.05,-.25,1.02),(-.36,.36,.62),22),up=((0,.80,.90),(0,.05,1.20),16),bench=((0,.10,1.10),(0,.90,.60),20),ft=((.10,.10,.60),(.45,-.60,.36),18),dash=((-.05,.25,1.02),(.0,-.40,.76),24),opn=((2.0,-1.3,2.2),(0,.05,.60),40))
light((0,.30,1.14),(0,.1,.5),4,.5); light((0,1.0,1.08),(0,1.3,.5),3,.5)
OPN=("Roof",)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; W=int(W); s.render.resolution_x=W; s.render.resolution_y=int(W*.60); s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=90
for v in VS: p,t,f=VW[v]; c.location=p; c.rotation_euler=(Vector(t)-Vector(p)).to_track_quat("-Z","Y").to_euler(); c.data.lens=f; s.render.filepath=f"{D}/{OUT}_{v}.jpg"; bpy.ops.render.render(write_still=True)
