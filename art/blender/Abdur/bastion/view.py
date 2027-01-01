import bpy,math
from mathutils import Vector as V
COL=dict(Ring=(.03,.03,.033),Shield=(.105,.115,.125),Cradle=(.03,.03,.033),Ammo=(.07,.075,.06),Receiver=(.035,.035,.038),Barrels=(.02,.02,.022),Grips=(.015,.015,.015),Sight=(.02,.02,.022),GunAccent=(.75,.17,.02),Body=(.105,.115,.125),Roof=(.105,.115,.125),Door=(.105,.115,.125),Hatch=(.105,.115,.125),Mirror=(.105,.115,.125),Trim=(.018,.018,.02),DoorDark=(.018,.018,.02),HatchDark=(.018,.018,.02),Shadow=(.006,.006,.007),GrilleMesh=(.03,.031,.034),Chrome=(.35,.36,.38),HatchMetal=(.12,.12,.13),
 Glass=(.02,.03,.035),Tyre=(.014,.014,.015),Rim=(.05,.05,.055),Brake=(.2,.2,.21),Caliper=(.6,.12,.02),Accents=(.75,.17,.02),InteriorTrim=(.12,.12,.13),Seats=(.06,.055,.05),Interior=(.035,.035,.038),
 DRL=(1,1,1),LowBeam=(.8,.85,.9),HighBeam=(.8,.85,.9),Headlights=(1,1,1),RunningLights=(1,.02,.01),BrakeLights=(.5,.01,.01),BrakeLight3=(.7,.01,.01),RearSignal=(.8,.25,.02),ReverseLights=(.7,.7,.7),MirrorSignal=(.8,.3,.02),MirrorGlass=(.3,.33,.36),Lens=(.05,.055,.06),Ambient=(1,.35,.05),Screens=(.01,.02,.03))
def look(objs,glass=.35):
    import re
    for n,o in objs.items():
        b=re.sub(r"_[FR]?[LR]$","",n).replace("G_","")
        k=b if b in COL else ("Glass" if "Glass" in b else "Trim" if ("Dark" in b or "Metal" in b) else "Interior")
        m=bpy.data.materials.get(k) or bpy.data.materials.new(k); m.use_nodes=True; p=m.node_tree.nodes["Principled BSDF"]; c=COL[k]; p.inputs["Base Color"].default_value=(*c,1)
        p.inputs["Roughness"].default_value={"Body":.42,"Roof":.42,"Door":.42,"Hatch":.42,"Glass":.08,"Chrome":.25,"Tyre":.85,"MirrorGlass":.05}.get(k,.55); p.inputs["Metallic"].default_value=.9 if k in("Chrome","MirrorGlass","Brake") else 0
        if k in("Glass",): p.inputs["Alpha"].default_value=1-glass
        if k=="Lens": p.inputs["Alpha"].default_value=.12; p.inputs["Roughness"].default_value=.05
        if k in("DRL","Headlights","RunningLights","Ambient"): p.inputs["Emission Color"].default_value=(*c,1); p.inputs["Emission Strength"].default_value=2.2
        o.data.materials.clear(); o.data.materials.append(m)
def studio():
    s=bpy.context.scene; s.render.engine="CYCLES"; s.cycles.samples=40; s.cycles.use_denoising=True; s.view_settings.view_transform="AgX"
    w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.32,.36,.42,1); w.node_tree.nodes["Background"].inputs[1].default_value=.75
    def area(loc,size,e,c=(1,1,1)):
        l=bpy.data.lights.new("a","AREA"); l.energy=e; l.size=size; l.color=c; o=bpy.data.objects.new("a",l); o.location=loc; o.rotation_euler=(V((0,0,3))-V(loc)).to_track_quat("-Z","Y").to_euler(); s.collection.objects.link(o)
    area((14,16,16),9,5200); area((-18,4,14),12,3000,(.9,.95,1)); area((0,-20,14),10,3000)
    me=bpy.data.meshes.new("g"); me.from_pydata([(-200,-200,0),(200,-200,0),(200,200,0),(-200,200,0)],[],[(0,1,2,3)]); g=bpy.data.objects.new("ground",me); s.collection.objects.link(g); m=bpy.data.materials.new("gr"); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.2,.21,.22,1); me.materials.append(m)
