import sys,time,traceback,pickle,glob,os
A=sys.argv[sys.argv.index("--")+1:]; W=A[0]; VIEWS=A[1].split(",") if len(A)>1 else ["side","top","front","rear","f34","r34"]
exec(open(W+"/panelkit.py").read()); exec(open(W+"/panels.py").read())
A_KIT=open(W+"/repo.txt").read().strip()+"/art/blender/Abdur/carkit_abdur.py"; log=open(W+"/asm.log","w"); T0_=time.time()
def say(*a): log.write(" ".join(str(x) for x in a)+"\n"); log.flush()
try:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    def mat(n,c,m=0,r=.4,a=1):
        x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=m; b.inputs["Roughness"].default_value=r; x.diffuse_color=(*c,a); x.metallic=m; x.roughness=r; return x
    MT=dict(Body=mat("Paint",(.60,.62,.65),.2,.3),Mirrors=mat("Paint2",(.60,.62,.65),.2,.3),Glass=mat("Glass",(.05,.07,.09),.1,.05,.45),Trim=mat("Trim",(.025,.025,.03)),Chrome=mat("Chrome",(.75,.76,.78),.6,.2),GrilleMesh=mat("GrilleMesh",(.04,.04,.045)),
        Headlights=mat("Lamp",(.9,.93,.97)),Taillights=mat("Tail",(.55,.02,.03)),Wheels=mat("Tyre",(.03,.03,.034),0,.9),Rims=mat("Rim",(.42,.43,.45),.3,.45),Brakes=mat("Brakes",(.36,.36,.38),.5,.4),Calipers=mat("Cal",(.80,.55,.03),.1,.35),
        Interior=mat("Interior",(.07,.07,.08),0,.8),InteriorTrim=mat("IntTrim",(.42,.43,.46),.5,.35),Screens=mat("Screens",(.01,.012,.016),0,.1))
    MT["LampCover"]=mat("LampCover",(.75,.80,.85),.1,.05,.22); MT["Accent"]=mat("Accent",(.55,.03,.04),0,.6); MT["Amber"]=mat("Amber",(.95,.42,.03),0,.2); MT["Carbon"]=mat("Carbon",(.045,.045,.05),.2,.25); MT["TailLens"]=mat("TailLens",(.16,.008,.014),.1,.08); MT["Lining"]=MT["Interior"]; ms={k:Mesh() for k in MT}; PD={}
    exec(open(W+"/edges.py").read())
    for n in PANELS:
        if n in("lampB","brake3","drl"): PD[n]=pickle.load(open(f"{W}/cache/{n}.pkl","rb")); continue
        d=PD[n]=pickle.load(open(f"{W}/cache/{n}.pkl","rb")); m=ms[d["part"]]; addpanel(n,d,m)
    if os.path.exists(W+"/details.py"): exec(open(W+"/details.py").read())
    tot=0
    for k,m in ms.items():
        if m.f: m.obj(k,MT[k]); tot+=m.ntri(); say(f"{k:12}{m.ntri()}")
    say("TOTAL",tot)
    bpy.ops.wm.save_as_mainfile(filepath=W+"/p992.blend")
    s=bpy.context.scene; s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.color_type="MATERIAL"; sh.light="STUDIO"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_specular_highlight=True
    s.display.render_aa="8"; s.view_settings.view_transform="Standard"; s.world=bpy.data.worlds.new("w"); sh.background_type="VIEWPORT"; sh.background_color=(.30,.33,.37)
    cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera=cam
    VW=dict(l1=((.25,-1,.10),(.3,-2.1,.25),1.5,.4),l2=((0,-1,.05),(0,-2.1,.3),2,.4),l3=((1,-.5,-.35),(.6,-1.3,.3),1.5,.6),p1=((.2,-1,.2),(.75,-1.85,.6),.22,.7),p2=((.5,-1,.3),(.62,-2.0,.50),.5,.5),p3=((.3,1,.7),(.4,2.0,.9),.9,.5),p4=((1,-.6,.5),(.65,-.6,.92),.5,.6),q1=((.3,1,1),(.2,1.85,.95),1.3,.6),q2=((.3,-1,.35),(.69,-1.8,.68),.55,.7),q3=((1,-.25,.08),(.9,-1.225,.35),.85,.9),q4=((.15,1,.12),(.35,2.2,.85),1.1,.6),q5=((.5,-1,.25),(.9,-.35,.9),.6,.6),q6=((.35,-1,.1),(.45,-2.1,.35),1.3,.5),q7=((.3,1,.05),(.4,2.2,.33),1.2,.5),tlc=((.9,1.2,.45),(.75,1.85,.75),.9,.6),tlo=((1.25,1.65,.55),(.75,1.85,.75),.7,.6),nos=((1.2,-4.8,.45),(.05,-1.2,.50),2.4,.6),arc=((1.75,-.865,.24),(.85,-1.2,.62),1.0,.6),wt=((1,.1,.1),(.65,.15,1.13),.45,.5),wq=((1,.2,.2),(.7,.95,1.0),.45,.6),ca=((-.15,1,.55),(0,-.2,.75),1.5,.7),cb=((.15,-1,.6),(0,.4,.75),1.5,.7),cc=((1,.5,.5),(0,.25,.7),1.8,.7),cd=((-1,.35,.25),(.6,.2,.65),1.4,.6),w1=((.75,-.8,.9),(0,.1,.9),2.0,.6),w2=((.2,1,.8),(0,1.1,1.0),1.5,.6),w3=((1,.1,.35),(.6,.2,1.0),1.6,.5),diff=((.25,1,.05),(.1,2.1,.36),1.6,.55),spl=((.5,-1,.25),(.5,-1.95,.2),1.1,.6),k1=((.6,1,.8),(.62,1.75,.95),.7,.7),k2=((1,.3,.5),(.68,1.6,.95),.6,.7),k3=((.2,1,.5),(.3,2.05,.95),.9,.6),k4=((.6,1,.3),(.72,1.85,.76),.5,.7),k5=((1,-.5,.3),(.8,-.25,.92),.55,.7),k6=((.3,-.6,1),(.4,.3,1.2),1.6,.6),k7=((1,0,.1),(.85,.2,.18),2.0,.35),k8=((1,-.9,.1),(.85,-1.65,.3),.8,.7),dr=((1,-.1,.15),(.85,.05,.4),1.5,.5),ds=((1,.2,.3),(.8,.2,.9),1.8,.5),nz=((.5,-1,.2),(.5,-1.9,.45),1.1,.6),rq=((.7,1,.25),(.6,1.9,.6),1.2,.6),side=((1,0,0),(0,0,.62),4.7,.42),top=((0,0,1),(0,0,.62),4.7,.42),front=((0,-1,0),(0,0,.64),2.15,.66),rear=((0,1,0),(0,0,.64),2.15,.66),f34=((.75,-1,.35),(0,0,.6),4.3,.5),r34=((.75,1,.35),(0,0,.6),4.3,.5),
      zq=((1,.25,.1),(.8,1.75,.6),.5,.6),zhc=((.3,-1,.3),(.48,-1.95,.74),.4,.6),
      zbad=((0,-1,.1),(0,-2,.64),.34,.6),ztr=((.25,1,.45),(.35,2.2,.95),1.0,.6),zcr=((.2,-1,.25),(.25,-2.1,.52),.8,.6),zcow=((.15,-1,.6),(.1,-.9,.95),1.6,.5),zst=((0,1,.5),(.36,-.4,.9),.5,.6),
      zmk=((0,1,.15),(0,2.3,.93),.36,.6),zmir=((.5,-1,.2),(.9,-.45,1.0),.6,.6),zmr2=((.4,1,.1),(.9,-.45,1.0),.6,.6),zfw=((1,-.2,.1),(.85,-1.38,.4),1.1,.6),zsill=((1,0,.25),(.85,0,.3),1.9,.35),zroof=((.5,-.6,1),(.3,.2,1.4),2.0,.6),zcor=((1,-.9,.15),(.8,-1.8,.45),1.0,.6),zrc=((1,.9,.15),(.8,1.95,.5),1.1,.6),zex=((.3,1,.05),(.4,2.3,.4),1.2,.5),zbp=((1,-.3,.3),(.75,.25,1.1),1.3,.6),
      cst=((-.9,-1,.6),(-.35,.15,.75),1.2,.8),cft=((-.2,1,.5),(.38,-.65,.6),1.0,.7),cdr=((-1,.1,.25),(.7,.0,.7),1.7,.6),cbk=((0,-1,.8),(0,1.0,.75),1.5,.7),
      zqi=((1,-.35,.25),(.6,1.25,1.15),.9,.6),zqj=((-1,-.5,.15),(.6,1.2,1.1),.9,.6),
      zcw=((.7,-.8,.7),(.55,-.75,.95),.9,.6),zar=((.6,-1,.2),(.72,-1.5,.35),1.2,.6),zqa=((.8,.5,.2),(.8,1.2,.4),1.3,.6),zfl=((-.2,-1,.1),(.55,-1.95,.25),.9,.55),zfo=((.3,-1,.15),(.76,-1.9,.29),.36,.7),zri=((-.1,1,.1),(.50,2.3,.66),.36,.7),zc1=((.5,-1,.35),(.79,-1.70,.80),.22,.7),zc2=((.4,-1,.35),(.47,-1.97,.74),.22,.7),zc3=((.5,-1,-.1),(.50,-2.0,.24),.25,.7),zli=((.5,-1,.1),(.62,-1.85,.71),.40,.6),zle=((.75,-.7,-.12),(.72,-1.85,.18),.6,.6),ztk=((.25,1,.2),(.1,2.2,.85),1.6,.55),zxh=((.35,1,.12),(.45,2.28,.33),.34,.7),zxl=((.25,1,.1),(0,2.3,.45),1.9,.45),ztl=((.55,1,.1),(.66,2.1,.80),.55,.65),zfr=((.3,-1,.06),(0,-2.05,.45),1.9,.5),zfg=((.35,-1,.1),(.66,-1.95,.33),.5,.6),zin=((.2,-1,.05),(.1,-2.1,.3),.7,.5),
      zlip=((.45,-1,.12),(.45,-2.0,.28),.8,.5),cab2=((.75,-.45,.75),(0,.3,.7),2.3,.6),
      zf=((.45,-1,.12),(.35,-1.9,.55),1.7,.62),zr=((.45,1,.2),(.35,2.0,.7),1.7,.62),zs=((1,-.15,.12),(.8,0,.85),2.4,.5),zarch=((1,-.1,.05),(.8,1.3,.5),1.6,.6),zlamp=((.5,-1,.1),(.6,-1.9,.68),.7,.6),ztail=((.8,1,.15),(.65,2.1,.78),.8,.6),zgrille=((0,-1,.1),(0,-2,.62),1.1,.5),cab=((0,1,.42),(0,-.4,.8),1.6,.6),drv=((-.35,1,.35),(.3,-.35,.85),1.2,.6))
    for n in VIEWS:
        d,c,sc,asp=VW[n]; d=Vector(d).normalized(); c=Vector(c); s.render.resolution_x=1400; s.render.resolution_y=int(1400*asp)
        cam.location=c+d*12; cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
        if n=="top": cam.rotation_euler=(0,0,math.pi/2)
        hid=[o for o in bpy.data.objects if n in("ca","cb","cc","cd","cab","drv","cab2","cst","cft","cdr","cbk") and o.name in("Glass","Body","Trim","Lining","Mirrors","Carbon")]
        for o in hid: o.hide_render=True
        cam.data.type="ORTHO"; cam.data.ortho_scale=sc; s.render.filepath=f"{W}/v_{n}.png"; bpy.ops.render.render(write_still=True)
        for o in hid: o.hide_render=False
    say("done",f"{time.time()-T0_:.0f}s")
except Exception: say(traceback.format_exc())
