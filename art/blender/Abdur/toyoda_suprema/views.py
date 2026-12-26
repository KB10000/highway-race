# views.py D blend out views [clay|col] [hide=mat,mat] [w=] : identical cameras for both cars
import bpy,sys,math
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,B,OUT,V=A[:4]; opt=A[4:]; clay="clay" in opt; W=next((int(x[2:]) for x in opt if x[:2]=="w="),1100); hide=next((x[5:].split(",") for x in opt if x[:5]=="hide="),[]); only=next((x[5:].split(",") for x in opt if x[:5]=="only="),None); dy=next((float(x[3:]) for x in opt if x[:3]=="dy="),0.)
bpy.ops.wm.open_mainfile(filepath=B if ":" in B else f"{D}/{B}"); s=bpy.context.scene
COL={"paint":(.55,.58,.62),"glassRed":(.7,.03,.03),"glass":(.08,.12,.16),"12":(.08,.12,.16),"11":(.5,.5,.52),"1":(.08,.12,.16),"lights14":(.9,.4,.05),"lights":(.8,.82,.85),"Drl":(1,1,1),"chassis":(.09,.09,.1),"Dashsc":(.05,.05,.06),"engine":(.3,.3,.32),"interior":(.2,.2,.21),"Meshpart2":(.12,.12,.13),"Meshpart":(.45,.46,.5),"Tire":(.05,.05,.05),"Rotor":(.4,.4,.42),"Caliper":(.7,.05,.05),"badges":(.8,.1,.1),"Plate":(.8,.8,.8),"Refl":(.7,.03,.03)}
for o in list(s.objects):
    if o.type!="MESH": 
        if o.type in("CAMERA","LIGHT"): bpy.data.objects.remove(o,do_unlink=True)
        continue
    m=o.get("mat"); o.hide_render=o.hide_render or any(h and (h in o.name) for h in hide) or (only is not None and not any(h in o.name for h in only))
    if m and not o.data.materials:
        c=next((v for k,v in COL.items() if m.startswith(k)),(.25,.25,.26)); o.color=(*c,1)
    elif o.data.materials and o.data.materials[0]: o.color=(*o.data.materials[0].diffuse_color[:3],1)
    if clay: o.color=(.62,.62,.62,1)