def shot(path,eye,at,lens=45,w=900,h=560,lit=False):
    """game coordinates"""
    f=lambda p:V((p[0],-p[2],p[1])); s=bpy.context.scene; c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.lens=lens; c.data.clip_start=.05; c.data.clip_end=500; c.location=f(eye); c.rotation_euler=(f(at)-f(eye)).to_track_quat("-Z","Y").to_euler()
    if lit:
        for p in((0,6.6,-.9),(0,6.5,5.5)):
            l=bpy.data.lights.new("in","POINT"); l.energy=260; l.shadow_soft_size=.5; o=bpy.data.objects.new("in",l); o.location=f(p); s.collection.objects.link(o)
    s.render.resolution_x=w; s.render.resolution_y=h; s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=88; s.render.filepath=path; bpy.ops.render.render(write_still=True)
def sheet(files,out,cols=2):
    import numpy as np
    I=[bpy.data.images.load(f) for f in files]; W,H=I[0].size; rows=-(-len(I)//cols); A=np.zeros((H*rows,W*cols,4),dtype=np.float32); A[...,3]=1
    for i,im in enumerate(I):
        a=np.empty(W*H*4,dtype=np.float32); im.pixels.foreach_get(a); r=rows-1-i//cols; c=i%cols; A[r*H:(r+1)*H,c*W:(c+1)*W]=a.reshape(H,W,4)
    n=bpy.data.images.new("s",W*cols,H*rows); n.pixels.foreach_set(A.ravel()); n.file_format="JPEG"; n.filepath_raw=out; n.save()
VIEWS=dict(f34=((-15,7,-20),(0,3.4,-.6),50),r34=((15,8,20),(0,3.6,.4),50),side=((-36,4,0),(0,3.9,0),62),front=((0,4,-34),(0,4,0),70),rear=((0,4.6,34),(0,4,0),70),top=((-4,30,-6),(0,2,0),48),nose=((-6.5,4.6,-14.5),(-1.2,3.2,-8),48),tail=((6.5,5.2,15),(1,3.8,8),48),door=((-13,5.5,-6),(-3,4,-1.5),45),arch=((-10,2.2,-9),(-3,2.2,-5.6),50))
VIEWS.update(eye=((-1.5,5.62,-.25),(-1.3,4.75,-3.5),20),dash=((1.4,5.7,.9),(-.5,4.0,-2.6),22),back=((0,5.6,-.4),(0,3.6,7),18),cabl=((-7.5,6.2,-3.2),(-1,3.6,-.9),32),nose2=((-7,6.5,-13),(-1,4,-6),42),
 gunner=((0,10.6,6.9),(0,8.6,0),32),gun34=((-7,12.5,-5.5),(0,8.3,1.9),40),gunb=((6.5,11.5,8.5),(0,8.4,2),40))
VIEWS.update(ads=((0,8.87,2.55),(0,8.87,-20),32.5),wall=((.6,5.6,2.4),(-3.4,4.0,3.2),22),under=((-9,-3.5,-13),(0,1.5,-1),40),seats=((.9,6.3,-2.6),(-.3,3.4,2.2),20),low=((-14,1.2,-15),(0,3.4,-2),45),gunin=((1.0,9.9,3.9),(-.1,8.1,0),26))
VIEWS.update(pill=((-6.5,6.4,-7.5),(-3.1,4.75,-3.6),60),pill2=((-7,4.6,-1.6),(-3.3,4.4,-3.4),50),dtail=((-6.5,3.6,14),(-2,3.6,8.6),42))
VIEWS.update(topf=((-9,13,-9),(0,5,-1),42),rtail=((-1.5,10.5,17),(0,6,6),40),hoodc=((-3.4,7.2,-11.2),(0,4.3,-6.4),45),foot=((-5.2,3.4,.4),(-1.5,3.0,-2.0),30))
VIEWS.update(h1=((-19.5,6.6,-24),(-.6,4.2,-1.2),52),h2=((18.5,9,24),(.5,4.2,1.2),52),o1=((-15,6.8,-7),(-1.5,3.8,-.2),46),o2=((-6,7,20),(-.3,3.9,7),42))
