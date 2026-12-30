# Splits the army tank (art/blender/Abdur/ArmyTank.blend) into parts that can move. blender -b --python build.py -- <folder>
import bpy,bmesh,sys,math
from mathutils import Vector
T=sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.open_mainfile(filepath=T+"/ArmyTank.blend")
dg=bpy.context.evaluated_depsgraph_get(); src=[o for o in bpy.data.objects if o.type=="MESH"]; bags={}
def comps(bm):
    seen=set(); out=[]
    for f in bm.faces:
        if f in seen: continue
        st=[f]; seen.add(f); c=[]
        while st:
            a=st.pop(); c.append(a)
            for v in a.verts:
                for b in v.link_faces:
                    if b not in seen: seen.add(b); st.append(b)
        out.append(c)
    return out
AXLES=[-7.7,-5.7,-3.8,-1.9,0,1.9,3.8,5.7,7.6]
LIFT=0.16  # the turret clears the rails on the deck
def where(name,lo,hi,mid):
    if name in ("Turret","Barrel"): return "T_"+name
    if name=="Tracks":
        if abs(mid.x)<3.6 and mid.z>4: return "T_Links"
        if mid.y<-7.7: return "K_Front"
        if mid.y>7.6: return "K_Rear"
        return "K_Low" if mid.z<1.35 else "K_Top"
    if name in ("Wheels","Hubs"):
        i=min(range(9),key=lambda i:abs(AXLES[i]-mid.y)); return f"{name[0]}{i+1}"
    if name in ("Armour","CamoDark","CamoTan","Details","Glass","Gear"):
        basket=lo.z>=4.5 and hi.x<=3.1 and lo.x>=-3.1 and lo.y>=5.1 and hi.y<=6.2
        own=lo.z>3.95 and hi.z>4.16 and abs(mid.x)<4.3 and -7<mid.y<5.6 and max(abs(lo.x),abs(hi.x))<4.6
        if name=="Details" and lo.y>4.5 and hi.z<4.6: own=False
        if basket or own: return "T_"+name
    return "H_"+name
for o in src:
    bm=bmesh.new(); bm.from_object(o,dg); bm.transform(o.matrix_world)
    for c in comps(bm):
        vs=list({v for f in c for v in f.verts}); lo=Vector([min(v.co[i] for v in vs) for i in range(3)]); hi=Vector([max(v.co[i] for v in vs) for i in range(3)]); mid=(lo+hi)/2
        g=where(o.name,lo,hi,mid)
        if o.name=="Details" and g=="H_Details" and lo.y>4.5 and 3.8<abs(mid.x)<4.8 and lo.z>3.9: # deck boxes out of the turret's way
            for v in vs: v.co.x=math.copysign(4.25+(abs(v.co.x)-3.85)*(0.6/0.9),v.co.x); v.co.y=5.2+(v.co.y-4.6)*0.8
        t=bags.setdefault(g,bmesh.new()); m={v:t.verts.new(v.co+(Vector((0,0,LIFT)) if g[0]=="T" else Vector())) for v in vs}
        for f in c:
            n=t.faces.new([m[v] for v in f.verts]); n.smooth=f.smooth
    bm.free()
for o in src: bpy.data.objects.remove(o)
made=[]
for k,b in sorted(bags.items()):
    bmesh.ops.triangulate(b,faces=b.faces); me=bpy.data.meshes.new(k); b.to_mesh(me); o=bpy.data.objects.new(k,me); bpy.context.collection.objects.link(o); made.append(o); mt=bpy.data.materials.new(k); me.materials.append(mt)
    xs=[v.co for v in me.vertices]; print("PART",k,len(me.polygons),"z",round(min(v.z for v in xs),2),round(max(v.z for v in xs),2),"r",round(max(math.hypot(v.x,v.y) for v in xs),2))
bpy.ops.wm.save_as_mainfile(filepath=T+"/tank_parts.blend"); [o.select_set(True) for o in made]
bpy.ops.export_scene.gltf(filepath=T+"/tank_parts.glb",export_format="GLB",use_selection=True,export_apply=True,export_yup=True)
# does the turning turret touch the hull? (every 6 degrees)
from mathutils.bvhtree import BVHTree
def tree(names,turn=0):
    b=bmesh.new()
    for o in made:
        if o.name in names: 
            me=o.data.copy(); me.transform(__import__("mathutils").Matrix.Rotation(math.radians(turn),4,"Z")); b.from_mesh(me)
    return BVHTree.FromBMesh(b)
H=tree([o.name for o in made if o.name[0]=="H"]); bad=0
for a in range(0,360,6):
    n=len(H.overlap(tree([o.name for o in made if o.name[0]=="T" and o.name!="T_Turret"],a)))
    if n: bad+=1; print("TOUCH",a,n)
print("TOUCH angles",bad)
