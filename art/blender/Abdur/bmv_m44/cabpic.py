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
VW=dict(drv=((.377,.30,1.10),(.24,-.40,.76),19),mid=((0,.84,1.08),(0,-.40,.68),20),pas=((-.362,.50,1.03),(.12,-.35,.70),20),bck=((0,.0,1.06),(0,1.3,.70),18),roof=((0,.60,.70),(0,.55,1.25),13),clu=((.377,.18,1.00),(.377,-.50,.88),30),con=((.05,.62,1.08),(.0,.0,.55),24),dr=((-.10,.10,.92),(.80,.0,.66),20),drr=((-.10,.85,.92),(.80,.85,.66),18),seat=((-.05,-.12,1.02),(-.40,.58,.62),22),up=((0,1.0,.90),(0,.10,1.22),16),lid=((0,1.05,1.12),(0,1.5,.55),16),ft=((.10,.15,.60),(.60,-.55,.36),18),opn=((2.0,-1.3,2.4),(0,.25,.60),40),gap=((0,.60,1.0),(.8,.36,.75),22),fc=((.2,-.05,.95),(.72,-.68,.75),26),shf=((0,.9,1.2),(.2,1.8,1.0),22),dash=((-.05,.40,1.02),(.0,-.25,.76),24))
light((0,.30,1.14),(0,.1,.5),4,.5); light((0,1.0,1.08),(0,1.3,.5),3,.5)
OPN=("Roof",)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; W=int(W); s.render.resolution_x=W; s.render.resolution_y=int(W*.60); s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=90
for v in VS: p,t,f=VW[v]; c.location=p; c.rotation_euler=(Vector(t)-Vector(p)).to_track_quat("-Z","Y").to_euler(); c.data.lens=f; s.render.filepath=f"{D}/{OUT}_{v}.jpg"; bpy.ops.render.render(write_still=True)
