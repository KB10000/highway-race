# rough picture of the draft showroom: parts from room.json, the new Suprema, the real camera takes
import bpy,sys,json,math
from mathutils import Vector,Matrix
D,*VS=sys.argv[sys.argv.index("--")+1:]; k=.25
bpy.ops.wm.open_mainfile(filepath=f"{D}/suprema_test.blend"); s=bpy.context.scene; bpy.context.view_layer.update()
C=dict(Body=(.52,.06,.02),Roof=(.52,.06,.02),Mirrors=(.52,.06,.02),Glass=(.02,.03,.04),RearGlass=(.02,.03,.04),Rims=(.10,.10,.11),Calipers=(.5,.02,.02),Chrome=(.4,.4,.42),Trim=(.02,.02,.022),Shadow=(.004,.004,.005),Wheels=(.015,.015,.017),Headlights=(1,1,.95),Taillights=(1,.03,.02))
def mat(n,c,r=.5,m=0,e=0,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; q=x.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value=(*c,1); q.inputs["Roughness"].default_value=r; q.inputs["Metallic"].default_value=m; q.inputs["Alpha"].default_value=a
    if e: q.inputs["Emission Color"].default_value=(*c,1); q.inputs["Emission Strength"].default_value=e
    if a<1: x.surface_render_method="BLENDED"
    return x
R=json.load(open(f"{D}/showroom/room.json")); lin=lambda c:tuple(x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in c)
Oy=3200; conv=lambda x,y,z:Vector((x*k,-z*k,(y-Oy)*k)); c=R["car"]; pos=conv(*c[:3]); h=Vector((-c[5],c[11],0)); rot=math.atan2(h.y,h.x)+math.pi/2; T=Matrix.Translation(pos)@Matrix.Rotation(rot,4,"Z")
car=[o for o in s.objects if o.type=="MESH"]
for o in s.objects:
    if o.type!="MESH": o.hide_render=True
for o in car:
    n=o.name.split(".")[0].split("_")[0]; m=mat(n,C.get(n,(.03,.03,.033)),.25 if n in("Body","Roof","Mirrors") else .1 if "Glass" in n else .5,0,3 if n in("Headlights","Taillights") else 0,.2 if n=="LampCover" else .5 if n=="TailLens" else 1)
    o.data.materials.clear(); o.data.materials.append(m); o.hide_render=False; w=o.matrix_world.copy(); o.matrix_world=T@w
    q=o.copy(); q.matrix_world=T@Matrix.Scale(-1,4,(0,0,1))@w; s.collection.objects.link(q)
bpy.ops.mesh.primitive_cube_add(size=1); cube=bpy.context.object.data; bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=.5,depth=1,rotation=(0,math.pi/2,0)); bpy.ops.object.transform_apply(); cyl=bpy.context.object.data
for o in list(s.objects):
    if o.data in(cube,cyl): s.collection.objects.unlink(o) if o.name in s.collection.objects else bpy.data.objects.remove(o)
F=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1))); MM={}
for p in R["parts"]:
    c=p["c"]; M=Matrix(((c[3],c[4],c[5],c[0]*k),(c[6],c[7],c[8],(c[1]-Oy)*k),(c[9],c[10],c[11],c[2]*k),(0,0,0,1)))
    W=F@M; L=p.get("light")
    if L:
        l=bpy.data.lights.new(p["n"],"SPOT" if L["a"] else "POINT"); l.color=L["c"]; l.energy=L["b"]*(1000 if L["a"] else 220)*(L["r"]/48)**1; l.shadow_soft_size=.5
        if L["a"]: l.spot_size=math.radians(L["a"]); l.spot_blend=.6
        o=bpy.data.objects.new(p["n"],l); o.matrix_world=W; s.collection.objects.link(o)
    if p["t"]>=1: continue
    key=(tuple(p["col"]),p["neon"],p["t"]); 
    if key not in MM: MM[key]=mat(str(key),lin(p["col"]),.35,0,2.2 if p["neon"] else 0,1-p["t"])
    o=bpy.data.objects.new(p["n"],(cyl if p["cyl"] else cube).copy()); o.data.materials.clear(); o.data.materials.append(MM[key]); o.matrix_world=W@Matrix.Diagonal((*[x*k for x in p["s"]],1)); s.collection.objects.link(o)
    if p["n"] in("Lens","Lamp") or p["neon"]: o.visible_shadow=False
    if p["n"]=="LogoBoard":
        for i,(tx,co) in enumerate((("UNTITLED",(1,1,1)),("HIGHWAY",(1,.2,.02)))):
            t=bpy.data.curves.new("t","FONT"); t.body=tx; t.size=.95; t.align_x="RIGHT" if i==0 else "LEFT"; t.materials.append(mat(tx,co,.5,0,2)); q=bpy.data.objects.new("t",t); s.collection.objects.link(q); q.matrix_world=Matrix.Translation(W.translation+Vector((-.08,-.1 if i else .1,0)))@Matrix.Rotation(-math.pi/2,4,"Z")@Matrix.Rotation(math.pi/2,4,"X")
g=mat("av",(.35,.35,.38))
base=Matrix(((c:=R["car"])and(c[3],c[4],c[5],c[0]*k),(c[6],c[7],c[8],(c[1]-Oy)*k),(c[9],c[10],c[11],c[2]*k),(0,0,0,1)))
A=F@(base@Vector((-6*k,0,-2*k)))
for x,z,sx,sz in ((0,3,1,2),(0,4.6,1.2,1.2),(-1.5,3,1,2),(1.5,3,1,2),(-.5,1,1,2),(.5,1,1,2)):
    o=bpy.data.objects.new("a",cube.copy()); o.data.materials.append(g); sx=2 if (x,z)==(0,3) else sx; o.matrix_world=Matrix.Translation(A+Vector((0,x*k,z*k)))@Matrix.Diagonal((k,sx*k,sz*k,1)); s.collection.objects.link(o)
w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.02,.022,.03,1)
s.render.engine="BLENDER_EEVEE"; s.eevee.taa_render_samples=24; s.view_settings.view_transform="Standard"; s.render.resolution_x=960; s.render.resolution_y=540; s.render.image_settings.file_format="JPEG"
TK=[(38,(180,30,4.4),(218,26,3),(0,1.9,0)),(34,(236,25,1.5),(226,20,1.2),(0,1.9,-1.5)),(32,(277,30,2.4),(303,30,2.4),(0,1.9,0)),(36,(344,28,4.4),(362,25,2.6),(0,2,1)),(30,(214,17,2.7),(224,15,2.3),(1.6,2,-7))]
cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera=cam; cam.data.sensor_fit="VERTICAL"; cam.data.clip_start=.02
for v in VS:
    i,t=v.split(":"); fov,a,b,l=TK[int(i)]; t=float(t); an,fr,he=[a[j]+(b[j]-a[j])*t for j in range(3)]; an=math.radians(an); B=R["car"]
    eye=conv(B[0]+math.cos(an)*fr,B[1]+he,B[2]+math.sin(an)*fr); tg=F@(base@Vector([x*k for x in l])); cam.location=eye; cam.rotation_euler=(tg-eye).to_track_quat("-Z","Y").to_euler(); cam.data.angle=math.radians(fov)
    s.render.filepath=f"{D}/compare/sr_{i}_{t}.jpg"; bpy.ops.render.render(write_still=True)