s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.color_type="OBJECT"; sh.light="STUDIO"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_specular_highlight=True; s.display.render_aa="8"; s.view_settings.view_transform="Standard"
exec(open(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)),"asgame.py")).read())      # hide back faces like the game does
s.world=bpy.data.worlds.new("w"); sh.background_type="VIEWPORT"; sh.background_color=(.30,.33,.37)
cam=bpy.data.objects.new("cc",bpy.data.cameras.new("cc")); s.collection.objects.link(cam); s.camera=cam; cam.data.type="ORTHO"; cam.data.clip_start=.001
VW=dict(n1=((1,-.6,.05),(.88,-1.00,.28),.42,.65),n2=((1,-.1,-.25),(.88,-1.02,.26),.42,.65),n3=((.45,-1,.1),(.72,-1.98,.45),.75,.8),n4=((1,-.5,.1),(.84,-1.80,.35),.45,.8),n5=((1,-.3,.1),(.90,-.75,.42),.75,.7),n6=((1,.1,.1),(.85,.0,.95),.35,.6),n7=((1,.3,.1),(.80,.95,1.0),.35,.6),n8=((1,-.3,.1),(.84,-.70,.95),.35,.6),q1=((.6,-1,.15),(.6885,-1.93,.740),.05,.7),q2=((.9,-.6,.2),(.822,-1.757,.756),.05,.7),q3=((.3,1,.3),(.606,2.198,.975),.06,.7),q4=((.2,1,.15),(.375,2.30,.812),.08,.7),q5=((0,1,.12),(.375,2.30,.812),.08,.7),q6=((.9,.6,.3),(.606,2.205,.968),.06,.7),zh1=((.6,-1,.15),(.665,-1.90,.735),.22,.6),zh2=((.6,-1,.15),(.50,-1.99,.70),.22,.6),zh3=((.9,-.6,.2),(.80,-1.80,.70),.22,.6),zt1=((.8,1,.3),(.62,2.10,.93),.24,.6),zt2=((1,.5,.15),(.80,1.93,.86),.24,.6),zt3=((.2,1,.15),(.45,2.22,.86),.24,.6),zt4=((1,.5,.6),(.78,1.98,.95),.24,.6),lo1=((1,-.25,-.12),(.88,-.55,.33),.9,.4),lo2=((1,.25,-.12),(.88,.35,.33),.9,.4),lo3=((1,-.5,.06),(.88,-.3,.33),1.2,.4),lo4=((1,.5,-.05),(.88,.3,.33),1.2,.4),band=((0,1,.12),(.22,2.35,.94),.95,.35),bandr=((.8,1,.3),(.55,2.2,.95),.6,.6),side=((1,0,0),(0,.07,.72),4.95,.36),top=((0,0,1),(0,.07,.7),4.95,.45),front=((0,-1,0),(0,0,.72),2.3,.68),rear=((0,1,0),(0,0,.72),2.3,.68),f34=((.75,-1,.32),(0,.05,.68),4.7,.5),r34=((.75,1,.32),(0,.07,.68),4.7,.5),
 nose=((.45,-1,.2),(.3,-2.0,.55),1.9,.6),tail=((.45,1,.2),(.3,2.1,.72),2.0,.62),lampf=((.6,-1,.15),(.62,-1.95,.62),.8,.6),lampr=((.6,1,.2),(.6,2.1,.85),.95,.6),grille=((0,-1,.05),(0,-2.2,.45),1.8,.45),wheel=((1,0,0),(.9,-1.4125,.327),.76,1),wheelr=((1,0,0),(.9,1.4125,.327),.76,1),wh3=((1,-.6,.15),(.88,-1.4125,.33),.8,1),exh=((.3,1,.05),(.4,2.3,.38),1.2,.55),diff=((0,1,-.05),(0,2.35,.4),1.9,.4),mir=((.5,-1,.15),(.95,-.6,.98),.5,.7),mirb=((.3,1,.15),(.95,-.6,.98),.5,.7),spoi=((.35,1,.5),(.3,2.1,1.08),1.3,.5),skirt=((1,-.15,.1),(.88,0,.35),2.2,.35),handle=((1,-.1,.15),(.88,0,.85),.6,.5),flank=((1,-.35,.15),(.88,-.1,.75),2.9,.42),quar=((1,.6,.25),(.75,1.6,.85),2.2,.6),hoodt=((0,-.25,1),(.4,-1.6,.8),1.5,.75),cowl=((.2,-1,.8),(.2,-1.1,.95),1.5,.5),low=((.6,-1,-.35),(0,0,.5),4.8,.45),
 intk=((.35,-1,.1),(.72,-1.95,.34),.6,.7),tlo=((.8,1,.3),(.68,2.05,.86),.55,.7),sail=((1,-.35,.3),(.8,-.72,1.0),.6,.7),
 i1=((-.25,1,.45),(0,-.35,.8),1.6,.65),i2=((0,-1,.6),(0,.4,.7),1.6,.7),i3=((-1,.1,.35),(.3,0,.65),2.2,.6),i4=((0,0,1),(0,.2,.7),2.6,.6),i5=((0,1,.12),(.37,-.35,.85),.8,.7),dr=((.10,1,.34),(.22,-.55,.86),.74,.75),pa=((-.75,.9,.45),(.25,-.45,.82),.95,.75),se=((-.30,-1,.35),(.30,.15,.80),1.05,.75),i6=((0,1,.3),(0,-.4,.7),.9,.8),i7=((1,.05,.1),(-.7,0,.7),2.2,.45))
for n in V.split(","):
    d,c,sc,asp=VW[n]; d=Vector(d).normalized(); s.render.resolution_x=W; s.render.resolution_y=int(W*asp); cam.location=Vector(c)+Vector((0,dy,0))+d*(8 if n[0]!="i" else 1.6); cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.data.ortho_scale=sc
    if n in("top","i4"): cam.rotation_euler=(0,0,math.pi/2)
    s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=90; s.render.filepath=f"{D}/{OUT}_{n}.jpg"; bpy.ops.render.render(write_still=True)
